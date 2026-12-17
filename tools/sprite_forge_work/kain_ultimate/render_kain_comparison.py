#!/usr/bin/env python3
"""
Render the 1920x1080 @ 60fps offline comparison video for Captain Kain's
dedicated Ultimate sprite animation:
  docs/visuals/boss-kain-ultimate-comparison.mp4

Sections included (A–G):
  A. Actual CG tail -> Old normal attack (boss_kain_attack.png: F0 upright reset -> F3)
  B. Actual CG tail -> New dedicated Ultimate (boss_kain_ultimate.png: F0-F3 -> F4 hold -> F5-F7)
  C. Synchronized side-by-side Old vs New (exact Godot battle timing)
  D. New Ultimate at 0.5x slow motion
  E. New Ultimate at exact 1:1 native pixel resolution (352x256)
  F. New Ultimate seamless handoff into animated combat_idle (5.2 fps)
  G. Original facing (Right) vs Horizontally Flipped (Left, flip_h=true)

Uses actual trimmed CG docs/visuals/boss-kain-ultimate-28f.mp4.
Explicitly labeled as an offline composite preview not yet integrated into Godot.
"""

import json
import os
import subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
WORK_DIR = os.path.join(ROOT, "tools", "sprite_forge_work", "kain_ultimate")
SPRITES_DIR = os.path.join(ROOT, "splatblade_godot", "assets", "sprites")
CG_MP4 = os.path.join(ROOT, "docs", "visuals", "boss-kain-ultimate-28f.mp4")
OUT_MP4 = os.path.join(ROOT, "docs", "visuals", "boss-kain-ultimate-comparison.mp4")

W, H = 1920, 1080
FPS = 60
IDLE_FPS = 5.2

# Exact Godot timing from BridgeTacticsManager.gd
DASH_S = 0.22
HITSTOP_S = 0.133
RETURN_S = 0.34
TOTAL_ACTION_S = DASH_S + HITSTOP_S + RETURN_S  # 0.693s


def load_font(size: int):
    for fp in (
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
    ):
        if os.path.exists(fp):
            try:
                return ImageFont.truetype(fp, size)
            except Exception:
                pass
    return ImageFont.load_default()


F_TITLE = load_font(30)
F_SUB = load_font(20)
F_BADGE = load_font(18)
F_CAP = load_font(22)
F_SM = load_font(16)


def decode_cg_frames(mp4_path: str, target_w: int, target_h: int) -> list[Image.Image]:
    """Decode all 28 frames of boss-kain-ultimate-28f.mp4 into RGB PIL Images."""
    cmd = [
        "ffmpeg", "-v", "error", "-i", mp4_path,
        "-vf", f"scale={target_w}:{target_h}:flags=lanczos",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "-"
    ]
    raw = subprocess.check_output(cmd)
    frame_bytes = target_w * target_h * 3
    n = len(raw) // frame_bytes
    frames = []
    for i in range(n):
        buf = raw[i * frame_bytes:(i + 1) * frame_bytes]
        frames.append(Image.frombytes("RGB", (target_w, target_h), buf))
    return frames


def slice_sheet(path: str, n_frames: int) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    fw = im.width // n_frames
    return [im.crop((i * fw, 0, (i + 1) * fw, im.height)) for i in range(n_frames)]


def new_ult_frame_index(t: float) -> tuple[int, str]:
    """Return (frame_idx, phase_label) for new 8-frame Ultimate at time t."""
    if t < DASH_S:
        idx = min(3, int(t / (DASH_S / 4.0)))
        return idx, "低身蓄势→高速突进 (0.00–0.22s)"
    if t < DASH_S + HITSTOP_S:
        return 4, "0.22s 奥义命中 + 0.133s 停顿"
    if t < TOTAL_ACTION_S:
        rt = t - (DASH_S + HITSTOP_S)
        if rt < 0.115:
            return 5, "爆发余势 (返回阶段 0.34s)"
        elif rt < 0.230:
            return 6, "收势回稳 (返回阶段 0.34s)"
        else:
            return 7, "回归战斗待机 (返回阶段 0.34s)"
    return -1, "战斗待机循环 (5.2 fps)"


