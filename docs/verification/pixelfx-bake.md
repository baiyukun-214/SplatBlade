# PixelFX 离线图集生成工具修复与验证

2026-12-16　通用特效离线生成工具　离线自动检查记录（首轮交付 + Codex 复核返修）

本次[任务](../task-pixelfx-bake.md)仅验证离线生成与自动检查。未启动 Godot，未改动游戏工程与现有美术素材，未处理冰湖素材，未提交。Codex 已更新[进度表](../ITERATION_PLAN.md#后续交接)。

## 结论

旧脚本因 `src/vendor/pixelfx` 已删除而无法启动，现已改为读取 `refs/pixelfx`（或 `PIXELFX_ROOT`）。绘制逻辑与随机种子一行未改。重新生成的五张图集与 `splatblade_godot/assets/vfx/` 下原图**解码后 0 个不同像素，且逐字节相同**，无需美术复核，也无需替换游戏内文件。

GLM 5.4 返修后 89 项通过，Codex 补齐缺图测试后 91 项通过。下文保留返修时的 89 项日志。

## 最终验收

2026-12-16，Codex 使用下列环境从项目根目录复跑。链接测试原先依赖两张原图，缺少 `vfx_shatter_slash.png` 或 `vfx_azure_thunder.png` 时会在复制文件处中断，其余图集均未对照。已改用本轮新生成的两张图作为链接测试样本，新增同时缺少这两张原图的检查。

```text
/usr/local/bin/node tools/test-godot-pixelfx.mjs
PIXELFX_BAKE checks=91 failures=0 review=0 missing=0
```

另在临时副本独立验证，以下场景未计入 91 项。

| 场景 | 实测 |
| --- | --- |
| 输出目录含 3 个符号链接与 2 个硬链接，连续生成两次 | 五个链接目标内容不变。输出为独立普通文件，均与 Git `01c590c` 的 PNG 字节一致，无临时文件残留 |
| 轮流缺少五张原图中的一张 | 每轮退出 1，点名缺失文件，另外四张均继续对照 |
| 同时缺少两张，另一张改一个像素 | 退出 1，`failures=2 review=1 missing=2`，其余两张一致 |
| 原图齐全，仅一张改一个像素 | 退出 0，`failures=0 review=1 missing=0` |
| 五张原图全部缺失 | 退出 1，逐张列出，`failures=5 review=0 missing=5` |

## 环境

| 项 | 值 |
| --- | --- |
| 分支 / 提交 | `upgrade/godot-4.8` · HEAD `01c590c`（本次改动未提交） |
| 机器 | Apple M3 · macOS 27.2.1 (26B131) |
| Node | v22.17.1（`/usr/local/bin/node`）。默认终端 `node` 是 v18.20.8，两个脚本都会拒绝并退出 1 |
| sharp | 0.35.5 · libvips 8.18.7（仓库根目录 `node_modules`，`package.json` + `package-lock.json`） |
| PixelFX | 0.3.1 · 提交 `5294518` · 本机 `refs/pixelfx`（`refs/` 被 Git 忽略；远程 `https://github.com/patch-gg/pixelfx.git`） |

## 改动文件

| 文件 | 状态 | 内容 |
| --- | --- | --- |
| `tools/bake-godot-pixelfx.mjs` | 修改 | 按脚本位置解析 PixelFX 源码；`PIXELFX_ROOT` 可指定其他仓库根目录；`--out <目录>`，默认 `artifacts/pixelfx-preview/`；缺源码、Node 低于 22、`--out` 落在 `splatblade_godot/` 内时明确报错并非零退出。图集先编码进输出目录内的独立临时文件，再原子重命名覆盖目录项，失败时清理临时文件。`slashLayer` 到 `hitImpact` 五段绘制函数、调色板、帧数与种子原样保留 |
| `tools/test-godot-pixelfx.mjs` | 新增 | 离线自动检查，最终 91 项。输出全部进临时目录，通过后删除 |
| `docs/verification/pixelfx-bake.md` | 新增 | 本记录 |

GLM 5.4 的改动限于以上三处。Codex 另更新任务单与进度表。

## 运行命令

在项目根目录，用 Node 22：

```sh
/usr/local/bin/node tools/bake-godot-pixelfx.mjs                   # 默认写到 artifacts/pixelfx-preview/
/usr/local/bin/node tools/bake-godot-pixelfx.mjs --out <目录>
/usr/local/bin/node tools/test-godot-pixelfx.mjs                   # 自动检查
```

换机器时先准备依赖（`refs/` 不入库，不要把 PixelFX 复制进项目）：

```sh
git clone https://github.com/patch-gg/pixelfx.git refs/pixelfx
npm ci
```

## 复核与返修

以下异常都在临时目录的副本里模拟，真实游戏素材只读。

### 1. 输出目录里的链接会写穿原图

**复现（修复前）。** 工程外的输出目录里放两个目录项，分别用符号链接和硬链接指向沙箱中“工程内”的两个文件。这两个文件故意存了别的图集的像素，写穿与否能从哈希看出来。运行修复前的脚本，退出码 0：

| 目录项 | 链接到 | 运行前 | 运行后 |
| --- | --- | --- | --- |
| `outside/vfx_basic_slash.png`（符号链接） | `game/vfx/vfx_basic_slash.png` | `ac00b93dc09cdb18…` | `f4b65b90b1968542…`（被改写） |
| `outside/vfx_hit_impact.png`（硬链接） | `game/vfx/vfx_hit_impact.png` | `b5134152942d0ede…` | `a46534702832ee0e…`（被改写） |

**修复。** 采用任务文档两种方案中的“独立临时文件 + 原子替换”。图集先用 `sharp().png().toBuffer()` 编码成字节，写入输出目录内的 `.vfx_<名字>.<12 位随机十六进制>.tmp`（以 `wx` 独占创建，预埋同名符号链接会得到 `EEXIST`），再 `rename` 覆盖目录项。`rename` 替换的是目录项本身：符号链接或硬链接被换成普通文件，它们通向的文件不动。任一步失败都会关闭句柄并删除临时文件再报错。`toBuffer()` 与原先 `toFile()` 的字节相同（实测及哈希对照）。

**复测（修复后）。** 同一沙箱场景：两个文件保持 `ac00b93d…` 与 `b5134152…` 不变；输出目录里五项都变成只有 1 个链接的普通文件，内容是生成结果。对同一目录再跑一次正常，无 `.tmp` 残留。真实仓库的 `artifacts/pixelfx-preview/`（已有普通文件）连跑两次同样正常，5 个文件，哈希等于原图。

**行为说明。** 指向任何位置的符号链接、硬链接都会被替换成普通文件，工具不会拒绝。若有人特意用链接把预览目录接到别处，生成后链接断开、目标文件保持原样。这是按“原子替换”方案的设计选择。

### 2. 原图缺失时测试整组跳过

**复现。** Codex 在只留四张原图的副本上得到 `checks=67 failures=0 review=0`。把新测试的缺图检查改回静默跳过后，内部运行同样报告 `failures=0 review=0 missing=1` 并以 0 退出。

**修复。** 原图逐张读取。缺失的每张记一项失败并点名，其余图集继续对照，汇总行增加 `missing=N`。原图齐全但像素不同仍只计入 `review=N`，不判失败。

**回归测试。** 在临时副本里运行测试自身（副本的对照原图用本次生成的图集，这样只检验测试逻辑，与工具是否复现原图无关）：

- 副本只留四张原图：内部运行 `PIXELFX_BAKE checks=87 failures=1 review=0 missing=1`，非零退出，失败行点名 `vfx_basic_slash.png`，其余四张各有一行对照结果。
- 副本原图齐全、把 `vfx_hit_impact.png` 改一个像素：内部运行 `checks=86 failures=0 review=1 missing=0`，退出 0，对照行报 `DIFF … 1 differing pixels`。

内部运行带 `PIXELFX_TEST_INNER=1`：不再嵌套下一层，并且总是删除自己的沙箱，包括按设计要失败的那一次。

### 3. GLM 5.4 返修时的实测结果

`/usr/local/bin/node tools/test-godot-pixelfx.mjs`，退出码 0，约 6 秒，从 `/tmp` 作为工作目录运行结果相同：

```
node v22.17.1 · sharp 0.35.5 · libvips 8.18.7 · PixelFX 0.3.1 (5294518) at <项目根目录>/refs/pixelfx
reference atlases: <项目根目录>/splatblade_godot/assets/vfx (read only), all five present

ok   project root: the directory holds exactly the five atlases   [vfx_azure_thunder.png vfx_basic_slash.png vfx_hit_impact.png vfx_shatter_slash.png vfx_starlight_heal.png]
ok   project root: vfx_basic_slash.png is one row of 8 × 128×128   [1024×128]
ok   project root: vfx_basic_slash.png is 8-bit RGBA   [colour type 6, 4 channels decoded]
ok   project root: vfx_basic_slash.png has visible pixels in every frame   [42–1260 px per frame]
ok   baked again: exits 0 and the directory still holds exactly the five atlases   [vfx_azure_thunder.png … vfx_starlight_heal.png]
ok   PIXELFX_ROOT = a directory that does not exist   [PIXELFX_ROOT is not a PixelFX checkout: …/no-such-checkout/src/core/index.js does not exist.]
ok   no refs/pixelfx and no PIXELFX_ROOT   [PixelFX source not found: …/refs/pixelfx/src/core/index.js does not exist.]
ok   --out inside splatblade_godot/   [Refusing to write into the game project: … is inside …/splatblade_godot.]
ok   linked entries: the files behind the links hold other pixels than the tool bakes   [sha256 ac00b93dc09cdb18, sha256 3d08a63a922375e0]
ok   a symlink in the output directory: the file it points to is unchanged   [sha256 ac00b93dc09cdb18 -> sha256 ac00b93dc09cdb18]
ok   a hard link in the output directory: the file it is bound to is unchanged   [sha256 3d08a63a922375e0 -> sha256 3d08a63a922375e0]
ok   linked entries: the five outputs are plain files of their own   [file, 1 link(s) | file, 1 link(s) | file, 1 link(s) | file, 1 link(s) | file, 1 link(s)]
ok   linked entries: no temporary file is left behind   [vfx_azure_thunder.png … vfx_starlight_heal.png]
ok   an output entry that cannot be replaced: exits non-zero, names it, leaves no temporary file   [vfx_basic_slash.png]
ok   a missing reference atlas: the test exits non-zero and names it   [PIXELFX_BAKE checks=87 failures=1 review=0 missing=1]
ok   a missing reference atlas: the other four are still compared
ok   an altered reference atlas: for art to review only, so the test still passes   [PIXELFX_BAKE checks=86 failures=0 review=1 missing=0]
ok   the reference atlases are unchanged by the whole run
no differences to review

PIXELFX_BAKE checks=89 failures=0 review=0 missing=0
```

覆盖项：

- 从项目根目录、从另一工作目录（相对 `--out`）各生成一次；另用 `--out=` 写法并显式设置 `PIXELFX_ROOT` 生成第三次；不带 `--out` 用默认目录生成第四次。产物解码后像素一致。
- 对已有普通文件的目录重复生成：仍恰好五个文件，像素不变。
- 文件名恰好是五个；PNG 头为 8 位、色彩类型 6（RGBA）、非隔行；单行，宽 = 帧数 × 128，高 128；每帧都有可见像素。
- 输出目录里的符号链接、硬链接通向工程内文件：目标内容不变，目录项换成普通文件，无临时文件残留。链接目标故意存了别的像素，并有一项前置检查保证这一点，写穿必然改变哈希。
- 输出目录项无法替换（同名目录）：非零退出、报出路径、不留临时文件。
- `PIXELFX_ROOT` 指向不存在的目录、没有 `src/core/index.js` 的目录、一个文件：均退出非零，报出缺失的完整路径，且不写任何文件。默认 `refs/pixelfx` 缺失时同样报出路径与两条解决办法。
- `--out` 直接指向、经符号链接指向、或相对工作目录落在 `splatblade_godot/` 内：均拒绝，目标目录保持为空。
- 原图缺失与原图被改两种场景，见上。

### 4. 测试自身的灵敏度

在临时副本里做人为破坏，确认测试能发现。真实文件未动。

| 破坏 | 结果 |
| --- | --- |
| 恢复写穿（`replace` 换回直接写目标路径） | 退出 1，5 项 FAIL。符号链接目标 `ac00b93d… → f4b65b90…`，硬链接目标 `3d08a63a… → b5134152…` |
| 缺图时恢复静默跳过 | 退出 1，1 项 FAIL。内部运行 `failures=0 missing=1` |
| 替换失败后不清理临时文件 | 退出 1，3 项 FAIL |
| 用复制到目标路径代替重命名 | 退出 1，10 项 FAIL。目标被改写，残留 `.tmp` |
| 像素比较恒为 0 | 退出 1，1 项 FAIL |
| 缺图只计入美术复核 | 退出 1，1 项 FAIL。内部运行 `failures=0 review=1 missing=1` |
| 换一个随机种子 | 退出 0，`failures=0 review=1`。对照段报 `726 differing pixels`，按约定只标记 |
| 帧数 8 改 7 | 退出 1，4 项 FAIL |
| 关闭写入护栏 | 退出 1，6 项 FAIL |
| 每张图随机翻转一个像素 | 退出 1，28 项 FAIL |
| 绕过工具自检抹掉第 5 帧 | 退出 1，12 项 FAIL |
| 忽略 `PIXELFX_ROOT` | 退出 1，8 项 FAIL |
| 去掉 Node 版本检查（首轮） | 未发现，测试与工具用同一个 Node 二进制；已改用 Node 18 手动验证 |

### 5. 原图未被改动

测试开始与结束各读一次五张原图，SHA-256 一致；全部返修与复测结束后，五张原图仍与 HEAD 中的 blob 相同。

## 原图对照

解码为 RGBA 后逐像素比较，原图只读：

| 文件 | 帧数 | 尺寸 | 字节 | 每帧可见像素（最少–最多） | 与原图不同像素 |
| --- | ---: | --- | ---: | --- | ---: |
| `vfx_basic_slash.png` | 8 | 1024×128 | 10,762 | 42–1,260 | **0**（逐字节相同） |
| `vfx_shatter_slash.png` | 10 | 1280×128 | 27,810 | 72–2,909 | **0**（逐字节相同） |
| `vfx_azure_thunder.png` | 9 | 1152×128 | 44,003 | 41–4,423 | **0**（逐字节相同） |
| `vfx_starlight_heal.png` | 10 | 1280×128 | 26,494 | 244–1,670 | **0**（逐字节相同） |
| `vfx_hit_impact.png` | 7 | 896×128 | 7,569 | 19–1,121 | **0**（逐字节相同） |

SHA-256（原图与再生成产物相同，可作跨机器基线）：

```
3d08a63a922375e08bcbe7e29694273adb5c304780ddba5679acda3fc7cf3f5d  vfx_azure_thunder.png
f4b65b90b1968542c5615c61b887dc845e2081c66adb35b0e95756eea52ab083  vfx_basic_slash.png
a46534702832ee0e9b27393efa08b4bfa97456191013f4ec84f711b3345ce651  vfx_hit_impact.png
ac00b93dc09cdb18422296f0adf87fa5e3ffa0692aba9bbb14ee51d2553feee7  vfx_shatter_slash.png
b5134152942d0ede7efe6f35d001985341c9c85d310b83828248b947e9242218  vfx_starlight_heal.png
```

无差异需复核。以后若美术调整绘制参数，测试会在对照段标出 `DIFF … N differing pixels <- flagged for art review`，并计入汇总行的 `review=N`，但不会判失败，也不会动原图。

零差异的原因：原图由提交 `3056df4`（2026-12-08）用当时 vendored 的 PixelFX 生成。该 vendored 副本的 27 个 `.js` 与本机 `refs/pixelfx@5294518` 逐字节比较全部相同；工具实际加载其中 19 个模块。绘制代码与种子未改，PNG 编码参数未改，所以在同一环境下字节一致。

## 遗留问题

- 仅在本机离线验证。换 Node、V8、libvips 或平台后 PNG 字节可能不同，届时以测试的像素对照为准。
- Node 版本拒绝只能手动验证：默认终端运行会得到 `This test needs Node 22 or newer; this is v18.20.8.` 并退出 1。
- 新克隆的仓库没有 `refs/pixelfx`，工具与测试会提示克隆地址后退出，属预期。
- 输出目录里指向别处的链接会被替换成普通文件而不是拒绝（见“行为说明”）。护栏检查与写入之间不针对并发或恶意替换目录的情况。
- 游戏内五张图未替换（与原图相同）。引擎内的观感与导入不在本任务范围，未验证。
- 默认预览产物在 `artifacts/pixelfx-preview/`，只在本机，已被 Git 忽略。
