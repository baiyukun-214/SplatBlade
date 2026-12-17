# 《碎星远征》凯恩 Boss 演出第二阶段交付与验收报告 — 猎星断罪斩专属战斗精灵动画

- **阶段范围**：Boss #1「王庭猎星队长 · 凯恩」（Captain Kain）猎星断罪斩专属 8 帧战斗精灵图、可复现构建脚本、元数据、逐帧脚底锚点校验板与 1920×1080 60fps 离线对比视频。
- **动作衔接基准**：严格以 Codex 试剪成片 `docs/visuals/boss-kain-ultimate-28f.mp4` 末帧（原片 F79，提取归档为 `tools/sprite_forge_work/kain_ultimate/sources/cg_last_frame.png`）的低重心、双手握剑、前倾蓄势姿态为 F0 承接参考，彻底消除此前切回普通攻击 `F0` 时突然直立举剑的断裂感。
- **协作边界确认**：未修改 `splatblade_godot/` 下任何代码与生产素材，未覆盖现有精灵或 CG，未触碰四名主角的奥义收招目录，未启动 Godot，未调用额外付费视频服务，未提交或推送 Git，未扩展其他 Boss。

## 一、交付文件清单

| 类别 | 文件路径 | 说明 |
| :--- | :--- | :--- |
| 8 帧专属奥义精灵图 | `tools/sprite_forge_work/kain_ultimate/boss_kain_ultimate.png` | `2816×256` RGBA 透明背景，横向 8 帧（每格 `352×256`，`base_height = 256`），向右朝向基准。 |
| 原始生成素材 | `tools/sprite_forge_work/kain_ultimate/sources/` | `cg_last_frame.png`（实际试剪末帧 F79）、`raw_strip_0_3.png`、`raw_strip_4_7.png`。 |
| 可复现构建脚本 | `tools/sprite_forge_work/kain_ultimate/build_kain_ultimate.py` | 绿幕去背与溢色抑制、二维连通域分帧、基于 F7 统一 1:1 比例锁定、靴底像素专属锚点对齐、元数据与校验板生成。 |
| 动作与锚点元数据 | `tools/sprite_forge_work/kain_ultimate/kain_ultimate_metadata.json` | 记录每格宽高、帧数、`base_height`、逐帧靴底锚点与 `bottom_pad`、起手/突进/命中/停顿/收招帧索引、建议时长、朝向翻转说明及 `sprite_sheets.json` 配置片段。 |
| 离线对比视频脚本 | `tools/sprite_forge_work/kain_ultimate/render_kain_comparison.py` | 使用 `docs/visuals/boss-kain-ultimate-28f.mp4` 渲染 1920×1080 @ 60fps A–G 全项对比预览。 |
| 逐帧校验板 | `docs/visuals/boss-kain-ultimate-sprites.png` | 同屏展示 F0–F7 透明底格子、`y=247` 基准线、黄色靴底锚点十字及现有 `boss_kain_combat_idle.png` 全 4 帧 1:1 对照。 |
| 离线对比视频 | `docs/visuals/boss-kain-ultimate-comparison.mp4` | 1920×1080、60 fps、H.264 离线合成预览（含 A–G 全部 7 个对比章节，明确标注尚未接入 Godot）。 |

## 二、技术规格与画布宽度说明

- **画布尺寸**：采用 **`352×256 × 8 帧`**（总图 `2816×256`，`base_height = 256`），而非强行压缩进 `256×256`。
  - **原因**：在严格锁死人物显示比例与 `boss_kain_combat_idle.png` F0 完全一致（统一全局缩放系数 `1/3`，人物站姿高度 `192px`）的前提下，凯恩爆发命中（F4）与余势前伸（F5）时破损暗红披风向后大幅扬起、绯红大剑向前充分探出，横向跨度达到 `277–319px`。若强行压进 `256px` 格宽，会导致角色整体缩小约 20% 或披风/剑尖被裁切。
  - **引擎兼容性**：`TacticsSpriteAnimator.gd` 通过 `res://data/sprite_sheets.json` 读取 `frames: 8` 与 `base_height: 256`（`pixel_size = _height / 256.0`），因此横向扩宽至 `352px` 不会改变角色在 3D 场景中的实际世界高度，且与 `boss_kain_combat_idle.png` 无缝衔接。
- **边缘与透明度核验**：采用 `#00FF00` 正交纯绿幕生成并配合边缘泛洪去背与绿溢抑制，彻底规避品红幕对凯恩暗红披风与绯红剑身的色边污染；零背景残色、零裁切、零杂点。
- **朝向与翻转**：全部 8 帧默认面向右侧（与 `boss_kain.png` / `boss_kain_combat_idle.png` / `boss_kain_attack.png` 一致），引擎通过 `flip_h = true` 水平翻转处理向左朝向。

## 三、逐帧动作、靴底锚点与 Godot 时间轴映射

> 全部 8 帧的靴底像素均单独剔除了绯红剑身、红电特效与暗红披风像素进行识别，并统一锁死在 **`y = 247`（`bottom_pad = 8px`）**，与 `boss_kain_combat_idle.png` 全 4 帧完全齐平。F3 高速突进帧前膝抬起，水平锚点取双靴中点以消除横向跳变。

