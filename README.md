# SplatBlade

基于 **Three.js + Spark（3D Gaussian Splatting）+ `pixelfx` + `threejs-aaa-vfx-builder`** 构建的 **2.5D 像素风微缩浮岛动作 RPG / Boss Rush**。

玩家将扮演失忆骑士「艾什（Ash）」，从边境小镇苏醒并重拾失传的碎星剑技，进入「晨星王都」整备神装、试招演武、与伙伴「莱拉（Lyra）」并肩讨伐多阶段巨型 Boss，在像素化的 3D 高斯泼溅立体微缩世界中体验高反馈近战动作与叙事冒险。

---

## 核心特性

- **像素风 3DGS 混合渲染管线**
  - 基于 `@sparkjsdev/spark` 进行高斯泼溅渲染并输出深度图，串联 `PixelPass`（像素化网格、边缘轮廓描边、调色板量化、深空星空背景）、`ImpactPostPass`（光学冲击波、冲击帧、屏幕闪烁与径向冲击）和 `UpscalePass`。
  - 所有战斗场景（竞技场浮岛、晨星王都广场）及角色模型均通过离线 SDF 烘焙（`.dio`）或带骨骼 GLB 采样转换（`.psf` + `.rig.glb`）生成。
- **多章节流程与王国主城 Hub**
  - **晨星王都 · 中央广场（`hub`）**：独立烘焙的王都高地广场（`kingdom.dio`），支持与莱拉对话推进剧情、在西侧铁匠铺更换装备、在东侧演武场木桩试招，以及通过北侧远征星门出征。
  - **序章 · 边境苏醒（`prologue`）**：迎战「遗迹守卫（Obsidian Warden）」，利用石柱打断冲锋并破防，通关后解锁伙伴莱拉与初始进阶装备。
  - **第一幕 · 熔核征讨（`act1`）**：在炽热熔岩配色生态下迎战高机动 Boss「锻造之王（Molten Forge Lord）」，重斧老将「布拉姆」剧情登场。
- **高反馈动作战斗与伙伴系统**
  - 主角具备**三段连斩**（第三段为 360° 旋风重斩）、**破防突刺**、**裂地重砸**与**无敌帧翻滚**（含 120ms 输入缓冲）。
  - 结合 Hitstop 顿帧、斜向/径向冲击帧、屏幕衰减震动、地面预警圈与零依赖 Web Audio 合成音效。
  - 伙伴「莱拉」自动跟随施放远程星弹与治疗光环，积攒就绪后可手动触发 **连携星陨奥义（`V`）**。
- **队伍、装备与本地存档**
  - 支持武器、防具、遗物、法术四槽位搭配（部分装备附带专属剑气配色与被动词条），数据持久化保存在 `localStorage`（`splatblade_save_v1`）。
- **PC 键鼠 + 移动端横屏触控**
  - 自动在触控设备上显示虚拟左摇杆与技能按键（也可通过 `?touch=1` 在桌面浏览器强制开启调试）。

---

## 快速开始

### 环境要求

- **Node.js >= 22**（仓库根目录已提供 `.nvmrc`）

### 安装与运行

```bash
nvm use
npm install
npm run dev        # 启动开发服务器（默认 http://127.0.0.1:5173/）
```

> **说明**：`npm run dev` 和 `npm run build` 会自动先执行 `node tools/ensure-assets.mjs`，若 `public/models/arena.dio` 或 `public/models/kingdom.dio` 缺失或源码更新，会自动重新烘焙。

### 常用脚本

| 命令 | 说明 |
| --- | --- |
| `npm run dev` | 检查/烘焙场景资产并启动 Vite 开发服务器 |
| `npm run build` | 检查/烘焙场景资产、执行 `tsc` 类型检查并构建生产包至 `dist/` |
| `npm run preview` | 本地预览 `dist/` 生产构建结果 |
| `npm run typecheck` | 仅运行 TypeScript 类型检查 |
| `npm run bake` | 手动烘焙战斗浮岛场景 `public/models/arena.dio` |
| `npx tsx tools/bake-kingdom.ts` | 手动烘焙晨星王都场景 `public/models/kingdom.dio` |
| `node tools/ensure-assets.mjs --force` | 强制重新烘焙全部 `.dio` 场景资产 |
| `npm run convert -- <glb路径> <名称> --count <点数>` | 将任意带骨骼 GLB 模型转换为 `.psf` + `.rig.glb` |

