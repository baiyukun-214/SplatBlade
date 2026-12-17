# 五人奥义战斗接入 · 2026-12-16

[实战录像](../visuals/ultimate-cutins-mobile.mp4) · [五人特写与标题页](../visuals/ultimate-cutins-mobile.jpg) · [原片审查](ult-flow-review.md)

## 开发工程已实现

- [标题页](../../splatblade_godot/scripts/TitleScreenController.gd)的「奥义」按钮循环切换完整、精简、关闭。完整默认播放 28 帧选段，使用现有 1.16 秒特写时间。精简显示 0.48 秒原画横幅，关闭跳过玩家特写，保留命中与结算。[设备偏好](../../splatblade_godot/scripts/GameState.gd)与低闪光共同保存在 `user://combat_display.cfg`。
- [石桥](../../splatblade_godot/scripts/BridgeTacticsManager.gd)和[高低差战场](../../splatblade_godot/scripts/ElevationTacticsManager.gd)共用[演出组件](../../splatblade_godot/scripts/BridgeAshUltimate.gd)。当回合角色具备 3 SP 时预载其视频。播放时绘制星图、姓名、招式、台词，隐藏缩放控件。缺片、启动超时或意外停止时回退立绘，结算无需等待视频结束事件。凯恩和古龙保留原演出。
- [转码脚本](../../tools/bake_ultimate_cutins.py)读取本地 `tools/ult_raw/`，输出[五支静音 OGV](../../splatblade_godot/assets/videos/ultimate/)。使用支持 libtheora 的 FFmpeg 和 ffprobe，必要时用 FFMPEG 环境变量指定编码器路径。ffprobe 完整解码确认每支均为 Theora 1280×720、24 fps、28 帧。起始帧从 0 计，艾什 4，露娜 42（30f69031），巴尔多 47，莱拉和米娅 21。原片保留四角星标记。

## 验证范围

macOS Apple M3，Godot 4.8.stable.official.6b1d9928d，隔离开发工程，Mobile / Metal，1.45 倍模拟触控。录像按艾什、露娜、巴尔多、莱拉、米娅顺序拼接，固定 30 fps 采集 422 帧，缩为 1248×576，静音 14.07 秒。此录像用于看构图与节奏，无法衡量设备帧耗。

| 测试 | 结果 |
| --- | --- |
| 1560×720 | CUTINS_DONE checks=490 failures=0，含 422 次录帧写入 |
| 1280×720，冰湖开启低闪光 | CUTINS_DONE checks=68 failures=0 |
| 无头 HUD_TOUCH=1，固定 30、60 fps | 两次均 HUD_DONE checks=138 failures=0 |

[专项场景](../../splatblade_godot/tools/ultimate_cutins_verify.gd)验证标题偏好互不覆盖、精简和关闭、模拟停播回退。实战使用完整档，石桥模拟点选艾什目标并确认，冰湖模拟释放其余四招，检查视频路径、播放进度、3 SP 消耗、伤害或治疗、交接与播放器停止。为检查治疗注入露娜损血。五条视频都观测到播放位置 1.10 秒，特写于 1.16 秒收起。测试以视口坐标注入触摸，避免录制时窗口坐标转换导致漏点。[五战场回归](../../splatblade_godot/tools/hud_verify.gd)原先在 60 fps 下固定等 34 帧会过早点击撤销，现等待实际到格和按钮可用。

## 复测

复制工程，副本应用名使用唯一的 `SplatSteamAudit_` 前缀，独立设置临时 HOME、CFFIXED_USER_HOME、XDG_DATA_HOME、XDG_CACHE_HOME、XDG_CONFIG_HOME。以下命令中的 AUDIT 指向隔离副本，GODOT 指向 4.8 引擎，SHOTS 指向新的临时目录。

```sh
"$GODOT" --path "$AUDIT" --headless --import
ROUTE_SHOTS="$SHOTS/wide" CUTIN_RECORD=1 "$GODOT" --path "$AUDIT" --rendering-method mobile --rendering-driver metal --resolution 1560x720 --fixed-fps 30 --audio-driver Dummy --quit-after 4000 res://tools/ultimate_cutins_verify.tscn
ROUTE_SHOTS="$SHOTS/short" CUTIN_QUIET=1 "$GODOT" --path "$AUDIT" --rendering-method mobile --rendering-driver metal --resolution 1280x720 --fixed-fps 30 --audio-driver Dummy --quit-after 4000 res://tools/ultimate_cutins_verify.tscn
for rate in 30 60; do
  HUD_TOUCH=1 "$GODOT" --path "$AUDIT" --headless --fixed-fps "$rate" --audio-driver Dummy --quit-after 9000 res://tools/hud_verify.tscn
done
```

## 未验证

首次导入时曾报项目字体缓存缺失，导入生成两份字体资源后运行正常。Mobile 渲染器仍有场景 SSAO 和体积雾不受支持的警告。矿井和熔炉沿用同一入口，未逐人录制。待 iPhone 检查首次播放、连续施放、触控和内存。未打包或发布。