| 帧号 | 动作阶段 | 建议时长 | 对应 Godot 战斗时间 | 靴底锚点 `(x, y)` | `boot_pad` | 有效内容尺寸 | 视觉要点 |
| :---: | :--- | :---: | :--- | :---: | :---: | :---: | :--- |
| **F0** | 承接 CG 低身蓄势 (`startup`) | `0.055s` | `0.000–0.055s` | `(155.0, 247)` | `8px` | `235×169` | 严格承接试剪末帧 F79 的低重心双手握剑前倾轮廓，无重新直立。 |
| **F1** | 蓄势释放前倾 (`startup`) | `0.055s` | `0.055–0.110s` | `(155.0, 247)` | `8px` | `231×154` | 重心进一步压低前压，披风与围巾向后产生惯性拉扯，局部星辉聚于剑刃。 |
| **F2** | 突进起始蹬地 (`dash`) | `0.055s` | `0.110–0.165s` | `(155.0, 247)` | `8px` | `241×151` | 后腿蹬直前冲轮廓，身体低伏流线化，披风水平向后扬起。 |
| **F3** | 高速低位突进 (`dash`) | `0.055s` | `0.165–0.220s` | `(155.0, 247)` | `8px` | `237×159` | 高速低重心冲刺剪影清晰，剑刃缠绕克制红电，不烘焙世界位移。 |
| **F4** | **奥义命中与停顿 (`hit_hold`)** | **`0.133s`** | **`0.220s` 命中 + 停顿保持** | `(154.5, 247)` | `8px` | `277×191` | 核心冲击关键帧：低身大跨步前斩爆发姿态，披风高扬，局部绯红电弧紧贴剑刃。 |
| **F5** | 爆发余势滞后 (`recovery`) | `0.115s` | 返回阶段 `0.353–0.468s` | `(143.5, 247)` | `8px` | `319×182` | 延续斩击贯力，大剑前伸余烬渐退，披风因惯性滞后高扬。 |
| **F6** | 收势回稳收剑 (`recovery`) | `0.115s` | 返回阶段 `0.468–0.583s` | `(154.5, 247)` | `8px` | `194×197` | 双靴稳落站定，躯干回正，大剑收归胸前格挡过渡，披风开始下垂。 |
| **F7** | 回归战斗待机 (`recovery`) | `0.110s` | 返回阶段 `0.583–0.693s` | `(154.5, 247)` | `8px` | `230×193` | 自然承接 `boss_kain_combat_idle.png` F0（站姿高度 `193px` vs 待机 `192px`），无缩放跳变或滑步。 |

- 总动作时长：`0.220s`（突进 F0–F3）+ `0.133s`（F4 命中停顿）+ `0.340s`（F5–F7 返回）= **`0.693s`**，精确对齐 `BridgeTacticsManager.gd` 现有节奏，之后无缝切入 `5.2 fps` 动态 `boss_kain_combat_idle.png`。

## 四、离线对比视频章节说明（`docs/visuals/boss-kain-ultimate-comparison.mp4`）

- **A**：实际试剪 CG 末段 → 现有 `boss_kain_attack.png`（复现切回 F0 突然直立举剑的问题）。
- **B**：实际试剪 CG 末段 → 新版 `boss_kain_ultimate.png`（完整展示低身承接、0.22s 命中停顿与收势回待机）。
- **C**：新旧动作按 Godot 真实时间轴同步同屏对比（含 0.22s / 0.353s / 0.693s 进度刻度）。
- **D**：新版动作 `0.5×` 慢放逐帧检视。
- **E**：新版动作 `1:1` 原始像素尺寸展示（与 `1:1` 战斗待机同地面齐平对照）。
- **F**：新版动作衔接 `5.2 fps` 动态 `boss_kain_combat_idle.png` 全 4 帧循环。
- **G**：原始朝向（向右）与水平翻转（`flip_h = true` 向左）同步对称验证。

## 五、尚未验证的内容与 Codex 后续接入事项

### 尚未验证（需实机接入后确认）
1. **Godot 3D 世界位移与残影叠加**：本精灵图未烘焙世界位移与大范围斩击特效，接入后 `0.22s` `TRANS_EXPO` 位移、4 道绯红残影与 `play_boss_cleave` 3D 交叉斩叠在 F2–F4 上的实际层次与遮挡关系尚未实机验证。
2. **石桥实景镜头与手机横屏真机观感**：在 `BridgeTacticsManager.gd` 摄像机推拉、震屏与 `low_flash` 模式下，352×256 帧的边缘采样与移动端小尺寸可读性需实机复测。
3. **CG 切回方向对齐**：`boss-kain-ultimate-28f.mp4` 末帧凯恩朝画面左侧，石桥实战若凯恩位于西侧面向右方（或反之），Codex 需结合 `flip_h` 与镜切过渡确认视觉方向最顺滑的接入方式。

### 需 Codex 接入的步骤
1. 将 `tools/sprite_forge_work/kain_ultimate/boss_kain_ultimate.png` 导入至 `splatblade_godot/assets/sprites/boss_kain_ultimate.png`。
2. 在 `splatblade_godot/data/sprite_sheets.json` 中登记：
   ```json
   "boss_kain_ultimate": { "frames": 8, "base_height": 256 }
   ```
3. 在 `BridgeTacticsManager.gd` 的 `_execute_kain_ultimate` 中改用 `play_action(charge_dir, false, true)` 驱动专属奥义表，按 `0.00–0.22s` 步进 `F0–F3`、`0.22s` 命中及 `0.133s` 停顿保持 `F4`、`0.34s` 返回阶段步进 `F5–F7`，结束后 `play_idle()`。
