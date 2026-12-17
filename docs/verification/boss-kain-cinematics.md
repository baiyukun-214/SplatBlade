# 《碎星远征》Boss 专属演出 Phase 1 交付与验收报告 — 王庭猎星队长 · 凯恩

- **阶段范围**：Boss #1「王庭猎星队长 · 凯恩」（Captain Kain）视觉设计、CG 分镜、关键帧原画、Google Flow 视频提示词、原始视频离线审查与汇总对照图。
- **协作边界确认**：未修改 `splatblade_godot/` 下任何代码与生产素材，未触碰此前四名主角的奥义收招目录，未启动 Godot，未调用外部付费视频 API，未提交或推送 Git，未扩展寒渊守望者与星穹古龙。

## 一、已实际生成并校验的素材（Ready）

| 类别 | 文件路径 | 分辨率 / 规格 | 校验状态与关键要点 |
| :--- | :--- | :--- | :--- |
| 角色视觉参考图 | `tools/boss_cinematics/kain/references/kain_character_sheet.png` | `1920×1080` PNG (16:9) | 已生成并核验：锁定黑短发+额前两缕分叉刘海、金琥珀眼、无胡须冷峻军官面容、黑金重甲、红围巾与金菱扣、胸前双红金四芒星徽、左肩立体金狮肩甲、旧化红披风与绯红星纹大剑；零文字/UI。 |
| 登场 CG 首帧 | `tools/boss_cinematics/kain/keyframes/kain_intro_start.png` | `1920×1080` PNG (16:9) | 已生成并核验：边境石桥低机位，地面暗红星辉与尘屑掠过，凯恩垂首立剑，红披风随夜风向左舒展，压迫感构图稳定。 |
| 登场 CG 末帧 | `tools/boss_cinematics/kain/keyframes/kain_intro_end.png` | `1920×1080` PNG (16:9) | 已生成并核验：低机位中近景，凯恩微抬头冷漠俯视，金琥珀眼与面容在移动端横屏下清晰突出，绯红星纹大剑斜置于左下前景，远景石桥与夜空自然虚化。 |
| 奥义 CG 首帧 | `tools/boss_cinematics/kain/keyframes/kain_ult_start.png` | `1920×1080` PNG (16:9) | 已生成并核验：凯恩位于画面右 2/3（左侧预留约 34% 暗色石桥夜空，严格匹配 `BridgeAshUltimate.gd` 左侧技能名/台词遮罩区），眼神由冷漠转凌厉，剑身星纹初燃。 |
| 奥义 CG 末帧 | `tools/boss_cinematics/kain/keyframes/kain_ult_end.png` | `1920×1080` PNG (16:9) | 已生成并核验：强烈斜向构图 + 轻微荷兰倾斜；压低重心向右前倾蓄势、左手撑近石板、绯红星纹大剑向右前蓄力、红披风猛然掀起映出暗红星蚀新月；严格停在高速突进前瞬间，无提前斩击/爆炸/受击/回待机。 |
| 登场 CG 提示词包 | `tools/boss_cinematics/kain/prompts/kain_intro_flow_prompts.md` / `kain_intro_single_image_flow.md` | Markdown | 包含首尾帧版与单图直出版（推荐主方案 + 高稳定备用方案）、分段时间轴、负面提示词及防变形约束。 |
| 奥义 CG 提示词包 | `tools/boss_cinematics/kain/prompts/kain_ultimate_flow_prompts.md` / `kain_ultimate_single_image_flow.md` | Markdown | 包含首尾帧版与单图直出版、28 帧 / 1.17s @ 24fps 剪辑窗口约束及与 Godot 0.22s 突进衔接的严禁项。 |
| 汇总对照图 | `docs/visuals/boss-kain-cinematics-preview.jpg` | `2400×1760` JPG | 同屏展示原常态/怒态立绘、原基础/待机战斗精灵、新版统一视觉参考图、登场/奥义两套 CG 首尾帧及预计切回战场的 `boss_kain_attack.png` 突进/斩击帧对照。 |

## 二、Google Flow 生成视频与离线审查结果（Reviewed — 已归档待 Codex 剪辑接入）

用户已通过单图直出方案完成两条 Flow 视频生成，已离线核验技术参数与逐帧画面并归档至 `tools/boss_cinematics/kain/previews/`：

