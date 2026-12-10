# 《碎星远征 SplatBlade》商业级开幕音画与配乐制作规范

## 1. 音频总线架构（Godot AudioBus）

`BgmManager.gd` 会在启动时自动初始化以下 5 条商业级混音总线（无需手动维护 `.tres`，桌面与移动端一致）：

| 总线 | 路由目标 | 挂载效果 / 职责 |
| :--- | :--- | :--- |
| `Master` | — | `AudioEffectLimiter`（`-1.0 dB` 兜底防爆音） |
| `BGM` | `Master` | 开幕组曲、场景与战斗配乐；支持 `BgmManager.duck_bgm()` 在对白/实机过渡时平滑压低 `3.5–4.5 dB` |
| `Ambience` | `Master` | 独立环境声景轨（雨夜石桥、河水、风雪）；支持 L-Cut 提前于画面淡入 |
| `SFX` | `Master` | 晶石裂响、斩击、绯红信号弹啸叫、烬星灯共鸣等瞬态音效 |
| `UI` | `Master` | 按钮、长按跳过圆环确认音，保持干声清脆 |

---

## 2. 视频素材音频剥离规范（必做）

商业项目应由引擎统一掌管 BGM 与音效时钟，避免 `.ogv` 视频自带音轨与引擎 BGM 相位冲突或切换硬断。

将两段动态 CG 剥离为纯画面轨：

```bash
cd splatblade_godot/assets/videos
ffmpeg -i cg_myth_demon.ogv -an -c:v copy cg_myth_demon_mute.ogv && mv cg_myth_demon_mute.ogv cg_myth_demon.ogv
ffmpeg -i cg_myth_dragons.ogv -an -c:v copy cg_myth_dragons_mute.ogv && mv cg_myth_dragons_mute.ogv cg_myth_dragons.ogv
```

> 注：如果暂时保留 `.ogv` 自带音频，`StoryDialogueManager.gd` 仍会自动跳过该段的 `sfx` 避免重音叠加。

---

## 3. 开幕组曲三段式编曲规范（总时长 ~90 秒，D 小调，4/4 拍）

核心记忆点：**「星穹圣骸」4–6 音符主导动机（Leitmotif）** —— 在七龙镇封时以宏大交响奏出，后续可作为标题曲钢琴变奏、米娅觉醒变奏与 Boss 战反击动机复用。

| 段落 | 时间轴 | BPM / 调性 | 配器与动态曲线 | 对应画面与音效卡点 |
| :--- | :--- | :--- | :--- | :--- |
| **Part A · 裂响与古魔** | `0:00 – 0:24` | `72 BPM` · D minor | 极低大提琴 Drone（`pp`）→ 晶石裂响后低音长号、战鼓、不协和弦乐 Tremolo 推向 `ff` | `cold_open` 黑屏裂响 → `cg_myth_demon.ogv` 深渊黑潮 |
| **Part B · 七龙与圣骸** | `0:24 – 0:46` | `76 BPM` · F major → D minor | 宏大弦乐齐奏主旋律 + 圣咏女声合唱 + 竖琴琶音（`ff`），尾声收束于清澈管钟 | `cg_myth_dragons.ogv` 七龙燃尽星辉凝结圣骸 |
| **Part C · 破局与雨夜** | `0:46 – 1:20` | `124 BPM` · D minor | 骤停 0.5s 后切入弦乐短弓（Spiccato）+ 军鼓滚奏；最后 15 秒剥离高频仅留低音大提琴脉冲（`mp`） | `cg_prologue_relic` 裂纹 → `cg_prologue_breakout` 劫狱 → L-Cut 雨声进 `m0_border_bridge` 实机 |

---

## 4. Suno / Udio 直接可用的分段作曲提示词

建议分两段生成，在 DAW / Audacity 中以 **0.5 秒静音 + 晶石裂响** 无缝拼接后导出为 `OGG Vorbis`（品质 6）：

### 前半段（0:00–0:46 神话史诗：古魔降世 + 七龙镇封）
```text
Cinematic JRPG orchestral overture, HD-2D fantasy RPG opening theme like Octopath Traveler and Triangle Strategy, D minor, 74 BPM, starts with haunting solo cello drone and shimmering crystal chimes, builds into thunderous war drums and dark low brass tension, then erupts into a soaring heroic string melody with ethereal female choir and harp arpeggios, emotional, grand, studio film score mix, no pop drums, instrumental
```

### 后半段（0:46–1:20 黑曜祭坛破局 + 雨夜石桥潜行脉冲）
```text
Urgent fantasy RPG chase orchestral cue, D minor, 124 BPM, sharp staccato strings ostinato, crisp snare drum rolls, heroic horn stabs, high tension nocturnal escape, gradually strips down in the final 15 seconds to a moody pulsing low cello and subtle dark atmospheric pad suitable for seamless loop into rainy bridge exploration, studio orchestral mix, instrumental
```

---

## 5. 即插即用资源路径约定

`BgmManager.gd` 已自动监听以下路径；音频就绪后直接放入即可自动生效（未放入时引擎会自动使用现有标题曲 + 程序化雨夜立体声环境音无缝兜底）：

- **开幕完整组曲**：`splatblade_godot/assets/audio/bgm_opening_overture.ogg`（或 `.wav`）
- **雨夜石桥环境音循环**：`splatblade_godot/assets/audio/amb_rain_bridge.ogg`（或 `.wav`）
