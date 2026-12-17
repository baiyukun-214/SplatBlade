# 奥义切回战场专属像素动作验收报告（露娜 / 巴尔多 Pilot）

## 1. 交付产物与范围边界
本次仅交付离线试做资产与对比样片，**未修改** `splatblade_godot/` 下任何战斗脚本、生产精灵目录、`.import`、`sprite_sheets.json` 或 Flow 奥义视频。

- 露娜专属奥义精灵图：`tools/sprite_forge_work/ultimate_return/hero_luna_ultimate.png`
- 巴尔多专属奥义精灵图：`tools/sprite_forge_work/ultimate_return/hero_baldo_ultimate.png`
- 可复现源原画：`tools/sprite_forge_work/ultimate_return/sources/hero_luna_ultimate_src_3x2.png`、`hero_baldo_ultimate_src_3x2.png`
- 可复现构建与校验脚本：`tools/sprite_forge_work/ultimate_return/build_ultimate_return_sprites.py`
- 独立元数据：`tools/sprite_forge_work/ultimate_return/ultimate_return_metadata.json`
- 离线对比视频：`docs/visuals/ultimate-return-pilot.mp4`（由 `tools/sprite_forge_work/ultimate_return/render_pilot_comparison.py` 离线合成）

## 2. 规格与自动校验结果（对齐 `tools/test_job_actions.py`）

| 校验项 | 规范要求 | `hero_luna_ultimate.png` | `hero_baldo_ultimate.png` | 结果 |
| --- | --- | --- | --- | --- |
| 整图尺寸 / 单帧格尺寸 | 横向 6 帧，按动作扩画布 | `600×84`（`100×84` × 6） | `600×80`（`100×80` × 6） | PASS |
| 逻辑基准高度 (`base_height`) | `80` | `80` | `80` | PASS |
| 有效差异帧数 | `6` 帧全不重复 | `6` | `6` | PASS |
| 颜色格式 / 透明通道 | `RGBA`，Alpha 仅 `{0, 255}` | `RGBA`，`[0, 255]` | `RGBA`，`[0, 255]` | PASS |
| 可见色数 | `<= 48`（对齐角色主色板） | `46` | `48` | PASS |
| 底部留白 (`bottom`) | 严格 `= 4px`（对齐 `hero_*.png`） | 6 帧均为 `4px` | 6 帧均为 `4px` | PASS |
| 左 / 上 / 右最小留白 | `>= 2px` | `L>=16, T>=6, R>=14` | `L>=21, T>=13, R>=13` | PASS |
| 脚部锚点 (`foot_anchor`) | 帧间稳定不滑步 | `[50, 80]` | `[50, 76]` | PASS |
| 朝向与比例 | 朝右，与站立精灵一致 | 朝右，F5 站立高 `68px`（基准 `68px`） | 朝右，F5 站立高 `63px`（基准 `63px`） | PASS |

## 3. 过场衔接与战斗触发节奏对齐（14 fps）

### 露娜 · 苍风雪鸮星雨（`luna.ogv` → `hero_luna_ultimate.png`）
- **原片尾帧衔接**：`luna.ogv` 在 F69 以银蓝高马尾、星纹披风、满弓蓄力结束。新动作 `F0–F1` 直接承接斜上方满弓蓄力与拉满过拉张力，彻底消除旧普攻回切时“先垂弓再重新举弓”的割裂感。
- **离弦触发对齐**：`FrostlakeTacticsManager.gd` 约 `0.19s` 触发星雨，对应 14 fps 下 `F2 (0.14s)` 离弦放箭与 `F3 (0.21s)` 后坐力峰值（右拉弦手甩开、左持弓臂微抬、银蓝马尾与少量白羽光点上扬，不遮脸、不重复绘制大范围星雨或第二只雪鸮）。
- **收招过渡**：`F4` 抬头目送星雨升空并半落弓，`F5` 回到与 `hero_luna.png` 一致的战斗待机姿态。

### 巴尔多 · 熔岩锻魂破（`baldo.ogv` → `hero_baldo_ultimate.png`）
- **原片尾帧衔接**：`baldo.ogv` 在 F74 以重心前压、战锤下砸姿态结束。新动作 `F0–F1` 直接延续前倾下劈轨迹加速落锤，**全程无重新举锤动作**，解决旧普攻回切时“落地前又重新高举锤子”的反逻辑问题。
- **冲击波触发对齐**：`ElevationTacticsManager.gd` 约 `0.28s` 触发地面冲击波，对应 14 fps 下 `F2 (0.14s)` 锤头触地与 `F3 (0.21s–0.28s)` 最深压低重心峰值（肩背团聚、双膝深屈，顶部留白从 `13px` 压低至 `25px`，力量感直观；锤头接触点仅保留克制的局部熔岩火花，不遮挡身体与面孔）。
- **收招过渡**：`F4` 停留一拍沉重停顿并开始提锤，`F5` 起身回到与 `hero_baldo.png` 一致的持盾戒备姿态。

## 4. 离线对比视频说明（`docs/visuals/ultimate-return-pilot.mp4`）
- **规格**：`1280×720`，`28 fps`（`14 fps` 的精确 2 倍帧率，确保 1x 与 0.5x 播放节奏零抖动），时长 `11.43s`。
- **内容**：依次展示露娜与巴尔多的 `原片尾段 → 旧普攻 vs 新专属奥义`，同时提供 **1x 实速（14 fps，循环 2 次）**、**0.5x 慢放（7 fps）** 与右侧 **1x 原生像素尺寸对照**，并在底部时间轴与高亮框标注 `0.19s` / `0.28s` 战斗触发窗口。
- **样本声明**：视频顶部已标注“离线对比样片 · 未修改 Godot 战斗代码 · 原片尾帧 + 14fps 精灵离线合成”。

## 5. 供 Codex 后续接入参考的元数据片段
验收通过后，Codex 可将两张精灵图迁入 `splatblade_godot/assets/sprites/`，生成对应 lossless `.png.import`，并在 `splatblade_godot/data/sprite_sheets.json` 中新增：

```json
"hero_luna_ultimate": {
  "frames": 6,
  "cell": [100, 84],
  "base_height": 80
},
"hero_baldo_ultimate": {
  "frames": 6,
  "cell": [100, 80],
  "base_height": 80
}
```

## 6. 遗留事项与下一步
- 当前两套精灵图均已通过全部离线像素与锚点校验，无阻断性缺陷。
- 待确认 `docs/visuals/ultimate-return-pilot.mp4` 观感验收通过后，再按同一管线扩展至莱拉与米娅，并交由 Codex 统一接入战斗代码。
