# GLM 5.4 第二批 · 红铁镇烟囱与炉栅蒸汽

2026-12-16 · [离线样片已验收](verification/red-iron-plumes.md)，未接入 Godot，待真机复查。以下保留原任务。先读根目录 `AGENTS.md` 与[交接记录](ITERATION_PLAN.md#后续交接)，核对分支和本地改动。上一批[炉火和余烬](visuals/red-iron-hearth-loop.gif)已验收，保持其像素尺度。

## 两个镜头

![取景标注，来自开发工程模拟触控截图，非实机](visuals/red-iron-plumes-brief.png)

上图只用于定位。合成用下列原图，裁切坐标均从左上角起算，宽高均为 904 × 420。保持原构图、曝光和 HUD。

### 01 大锻炉 · 连续烟柱

- [红铁镇抵达](visuals/mobile-bridge-arrival.jpg)第二排左图，裁切起点 (25, 573)。烟囱在裁图横向约 184 像素处，靠近上沿。参照[镇上大锻炉](../splatblade_godot/scripts/RedIronTownBuilder.gd)中 `_build_central_great_forge()` 的烟囱与现有烟雾。
- 根部狭窄，灰褐色烟团缓慢翻卷，遇风略向右偏，边缘破碎变薄。用明暗分层表现体积，保持烟团之间的空隙。避免一串等大的圆球和整团明灭。
- 建议 12 fps、36 帧、3 秒循环。原机位只露出烟柱下段，允许自然出画。另在深浅两种纯色底上展示完整烟柱和连续两次循环，检查黑边与衔接。不要把烟口挪到屋顶或炉门。

### 02 熔炉核心 · 炉栅冷却瞬间

- [熔炉战场](visuals/mobile-foundry-lake.jpg)第一排右图，裁切起点 (967, 82)。以裁图内约 (518, 212) 的空炉栅做单格示意。请裁出局部避开左下角「虹吸切断」提示，注明「冷却效果示意」。原截图记录了另一条分支，只借用地形与镜头。
- [战斗逻辑](../splatblade_godot/scripts/FurnaceBossManager.gd)的 `_call_crews()` 仅在冷却分支向八格调用 `_spray()`。打断十字斩时不喷汽。[炉栅](../splatblade_godot/scripts/RedIronFurnaceBossBuilder.gd)在 0.36 秒内转青。样片按现有单次喷汽约 0.84 秒设计，建议 12 fps、10 帧，喷发一次后留出静止时间。
- 两三股冷白水汽从栅缝快速抬起，向外扩散，末帧完全消散。起势清楚，保留脚下格线和相邻角色轮廓。另在简易底板上同时播放八份，检查叠加是否糊成白墙。无需模拟战斗结算。

## 交付范围

1. 仅在 `tools/red-iron-plumes/` 新增生成与验证脚本。沿用 Node 22、sharp、ffmpeg 和本地 PixelFX。可只读复用[上一批工具](../tools/red-iron-hearth/lib.mjs)，明确指定新输出路径，防止默认写回炉火目录。固定随机种子，无需新增框架。
2. 两张独立透明 RGBA 图集和播放参数写进 `artifacts/red-iron-plumes/`，附 PixelFX 许可。记录帧宽高、行列、锚点、帧率、循环或单次播放，以及推荐显示尺寸。烟汽用普通透明混合，避免发光。图集不含地形和 UI。
3. 交付 `docs/visuals/red-iron-plumes-preview.mp4`，每段标明「离线合成样片 · 非实机」。先看实际显示比例的前后对照，再看完整烟柱和八格叠加。建议总长 15–25 秒。
4. 在 `docs/verification/red-iron-plumes.md` 给出视频链接、复现命令、来源、两次生成的像素一致性、循环接缝、单次消散、透明边缘、遮挡和仍需引擎验证的部分。用临时目录复测，确认输出不会覆盖工程或沿符号链接改写其他文件。

只写以上四处。不要启动 Godot、修改游戏工程、冰湖、Sprite Forge、已验收工具和素材，不安装 Codixel，不提交或推送。交付后停下，Codex 负责复核与更新进度。
