# SplatBlade · 碎星远征

《碎星远征》是用 Godot 4.8 制作的 HD-2D 回合制战棋 RPG。当前目标是交付可在本地试玩的 Steam Demo、实机素材与发行前问题清单。

**[开发进度与下一步 · 12 项计划](docs/ITERATION_PLAN.md)** 是本项目的交接入口。接手开发时先看对应行的已完成内容、验证范围和剩余工作。

| 想了解什么 | 从这里开始 |
| --- | --- |
| 当前工程 | 用 Godot 4.8 打开 [project.godot](splatblade_godot/project.godot)，入口为[标题场景](splatblade_godot/scenes/title/title_screen.tscn) |
| 可试玩的内容、按键与发行前问题 | [R21 本地试玩说明](docs/steam-demo-r21.md) |
| 新增支线、两种结局与专项实拍 | [R22 第十盏灯 · 开发记录](docs/steam-demo-r22.md) |
| 地牢、刷材料与首领前安全区 | [三号井设计提案](docs/red-iron-depths.md) |
| 协作和测试 | [AGENTS.md](AGENTS.md) |

## 本地环境

- 主线从「新的远征」开始，经石桥、红铁镇、矿井、熔炉和冰湖抵达苍穹裂谷。选择「独立试炼」可直接体验裂谷与古龙战。
- 本地模型库 `splatblade_godot/assets/models/` 和导出包 `dist/` 由 Git 忽略。新检出需另备本地模型库。已有构建可用 `python3 tools/demo_assets.py --check <构建目录>/model-inputs.json` 检查所需模型。
- [构建工具](tools/build_steam_demo.py) 需要 Godot 4.8 和对应的导出模板。[资源筛选单元测试](tools/test_demo_assets.py) 可在仓库根目录用 `python3 -m unittest tools.test_demo_assets` 单独运行。
- 根目录的 [package.json](package.json) 提供素材工具依赖。Web 原型的运行说明、原始致谢与许可见[历史 README](docs/history/web-readme.md)。

当前工作限本地开发和验证。Steam 发布、外部提交和素材授权核验另行处理。
