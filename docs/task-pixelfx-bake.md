# GLM 5.4 独立任务 · 修复 PixelFX 离线图集生成工具

2026-12-16 · **离线工具已验收**。GLM 5.4 已完成返修，Codex 补齐缺图回归测试，[最终 91 项检查通过](verification/pixelfx-bake.md#最终验收)。以下保留原任务与返修要求供追溯。冰湖素材由 Gemini 独立处理。

## 复核与返修

Codex 在 `upgrade/godot-4.8` 的本地工作区用 Node 22.17.1 复跑，得到 `PIXELFX_BAKE checks=68 failures=0 review=0`。另在临时副本生成 5 张图集，用 Pillow 检查 44 帧均有可见像素，PNG 与 `01c590c` 中的原图逐字节相同。以下两项用临时副本和测试文件复现，真实游戏素材未改动。

1. **优先保护原图。** 在工程外的输出目录中，若已有同名 PNG 通过符号链接或硬链接指向工程内的文件，生成脚本直接写入该文件会改掉原图。两种情况均复现，退出码均为 0。请在输出目录内用独立临时文件生成，再原子替换输出目录项，或在写入前拒绝这两类链接。补上两项回归测试，断言目标文件内容不变，同时确认普通预览文件仍可重复生成。
2. **缺图时明确失败。** 临时副本只留四张原图，缺少 `vfx_basic_slash.png` 时，测试跳过整组对照并报告 `checks=67 failures=0 review=0`。请逐张检查，列出缺失文件名并非零退出，继续对照其余图集。保留原图齐全但像素发生变化时只计入美术复核的约定。

两项均已关闭。预览目录中的同名文件链接会被独立 PNG 替换，链接指向的原文件保持不变。任意一张或多张原图缺失时会逐张报错，并继续比较其余原图。

## 工作范围

先读仓库协作入口，核对分支和工作区，保留他人改动。只修改 [生成脚本](../tools/bake-godot-pixelfx.mjs)，新增 `tools/test-godot-pixelfx.mjs` 和 `docs/verification/pixelfx-bake.md`。结果写进验证记录，交给 Codex 统一更新进度表。无需启动 Godot、改动游戏工程、处理冰湖或 Sprite Forge、接入 Codixel、提交或推送。

## 要解决的问题

1. 旧脚本从已不存在的 `src/vendor/pixelfx` 导入模块。本机已有 `refs/pixelfx/src`，版本 0.3.1，提交 `5294518`。改用相对脚本位置解析的本地源码，允许用 `PIXELFX_ROOT` 指定其他 PixelFX 仓库根目录。缺失时明确提示所需路径并以非零状态退出。`refs/` 被 Git 忽略，不要把第三方仓库复制进项目。
2. 保留现有绘制逻辑和随机种子。支持 `--out <目录>`，默认输出到项目根目录下的 `artifacts/pixelfx-preview/`。所有测试输出放在临时目录，游戏内现有 PNG 仅用于读取对照，禁止覆盖。
3. 用 Node 22 和已有的 `sharp` 做自动检查。本机可用 `/usr/local/bin/node`，默认终端可能是 Node 18。

## 验收

在项目根目录运行 `node tools/test-godot-pixelfx.mjs`。测试应从项目根目录和另一工作目录分别生成一次，检查文件名、单行 RGBA、每帧 128 × 128、每帧有可见像素、两次解码后的像素一致。另测无效的 `PIXELFX_ROOT` 能明确报错。

| 文件名 | 帧数 |
| --- | ---: |
| `vfx_basic_slash.png` | 8 |
| `vfx_shatter_slash.png` | 10 |
| `vfx_azure_thunder.png` | 9 |
| `vfx_starlight_heal.png` | 10 |
| `vfx_hit_impact.png` | 7 |

将产物与 `splatblade_godot/assets/vfx/` 下同名原图逐一比较解码后的 RGBA。记录各图不同像素数，若有差异标明待美术复核，勿改原图或用复制原图代替生成。交付时列出改动文件、运行命令、版本、实测结果和遗留问题。只报告离线测试范围。
