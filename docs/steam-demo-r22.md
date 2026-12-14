# R22 开发记录 · 第十盏灯

2026-12-14 · 游戏代码 `dc9686b` · Godot 4.8 · **已完成支线专项，尚未生成 R22 试玩包**

[返回进度表](ITERATION_PLAN.md) · [上次可试玩构建 R21](steam-demo-r21.md) · [日志摘录](verification/r21-r22.txt)

## 本次完成

1. 红铁镇五间室内有各自的陈设。旅店有吊灯和二层落脚台，工坊有旋转飞轮，议事厅有星盘与双笼沙盘，铁匠铺有炉管，公会有矿灯墙和紫晶。室内镜头限制旋转范围，门框和灯柱补足前景。
2. 到旅店账本、铁匠铺工作台、工坊图纸和议事厅沙盘前按 F 阅读，顺序不限。线索在打开时记入进度。左右方向键、回车或翻页按钮可看另一页。F、空格、Esc、右键或「合上」退出。门口提示未读线索，室内任务栏显示进度。
3. 集齐四条线索并完成矿井救援后，到矿工公会与梅婶交谈。公会墙上亮起九盏灯，排班簿依照提前升笼数改变。可先取消。按 1 挂在东井口，按 2 挂在公会长桌，也可点按钮。选定后挂灯地点固定，巴尔多的手记随之变化。
4. 获得一枚「学徒的灯扣」，可在装备页穿戴，速度 +3、暴击 +5。独立古龙试炼不能领此奖励。

## 已验证的范围

| 场景 | 环境 | 结果 |
| --- | --- | --- |
| 桌面 | Apple M3、Metal Forward+、1600 × 900 | 121 项通过，0 项失败 |
| 模拟触控 | 同一台 Mac、1560 × 720、模拟触控布局与 1.32 倍缩放 | 121 项通过，0 项失败 |

两次运行使用同一套[支线测试](../splatblade_godot/tools/lamp_verify.gd)。脚本在隔离副本中定位到各门口并发送输入，验证入室、阅读、翻页、未解锁提示、取消、两种挂灯选择、手记、饰品属性和存档。脚本设置了救援进度，公会结局另测了读档后的挂灯与奖励唯一性。检查项含截图写入，不能据此推断手机真机表现或自然游玩全程通过。

**公会挂灯后读档 · 桌面实拍缩图**

![矿工公会九盏归班灯与长桌边的第十盏灯](visuals/r22-table.jpg)

**选择挂灯位置 · 模拟触控实拍缩图**

![梅婶的挂灯选择与取消按钮](visuals/r22-choice.jpg)

## 复查与后续

- 入口在 [TenthLamp.gd](../splatblade_godot/scripts/TenthLamp.gd)，室内交互在 [TownInteriorController.gd](../splatblade_godot/scripts/TownInteriorController.gd)，场景陈设在 [RedIronRooms.gd](../splatblade_godot/scripts/RedIronRooms.gd)。存档沿用 `flags.lamp_note_<房间编号>`、`flags.tenth_lamp` 和 `owned_equipment` 中的 `rel_tenth_light`。
- 在独立、已导入的 Godot 4.8 工程副本中运行 [lamp_verify.tscn](../splatblade_godot/tools/lamp_verify.tscn)。副本应用名以 `SplatSteamAudit_` 开头，用户目录和 `ROUTE_SHOTS` 指向新的测试目录。使用 `--fixed-fps 30`。第二次设 `LAMP_TOUCH=1`，日志以 `LAMP_DONE` 和 `failed=0` 核对，另查脚本错误和退出警告。
- [ ] 从新档正常过桥和下井，验证先读后救、先救后读、两种结局重启游戏后的持久化与旧档兼容。
- [ ] 跑完整主线回归、导出两端、检查导出资源和退出残留。保留 R21 作为独立历史构建。
- [ ] 在发行程序和目标设备上检查控制器、触屏安全区及从序章进入红铁镇的转场。