---

## 操作说明

### 键盘与鼠标

| 操作 | 按键 / 鼠标 | 说明 |
| --- | --- | --- |
| 开始 / 重开 | `Space` 或 `Enter` | 标题页开始或结算页重开 |
| 移动 | `W A S D` 或 `方向键` | 自动对齐当前相机朝向 |
| 无敌帧翻滚 | `Space` | 带 120ms 输入缓冲，可穿透弹幕 |
| 三段连斩 | `鼠标左键` 或 `1` | 第三段为 360° 旋风重斩 |
| 破防突刺 | `2` | 冷却 3.2s，附带冲击帧与强顿帧 |
| 裂地重砸 | `3` | 冷却 5.5s，跃起蓄力并砸向地面预警圈 |
| 连携星陨奥义 | `V` | 与莱拉协同召唤星陨轰击（主城 CD 4s / 战斗 CD 12s） |
| 王都交互 | `F` | 在晨星王都靠近铁匠铺、星门或莱拉时触发交互 |
| 队伍与装备面板 | `C` | 查看角色属性并切换武器 / 防具 / 遗物 / 法术 |
| 章节与地图面板 | `Tab` | 切换晨星王都、序章与第一幕关卡 |
| 旋转 / 缩放 / 回正镜头 | `Q / E` 或 `右键拖动` · `滚轮` · `R` | 自由调整俯视角观察角度与距离 |
| 暂停 / 静音 / 调参面板 | `Esc` · `M` · `` ` `` 或 `F1` | 调参面板支持实时修改渲染与相机参数 |

> **战术提示**：Boss 蓄力冲锋时地面会出现红金预警通道，将其引向浮岛上的 4 根石柱撞击，可触发 **2.2 秒 `STAGGERED` 破防眩晕（全伤害 1.5×）**。

---

## URL 调试与渲染参数

在浏览器地址栏附加以下查询参数可覆盖默认视觉与输入设置（详见 `src/settings.ts`）：

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `?px=<n>` | `1` | 像素块对应的 CSS 像素大小（如 `?px=3` 获得更粗犷的复古像素颗粒） |
| `?ss=<1\|2>` | `2` | 超采样倍率（`1` 为单采样，`2` 为 2×2 超采样） |
| `?outline=<0\|1>` | `1` | 是否开启像素轮廓描边 |
| `?quant=<0\|1>` | `0` | 是否启用调色板色阶量化（HD-2.5D 默认关闭；`?quant=1` 可开复古色阶） |
| `?crisp=<0\|1>` | `1` | `1` 为锐利像素化 Splat，`0` 为经典柔和混合高斯 |
| `?shadow=<0\|1>` | `1` | 是否渲染角色脚底接触阴影 / 探索方向光阴影 |
| `?detail=<0~1>` | `1.0` | 模型 surfel 绘制比例（默认全量；`?detail=0.33` 可降密度提帧率） |
| `?bloom=<0\|1>` | `1` | 是否开启探索场景 bloom |
| `?touch=1` | 自动检测 | 强制在桌面端显示移动端横屏虚拟摇杆与触控按钮 |

---

## 角色模型与资产管线

主角、Boss 与伙伴莱拉使用 KayKit 的 CC0 带骨骼 GLB 模型，转换后的 `.psf` 与精简骨架 `.rig.glb` 存放在 `public/models/`；当模型文件缺失时启动流程会自动回退至程序化占位模型。

| 资产文件 | 来源模型 | Surfel 数 | 骨骼与动画 |
| --- | --- | --- | --- |
| `hero.psf` + `hero.rig.glb` | KayKit Adventurers · Knight | 87,384 | 41 关节 / 76 个动画片段 |
| `boss.psf` + `boss.rig.glb` | KayKit Skeletons · Skeleton Warrior | 111,439 | 41 关节 / 95 个动画片段 |
| `lyra.psf` + `lyra.rig.glb` | KayKit Adventurers · Mage | 72,888 | 41 关节 / 76 个动画片段 |

### 转换自定义 GLB 模型

```bash
npm run convert -- path/to/model.glb hero --count 65000     # 替换主角
npm run convert -- path/to/model.glb boss --count 85000     # 替换 Boss
npm run convert -- path/to/model.glb lyra --count 55000     # 替换伙伴莱拉
```

- `--count N`：指定名义 surfel 数量；小三角形会按 1.35× 过采样以保证覆盖率。
- `--keep <regex>`：筛选刚体部件（KayKit 模型默认同时挂载多把武器/盾牌，未指定时按预设筛选；如不希望法师戴大帽，可使用 `--keep '^(Mage_(Arm|Body|Head|Leg).*|Mage_Cape|2H_Staff)$'`）。
- **朝向与动画映射**：KayKit 模型默认朝向 `+Z`，加载时自动旋转 `π` 对齐游戏 `-Z` 前向；`src/world/Rig.ts` 与 `src/world/AnimSet.ts` 通过正则优先级匹配实体状态到动画片段，未命中时自动回退至程序化动作。
- **性能优化**：HD-2.5D 默认以 `?detail=1.0` 全量绘制角色 Splat；若需要更高帧率，可改用 `?detail=0.33` 抽样并按 $\sqrt{1/\text{detail}}$ 放大 surfel 半径保覆盖率。
- **立绘与调试**：`public/portraits/` 存放剧情与队伍页面立绘（`ash.jpg`、`lyra.jpg`、`bram.jpg`、`silas.jpg`）；开发环境下可通过 `window.__SPLATBLADE_DEBUG__` 与 `window.__SPLATBLADE__` 检查实时状态。

---

## 目录结构

```text
src/
  authoring/          Node 端 SDF 建模、噪波与烘焙光照（arena、kingdom、hero、boss）
  core/               主循环 Loop、键盘/鼠标/触屏 Input、Web Audio 合成音效 AudioSynth
  entities/           Player（三段连招/技能/翻滚）、Boss（两阶段 AI）、Companion（莱拉）、ProjectilePool
  game/               Game 主控（多章节切换、主城交互、战斗循环、连携爆发、HUD 联动）
  render/             PixelRenderer（Spark depthWrite → PixelPass → ImpactPostPass → UpscalePass）
  story/              GameProgress（localStorage 存档与数值计算）、StoryData（角色/装备/剧情脚本）
  systems/            CameraRig（智能双人构图、轨道旋转缩放、冲刺 FOV、衰减震屏）
  ui/                 BattleHud、ChapterMapModal、DialogueOverlay、EquipmentModal、TouchControls、DevPanel
  vendor/pixelfx/     本地抽离的零依赖 pixelfx 运行时与斩击/暴击/砸地特效（MIT）
  vfx/                PixelFxBillboard、GroundTelegraph、CombatVfxManager、AmbientAndHeroFx、VfxTimeline
  world/              Arena、HubProps、BorderBridgeSet、KingdomBuildings、BattleStageBuilder、EnvAssetKit、ChapterData、Model（.psf 加载）、Rig、AnimSet、Surfels、format