### 1. Boss 登场 CG（`tools/boss_cinematics/kain/previews/kain_intro_flow_raw.mp4`）
- **实测规格**：`1280×720` / `24 fps` / `120 帧`（`5.035s`）/ 含音轨（烘焙时静音丢弃）。
- **视觉审查结论（通过）**：
  - 角色一致性极高：黑短发与两缕刘海、金琥珀眼、红围巾金菱扣、双胸红金星徽、左肩立体金狮肩甲、黑金重甲与绯红星纹大剑全程无漂移、无左右镜像；右手五指握剑结构完整。
  - 镜头与节奏自然：`0.0s–2.0s` 石桥低机位微风起势 → `2.0s–3.8s` 稳步推升至中近景并抬剑冷漠俯视 → `3.8s–5.0s` 压迫感定格，完全符合军官威严气质。
  - 细节提醒：右下角暗区留有一枚极小的四角星角标，Codex 转码时做 `1.03x–1.04x` 轻微裁边或暗角压暗即可彻底去除。

### 2. Boss 奥义 CG — 「猎星断罪斩」（`tools/boss_cinematics/kain/previews/kain_ultimate_flow_raw.mp4`）
- **实测规格**：`1280×720` / `24 fps` / `96 帧`（`4.032s`）/ 含音轨（烘焙时静音丢弃）。
- **视觉审查结论（通过）**：
  - 角色与装备稳定：金狮肩甲始终锁定左肩、双手握剑与剑身星纹笔直不弯、面部冷峻转凌厉清晰锐利。
  - 演出节奏出色：`0.0s–1.0s` 眼神转厉 → `1.0s–2.4s` 举剑聚能并浮现左上方黑红星蚀 → `2.4s–4.0s` 重心压低前倾、披风翻卷、红电缠绕剑刃，**完整停在即将突进的蓄势临界点**（无提前挥斩、无爆炸、无敌人受击、无恢复站立）。
  - **推荐剪辑窗（28 帧 / 1.17s @ 24 fps）**：
    - 方案 i（纯等速裁切，动作最稳）：截取 **`2.75s–3.92s`**（约第 66–94 帧），聚焦“压低重心 + 双手定剑 + 红披风翻卷 + 星蚀蓄势”的爆发临界点。
    - 方案 ii（轻度加速保留星蚀展开）：截取 **`1.80s–3.92s`** 做 `1.8x` 变速压缩为 28 帧，兼顾星蚀升起与最终低身蓄势。
  - 细节提醒：右下角同样有微小四角星角标，烘焙时一并微裁/压暗处理。

## 三、待 Codex 实机验证的效果（Unverified Until Engine Integration）

1. **奥义 28 帧实机衔接体感**：裁切后的 `1.17s` 片段接入 `BridgeTacticsManager.gd`（`0.42s` 蓄力 → `1.17s` CG → `0.22s` 残影突进 → 绯红交叉斩）后的真机节奏与闪烁舒适度。
2. **移动端横屏与 OGV 压缩画质**：`1280×720` Theora `.ogv` 编码后暗部星夜、黑红星蚀是否产生色带，以及左侧 34% 暗色渐变压暗区叠加「猎星断罪斩」技能字卡与台词后的实际观感。

## 四、后续需交由 Codex 接入的内容（Next Steps for Codex）

1. **视频烘焙与转码**：
   - 将 `kain_ultimate_flow_raw.mp4` 按推荐剪辑窗精确输出为 `1.17s`（28 帧 @ 24 fps）、`1280×720` 无声 Theora `.ogv`（微裁 `1.03x–1.04x` 去除右下角星标），接入 `splatblade_godot/assets/videos/ultimate/kain.ogv`。
   - 将 `kain_intro_flow_raw.mp4` 剪辑为 `3.5s–4.5s`、`1280×720` 无声 `.ogv`（微裁去除右下角星标）并配套过场音效/BGM 淡入淡出。
2. **Godot 战斗系统接入**：
   - 在 `BridgeAshUltimate.gd` 中为 `"kain"` 注册视频奥义播放路径与专属星轨/暗红配色（当前 `cutin_accent` 已预置 `#ffb3ad`，但 `STAR_PATHS` 仅含五名主角，需扩展 Boss 路径并确保遵循 `CutinMode` 与 `low_flash` 设置）。
   - 在 `BridgeTacticsManager.gd` 的 `_execute_kain_ultimate` 中微调 `0.42s` 蓄力 → `1.17s` 奥义 CG → `0.22s` 突进残影的切换无缝度，并接入石桥开场 Boss 登场 CG 播放与跳过机制。
3. **验收后再扩展**：待凯恩全流程验收通过后，再按同一管线推进「寒渊守望者」与「星穹古龙」。
