import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

struct RGBA {
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var a: UInt8
}

func loadPNG(_ path: String) -> (width: Int, height: Int, pixels: [UInt8])? {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let cgImg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        print("ERROR: Failed to load \(path)")
        return nil
    }
    let w = cgImg.width
    let h = cgImg.height
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
    guard let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: bitmapInfo.rawValue) else {
        return nil
    }
    ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: w, height: h))
    // Un-premultiply if needed (source green screens are opaque alpha=255)
    return (w, h, data)
}

func savePNG(_ path: String, width: Int, height: Int, pixels: [UInt8]) {
    var data = pixels
    // Premultiply alpha for CGImage
    for i in stride(from: 0, to: data.count, by: 4) {
        let a = Int(data[i + 3])
        if a == 0 {
            data[i] = 0; data[i + 1] = 0; data[i + 2] = 0
        } else if a < 255 {
            data[i] = UInt8((Int(data[i]) * a) / 255)
            data[i + 1] = UInt8((Int(data[i + 1]) * a) / 255)
            data[i + 2] = UInt8((Int(data[i + 2]) * a) / 255)
        }
    }
    let cs = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
    guard let ctx = CGContext(data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: cs, bitmapInfo: bitmapInfo.rawValue),
          let cgImg = ctx.makeImage() else {
        print("ERROR: Failed to create CGImage for \(path)")
        return
    }
    let url = URL(fileURLWithPath: path)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        print("ERROR: Failed to create destination \(path)")
        return
    }
    CGImageDestinationAddImage(dest, cgImg, nil)
    if !CGImageDestinationFinalize(dest) {
        print("ERROR: Failed to finalize \(path)")
    }
}

/// Remove chroma-key pure green background + anti-aliased fringe + green spill
func chromaKeyAndDespill(_ pixels: inout [UInt8], width: Int, height: Int, hardPixelArt: Bool) {
    let n = width * height
    var isBg = [Bool](repeating: false, count: n)
    var queue = [Int]()
    queue.reserveCapacity(n / 2)

    @inline(__always)
    func isGreenSeed(_ idx: Int) -> Bool {
        let p = idx * 4
        let r = Int(pixels[p])
        let g = Int(pixels[p + 1])
        let b = Int(pixels[p + 2])
        let maxRB = max(r, b)
        let excess = g - maxRB
        return g > 130 && excess > 48
    }

    // Seed from all 4 image borders
    for x in 0..<width {
        let top = x
        let bot = (height - 1) * width + x
        if !isBg[top] && isGreenSeed(top) { isBg[top] = true; queue.append(top) }
        if !isBg[bot] && isGreenSeed(bot) { isBg[bot] = true; queue.append(bot) }
    }
    for y in 0..<height {
        let left = y * width
        let right = y * width + (width - 1)
        if !isBg[left] && isGreenSeed(left) { isBg[left] = true; queue.append(left) }
        if !isBg[right] && isGreenSeed(right) { isBg[right] = true; queue.append(right) }
    }

    // Also seed interior enclosed bright-green holes (e.g. between legs, under arms, inside cloak/weapon loops)
    for idx in 0..<n {
        if !isBg[idx] {
            let p = idx * 4
            let r = Int(pixels[p])
            let g = Int(pixels[p + 1])
            let b = Int(pixels[p + 2])
            let excess = g - max(r, b)
            if g > 185 && excess > 95 {
                isBg[idx] = true
                queue.append(idx)
            }
        }
    }

    // BFS flood-fill through green pixels
    var head = 0
    while head < queue.count {
        let cur = queue[head]
        head += 1
        let cx = cur % width
        let cy = cur / width
        let neighbors = [
            cx > 0 ? cur - 1 : -1,
            cx + 1 < width ? cur + 1 : -1,
            cy > 0 ? cur - width : -1,
            cy + 1 < height ? cur + width : -1
        ]
        for nb in neighbors where nb >= 0 && !isBg[nb] {
            if isGreenSeed(nb) {
                isBg[nb] = true
                queue.append(nb)
            }
        }
    }

    // Apply alpha=0 to background
    for idx in 0..<n where isBg[idx] {
        pixels[idx * 4 + 3] = 0
    }

    // Edge fringe cleanup & green despill (2-ring pass around transparent background)
    var isEdge = [Bool](repeating: false, count: n)
    for y in 0..<height {
        for x in 0..<width {
            let idx = y * width + x
            if isBg[idx] { continue }
            var touchesBg = false
            for dy in -1...1 {
                for dx in -1...1 {
                    let nx = x + dx, ny = y + dy
                    if nx >= 0 && nx < width && ny >= 0 && ny < height {
                        if isBg[ny * width + nx] { touchesBg = true; break }
                    }
                }
                if touchesBg { break }
            }
            if touchesBg { isEdge[idx] = true }
        }
    }

    for idx in 0..<n {
        if isBg[idx] { continue }
        let p = idx * 4
        let r = Int(pixels[p])
        let g = Int(pixels[p + 1])
        let b = Int(pixels[p + 2])
        let maxRB = max(r, b)
        let excess = g - maxRB

        if isEdge[idx] {
            if excess > 22 {
                if hardPixelArt && excess > 32 {
                    pixels[p + 3] = 0
                } else {
                    // Soft alpha fade + complete green despill
                    let alphaF = max(0.0, min(1.0, 1.0 - Double(excess - 16) / 60.0))
                    pixels[p + 3] = UInt8(alphaF * 255.0)
                    pixels[p + 1] = UInt8(maxRB)
                }
            } else if excess > 0 {
                // Despill subtle green reflection on outline
                pixels[p + 1] = UInt8(maxRB)
            }
        } else if excess > 28 && g > 110 {
            // Subtle despill on 2nd-ring halo pixels (e.g. glow/hair fringe)
            pixels[p + 1] = UInt8(min(g, maxRB + 12))
        }
    }
}

