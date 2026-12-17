# 凯恩登场和奥义实战 · 2026-12-17

[22.27 秒游戏实录](../visuals/kain-ultimate-live.mp4) · [关键帧图集](../visuals/kain-ultimate-live.jpg) · [运行日志摘录](kain-ultimate-live.txt) · [接入前对照](boss-kain-cutin-review.md)

## 已完成

- [素材构建](../../tools/bake_kain_returns.py)保留 Gemini 原片和原图。使用 Pillow、ffprobe 和带 libtheora 的 FFmpeg，从仓库根目录运行 `python3 tools/bake_kain_returns.py`，可通过 `FFMPEG` 指定编码器。零起始帧，登场取 F18–113，奥义取 F52–79。两支静音 Theora 均为 1280×720、24 fps。新图写入 [精灵表](../../splatblade_godot/data/sprite_sheets.json)。凯恩每格 368×256，脚位相对中心向左 28 像素，校正了 F5。莱拉 F4 向右校正 6 像素。
- [石桥](../../splatblade_godot/scripts/BridgeTacticsManager.gd)在伏击布阵后、对白前播放 4 秒登场，战败重试不重复插播。[演出组件](../../splatblade_godot/scripts/BridgeAshUltimate.gd)支持触摸跳过、确认和取消键。精简档略过登场，只显示 0.48 秒奥义立绘。关闭档跳过视频和横幅，保留战场动作。
- 完整档奥义为 1.16 秒。为衔接向右突进，镜像凯恩奥义画面，标题和星图单独绘制。0.22 秒突进依次显示 F0–3，F4 命中停顿，0.34 秒 F5–7 回位。演出隐藏缩放控件和命中时的头顶血条，减弱战后白闪。[战斗特效](../../splatblade_godot/scripts/Hd2dCombatVfx.gd)搭配[交叉斩痕](../../splatblade_godot/shaders/kain_judgment.gdshader)，低闪光模式减少残影并降低斩光亮度。
- [精灵动画器](../../splatblade_godot/scripts/TacticsSpriteAnimator.gd)、[高低差战场](../../splatblade_godot/scripts/ElevationTacticsManager.gd)与[冰湖](../../splatblade_godot/scripts/FrostlakeTacticsManager.gd)接入露娜、巴尔多、莱拉、米娅的六帧动作。巴尔多镜头按人与落点间距取景。石桥的莱拉与米娅保留升降节奏，落地补齐最后两帧。

## 验证范围

分支 `upgrade/godot-4.8`，基于 `01c590c` 的工作区。Apple M3，Godot 4.8 stable 6b1d9928d，Mobile / Metal 开发工程，固定 30 fps，1.45 倍模拟触控布局，左右及底部留白 85、65、54。仅在独立应用名 `SplatSteamAudit_Live_OPHtKc` 和临时 HOME、CFFIXED_USER_HOME、XDG 数据、配置及缓存目录中运行。四次最终运行均只有 Mobile 不支持 SSAO 和体积雾的提示。

| 运行 | 检查结果 | 观察 |
| --- | --- | --- |
| 1560×720 完整档 | 881 项，0 失败，含 793 次写帧 | 登场播放位置达到 3.967 秒，凯恩奥义到 1.067 秒，特写于 1.16 秒关闭 |
| 1280×720 完整档、低闪光 | 88 项，0 失败 | 触控跳过、精简与关闭、模拟播放器停播回退、四人 F0–5、凯恩 F0–7 |
| 1560×720 点灯 | 97 项，0 失败 | 第 2 回合撤离，反击、抵达、取舆图、重载通过 |
| 1280×720 鸣钟、低闪光 | 96 项，0 失败 | 同一路程，未检测到全屏闪光和震屏 |

[奥义专项](../../splatblade_godot/tools/ultimate_cutins_verify.gd)在石桥点按艾什，另用脚本触发莱拉、米娅和凯恩。冰湖按回合触控施放四招，为验证治疗预设露娜损血。检查播放资源、实际 Sprite3D 纹理和帧序、SP、伤害或回复、相机解锁和播放器退出。两种分辨率均验证精简、关闭、跳过及回退。

[过桥路线](../../splatblade_godot/tools/bridge_crossing_verify.gd)从标题新游戏开始，未改剧情标记或直接调用凯恩奥义。首次使用窗口坐标时偏好按钮漏点，视口直接推送触摸事件时对白没有推进。最终在隔离副本改用视口触摸事件并对剧情翻页单独发送鼠标左键。逐帧采集护送后的 125 帧，两条路线均在第 80、82、84、85、87、91、95、98 帧看到凯恩 F0–7，F4 时引擎时间倍率为 0。低闪光路线也保留命中停顿。

实录拼接完整登场、点灯路线实际护送后的凯恩反击、石桥艾什、冰湖露娜、巴尔多、莱拉、米娅。未包含登场与护送之间的游玩过程。共 668 帧，等速缩至 1248×576，无音轨。录帧用于复核节奏和构图，无法据此判断手机帧率。

## 待核对

- 原片的四角星仍可见，登场星空与石桥夜雨有差异，奥义镜像会对调非对称肩甲。后续补片可直接生成朝右动作，并统一天气和肩甲。
- 未做 iPhone 真机验证、导出包或其他战场全流程回归。真机优先复核首次解码、跳过后对白触摸、后台恢复、奥义切回和过桥加载。