def old_atk_frame_index(t: float) -> tuple[int, str]:
    """Reproduce current Godot behavior: F0 upright reset during 0.22s dash -> F3 hitstop -> F4/F5 return."""
    if t < DASH_S:
        return 0, "旧逻辑：切普通攻击 F0（突然直立举剑）"
    if t < DASH_S + HITSTOP_S:
        return 3, "旧逻辑：0.22s 直接跳 F3 命中停顿"
    if t < TOTAL_ACTION_S:
        rt = t - (DASH_S + HITSTOP_S)
        return (4 if rt < 0.17 else 5), "旧逻辑：F4–F5 收招返回"
    return -1, "战斗待机循环 (5.2 fps)"


def make_base_frame(section_code: str, section_title: str, subtitle: str) -> Image.Image:
    im = Image.new("RGB", (W, H), (14, 17, 25))
    dr = ImageDraw.Draw(im)
    # Top header
    dr.rectangle([0, 0, W, 88], fill=(22, 26, 38))
    dr.rectangle([0, 86, W, 90], fill=(186, 46, 56))
    # Section badge
    dr.rectangle([28, 18, 92, 68], fill=(186, 46, 56))
    dr.text((49, 26), section_code, fill=(255, 248, 236), font=F_TITLE)
    dr.text((112, 16), section_title, fill=(246, 238, 222), font=F_TITLE)
    dr.text((112, 54), subtitle, fill=(172, 182, 204), font=F_SUB)
    # Right-aligned offline preview disclaimer badge
    badge_txt = "离线合成预览 · 尚未接入 Godot"
    dr.rectangle([W - 360, 22, W - 28, 66], fill=(38, 30, 36), outline=(196, 84, 92), width=2)
    dr.text((W - 340, 32), badge_txt, fill=(248, 186, 186), font=F_BADGE)
    # Footer bar
    dr.rectangle([0, H - 46, W, H], fill=(19, 23, 33))
    dr.text((28, H - 34), "《碎星远征》王庭猎星队长 · 凯恩 | 猎星断罪斩专属奥义精灵 (boss_kain_ultimate.png, 352×256 × 8 帧) | 实际试剪 CG: boss-kain-ultimate-28f.mp4", fill=(134, 146, 170), font=F_SM)
    return im


def draw_stage_box(im: Image.Image, x: int, y: int, bw: int, bh: int, title: str, accent=(92, 102, 130)):
    dr = ImageDraw.Draw(im)
    dr.rectangle([x, y, x + bw, y + bh], fill=(20, 24, 36), outline=accent, width=2)
    dr.rectangle([x + 2, y + 2, x + bw - 2, y + 42], fill=(28, 33, 48))
    dr.text((x + 16, y + 10), title, fill=(242, 234, 218), font=F_CAP)
    # Subtle stone bridge floor band
    floor_y = y + bh - 86
    dr.rectangle([x + 2, floor_y, x + bw - 2, y + bh - 2], fill=(26, 29, 40))
    dr.line([x + 2, floor_y, x + bw - 2, floor_y], fill=(72, 86, 114), width=2)
    return floor_y


def paste_sprite(im: Image.Image, sp: Image.Image, foot_x: int, foot_y: int, scale: float, flip_h: bool = False, anchor_x_px: float = None):
    """Paste sprite so its foot baseline (y=247 in 256px sheet) sits strictly on foot_y."""
    s = sp.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if flip_h else sp
    sw, sh = s.size
    if anchor_x_px is None:
        ax = sw * 0.5
    else:
        ax = (sw - anchor_x_px) if flip_h else anchor_x_px
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    res = Image.Resampling.NEAREST if scale >= 1.0 else Image.Resampling.LANCZOS
    s_scaled = s.resize((nw, nh), res)
    px = int(round(foot_x - ax * scale))
    py = int(round(foot_y - 247.0 * scale))
    im.paste(s_scaled, (px, py), s_scaled)