func extractSubImage(_ src: [UInt8], srcW: Int, rx: Int, ry: Int, rw: Int, rh: Int) -> [UInt8] {
    var out = [UInt8](repeating: 0, count: rw * rh * 4)
    for y in 0..<rh {
        let sOff = ((ry + y) * srcW + rx) * 4
        let dOff = (y * rw) * 4
        out.replaceSubrange(dOff..<(dOff + rw * 4), with: src[sOff..<(sOff + rw * 4)])
    }
    return out
}

func bboxAlpha(_ pixels: [UInt8], w: Int, h: Int, alphaThresh: UInt8 = 16) -> (minX: Int, minY: Int, maxX: Int, maxY: Int) {
    var minX = w, minY = h, maxX = -1, maxY = -1
    for y in 0..<h {
        for x in 0..<w {
            if pixels[(y * w + x) * 4 + 3] >= alphaThresh {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
    }
    if maxX < minX { return (0, 0, w - 1, h - 1) }
    return (minX, minY, maxX, maxY)
}

func resizeAndPlace(_ src: [UInt8], srcW: Int, srcH: Int, dstW: Int, dstH: Int, dstRect: CGRect, nearest: Bool) -> [UInt8] {
    var sData = src
    for i in stride(from: 0, to: sData.count, by: 4) {
        let a = Int(sData[i + 3])
        if a == 0 {
            sData[i] = 0; sData[i + 1] = 0; sData[i + 2] = 0
        } else if a < 255 {
            sData[i] = UInt8((Int(sData[i]) * a) / 255)
            sData[i + 1] = UInt8((Int(sData[i + 1]) * a) / 255)
            sData[i + 2] = UInt8((Int(sData[i + 2]) * a) / 255)
        }
    }
    let cs = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
    guard let sCtx = CGContext(data: &sData, width: srcW, height: srcH, bitsPerComponent: 8, bytesPerRow: srcW * 4, space: cs, bitmapInfo: bitmapInfo.rawValue),
          let sImg = sCtx.makeImage() else {
        return [UInt8](repeating: 0, count: dstW * dstH * 4)
    }
    var out = [UInt8](repeating: 0, count: dstW * dstH * 4)
    guard let dCtx = CGContext(data: &out, width: dstW, height: dstH, bitsPerComponent: 8, bytesPerRow: dstW * 4, space: cs, bitmapInfo: bitmapInfo.rawValue) else {
        return out
    }
    dCtx.interpolationQuality = nearest ? .none : .high
    // CGContext origin is bottom-left; flip vertically when specifying top-down rect
    let cgRect = CGRect(x: dstRect.origin.x, y: CGFloat(dstH) - dstRect.origin.y - dstRect.size.height, width: dstRect.size.width, height: dstRect.size.height)
    dCtx.draw(sImg, in: cgRect)

    // Un-premultiply back to straight RGBA
    for i in stride(from: 0, to: out.count, by: 4) {
        let a = Int(out[i + 3])
        if a > 0 && a < 255 {
            out[i] = UInt8(min(255, (Int(out[i]) * 255) / a))
            out[i + 1] = UInt8(min(255, (Int(out[i + 1]) * 255) / a))
            out[i + 2] = UInt8(min(255, (Int(out[i + 2]) * 255) / a))
        }
    }
    return out
}

// ============================================================================
//  1. PROCESS 4 EXPRESSION SHEETS (3x2 = 24 PORTRAITS)
// ============================================================================
let projectRoot = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/splatblade_godot"
let exprDir = "\(projectRoot)/gemini_refs/表情板"
let portraitOutDir = "\(projectRoot)/assets/portraits"
let exprNames = ["neutral", "smile", "surprised", "angry", "sad", "determined"]
let charExprMap: [(cn: String, id: String)] = [
    ("艾什", "ash"),
    ("莱拉", "lyra"),
    ("米娅", "mia"),
    ("凯恩", "kain"),
]

func resolveRefPath(_ dir: String, _ baseName: String) -> String? {
    let fm = FileManager.default
    for ext in ["jpg", "jpeg", "png", "webp"] {
        let p = "\(dir)/\(baseName).\(ext)"
        if fm.fileExists(atPath: p) { return p }
    }
    return nil
}

print("=== Processing Expression Sheets ===")
for item in charExprMap {
    guard let inPath = resolveRefPath(exprDir, "\(item.cn)_表情板"),
          let loaded = loadPNG(inPath) else {
        print("  SKIP: Missing expression sheet for \(item.cn)")
        continue
    }
    let cellW = loaded.width / 3
    let cellH = loaded.height / 2

    var cells = [[UInt8]]()
    var uMinX = cellW, uMinY = cellH, uMaxX = 0, uMaxY = 0

    for idx in 0..<6 {
        let col = idx % 3
        let row = idx / 3
        var sub = extractSubImage(loaded.pixels, srcW: loaded.width, rx: col * cellW, ry: row * cellH, rw: cellW, rh: cellH)
        chromaKeyAndDespill(&sub, width: cellW, height: cellH, hardPixelArt: false)
        let bb = bboxAlpha(sub, w: cellW, h: cellH, alphaThresh: 20)
        uMinX = min(uMinX, bb.minX)
        uMinY = min(uMinY, bb.minY)
        uMaxX = max(uMaxX, bb.maxX)
        uMaxY = max(uMaxY, bb.maxY)
        cells.append(sub)
    }

    // Shared union bounding box across all 6 expressions so head never shifts when changing emotion!
    let pad = 12
    let cropX = max(0, uMinX - pad)
    let cropY = max(0, uMinY - pad)
    let cropW = min(cellW - cropX, (uMaxX - uMinX + 1) + pad * 2)
    let cropH = min(cellH - cropY, (uMaxY - uMinY + 1) + pad * 2)
    let outSize = 512
    let scale = min(Double(outSize - 24) / Double(cropW), Double(outSize - 24) / Double(cropH))
    let drawW = Double(cropW) * scale
    let drawH = Double(cropH) * scale
    let drawX = (Double(outSize) - drawW) * 0.5
    let drawY = Double(outSize) - drawH - 4.0

    for idx in 0..<6 {
        let cropped = extractSubImage(cells[idx], srcW: cellW, rx: cropX, ry: cropY, rw: cropW, rh: cropH)
        let finalPx = resizeAndPlace(cropped, srcW: cropW, srcH: cropH, dstW: outSize, dstH: outSize, dstRect: CGRect(x: drawX, y: drawY, width: drawW, height: drawH), nearest: false)
        let outPath = "\(portraitOutDir)/portrait_\(item.id)_\(exprNames[idx]).png"
        savePNG(outPath, width: outSize, height: outSize, pixels: finalPx)
        if idx == 0 {
            savePNG("\(portraitOutDir)/portrait_\(item.id).png", width: outSize, height: outSize, pixels: finalPx)
        }
    }
    print("  [OK] \(item.id): 6 expressions + base portrait -> 512x512 (src=\(URL(fileURLWithPath: inPath).lastPathComponent), union crop \(cropW)x\(cropH))")
}

// ============================================================================
//  2. PROCESS 4 PIXEL SPRITE SHEETS (SUPPORTS BOTH 4-ROW 16:9 GRID & 1-ROW STRIP)
// ============================================================================
let spriteDir = "\(projectRoot)/gemini_refs/像素序列图"
let spriteOutDir = "\(projectRoot)/assets/sprites"

struct SpriteSpec {
    let cn: String
    let stem: String
    let expectedFrames: Int
    let actionName: String // "attack" or "cast"
    let actionCount: Int
}

let spriteSpecs: [SpriteSpec] = [
    SpriteSpec(cn: "艾什", stem: "hero_ash", expectedFrames: 22, actionName: "attack", actionCount: 6),
    SpriteSpec(cn: "凯恩", stem: "boss_kain", expectedFrames: 22, actionName: "attack", actionCount: 6),
    SpriteSpec(cn: "莱拉", stem: "hero_lyra", expectedFrames: 20, actionName: "cast", actionCount: 4),
    SpriteSpec(cn: "米娅", stem: "hero_mia", expectedFrames: 20, actionName: "cast", actionCount: 4),
]

func stripEdgeBleed(_ sub: inout [UInt8], sw: Int, sh: Int) {
    var visited = [Bool](repeating: false, count: sw * sh)
    var components = [(pixels: [Int], touchesEdge: Bool)]()
    var totalOpaque = 0
    for y in 0..<sh {
        for x in 0..<sw {
            let idx = y * sw + x
            if visited[idx] || sub[idx * 4 + 3] < 24 { continue }
            var q = [idx]
            visited[idx] = true
            var head = 0
            var touchesEdge = false
            while head < q.count {
                let cur = q[head]; head += 1
                let cx = cur % sw; let cy = cur / sw
                if cx <= 2 || cx >= sw - 3 { touchesEdge = true }
                for dy in -1...1 {
                    for dx in -1...1 {
                        if dx == 0 && dy == 0 { continue }
                        let nx = cx + dx; let ny = cy + dy
                        if nx >= 0 && nx < sw && ny >= 0 && ny < sh {
                            let ni = ny * sw + nx
                            if !visited[ni] && sub[ni * 4 + 3] >= 24 {
                                visited[ni] = true
                                q.append(ni)
                            }
                        }
                    }
                }
            }
            totalOpaque += q.count
            components.append((q, touchesEdge))
        }
    }
    let maxDropArea = max(120, Int(Double(totalOpaque) * 0.06))
    for comp in components {
        if comp.touchesEdge && comp.pixels.count < maxDropArea {
            for idx in comp.pixels {
                sub[idx * 4 + 3] = 0
            }
        }
    }
}

struct FrameCrop {
    let pixels: [UInt8]
    let w: Int
    let h: Int
    let footY: Int
}

print("\n=== Processing Pixel Sprite Sheets ===")
for spec in spriteSpecs {
    guard let inPath = resolveRefPath(spriteDir, "\(spec.cn)_像素序列图"),
          var loaded = loadPNG(inPath) else {
        print("  SKIP: Missing pixel sprite sheet for \(spec.cn)")
        continue
    }
    let w = loaded.width
    let h = loaded.height
    chromaKeyAndDespill(&loaded.pixels, width: w, height: h, hardPixelArt: true)

    let groupCounts = [4, 6, 6, spec.actionCount]
    var frames = [FrameCrop]()
    var maxW = 1
    var maxH = 1

    let isFourRowGrid = (Double(w) / Double(h)) < 3.0
    if isFourRowGrid {
        var rowCount = [Int](repeating: 0, count: h)
        for y in 0..<h {
            var c = 0
            for x in 0..<w {
                if loaded.pixels[(y * w + x) * 4 + 3] >= 32 { c += 1 }
            }
            rowCount[y] = c
        }
        var rowSpans = [(start: Int, end: Int)]()
        var inR = false, rStart = 0
        for y in 0..<h {
            if rowCount[y] >= 8 {
                if !inR { inR = true; rStart = y }
            } else if inR {
                rowSpans.append((rStart, y - 1))
                inR = false
            }
        }
        if inR { rowSpans.append((rStart, h - 1)) }
        var rowBands = [(start: Int, end: Int)]()
        for sp in rowSpans {
            if let last = rowBands.last, sp.start - last.end <= 24 {
                rowBands[rowBands.count - 1].end = sp.end
            } else {
                rowBands.append(sp)
            }
        }
        rowBands = rowBands.filter { ($0.end - $0.start + 1) >= 80 }
        if rowBands.count != 4 {
            rowBands = (0..<4).map { r in (r * h / 4, (r + 1) * h / 4 - 1) }
        }

        for (rIdx, rb) in rowBands.enumerated() {
            let k = groupCounts[rIdx]
            let rh = rb.end - rb.start + 1
            var colCount = [Int](repeating: 0, count: w)
            for x in 0..<w {
                var c = 0
                for y in rb.start...rb.end {
                    if loaded.pixels[(y * w + x) * 4 + 3] >= 32 { c += 1 }
                }
                colCount[x] = c
            }
            var rawSpans = [(start: Int, end: Int)]()
            var inS = false, sStart = 0
            for x in 0..<w {
                if colCount[x] >= 3 {
                    if !inS { inS = true; sStart = x }
                } else if inS {
                    rawSpans.append((sStart, x - 1))
                    inS = false
                }
            }
            if inS { rawSpans.append((sStart, w - 1)) }
            var spans = [(start: Int, end: Int)]()
            for gap in [28, 44, 16, 60] {
                var m = [(start: Int, end: Int)]()
                for sp in rawSpans {
                    if let last = m.last, sp.start - last.end <= gap {
                        m[m.count - 1].end = sp.end
                    } else {
                        m.append(sp)
                    }
                }
                m = m.filter { ($0.end - $0.start + 1) >= 40 }
                if m.count == k { spans = m; break }
            }
            if spans.count != k {
                let rowMinX = rawSpans.first?.start ?? 0
                let rowMaxX = rawSpans.last?.end ?? (w - 1)
                let rw = Double(rowMaxX - rowMinX + 1)
                var cuts = [rowMinX]
                for i in 1..<k {
                    let approx = rowMinX + Int(round(rw * Double(i) / Double(k)))
                    let lo = max(rowMinX + 10, approx - 60)
                    let hi = min(rowMaxX - 10, approx + 60)
                    var bestX = approx, bestV = Int.max, bestD = Int.max
                    for x in lo...hi {
                        let v = colCount[x]; let d = abs(x - approx)
                        if v < bestV || (v == bestV && d < bestD) { bestV = v; bestX = x; bestD = d }
                    }
                    cuts.append(bestX)
                }
                cuts.append(rowMaxX + 1)
                spans = (0..<k).map { i in (cuts[i], cuts[i + 1] - 1) }
            }
            for sp in spans {
                let sw = sp.end - sp.start + 1
                var sub = extractSubImage(loaded.pixels, srcW: w, rx: sp.start, ry: rb.start, rw: sw, rh: rh)
                stripEdgeBleed(&sub, sw: sw, sh: rh)
                let bb = bboxAlpha(sub, w: sw, h: rh, alphaThresh: 32)
                let fw = bb.maxX - bb.minX + 1
                let fh = bb.maxY - bb.minY + 1
                let tight = extractSubImage(sub, srcW: sw, rx: bb.minX, ry: bb.minY, rw: fw, rh: fh)
                frames.append(FrameCrop(pixels: tight, w: fw, h: fh, footY: bb.maxY))
                maxW = max(maxW, fw)
                maxH = max(maxH, fh)
            }
        }
        print("  \(spec.stem): 4-row grid -> \(frames.count) frames (expected \(spec.expectedFrames))")
    } else {
        var colCount = [Int](repeating: 0, count: w)
        for x in 0..<w {
            var c = 0
            for y in 0..<h {
                if loaded.pixels[(y * w + x) * 4 + 3] >= 32 { c += 1 }
            }
            colCount[x] = c
        }
        var rawSpans = [(start: Int, end: Int)]()
        var inSpan = false, sStart = 0
        for x in 0..<w {
            if colCount[x] >= 3 {
                if !inSpan { inSpan = true; sStart = x }
            } else if inSpan {
                rawSpans.append((sStart, x - 1))
                inSpan = false
            }
        }
        if inSpan { rawSpans.append((sStart, w - 1)) }

        var groups = [(start: Int, end: Int)]()
        for gapThresh in [44, 65, 95, 130] {
            var g = [(start: Int, end: Int)]()
            for sp in rawSpans {
                if let last = g.last, sp.start - last.end <= gapThresh {
                    g[g.count - 1].end = sp.end
                } else {
                    g.append(sp)
                }
            }
            g = g.filter { ($0.end - $0.start + 1) >= 200 }
            if g.count == 4 { groups = g; break }
        }
        if groups.count != 4 {
            print("  WARNING: Expected 4 action groups for \(spec.stem), got \(groups.count)")
            continue
        }
        var merged = [(start: Int, end: Int)]()
        for (gIdx, grp) in groups.enumerated() {
            let k = groupCounts[gIdx]
            let gW = Double(grp.end - grp.start + 1)
            var cuts = [grp.start]
            for i in 1..<k {
                let approx = grp.start + Int(round(gW * Double(i) / Double(k)))
                let searchLo = max(grp.start + 10, approx - 48)
                let searchHi = min(grp.end - 10, approx + 48)
                var bestX = approx, bestVal = Int.max, bestDist = Int.max
                for x in searchLo...searchHi {
                    let v = colCount[x]; let d = abs(x - approx)
                    if v < bestVal || (v == bestVal && d < bestDist) { bestVal = v; bestX = x; bestDist = d }
                }
                cuts.append(bestX)
            }
            cuts.append(grp.end + 1)
            for i in 0..<k { merged.append((cuts[i], cuts[i + 1] - 1)) }
        }
        print("  \(spec.stem): 1-row strip -> \(merged.count) frames (expected \(spec.expectedFrames))")
        for sp in merged {
            let sw = sp.end - sp.start + 1
            var sub = extractSubImage(loaded.pixels, srcW: w, rx: sp.start, ry: 0, rw: sw, rh: h)
            stripEdgeBleed(&sub, sw: sw, sh: h)
            let bb = bboxAlpha(sub, w: sw, h: h, alphaThresh: 32)
            let fw = bb.maxX - bb.minX + 1
            let fh = bb.maxY - bb.minY + 1
            let tight = extractSubImage(sub, srcW: sw, rx: bb.minX, ry: bb.minY, rw: fw, rh: fh)
            frames.append(FrameCrop(pixels: tight, w: fw, h: fh, footY: bb.maxY))
            maxW = max(maxW, fw)
            maxH = max(maxH, fh)
        }
    }

    guard frames.count == spec.expectedFrames else {
        print("  ERROR: Frame count mismatch for \(spec.stem): got \(frames.count), expected \(spec.expectedFrames)")
        continue
    }

    // Proportional cross-character height normalization based on each character's idle frame height
    // so Kain (192px) > Ash (180px) >= Lyra (176px) > Mia (162px), matching canon heights in Godot!
    let targetIdleH: Double
    switch spec.stem {
    case "boss_kain": targetIdleH = 192.0
    case "hero_ash":  targetIdleH = 180.0
    case "hero_lyra": targetIdleH = 176.0
    case "hero_mia":  targetIdleH = 162.0
    default:          targetIdleH = 178.0
    }
    let idleH = Double(max(frames[0].h, 1))
    let cellSize = 256
    let padBottom = 8
    let baseScale = targetIdleH / idleH

    func buildStrip(_ indices: Range<Int>, outPath: String) {
        let count = indices.count
        let stripW = cellSize * count
        var strip = [UInt8](repeating: 0, count: stripW * cellSize * 4)

        for (i, fIdx) in indices.enumerated() {
            let f = frames[fIdx]
            let s = min(baseScale, Double(cellSize - 4) / Double(max(f.w, 1)), Double(cellSize - padBottom - 4) / Double(max(f.h, 1)))
            let dw = Double(f.w) * s
            let dh = Double(f.h) * s
            let dx = (Double(cellSize) - dw) * 0.5
            let dy = Double(cellSize - padBottom) - dh
            let cellPx = resizeAndPlace(f.pixels, srcW: f.w, srcH: f.h, dstW: cellSize, dstH: cellSize, dstRect: CGRect(x: dx, y: dy, width: dw, height: dh), nearest: false)
            for y in 0..<cellSize {
                let sOff = y * cellSize * 4
                let dOff = (y * stripW + i * cellSize) * 4
                strip.replaceSubrange(dOff..<(dOff + cellSize * 4), with: cellPx[sOff..<(sOff + cellSize * 4)])
            }
        }
        savePNG(outPath, width: stripW, height: cellSize, pixels: strip)
    }

    buildStrip(0..<1, outPath: "\(spriteOutDir)/\(spec.stem).png")
    buildStrip(0..<4, outPath: "\(spriteOutDir)/\(spec.stem)_combat_idle.png")
    buildStrip(4..<10, outPath: "\(spriteOutDir)/\(spec.stem)_walk.png")
    buildStrip(10..<16, outPath: "\(spriteOutDir)/\(spec.stem)_run.png")
    buildStrip(16..<(16 + spec.actionCount), outPath: "\(spriteOutDir)/\(spec.stem)_\(spec.actionName).png")
    print("  [OK] \(spec.stem): exported base(1f), combat_idle(4f), walk(6f), run(6f), \(spec.actionName)(\(spec.actionCount)f) @ 256x256/frame (idleH=\(Int(idleH))->\(Int(targetIdleH))px, baseScale=\(String(format: "%.3f", baseScale)))")
}
print("\n=== ALL DONE ===")
