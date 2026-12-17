# 凯恩 CG 离线复核 · 2026-12-17

## 石桥运行核查 · 新动作未接入

[模拟触控布局截图](../visuals/boss-kain-runtime-audit.jpg) · [运行日志](boss-kain-runtime-audit.txt) · [八帧校验图](../visuals/boss-kain-ultimate-sprites.png) · [Gemini 离线对比](../visuals/boss-kain-ultimate-comparison.mp4)

在 `upgrade/godot-4.8` 的 `01c590c` 工作区副本中复查。使用独立 `SplatSteamAudit_` 应用名与临时用户目录。默认 Godot 4.7.2 加载失败，已排除。使用 4.8 stable 6b1d9928d 重新导入，Apple M3、Mobile / Metal、1560×720、1.45 倍模拟触控布局、固定 30 fps、完整档。运行时只有 SSAO 与体积雾不受支持警告。未在 iPhone 测试。

隔离脚本沿用 `hud_verify.gd` 的石桥加载流程，找到 `id=kain` 后调用 `_execute_kain_ultimate(kain, true)`，逐次绘制采样，非自然推进回合。日志仅在状态变化等关键时刻打印。共采样 80 帧。凯恩专属图为空，12–45 帧显示立绘横幅，46–52 帧为普通攻击 F0，53–67 帧为普通攻击 F3，68 帧回待机。全程 `movie=false`。动画器、石桥管理器、特写组件与精灵表均核对过与当前工程一致。

在临时副本重跑[构建脚本](../../tools/sprite_forge_work/kain_ultimate/build_kain_ultimate.py)，新图解码 RGBA、JSON 和试剪末帧分别与交付一致。8 格互异，每格 352×256。FFprobe 解码 1046 帧，1920×1080、60 fps。样片给旧动作加了 F4–5，实际脚本回程保持 F3。样片还按每帧脚位重新居中，F4–6 的横向锚点是 154.5、143.5、154.5，游戏按格中心显示会有 11 个源像素的偏移风险。F7 对待机 F0 的中点按各自格中心折算相差约 6.5 个源像素。尚未在游戏中测试新图。

后续在精灵表登记 8 帧、逻辑高度 256，否则按 2816 ÷ 256 会推断为 11 帧。校正横向锚点后，检查 CG 朝左与本次实测 `flip_h=false` 朝右的转场。突进 0.22 秒内播 F0–3，命中停在 F4，回程 0.34 秒播 F5–7，接动态待机。奥义视频仍需另接播放路径。

## 两条 Flow 视频已试剪，待接入

[登场 4 秒](../visuals/boss-kain-intro-96f.mp4) · [猎星断罪斩 28 帧](../visuals/boss-kain-ultimate-28f.mp4) · [关键帧及两种横屏试排](../visuals/boss-kain-flow-review.jpg)

在 macOS 上以 FFmpeg 完整解码 `tools/boss_cinematics/kain/previews/` 两条原片，查看全部 216 帧缩图并抽看关键帧。两支视频均为 1280×720、24 fps。按视频流计时，帧号从 0 开始，表内首尾均包含。AAC 音轨使容器时长多出约 0.03 秒。

| 原片 | 视频流 | 等速试剪 | 选段依据 |
| --- | --- | --- | --- |
| `kain_intro_flow_raw.mp4` | 120 帧，5 秒 | F18–113，共 96 帧 | 缩短开头站定和末段停留，保留全身、推近、抬眼和最后的凝视。披风主要向左，晴空城垛与石桥夜雨仍有差异 |
| `kain_ultimate_flow_raw.mp4` | 96 帧，4 秒 | F52–79，共 28 帧 | F66 已经前倾。从 F52 起可见眼神、重心下沉、披风扬起和红电增强，避开后段重复停留。星蚀在选段开始时已形成 |

两支试剪均为静音 H.264 MP4，原始画幅，未覆盖源文件。逐帧按 160×90 灰度与原片对应画面核对，单帧平均绝对差最大分别为 0.229 和 0.233 灰阶以内。右下固定四角星约在 (1160, 600)，1.04 倍居中缩放仅会从原片右边和下边分别裁掉约 25 和 14 像素，仍可见。试剪保留原标记，正式素材需核对源平台导出选项。

### 接入前注意

