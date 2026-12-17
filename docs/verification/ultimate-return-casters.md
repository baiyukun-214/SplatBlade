# 奥义切回战场专属像素动作验收报告（莱拉 / 米娅 Casters Pilot）

## 1. 交付产物与范围边界
本次仅在独立目录交付莱拉与米娅的离线试做资产与双节奏对比视频，**完整保留**上一批 `tools/sprite_forge_work/ultimate_return/`（露娜/巴尔多）与 `splatblade_godot/` 下全部原有素材与工程代码。

- 莱拉专属奥义精灵图：`tools/sprite_forge_work/ultimate_return_casters/hero_lyra_ultimate.png`
- 米娅专属奥义精灵图：`tools/sprite_forge_work/ultimate_return_casters/hero_mia_ultimate.png`
- 可复现源原画：`tools/sprite_forge_work/ultimate_return_casters/sources/hero_lyra_ultimate_src_3x2.png`、`hero_mia_ultimate_src_3x2.png`
- 可复现构建与校验脚本：`tools/sprite_forge_work/ultimate_return_casters/build_casters_ultimate.py`
- 独立元数据：`tools/sprite_forge_work/ultimate_return_casters/ultimate_return_casters_metadata.json`
- 离线对比视频：`docs/visuals/ultimate-return-casters.mp4`（由 `tools/sprite_forge_work/ultimate_return_casters/render_casters_comparison.py` 离线合成）

## 2. 规格与自动校验结果（对齐 `tools/test_job_actions.py` 与 `hero_*_combat_idle.png`）

| 校验项 | 规范要求 | `hero_lyra_ultimate.png` | `hero_mia_ultimate.png` | 结果 |
| --- | --- | --- | --- | --- |
| 整图尺寸 / 单帧格尺寸 | 横向 6 帧，按动作扩画布 | `648×84`（`108×84` × 6） | `600×80`（`100×80` × 6） | PASS |
| 逻辑基准高度 (`base_height`) | `80` | `80` | `80` | PASS |
| 有效差异帧数 | `6` 帧全不重复 | `6` | `6` | PASS |
| 颜色格式 / 透明通道 | `RGBA`，Alpha 仅 `{0, 255}` | `RGBA`，`[0, 255]` | `RGBA`，`[0, 255]` | PASS |
| 可见色数 | `<= 48`（锁定角色主色板 + 局部辉光） | `47` | `45` | PASS |
| 底部留白 (`bottom`) | 严格 `= 4px`（对齐 `hero_*_combat_idle.png`） | 6 帧均为 `4px` | 6 帧均为 `4px` | PASS |
| 左 / 上 / 右最小留白 | `>= 2px` | `L>=15, T>=4, R>=7` | `L>=18, T>=11, R>=21` | PASS |
| 脚部锚点 (`foot_anchor`) | 对齐真实 `hero_*_combat_idle.png` F0 | `[59, 80]`（相对 `combat_idle F0` 偏差 `+0.50 px`） | `[44, 76]`（相对 `combat_idle F0` 偏差 `0.00 px`） | PASS |
| 朝向与比例 | 朝右，F5 贴合 `combat_idle F0` | 朝右，F5 高度 `73px`（基准 `73px`） | 朝右，F5 高度 `64px`（基准 `64px`） | PASS |

## 3. 过场衔接、动作表现与双节奏时机（6.5 fps / 石桥手动）