def draw_timeline_bar(dr: ImageDraw.ImageDraw, x: int, y: int, w: int, t: float, total_s: float, label: str):
    dr.rectangle([x, y, x + w, y + 14], fill=(32, 37, 52), outline=(74, 84, 108), width=1)
    # Phase markers: 0.22s (hit), 0.353s (end hitstop), 0.693s (end return)
    for mark_t, col in ((DASH_S, (235, 92, 92)), (DASH_S + HITSTOP_S, (242, 198, 96)), (TOTAL_ACTION_S, (112, 204, 148))):
        if mark_t <= total_s:
            mx = x + int(w * (mark_t / total_s))
            dr.line([mx, y - 4, mx, y + 18], fill=col, width=2)
    prog = max(0.0, min(1.0, t / total_s))
    dr.rectangle([x + 1, y + 1, x + max(2, int(w * prog)), y + 13], fill=(208, 66, 76))
    dr.text((x, y + 20), label, fill=(220, 226, 240), font=F_SM)


def main():
    with open(os.path.join(WORK_DIR, "kain_ultimate_metadata.json"), "r", encoding="utf-8") as f:
        meta = json.load(f)
    ult_anchors = [fd["foot_anchor"][0] for fd in meta["frame_details"]]

    cg_frames = decode_cg_frames(CG_MP4, 1280, 720)
    ult_frames = slice_sheet(os.path.join(WORK_DIR, "boss_kain_ultimate.png"), 8)
    atk_frames = slice_sheet(os.path.join(SPRITES_DIR, "boss_kain_attack.png"), 6)
    idle_frames = slice_sheet(os.path.join(SPRITES_DIR, "boss_kain_combat_idle.png"), 4)
    # Idle F0 boot anchor x in 256px cell is ~100px
    idle_anchor_x = 100.0
    atk_anchor_x = 128.0

    # Spawn ffmpeg pipe for crisp 1920x1080 @ 60fps H.264 MP4
    os.makedirs(os.path.dirname(OUT_MP4), exist_ok=True)
    cmd = [
        "ffmpeg", "-y", "-v", "error",
        "-f", "rawvideo", "-vcodec", "rawvideo",
        "-s", f"{W}x{H}", "-pix_fmt", "rgb24", "-r", str(FPS), "-i", "-",
        "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "18",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart", OUT_MP4
    ]
    env = os.environ.copy()
    env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + env.get("PATH", "")
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, env=env)

    def emit(img: Image.Image):
        proc.stdin.write(img.tobytes())

    def render_cg_to_action(code: str, title: str, subtitle: str, use_new: bool, cg_tail_s: float = 0.85, post_idle_s: float = 0.75):
        # Play actual CG tail (last ~0.85s of 1.167s 28f clip) -> immediate switch to battlefield sprite
        cg_total_s = len(cg_frames) / 24.0
        cg_start_s = max(0.0, cg_total_s - cg_tail_s)
        n_cg = int(round(cg_tail_s * FPS))
        for f in range(n_cg):
            t_cg = cg_start_s + f / FPS
            cidx = min(len(cg_frames) - 1, int(t_cg * 24.0))
            im = make_base_frame(code, title, subtitle)
            dr = ImageDraw.Draw(im)
            # Centered 1280x720 CG
            cx, cy = (W - 1280) // 2, 135
            dr.rectangle([cx - 3, cy - 3, cx + 1283, cy + 723], outline=(206, 68, 78), width=3)
            im.paste(cg_frames[cidx], (cx, cy))
            dr.text((cx, cy + 736), f"实际试剪奥义 CG（F{52 + cidx} / 28 帧 @ 24 fps）→ 即将切回石桥战场", fill=(242, 206, 134), font=F_CAP)
            emit(im)

        # Action + idle follow-through
        dur_s = TOTAL_ACTION_S + post_idle_s
        n_act = int(round(dur_s * FPS))
        for f in range(n_act):
            t = f / FPS
            im = make_base_frame(code, title, subtitle)
            dr = ImageDraw.Draw(im)
            fy = draw_stage_box(im, 210, 125, 1500, 790,
                                "新版专属奥义衔接（2.4× 放大预览）" if use_new else "现有普通攻击衔接（2.4× 放大预览）",
                                accent=(110, 188, 138) if use_new else (196, 86, 92))
            if use_new:
                idx, phase = new_ult_frame_index(t)
                if idx >= 0:
                    paste_sprite(im, ult_frames[idx], W // 2, fy, 2.4, False, ult_anchors[idx])
                    badge = f"boss_kain_ultimate F{idx} | t={t:.2f}s | {phase}"
                else:
                    ii = int((t - TOTAL_ACTION_S) * IDLE_FPS) % 4
                    paste_sprite(im, idle_frames[ii], W // 2, fy, 2.4, False, idle_anchor_x)
                    badge = f"boss_kain_combat_idle F{ii} | t={t:.2f}s | {phase}"
            else:
                idx, phase = old_atk_frame_index(t)
                if idx >= 0:
                    paste_sprite(im, atk_frames[idx], W // 2, fy, 2.4, False, atk_anchor_x)
                    badge = f"boss_kain_attack F{idx} | t={t:.2f}s | {phase}"
                else:
                    ii = int((t - TOTAL_ACTION_S) * IDLE_FPS) % 4
                    paste_sprite(im, idle_frames[ii], W // 2, fy, 2.4, False, idle_anchor_x)
                    badge = f"boss_kain_combat_idle F{ii} | t={t:.2f}s | {phase}"
            draw_timeline_bar(dr, 240, 940, 1440, min(t, TOTAL_ACTION_S), TOTAL_ACTION_S, badge)
            emit(im)

    # A. CG tail -> Old normal attack
    render_cg_to_action("A", "实际 CG 末段 → 现有普通攻击动作（问题复现）",
                        "切回战场后调用 boss_kain_attack F0，角色突然直立举剑破坏 CG 低身蓄势连贯性", use_new=False)

    # B. CG tail -> New dedicated ultimate
    render_cg_to_action("B", "实际 CG 末段 → 新版凯恩专属奥义动作（修复效果）",
                        "F0 直接承接 CG 末帧低身双手蓄势 → 0.22s F4 命中停顿 → 0.34s 收势回战斗待机", use_new=True)

    # C. Synchronized Old vs New side-by-side (2 loops)
    loop_s = TOTAL_ACTION_S + 0.65
    for _ in range(2):
        for f in range(int(round(loop_s * FPS))):
            t = f / FPS
            im = make_base_frame("C", "新旧动作同步对比（严格按 Godot 实际时间轴）",
                                 "0.00–0.22s 突进 | 0.22s 命中 + 0.133s 停顿 | 0.34s 返回 → 5.2 fps 战斗待机")
            dr = ImageDraw.Draw(im)
            fy_l = draw_stage_box(im, 48, 125, 892, 760, "旧版：boss_kain_attack.png（切回直立起势）", accent=(196, 86, 92))
            fy_r = draw_stage_box(im, 980, 125, 892, 760, "新版：boss_kain_ultimate.png（低身承接→爆发→回待机）", accent=(110, 188, 138))

            oidx, ophase = old_atk_frame_index(t)
            if oidx >= 0:
                paste_sprite(im, atk_frames[oidx], 494, fy_l, 2.2, False, atk_anchor_x)
                olbl = f"attack F{oidx} · {ophase}"
            else:
                ii = int((t - TOTAL_ACTION_S) * IDLE_FPS) % 4
                paste_sprite(im, idle_frames[ii], 494, fy_l, 2.2, False, idle_anchor_x)
                olbl = f"combat_idle F{ii}"
            dr.text((70, fy_l + 24), olbl, fill=(242, 178, 178), font=F_BADGE)

            nidx, nphase = new_ult_frame_index(t)
            if nidx >= 0:
                paste_sprite(im, ult_frames[nidx], 1426, fy_r, 2.2, False, ult_anchors[nidx])
                nlbl = f"ultimate F{nidx} · {nphase}"
            else:
                ii = int((t - TOTAL_ACTION_S) * IDLE_FPS) % 4
                paste_sprite(im, idle_frames[ii], 1426, fy_r, 2.2, False, idle_anchor_x)
                nlbl = f"combat_idle F{ii}"
            dr.text((1002, fy_r + 24), nlbl, fill=(176, 232, 194), font=F_BADGE)

            draw_timeline_bar(dr, 48, 916, 1824, min(t, TOTAL_ACTION_S), TOTAL_ACTION_S, f"同步计时 t = {t:.2f}s（第 1 竖线=0.22s 命中 / 第 2 竖线=0.353s 停顿结束 / 第 3 竖线=0.693s 进待机）")
            emit(im)

    # D. New Ultimate 0.5x Slow Motion
    slow_total_s = TOTAL_ACTION_S * 2.0 + 0.6
    for f in range(int(round(slow_total_s * FPS))):
        t_real = (f / FPS) * 0.5
        im = make_base_frame("D", "新版奥义动作 0.5 倍速慢放（逐帧细节检视）",
                             "重点核查重心连贯性、披风惯性回弹、靴底锚点 y=247 与局部绯红电弧克制度")
        dr = ImageDraw.Draw(im)
        fy = draw_stage_box(im, 210, 125, 1500, 770, "0.5× 慢放检视（2.4× 放大）", accent=(214, 168, 86))
        idx, phase = new_ult_frame_index(t_real)
        if idx >= 0:
            paste_sprite(im, ult_frames[idx], W // 2, fy, 2.4, False, ult_anchors[idx])
            lbl = f"0.5× 慢放 | 等效战斗时间 t={t_real:.3f}s | F{idx} — {phase}"
        else:
            ii = int((t_real - TOTAL_ACTION_S) * IDLE_FPS) % 4
            paste_sprite(im, idle_frames[ii], W // 2, fy, 2.4, False, idle_anchor_x)
            lbl = f"0.5× 慢放 | 衔接 boss_kain_combat_idle F{ii}"
        draw_timeline_bar(dr, 210, 922, 1500, min(t_real, TOTAL_ACTION_S), TOTAL_ACTION_S, lbl)
        emit(im)

    # E. Native 1:1 Pixel Size Display (352x256 alongside 1:1 combat_idle 256x256)
    e_s = TOTAL_ACTION_S + 0.85
    for _ in range(2):
        for f in range(int(round(e_s * FPS))):
            t = f / FPS
            im = make_base_frame("E", "新版动作原始像素尺寸展示（1:1 原比例无缩放）",
                                 "严格按 256px 逻辑高度 1:1 渲染，检验移动端小尺寸剪影可读性与待机比例一致性")
            dr = ImageDraw.Draw(im)
            fy = draw_stage_box(im, 210, 145, 1500, 700, "1:1 原始像素尺寸对照（左：新版奥义 352×256 | 右：战斗待机 256×256）", accent=(96, 166, 212))
            idx, phase = new_ult_frame_index(t)
            if idx >= 0:
                paste_sprite(im, ult_frames[idx], 740, fy, 1.0, False, ult_anchors[idx])
                lt = f"boss_kain_ultimate F{idx} (1:1)"
            else:
                ii = int((t - TOTAL_ACTION_S) * IDLE_FPS) % 4
                paste_sprite(im, idle_frames[ii], 740, fy, 1.0, False, idle_anchor_x)
                lt = f"→ combat_idle F{ii} (1:1)"
            ii_ref = int(t * IDLE_FPS) % 4
            paste_sprite(im, idle_frames[ii_ref], 1180, fy, 1.0, False, idle_anchor_x)
            dr.text((620, fy + 24), lt, fill=(235, 224, 198), font=F_BADGE)
            dr.text((1060, fy + 24), f"参考：combat_idle F{ii_ref} (1:1)", fill=(168, 214, 186), font=F_BADGE)
            draw_timeline_bar(dr, 210, 882, 1500, min(t, TOTAL_ACTION_S), TOTAL_ACTION_S, f"原始 1:1 像素预览 | t={t:.2f}s | 脚底严格齐平 y=247")
            emit(im)

    # F. Seamless Handoff into Animated Combat Idle (5.2 fps)
    f_s = TOTAL_ACTION_S + 1.55
    for f in range(int(round(f_s * FPS))):
        t = f / FPS
        im = make_base_frame("F", "新版动作衔接动态战斗待机（5.2 fps 实机节奏）",
                             "验证 F7 收招切入 boss_kain_combat_idle.png 全 4 帧循环无跳变、无缩放漂移、无滑步")
        dr = ImageDraw.Draw(im)
        fy = draw_stage_box(im, 210, 125, 1500, 770, "F0–F7 → boss_kain_combat_idle F0–F3 连续过渡（2.4× 放大）", accent=(110, 188, 138))
        idx, phase = new_ult_frame_index(t)
        if idx >= 0:
            paste_sprite(im, ult_frames[idx], W // 2, fy, 2.4, False, ult_anchors[idx])
            lbl = f"阶段：专属奥义 F{idx} ({phase})"
        else:
            ii = int((t - TOTAL_ACTION_S) * IDLE_FPS) % 4
            paste_sprite(im, idle_frames[ii], W // 2, fy, 2.4, False, idle_anchor_x)
            lbl = f"阶段：动态战斗待机循环 combat_idle F{ii} (5.2 fps)"
        draw_timeline_bar(dr, 210, 922, 1500, min(t, TOTAL_ACTION_S), TOTAL_ACTION_S, lbl)
        emit(im)

    # G. Original Facing (Right) vs Horizontally Flipped (Left, flip_h=true)
    g_s = TOTAL_ACTION_S + 0.70
    for _ in range(2):
        for f in range(int(round(g_s * FPS))):
            t = f / FPS
            im = make_base_frame("G", "原始朝向（向右）与水平翻转（flip_h=true 向左）对照",
                                 "验证引擎水平翻转后轮廓可读性、重心方向与脚底锚点完全对称")
            dr = ImageDraw.Draw(im)
            fy_l = draw_stage_box(im, 48, 125, 892, 760, "原始朝向：向右 (flip_h = false)", accent=(110, 188, 138))
            fy_r = draw_stage_box(im, 980, 125, 892, 760, "水平翻转：向左 (flip_h = true)", accent=(96, 166, 212))
            idx, phase = new_ult_frame_index(t)
            if idx >= 0:
                paste_sprite(im, ult_frames[idx], 494, fy_l, 2.2, False, ult_anchors[idx])
                paste_sprite(im, ult_frames[idx], 1426, fy_r, 2.2, True, ult_anchors[idx])
                lbl = f"boss_kain_ultimate F{idx} · {phase}"
            else:
                ii = int((t - TOTAL_ACTION_S) * IDLE_FPS) % 4
                paste_sprite(im, idle_frames[ii], 494, fy_l, 2.2, False, idle_anchor_x)
                paste_sprite(im, idle_frames[ii], 1426, fy_r, 2.2, True, idle_anchor_x)
                lbl = f"boss_kain_combat_idle F{ii} (5.2 fps)"
            draw_timeline_bar(dr, 48, 916, 1824, min(t, TOTAL_ACTION_S), TOTAL_ACTION_S, lbl)
            emit(im)

    proc.stdin.close()
    ret = proc.wait()
    assert ret == 0, f"ffmpeg exited with {ret}"
    print(f"Rendered {OUT_MP4}: {os.path.getsize(OUT_MP4)/1024/1024:.2f} MB")


if __name__ == "__main__":
    main()
