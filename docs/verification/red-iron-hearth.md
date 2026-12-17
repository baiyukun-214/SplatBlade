# 红铁镇大锻炉炉火与余烬 · 离线样片验证

2026-12-16　红铁镇大锻炉炉火与余烬　离线样片记录（GLM 5.4 交付，Codex 已验收离线样片）

本次[任务](../task-red-iron-hearth.md)只做一处离线美术样片。未启动 Godot，未写入 `splatblade_godot/`，未改冰湖、Sprite Forge 与已验收的 PixelFX 生成器和测试，未提交。已同步[进度表](../ITERATION_PLAN.md#后续交接)。

## 结论

两张透明 RGBA 图集和前后对比视频已交付：[red-iron-hearth-preview.mp4](../visuals/red-iron-hearth-preview.mp4)。炉火层 96 × 80、余烬层 96 × 160，各 24 帧、12 帧/秒、2 秒无缝循环、6 列 4 行，共用炉口底边中点的底部中心锚点。GLM 交付时 48 项通过，Codex 补测后 49 项通过。两次生成图集逐字节相同，两次出片视频逐字节相同。

全部结论都来自离线合成，没有引擎渲染和真机画面。合成画面是设计样稿，不是实机截图。

## Codex 离线验收

[两秒局部动图](../visuals/red-iron-hearth-loop.gif)由复生成的两层图集与原截图合成，左原图、右样片，局部放大两倍。GIF 限色，颜色以完整视频为准。

- 独立在临时目录重建图集、元数据、许可文件和 19 秒视频，均与交付版本逐字节相同。视频完整解码得到 228 帧，检查了整幅、近景与最后对白画面。字体配置有提示，片中文字正常。
- 检查原始合成的 24 帧，限定区域外没有改动。铁栅与煤堆保留前后关系，火舌有清楚的高低变化，余烬没有盖住巴尔多或对白。接受两层不同高度以保留辉光、漂移空间和共同锚点。
- 以炉口遮罩内 2155 个像素计算，原截图平均亮度约 165，合成后各帧均值约 50–69（sRGB 加权，0–255）。局部暗缝增强了层次，整体火力偏弱。下一步在引擎里优先试暖色炭床反光，保留火尖暗缝，复核横向转镜遮挡与原有火星叠加。此数值只用于截图对照。
- 临时目录复现视频输出文件为符号链接时会覆盖链接目标。已让 `compose-preview.mjs` 在编码前拒绝该路径，`verify-hearth.mjs` 增加目标保持原样的检查。复测正常出片仍逐字节相同，结果为 `HEARTH_VERIFY checks=49 failures=0`。没有修改炉火与余烬的绘制逻辑。
- 跨机器复现还需源截图 `docs/visuals/mobile-bridge-arrival.jpg`。当前该图尚未提交，后续同步时一并保留。

## 环境

| 项 | 值 |
| --- | --- |
| 分支 / 提交 | `upgrade/godot-4.8` · HEAD `01c590c`（本次改动未提交） |
| 机器 | Apple M3 · macOS 27.2.1 |
| Node | v22.17.1（`/usr/local/bin/node`）。默认终端 `node` 是 v18.20.8，三个脚本都会拒绝并退出 1 |
| sharp | 0.35.5 · libvips 8.18.7（仓库根目录 `node_modules`） |
| PixelFX | 0.3.1 · 提交 `5294518` · `refs/pixelfx`（`refs/` 被 Git 忽略；远程 `https://github.com/patch-gg/pixelfx.git`，MIT） |
| ffmpeg | 9.0.2（`/opt/homebrew/bin/ffmpeg`，libx264） |

## 交付文件

| 文件 | 内容 |
| --- | --- |
| `tools/red-iron-hearth/hearth-fx.mjs` | 两层动画的画法，固定种子 1908 |
| `tools/red-iron-hearth/bake-hearth.mjs` | 生成两张图集、`hearth.json` 和 PixelFX 许可文件 |
| `tools/red-iron-hearth/composite.mjs` | 把两层合成到截图上：压暗发光面、遮罩、溢光、余烬在最前 |
| `tools/red-iron-hearth/placement.mjs` | 截图上的裁切范围、锚点、炉口范围和发光面颜色 |
| `tools/red-iron-hearth/compose-preview.mjs` | 出对比视频和三张静帧 |
| `tools/red-iron-hearth/lib.mjs` | Node 22 检查、参数、PixelFX 定位、临时文件加原子替换的写入 |
| `tools/red-iron-hearth/verify-hearth.mjs` | 离线自动检查，最终 49 项 |
| `artifacts/red-iron-hearth/` | 图集、`hearth.json`、许可文件、三张静帧。该目录被 Git 忽略，换机器需按下面的命令重新生成 |
| `docs/visuals/red-iron-hearth-preview.mp4` | 对比视频 |
| `docs/verification/red-iron-hearth.md` | 本记录 |

`tools/bake-godot-pixelfx.mjs` 和 `tools/test-godot-pixelfx.mjs` 在本次任务中没有改动。写入方式与它们一致：先写输出目录内的独立临时文件，再原子重命名；`--out` 落在 `splatblade_godot/` 内时拒绝并非零退出。

## 运行命令

在项目根目录，用 Node 22：

```sh
/usr/local/bin/node tools/red-iron-hearth/bake-hearth.mjs       # 图集写到 artifacts/red-iron-hearth/
/usr/local/bin/node tools/red-iron-hearth/compose-preview.mjs   # 视频和静帧
/usr/local/bin/node tools/red-iron-hearth/verify-hearth.mjs     # 自动检查，只在临时目录里生成
```

最终一次运行的输出：

```text
hearth_fire.png  24 frames of 96×80 in 6×4 = 576×320, 120477 bytes, 168458 visible pixels in all
hearth_embers.png  24 frames of 96×160 in 6×4 = 576×640, 19840 bytes, 6712 visible pixels in all
written to <仓库根>/artifacts/red-iron-hearth
HEARTH_PREVIEW frames=228 seconds=19 1920x1080 12 fps digest=f108f91c9b3f98ce
video   <仓库根>/docs/visuals/red-iron-hearth-preview.mp4 (3207342 bytes)
versions  node v22.17.1  sharp 0.35.5  libvips 8.18.7  ffmpeg 9.0.2  PixelFX 0.3.1 (5294518)
HEARTH_VERIFY checks=48 failures=0
```

`compose-preview.mjs` 会先打印一行说明，随后 libvips 可能打印 `Fontconfig error: Cannot load default config file`。这台 Mac 没有安装 fontconfig 的默认配置，字幕直接从字体文件加载，这行报错不影响结果。

## 素材来源

| 素材 | 来源与用途 |
| --- | --- |
| 源截图 | [mobile-bridge-arrival.jpg](../visuals/mobile-bridge-arrival.jpg)（1896 × 2060）第三排左图，裁 `x=25, y=1064, w=904, h=420`。沿用任务单指定的现有图，本次没有重新截取 |
| 炉口定位 | 对照 [RedIronTownBuilder.gd](../../splatblade_godot/scripts/RedIronTownBuilder.gd) 的 `_build_central_great_forge()`（只读），在裁切图上量得：炉口 x 184–271、y 189–267；四格亮面约 (255,182,60)，x 195–206、214–225、233–245、253–266，顶边 y 194–200；五根栅条在 x 184–193、207–213、226–232、246–252、267–270；横杆 y 226–241 略向右下斜；下方两处暗窗 x 234–246、256–266；矿车挡住左下 |
| 绘制函数 | `refs/pixelfx/src/fx/fire/_lib.js` 的 `flameTongue`、`firePuff`、`lick`、`ember`、`spark`、`drift`、`noiseFor`，以及 `core` 的画笔与帧缓冲 |
| 字幕字体 | `splatblade_godot/assets/fonts/fusion_pixel_12px_mono.ttf`（只读），游戏自带的像素字体 |

## 输出规格

| 层 | 单帧 | 图集 | 帧内锚点 | 在裁切图上的左上角 | sha256 |
| --- | --- | --- | --- | --- | --- |
| `hearth_fire.png` | 96 × 80 | 576 × 320 | (48, 80) | (180, 188) | `edbcf175f36cf51abbe9a149af52bcaac8c98892c80b30a186dafbd6be98a630` |
| `hearth_embers.png` | 96 × 160 | 576 × 640 | (48, 160) | (180, 108) | `566e8c4dffe3d0a9c037ec1ea2f67a7f12ef8e240fa635bff17a9cf776083e01` |
| `hearth.json` | 帧率、帧数、排布、锚点、每帧火势 `surge`、PixelFX 版本与许可 | | | | `c08c2262020556679f5ec769d3080de7f146623efe3af99d1f94495611a3588e` |

两层共用裁切图上的锚点 (228, 268)，即炉口底边中点。图集像素与裁切图像素一一对应；帧序从左到右、从上到下。

与任务单建议的 96 × 64 有出入，记录如下：

- **炉火层 96 × 80。** 锚点在炉口底边。锚点到炭床顶 38 行，炭床顶到栅顶 38 行，再加 4 行余量。64 行会把格子顶部的辉光裁掉。
- **余烬层 96 × 160。** 两层要共用同一个底部中心锚点，而栅顶在锚点上方 76 行。余烬连光晕最高到锚点上方 131 行（裁切图 y ≈ 137），上方留 29 行空白。

图集里只有动态部分：炭床、火舌、辉光、火花、余烬。栅条、横杆、矿料、砖和原发光面都不在图集里。

## 画法

**炉火层。** 自下而上分四段，都由周期噪声和固定种子驱动。

- 炭床：抖动网格拼出的暗色碎煤，裂缝大部分是暗红，少数地方沿裂缝爬出橙色亮斑。
- 白热带：从栅根到两端连成一条，顶边沸腾起伏，最热处游走，黄白只留在这里。
- 火舌：10 条，间距、宽度和基准高度各不相同，每条有自己的噪声通道，所以错开起落。三根内侧栅条后各有一条更暗的红火舌，只在栅条两侧露出一点。火尖分两叉伸出、收回。每条火舌由外到内是暗红边、橙、金，黄色芯只到三成高度。
- 辉光：格子自火苗往上由炭红过渡到近黑，用 10 阶不透明色带画，色带边界随噪声起伏，整体亮度跟着火势缓慢呼吸（幅度 ±30%）。没有用半透明雾，因为半透明会走有序抖动，动起来点子会爬。

火舌的噪声频率都不相同，也没有一个慢到能在 2 秒里只起一个包，所以火面不会整面同步闪烁。火舌的平均高度约 17.6 像素，24 帧之间的离散是 1.10 像素。

**余烬层。** 16 个亮点，每 2 秒各出生一次。出生帧按火势从低到高挑选，挑的时候每隔两个跳过一个，所以落在火势较低的三分之二帧里，又不会挤在最低的几帧。离开栅顶时近白，经黄、橙变暗红，末期闪烁后熄灭；上升约 47 行，随风略向右偏并轻微摆动。

**合成（仅预览）。**

- 发光面遮罩：在炉口范围内按发光面的色相取出 2155 个像素，再从亮面向相邻的暖色阴影像素泛洪，所以横杆下方的暗窗也算在内。栅条、矿料和砖不在遮罩里。
- 压暗原发光面到原来的 (0.20, 0.13, 0.12) 倍，再把炉火叠上去。火色按原发光面的亮度乘 0.55–1，保留横杆在暗窗上的阴影。
- 炉口外 11 像素内的暗色铁件和矿料加一层橙色溢光，透明度不超过 0.20，强弱跟随 `surge`。紧贴炉口的一圈受光像素随发光面一起压暗。
- 余烬画在最前面，位于过梁砖之前。角色、招牌和对白都在改动范围之外。

炉口的平均亮度在第 6 帧从截图里的 165 变成合成后的 60。

## 视频

1920 × 1080，12 帧/秒，228 帧，19.0 秒，H.264 High、yuv420p，3,207,342 字节，sha256 `2b9a7de7cb123ef43c80057e4a44b7e3fb13119f007526751fa25e20f1eafe17`。

| 时间 | 镜头 | 内容 |
| --- | --- | --- |
| 0–7 秒 | 整幅对白，1× | 左原图、右合成，先静帧 1 秒，再连续 3 轮循环。两侧下方各附一张 2× 炉口插图 |
| 7–15 秒 | 炉口局部，4× | 左原图、右合成，连续 4 轮循环 |
| 15–19 秒 | 合成后整幅，2× | 只看整体观感，连续 2 轮循环 |

每一帧右上角都有「离线合成样片 · 非实机」，底部注明循环轮数。左右取自同一张截图，画面内容只有炉口附近不同。

连续两次运行 `compose-preview.mjs`，送进编码器的 228 帧摘要相同（`f108f91c9b3f98ce`），mp4 的 sha256 也相同。

`artifacts/red-iron-hearth/` 里另有三张静帧：`preview-wide.png`（整幅对比）、`preview-closeup.png`（炉口局部）、`preview-atlas.png`（两层各 24 帧）。静帧只在本机，仓库内的证据是视频。

## 验证结果

任务单要求的四项：

| 要求 | 结果 |
| --- | --- |
| 两次生成像素一致 | 独立目录各生成一次，两张图集、`hearth.json` 和两个许可文件逐字节相同 |
| 首尾衔接 | 直接从 PixelFX 在 t = 2 秒重画，与第 0 帧逐像素相同；在 t = −1/12 秒重画，与第 23 帧逐像素相同。第 23 帧到第 0 帧的平均每像素差：炉火 21.72（其余相邻帧 16.79–23.17），余烬 12.60（其余 10.50–19.68） |
| 透明边缘 | 炉火 24 帧的顶行和左右两侧最外一列、余烬 24 帧的四条边全部透明，没有被裁切的内容。alpha < 8 的像素已清零 |
| 栅条遮挡 | 24 帧里，炉火只落在发光面遮罩的 2155 个像素上，遮罩之外改动的像素为 0；五根栅条中线列上遮罩像素为 0 |

其余检查：

- 炉口范围之外（裁切图 x 168–288、y 104–280 以外）24 帧改动的像素为 0，所以构图和曝光左右一致。
- 溢光没有超出离炉口 11 步的范围。
- 每个余烬都在余烬层有内容的位置，余烬本体都在栅顶以上。
- 格子上部（火根以上 5–30 行）在 24 帧里全部被炉火和辉光填满。
- 火焰上部五分之二里每帧只有 0–2 个黄白像素，都是火花。
- 火面没有整面同步闪烁：10 条火舌两两比较 45 对，高度相关系数超过 0.6 的有 6 对，最高 0.86。层亮度相邻两帧最大变化 7.2%。
- 写入保护：拒绝写入 `splatblade_godot/`；输出目录里指向外部文件的硬链接和符号链接被替换成新文件，外部文件内容不变；Node 18 被拒绝；没有临时文件残留。

GLM 交付时的 48 项检查输出

```text
ok   bake runs to the end both times (exit 0)   [hearth_fire.png  24 frames of 96×80 in 6×4 = 576×320, 120477 bytes, 168458 visible pixels in all]
ok   baked twice: hearth_fire.png is byte for byte the same   [edbcf175f36c · 120477 bytes]
ok   baked twice: hearth_embers.png is byte for byte the same   [566e8c4dffe3 · 19840 bytes]
ok   baked twice: hearth.json is byte for byte the same   [c08c22620205 · 1531 bytes]
ok   baked twice: LICENSE-pixelfx.txt is byte for byte the same   [0a77565a50c3 · 1093 bytes]
ok   baked twice: NOTICE-pixelfx.md is byte for byte the same   [d12932473f98 · 620 bytes]
ok   the output directory holds the five files and no temporary file   [LICENSE-pixelfx.txt NOTICE-pixelfx.md hearth.json hearth_embers.png hearth_fire.png]
ok   hearth.json: 24 frames at 12 fps, a 2-second loop, 6 × 4, seed 1908
ok   hearth.json: both layers hang from the bottom-centre anchor (228, 268) of the crop   [fire 96×80 at 180,188, embers 96×160 at 180,108]
ok   hearth.json: the PixelFX version, commit and licence are recorded   [0.3.1 5294518]
ok   the licence files beside the atlases are PixelFX’s own
ok   fire atlas is 576×320: 24 frames of 96×80 in 6 × 4   [576×320]
ok   fire: 24 frames in the atlas
ok   embers atlas is 576×640: 24 frames of 96×160 in 6 × 4   [576×640]
ok   embers: 24 frames in the atlas
ok   fire: every frame has something in it (opaque pixels per frame 7008 … 7022)
ok   fire: the top row and both side columns of every frame are fully transparent, so nothing is cut off   [0 pixels on an edge]
ok   fire: no sub-visible alpha is left round the shapes   [0 pixels]
     fire: 2232 opaque pixels on the frames' bottom row (the anchor row)
ok   fire: the fire and its glow fill the top of the grate’s cells (opaque cover of the band 5 … 30 px above the roots, least of all frames)   [100 %]
ok   embers: every frame has something in it (opaque pixels per frame 11 … 30)
ok   embers: the top row and both side columns of every frame are fully transparent, so nothing is cut off   [0 pixels on an edge]
ok   embers: no sub-visible alpha is left round the shapes   [0 pixels]
     embers: 0 opaque pixels on the frames' bottom row (the anchor row)
ok   embers: nothing reaches the bottom row, the anchor far below the grate
ok   fire loop: drawn one loop later, t = 2 s and 2 s + 5 frames, it is frame 0 and frame 5 again, pixel for pixel
ok   embers loop: drawn one loop later, t = 2 s and 2 s + 17 frames, it is frame 0 and frame 17 again, pixel for pixel
ok   fire loop: drawn a frame before the start, t = −1/12 s, it is the last frame, pixel for pixel
ok   embers loop: drawn a frame before the start, t = −1/12 s, it is the last frame, pixel for pixel
ok   fire loop: the step from the last frame back to the first is no larger than the steps between the other frames (mean difference per pixel)   [seam 21.72; the other steps 16.79 … 23.17]
ok   embers loop: the step from the last frame back to the first is no larger than the steps between the other frames (mean difference per pixel)   [seam 12.60; the other steps 10.50 … 19.68]
ok   fire: the 10 tongues do not rise and fall as one (pairs whose heights track each other, correlation above 0.6)   [6 of 45 pairs; the closest pair correlates at 0.86]
ok   fire: the fire as a whole only breathes (spread of its mean height under a quarter of it)   [mean 17.6 px, spread 1.10 px]
ok   fire: the brightness of the layer does not jump from one frame to the next (largest step as a share of it)   [7.2 %]
ok   fire: yellow and near white stay low in the fire (pale pixels in the top two fifths of the flames, per frame)   [0 … 2 pixels per frame]
ok   mask: the opening is found (pixels of the glowing panel seen between the bars)   [2155 pixels]
ok   mask: the five bars are left out of the opening (panel pixels on their centre columns, rows 196–224)   [0 pixels]
ok   composite frame 0: drawn twice, the same pixels
ok   composite frame 8: drawn twice, the same pixels
ok   composite frame 16: drawn twice, the same pixels
ok   composite: nothing changes away from the hearth (pixels changed outside x 168–288, y 104–280, over all 24 frames)   [0 pixels]
ok   composite: the fire is drawn only where the opening is seen (changed pixels outside the panel, over all 24 frames)   [0 pixels; 2155 … 2155 panel pixels change per frame]
ok   composite: the light of the fire reaches no further than 11 steps from the opening   [0 pixels]
ok   composite: every ember is where the ember layer has one, and the body of every ember is above the grate (over all 24 frames)   [0 pixels]
ok   composite: the fire is visible in every frame (panel pixels changed per frame)   [2155 … 2155]
     the opening's mean luminance in frame 6: 165 in the screenshot, 60 in the composite, over 2155 pixels
ok   bake refuses to write into the game project   [exit 1]
ok   bake replaces entries that link to files outside without writing through the links (hard link and symbolic link)   [the files behind the links are unchanged]
ok   compose-preview refuses to write into the game project   [exit 1]
ok   --help prints the usage and exits 0; an unknown argument is refused
ok   bake refuses to run on Node v18.20.8 and says so
HEARTH_VERIFY checks=48 failures=0
```

## 检查自身的灵敏度

全绿不等于检查有效，所以交付前故意把缺陷改回去，确认检查会变红。改回后随即还原，检查集与最终交付的相同。

| 故意改坏 | 来历 | 失败的检查 |
| --- | --- | --- |
| 余烬合成时像素序号漏乘 4，余烬被画到画面上方 | 制作中出过的真实缺陷 | 炉口范围之外改动 2837 个像素；余烬位置检查失败 |
| 辉光色带写进图集时用的是颜色字符串，实际没有画出 | 制作中出过的真实缺陷 | 格子上部填充率从 100% 掉到 33% |
| 火势帧号在循环末尾不回绕 | 制作中出过的真实缺陷 | t = 2 秒重画与第 0 帧不一致；t = −1/12 秒重画与第 23 帧不一致 |
| 不清除 alpha < 8 的像素 | 合成的变异 | 两层次可见 alpha 检查失败；两组循环重画检查失败 |

另外两处真实缺陷是检查第一次运行时报出的，修复后没有再做变异：最外侧栅条后的后排火舌顶到帧边缘，已改为只放在三根内侧栅条后；遮罩泛洪吃进栅条受光面 6 个像素，已收紧阴影像素的色相下限。

其中「辉光没有画出」在补上填充率检查之前没有任何一项能发现，那一项就是为此加的。

## 仍需引擎验证的部分

1. **图集像素与场景尺寸的对应。** 图集按截图裁切图的像素画，1 个图集像素等于裁切图 1 像素。引擎里炉火面片显示多大，取决于相机距离和内部渲染分辨率，需要实测对齐 1.36 × 0.92 米的发光面。
2. **遮挡。** 预览用的是从截图算出的二维遮罩。引擎里栅条（z = 1.66）、横杆（z = 1.68）、煤块（z = 1.58）和过梁（z = 1.58）都在发光面（z = 1.48）之前。面片放在两者之间时应由几何体自然遮挡，需要确认没有深度冲突，矿车也能挡住它。
3. **压暗原发光面。** 预览把原橙色表面乘到 (0.20, 0.13, 0.12)。引擎里要相应调低发光面材质的自发光，或直接换成面片上的暗底。预览还按原发光面亮度给火色乘了 0.55–1 来保留横杆阴影，引擎有真实光影，这一步未必需要。
4. **溢光。** 预览在炉口外 11 像素内加了跟随 `surge` 的橙色溢光。引擎可以用同一组 24 个数值驱动一盏灯的强度，与帧序同步。
5. **余烬层的深度。** 余烬要画在过梁砖之前。面片的深度和透明排序需要确认，同时不能盖到走到炉前的人物。
6. **纹理导入与播放。** 最近邻过滤；帧要取在 6 × 4 网格中各格的中心；12 帧/秒循环时第 23 帧回第 0 帧不能停顿。有序抖动的边缘不能被压缩破坏。
7. **手机画面上的观感。** 真机的像素密度和这张截图不同，火舌 1 像素的边缘缩小后可能闪烁。需要在真机上看；如果偏细，按引擎内部像素分辨率重新烘焙。
8. **与场景现有特效的关系。** 任务单提到场景已有灯光、火星和烟囱烟雾，新的余烬层接入时要决定是否替换原有火星。
9. **色调映射与后期。** 合成在截图的 sRGB 数值上完成。引擎的色调映射和辉光后期可能让颜色略有不同。

## 遗留与说明

- 全部是离线结果，没有启动 Godot，没有真机画面。
- 遮罩的色相和亮度阈值只对着这一张 JPEG 截图调过，只用于预览，不能当作引擎里的方案。
- 45 对火舌里有 6 对的高度相关系数超过 0.6，最高 0.86。整体不构成整面同步闪烁，但这 6 对火舌的起伏比较接近。
- 这个机位下炭床大部分被横杆和矿车挡住，只在右下暗窗露出一条。
- `artifacts/` 被 Git 忽略，图集不在仓库里。换机器需要把 PixelFX 克隆到 `refs/pixelfx` 并停在 `5294518`，再运行生成命令，结果逐字节相同。
- 本次会话期间，`splatblade_godot/data/sprite_sheets.json` 和 `splatblade_godot/assets/sprites/hero_luna_hurt.png` 在 13:12 被改动。这不是本次的脚本所为，本次脚本不写入 `splatblade_godot/`；看起来是并行的 Sprite Forge 输出，请对应负责人确认。