- 成片双手蓄势朝画面左侧，和此前单手撑地朝右的末帧设计不同。当前[石桥脚本](../../splatblade_godot/scripts/BridgeTacticsManager.gd)切回时使用普通攻击 F0，0.22 秒后切 F3。应以实际 F79 作为过渡动作参考，按实战镜头核对朝向和起势，避免突然直立。
- 离线套用[玩家奥义版式](../../splatblade_godot/scripts/BridgeAshUltimate.gd)，1280×720 和 1560×720 两种演出带均未挡脸，短屏左下文字叠到红电。建议精简为「凯恩」与招式名，并在实战复测。试排未包含动态星图、渐入渐出与安全区。
- 尚未转码 OGV、接入引擎或测试 iPhone。原始交付说明见 [Gemini 验收记录](boss-kain-cinematics.md)。

## 2026-12-16 原画阶段记录

**优先试一条「猎星断罪斩」。登场先统一风向和桥景。** [Gemini 原方案](boss-kain-cinematics.md) · [全套原画](../visuals/boss-kain-cinematics-preview.jpg) · [两种横屏构图与接帧对照](../visuals/boss-kain-cutin-review.jpg)

## 给 Flow 的单条试片

先核对源平台是否提供无可见标记的原图导出。四张关键帧和角色设定图的右下角均已有同一四角星，原图直接输入可能将标记带入动画。若仅作内部动作测试，可保留原图标记，暂缓批量生成。

选用首尾帧模式，16:9 横屏，仅上传[奥义首帧](../../tools/boss_cinematics/kain/keyframes/kain_ult_start.png)和[奥义末帧](../../tools/boss_cinematics/kain/keyframes/kain_ult_end.png)。无需上传多视角拼图。以下提示词单独使用，按 4 秒原片设计。若平台只有更长选项，可延长开头的停留，保留最后约 1.17 秒的完整动作。实际输出选项以用户界面为准。

```text
One continuous 16:9 hand-drawn anime shot of Captain Kain on a dark stone bridge. Match the two supplied frames. Preserve his short black hair, amber eyes, red scarf, two chest badges, and the single golden beast on his left shoulder. Keep his face clear on the right and leave the lower left quiet for game text.

Until the last 1.17 seconds, stay near the opening portrait. His eyes sharpen, the cape stirs, and faint crimson light gathers. Keep his body upright for this opening beat.

In the final 1.17 seconds, perform one decisive change of pose. Ease the camera back and down just enough to reveal his full silhouette. His left hand visibly separates from the other hand and lowers toward the stones as he sinks into the supplied low pose facing screen right. Keep both arms continuous and the red blade a single consistent shape. The cape lifts to screen left. A dim crimson crescent appears behind him. Reach the end pose about 0.2 seconds before the end and hold it with only hair and cape motion.

End exactly on the supplied final pose, before he moves forward. No cuts, mirrored costume, extra characters, extra hands, impact, full-screen flash, return to standing, text, or interface.
```

原始 MP4 可放入 `tools/boss_cinematics/kain/previews/`。验收看能否连续截出完整下沉和短暂停留，按 24 fps 目标取 28 帧。未验证实际生成帧率、手部连续性与特效时机。

## 交接

- **Gemini**　登场首帧披风向画面左侧展开，末帧转向右侧。原提示词要求恒定向左吹。建议保留末帧脸型，统一披风方向，用[石桥夜雨实景的模拟触控截图](../visuals/mobile-bridge-escort.jpg)校准背景。减少新城堡轮廓，保留低石栏、远处一盏暖灯和湿地反光。奥义原提示词要求推近，实际首尾帧由半身转全身，试片按上方拉开镜头的版本。
- **Codex**　[动画器](../../splatblade_godot/scripts/TacticsSpriteAnimator.gd)换表后从 F0 起播。[凯恩奥义](../../splatblade_godot/scripts/BridgeTacticsManager.gd)在 0.42 秒蓄力、特写后调用普通攻击，突进 0.22 秒后直接指定 F3。交付图选用的 F2 已带弧光，与低姿态末帧不完全一致。接入前应补低姿态过渡，避免起身和二次起势。沿用现有命中时点。
- **证据范围**　macOS 本地用 Pillow 解码 5 张 1920×1080 RGB PNG。按[玩家演出布局](../../splatblade_godot/scripts/BridgeAshUltimate.gd)试排 1280×720 和 1560×720 的演出带，含左侧 34% 和右侧 5.5% 渐变、游戏字体及凯恩台词。脸部无遮挡，短屏台词末尾靠近靴子。未模拟动态星图、进出动画和设备安全区。当前凯恩仍用立绘横幅，未生成视频、未接入、未运行 Godot 或 iPhone。