public/
  models/             烘焙完成的场景（arena.dio、kingdom.dio）与角色 Splat/骨架资产
  portraits/          角色立绘（ash.jpg、lyra.jpg、bram.jpg、silas.jpg）
tools/                bake-arena.ts、bake-kingdom.ts、convert-model.ts、ensure-assets.mjs
```

---

## 致谢与许可

- 像素化 Splat 渲染与模型转换管线：[cobanov/pixelart-gaussiansplat](https://github.com/cobanov/pixelart-gaussiansplat)（MIT）
- 代码驱动像素特效运行时与斩击/暴击/砸地特效：[patch-gg/pixelfx](https://github.com/patch-gg/pixelfx)（MIT，含 Sprite Fusion 衍生代码声明）
- 光学冲击后处理与时间轴工具：[majidmanzarpour/threejs-game-skills](https://github.com/majidmanzarpour/threejs-game-skills)（MIT）
- 主角、Boss 与莱拉模型：[KayKit](https://kaylousberg.com/) Adventurers / Skeletons 资源包（Kay Lousberg，[CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/)）；`Knight.glb`、`Skeleton_Warrior.glb` 与 `Mage.glb` 取自 [cairnfall-public](https://github.com/euuuuuuan/cairnfall-public)
- 3D Gaussian Splatting 渲染引擎：Spark © World Labs；[three.js](https://threejs.org)（MIT）
