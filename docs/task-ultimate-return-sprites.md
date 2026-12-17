# Gemini 任务单 · 四人奥义收招

## 第二批 · 莱拉与米娅离线复核

**2026-12-16 · 米娅可用，莱拉需校正 F4。两人尚未接入。** [CG 末帧、六帧动作与战斗待机](visuals/ultimate-return-casters-review.png) · [莱拉脚位试排](visuals/ultimate-return-lyra-anchor.png) · [Gemini 双节奏样片](visuals/ultimate-return-casters.mp4) · [交付报告](verification/ultimate-return-casters.md)

Codex 在 macOS 临时副本用[构建脚本](../tools/sprite_forge_work/ultimate_return_casters/build_casters_ultimate.py)重建，两张图解码后 RGBA 逐像素一致，JSON 相同。两套均有 6 个不同帧，逻辑高度 80、底部留白 4 px、透明度仅 0 和 255。莱拉单格 108×84、47 色，米娅 100×80、45 色。原有转职单测未覆盖奥义图或其导入。FFprobe 解码样片共 381 帧，1280×720、26 fps、14.65 秒。已抽看原速、半速和石桥段，未运行 Godot 或 iPhone。

- 米娅双手托灯接抬灯，F2–3 展手，F5 与战斗待机 F0 脚部中点一致。战斗待机其余帧的脚部中点相对 F0 约偏 1 px。样片从待机 F0 开始，游戏按 5.2 fps 续播待机，需实测切换。
- 莱拉高举转挥落的轮廓清晰。F5 对待机 F0 的偏差确为 +0.5 px。检查整个动作时，F4 底部 6 行有三段轮廓，构建脚本取最右两段，误把杖尾当作靴子。按最外两只靴子计算，相对半格宽的中点从 F3 的 +5.5 px 跳到 F4 的 −1 px，F5 回到 +5.5 px。试排把 F4 右移 6 px 后为 +5 px。建议修正脚位识别后重建，核对所有相邻帧。试排未写入源图或游戏。
- [石桥](../splatblade_godot/scripts/BridgeTacticsManager.gd)两人切回后在约 0.15 / 0.20 秒切到 F2，按目标数决定停留时间。当前脚本停在 F3 后直接回待机，需在落地阶段补 F4–5。样片中固定的 F2 停顿仅供预览。
- [高低差战场](../splatblade_godot/scripts/ElevationTacticsManager.gd)按 [动画器](../splatblade_godot/scripts/TacticsSpriteAnimator.gd) 的 6.5 fps 匀速播放，F2 从 0.308 秒开始，F3 从 0.462 秒开始。莱拉 0.45 秒释放时理论上仍是 F2，米娅 0.48 秒提示在 F3。建议保留 F2–3 释放姿势，实测首次落雷与回复时是否过早收回。两条路径都需显式选择奥义精灵，复测完整、精简与关闭三档。

## 第一批 · 露娜与巴尔多

**2026-12-16 · 两套离线样片已交付，待接入。** [Gemini 交付说明](verification/ultimate-return-pilot.md) · [离线对比视频](visuals/ultimate-return-pilot.mp4) · [六帧与战斗待机复核图](visuals/ultimate-return-review.png)。下方保留原任务要求。

## Codex 离线复核

在 macOS 临时目录用 [构建脚本](../tools/sprite_forge_work/ultimate_return/build_ultimate_return_sprites.py)从两张源图重建。JSON 一致，两张 PNG 压缩数据不同，Pillow 解码后 RGBA 差异均为 0 像素。独立检查两套各 6 帧，帧间互异，逻辑高度 80，透明度仅 0 和 255，底部均留 4 px，左、上、右至少留 2 px。露娜单格 100×84、46 色，巴尔多 100×80、48 色。现有转职单测未覆盖这两套动作。

- **露娜通过。** 满弓接回战场，F2 离弦、F3 回弹。[冰湖](../splatblade_godot/scripts/FrostlakeTacticsManager.gd)的 0.19 秒发射落在 F2 内。
- **巴尔多保留画稿，待调时序。** 在 14 fps 匀速预览中，F2 约 0.143 秒已有触地火花，F3 压至最低，F4 开始起身。[高低差战场](../splatblade_godot/scripts/ElevationTacticsManager.gd)的冲击波与震屏在 0.28 秒，首次火花早约 0.137 秒。建议按战斗时间控制 F0–1 的下落，在冲击波开始时切入 F2，再用 F3 表现重压，保留现有伤害时机。
- **回待机待验证。** [样片脚本](../tools/sprite_forge_work/ultimate_return/render_pilot_comparison.py)用普通立姿。[动画器](../splatblade_godot/scripts/TacticsSpriteAnimator.gd)优先使用战斗待机。复核图按脚底与单格中线对齐，金框沿用原任务目标帧。两人 F5 的后脚轮廓与战斗待机 F0 横向均相差约 2 px，实战还需检查动态待机切换是否滑步。