### 莱拉 · 苍雷星陨（`lyra.ogv` → `hero_lyra_ultimate.png` → `hero_lyra_combat_idle.png`）
- **CG 末帧承接**：`lyra.ogv` 末帧为高举日月星杖引雷。新动作 `F0–F1` 直接承接高举法杖蓄力与顶点张力（左手前指锁定目标、杖顶局部青白电弧），无回退或重起势。
- **爆发与可停留释放姿势**：`F2` 为**首个可见释放帧（可停留）**，以凌厉的斜前下方挥杖指令切入，紫金披风与金发向后上方大幅甩起；`F3` 承接雷电爆发余势与衣发回弹；`F4` 顺滑回拉法杖并展现披风落回的二次动作；`F5` 直接贴合 `hero_lyra_combat_idle.png` F0（脚部中线偏差仅 `+0.50 px`）。大范围落雷交由 Godot 绘制，角色仅保留杖尖局部电弧，不遮挡面部。
- **双战场节奏对照**：
  - **石桥战场（`BridgeTacticsManager.gd`）**：特写前蓄力至 `F1`，切回后约 **`0.15s`** 手动切入 **`F2`（可停留释放姿势）**，特效结束后顺接 `F3→F5→combat_idle`。
  - **高低差 / 常规战场（`6.5 fps`）**：`F2 (0.31s)` 首个可见释放帧，`F3 (0.46s)` 紧贴 **`0.45s` 释放点**，`F4 (0.62s)` 对应 **`~0.65s` 首次落雷结算**。

### 米娅 · 圣灯祈福（`mia.ogv` → `hero_mia_ultimate.png` → `hero_mia_combat_idle.png`）
- **CG 末帧承接**：`mia.ogv` 末帧为双手温柔托举圣灯。新动作 `F0` 严格承接胸前双手托灯，`F1` 舒展抬灯至肩前、左手抚胸祈祷，衔接自然无跳跃。
- **神圣祈福与可停留释放姿势**：`F2` 为**首个可见释放帧（可停留）**，右臂舒展斜前上举圣灯、左手向外轻展呈温柔祝福手势，披肩柔和扬起并伴随圣灯周围极克制的暖金微光光点（不遮挡面孔、不绘制群体治疗大光环）；`F3` 保持温柔神性的高光停顿；`F4` 缓慢舒缓落灯；`F5` 直接贴合 `hero_mia_combat_idle.png` F0（脚部中线偏差 `0.00 px`）。
- **双战场节奏对照**：
  - **石桥战场（`BridgeTacticsManager.gd`）**：特写前蓄力至 `F1`，切回后约 **`0.20s`** 手动切入 **`F2`（可停留祝福姿势）**，特效结束后顺接 `F3→F5→combat_idle`。
  - **高低差 / 常规战场（`6.5 fps`）**：`F2 (0.31s)` 首个可见释放帧，`F3 (0.46s)` 紧贴 **`0.48s` 起效提示**，`F4 (0.62s)` 对应 **`~0.66s` 首次回复结算**。

## 4. 离线对比视频说明（`docs/visuals/ultimate-return-casters.mp4`）
- **规格**：`1280×720`，`26 fps`（`6.5 fps` 的精确 4 倍帧率，确保 1x = 4 ticks/帧、0.5x = 8 ticks/帧零抖动），时长 `14.65s`。
- **内容**：依次展示莱拉与米娅的：
  1. **高低差 / 常规战场 1x 原速（`6.5 fps`）**：原片尾段 → 旧 `hero_*_cast.png` vs 新动作 → 真实动态 `hero_*_combat_idle.png`，时间轴单独区分**释放/起效（金框 ★）**与**结算（青框 ◆）**；
  2. **高低差 / 常规战场 0.5x 半速（`3.25 fps`）**：逐帧核对释放姿势与脚底中线对齐；
  3. **石桥战场手动节奏 1x 原速**：展示 `F1 → 0.15s / 0.20s 手动切 F2 停留 → 收招接 combat_idle`；
  4. 右侧常驻 **1x 原生像素尺寸对照**，顶部注明离线样片来源。

## 5. 供 Codex 后续接入参考的元数据片段

```json
"hero_lyra_ultimate": {
  "frames": 6,
  "cell": [108, 84],
  "base_height": 80
},
"hero_mia_ultimate": {
  "frames": 6,
  "cell": [100, 80],
  "base_height": 80
}
```