本次未运行 Godot 或 iPhone。两套动作仍在工具目录，当前 `play_action_auto()` 经 `play_strike()` 未选择奥义图。后续由 Codex 处理导入、专属动作选择和完整、精简、关闭三档实战验证。

## 第二批原任务 · 莱拉与米娅（已交付）

Gemini 只做离线样片，沿用下方像素规格和源文件交付方式，单独放在 `tools/sprite_forge_work/ultimate_return_casters/`。分别从 [莱拉](../splatblade_godot/assets/videos/ultimate/lyra.ogv)与[米娅](../splatblade_godot/assets/videos/ultimate/mia.ogv)的末帧接起。莱拉用短促挥落引雷，米娅用缓慢舒展送出祝福。保留一帧可停留的释放姿势，雷击和群体治疗光效留给引擎。收招对照各自的 `hero_*_combat_idle.png`。交付原速与半速对照、首个可见释放帧和时间标记，保留本批文件与游戏工程。

预览分两种节奏。[石桥](../splatblade_godot/scripts/BridgeTacticsManager.gd)在特写前已蓄力至 F1，切回后莱拉约 0.15 秒、米娅约 0.20 秒手动切 F2 释放。高低差战场按 6.5 fps 播放，莱拉 0.45 秒释放、约 0.65 秒首次落雷，米娅 0.48 秒起效提示、约 0.66 秒首次回复。单独标注释放与结算，不沿用本批 14 fps 时间轴。

[特写末帧与现有普攻对照](visuals/ultimate-return-brief.jpg) · [接入后的实战录像](visuals/ultimate-cutins-mobile.mp4) · [现有转职动作](visuals/party-forms-refresh.png)

## 关键帧

目前两人切回战场时都会从普攻起势重新开始。请以画面中的角色朝向为基准，保持与现有精灵一致，允许引擎水平翻转。直接从特写中的动作接下去，关闭动画时单独播放也能读懂。帧号从 0 起。

| 角色 | F0–1 接住特写 | F2–3 释放 | F4–5 收势 |
| --- | --- | --- | --- |
| [露娜](../splatblade_godot/assets/videos/ultimate/luna.ogv) | 延续原片 F69 满弓，保留银蓝高马尾和星纹披肩 | F2–3 之间松弦，身体和发束有短促回弹，白羽的羽光向上散开 | 视线跟随星雨，披肩落回，接待机 |
| [巴尔多](../splatblade_godot/assets/videos/ultimate/baldo.ogv) | 延续原片 F74 下落方向，重心已经前倾，避免重新举锤 | F3–4 之间触地，肩背和膝盖压低，轮廓清晰 | 保持一拍重击余势，起身接回盾卫待机 |

[露娜的发射](../splatblade_godot/scripts/FrostlakeTacticsManager.gd)在切回后约 0.19 秒，[巴尔多的冲击波](../splatblade_godot/scripts/ElevationTacticsManager.gd)约 0.28 秒。以 14 fps 预览，按相邻帧覆盖接触瞬间。星雨、冲击波、伤害数字和震屏由 Godot 绘制。角色身上仅保留少量局部辉光，避免遮脸、重复爆发或出现第二只白羽。

## 交付与验收

1. 在 `tools/sprite_forge_work/ultimate_return/` 交付 `hero_luna_ultimate.png`、`hero_baldo_ultimate.png`、可复现源文件及独立元数据。记录每格宽高、帧数、逻辑高度、释放帧和脚底锚点。
2. 参照[项目精灵规范检查](../tools/test_job_actions.py)和[精灵表](../splatblade_godot/data/sprite_sheets.json)。每套横排 6 个不同姿势，RGBA，透明度仅 0 或 255，可见颜色不超过 48 种，逻辑高度 80。按动作需要加宽画布，左、右、上各至少留 2 px，脚下留 4 px。保持人物大小与足底稳定。
3. 交付 `docs/visuals/ultimate-return-pilot.mp4`，对照特写末段接旧动作、接新动作，包含原速与半速，另给 1 倍像素尺寸对照。离线样片注明来源。在 `docs/verification/ultimate-return-pilot.md` 记录检查结果和遗留问题。
4. 本批先做离线样片。无需重生成 Flow 视频、调用付费服务、改生产目录或启动 Godot。Codex 后续负责[动画器](../splatblade_godot/scripts/TacticsSpriteAnimator.gd)、资源导入、特效时机与三档演出复测。通过后再评估莱拉和米娅。
