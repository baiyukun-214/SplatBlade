# 《碎星远征》Steam Demo 开发进度与交接

**2026-12-15 更新** · `upgrade/godot-4.8` · [Godot 4.8 工程](../splatblade_godot/project.godot) · 包含古龙精修（`0695a2b`）、像素字体与标题精修（`6fb6dfd`）、三号井样板（`b9cf4f4`）、ABC 三阶段成果（`ae63862`）、体验细节打磨（`12b6c42`）及最新**手机触控体验全面升级与主菜单视觉美学重塑**（1.45× 移动端缩放、探索/战棋自动拉近与双指捏合/单手缩放条、五大战场 76px 触控点格吸附与 1.45× 点人热区、城镇大号防叠压互动条与四大菜单键、「星辉典籍」主菜单视觉重构及全弹窗大字号大热区）

目标是交付本地可试玩的高品质 Steam Demo、实机素材和发行前问题清单。苍穹裂谷先做综合样板，再把通过验收的改动推广到其他章节。**现已完成本轮手机触控体验升级与主菜单视觉重塑，并在隔离开发工程通过 11 场桌面与模拟触控专项回归（1,551 项引擎校验 + 8 项资产单测全过，全部 0 报错 0 警告 0 ObjectDB 残留），产出全新四联实拍图集（见[主菜单典籍重塑实拍](visuals/mobile-ui-menu-overhaul.jpg)与[城镇战场与弹窗模拟触控实拍](visuals/mobile-battle-town-overhaul.jpg)）。下一步可在用户指示时提交本地记录、真机实测或统一导出双端试玩包。**

## 当前可以交付什么

| 基线 | 已完成并核对的内容 | 不能据此认定的内容 |
| --- | --- | --- |
| [R21 本地试玩包](steam-demo-r21.md) | macOS、Windows 已导出。开发引擎加载导出 PCK 模拟输入，6 条主线路线共 1,273 项检查通过。24 个模型和 5 个室内完成加载检查 | 不含《第十盏灯》、新版银白古龙与像素点阵字体。未在两端发行程序上人工全程通关。室内专项退出报告 2 个 ObjectDB 残留 |
| [R22 开发版](steam-demo-r22.md) | 5 间室内改造、《第十盏灯》、灯扣饰品和分支手记已提交。桌面与模拟触控各 121 项专项检查通过 | 未完成本版全流程回归、重新导出及手机真机验证 |
| 古龙精修开发版（已提交 `0695a2b`） | 对照片头七龙 CG 重做星穹银白古龙 3D 模型（平滑法线、19 关节、38,044 面）、无噪点叠鳞与珠光星座翼着色器、全新银白立绘；顺手修补 `BgmManager`/`SfxManager` 退出清理、`SceneTransition` 预编译白名单、`CombatFocus` 暴击护甲公式与星辉石碑浮标防遮挡。隔离开发工程 `valhara_verify` 217 项全过且 0 ObjectDB 残留，`rift_run` 0 报错通过 | 仅通过开发工程隔离专项，尚未重新导出双端试玩包、未跑完整六条主线 PCK 回归与真机实测；无头 Dummy 音频驱动下室内立即退出仍存在混音线程排干竞态告警 |
| 像素字体 + 飘字 + 标题精修开发版（已提交 `6fb6dfd`） | 全工程换装 SIL OFL 1.1 商用点阵双字体（Fusion Pixel 12px Mono + 寒蝉点阵体 16px，许可证随包入库，1,786 字符 100% 覆盖 0 缺字）；新建屏幕像素对齐 `CombatPopup` 覆盖全部五处战场（8 向硬边、短投影、金色星芒机制词、粗红伤害、避开头脸血条）；对白/手记/室内见闻/CG 字幕分层启用 16px 细密点阵与宽松行距；标题页换装专属《碎星远征》金属星刃字标、修复星剑指针与流金底线遮挡、精调留白与进场/出发节奏。隔离开发工程六场景 635 项检验全过（0 残留）、资产单测 8/8 通过 | 仅通过开发工程隔离验证，尚未重新导出双端试玩包、未在手机真机实测字号，也尚未完成开场 CG 全分镜音画连续录像与读档返回完整录屏验收 |
| ABC 三阶段综合开发版（已提交 `ae63862`） | **A 阶段**：新建冰湖「沉桥下层」与裂谷「悬钟底层」完整探索闭环（航灯旧路、水闸降水位露冰洞、霜晶核/古龙晶鳞单趟防刷、冰洞抉择与霜晶护符锻造、10s 风向周期与避风石壁、永久防风栈桥与守钟人秘室一次性手记）；**B 阶段**：赤鬃（14,396 面）、霜翎（13,808 面）、寒渊守望者（28,622 面）全面平滑重塑+超采样立绘+无噪点锻钢着色器，升级角色体积光并补齐石桥/红铁镇前景镜头避让；**C 阶段**：补齐灰烬海岸回信双分支跨章后续（红铁镇巴尔多/冰湖托林/露娜/五人手记/旧档与重访防重），9 条 WAV 全部延展至 33.8s～63.5s 且首尾接缝 `0.0000`，接入逐曲目 RMS 响度配平与退出清理。隔离开发工程 8 场专项/回归共 678 项全过 + 资源单测 8/8 OK | 仅通过开发工程隔离验证，尚未重新导出双端试玩包、未跑真机验证；`bridge_route.gd` 需在打包前适配新三境入口 |
| 体验细节深度打磨版（已提交 `12b6c42`） | **03 战斗**：熔炉「熔核护符」、冰湖「霜晶护符」、`CombatFocus` 与石桥/裂谷治疗预览实算 100% 同源；全五战场补齐暴击星环与镜头微推，苍穹裂谷补齐近战前冲回位与全员差异化命中特效，加宽凯恩血条板根治等宽点阵裁字；**04 弹窗与地图**：`JourneyAtlas` 支持三境地下呼出返程与全线新支线手记、`TownMinimapOverlay` 适配触控安全区/音效/右键与触控关闭并消除东区标牌叠压、`FieldPerimeter`/`FieldHud` 补全悬停重绘与裂谷悬钟入口标；**11 开场 CG**：按 8.04s 实测时长校准古魔/七龙字幕时间轴、新增双层交叉叠化防黑帧、解除触控层与 CG 跳过按钮叠压、标题页新增零写档「✦ 回看序章」与 3D 运镜 `Esc` 跳过；**09 清理**：加固 `BgmManager` 退出防重启护栏并清零 `lamp_verify` 历史 4 个 ObjectDB 残留。隔离开发工程 10 场验证共 1,350 项 + 资产单测 8/8 全过，0 报错 0 残留 | 仅通过开发工程隔离验证，尚未重新导出双端试玩包与手机真机实测；`bridge_route.gd` 需在打包前同步适配新三境入口 |
| 手机触控大升级与菜单视觉重塑版（R24 开发版） | **01 镜头与缩放**：`scale.mobile` 提至 `1.45`、移动端探索/战棋镜头自动拉近（`0.80×/0.84×`）、真机双指捏合缩放、18px 单指防误触死区与左中单手 `＋/－` 缩放条；**03 战场触控**：五大战场统一 28px 轻触防抖、76px 屏幕合法格吸附、1.45× 角色身体点击热区、屏蔽模拟鼠标双发并放大预测卡与行动指令字号；**04 菜单与全弹窗**：`PartyMenuOverlay` 重构为「星辉典籍」双线切角鎏金外框+立体卡片+胶囊徽章+星盘水印+选中皇冠与大字号（20–38px），`BossPrepOverlay`/`CheckpointMenuOverlay`/`JourneyAtlas`/`TownInteriorController`/`DialogueStage` 全面放大字号与按钮热区；城镇探索修复折叠任务栏吞菜单键、放大四大菜单键与互动条并实现与右下「互动/疾跑」圆钮及区域横幅零重叠。隔离开发工程 11 场桌面与模拟触控验证共 1,551 项 + 资产单测 8/8 全过，0 报错 0 警告 0 残留 | 仅通过开发工程桌面与模拟触控隔离实拍，尚未在真实 iOS/Android 手机真机实测双指捏合与点格手感，也尚未重新导出双端试玩包 |

[查看 R21/R22 日志摘录](verification/r21-r22.txt) · [查看古龙精修验证摘录](verification/valhara-refine.txt) · [查看像素字体与标题验证摘录](verification/pixel-font-title.txt) · [查看三号井与门前整备验证摘录](verification/red-iron-depths.txt) · [查看沉桥与悬钟底层验证摘录](verification/frost-rift-depths.txt) · [查看阶段 B 视觉精修摘录](verification/visual-stage-b.txt) · [查看阶段 C 剧情音频验证摘录](verification/story-audio-stage-c.txt) · [查看体验细节打磨验证摘录](verification/experience-polish.txt) · [查看手机触控与菜单重塑验证摘录](verification/mobile-ui-overhaul.txt) · [古龙近景同机位对照](visuals/valhara-closeup-compare.jpg) · [古龙战术与二阶段同机位对照](visuals/valhara-tactics-compare.jpg) · [晶卫与守望者同机位对照](visuals/stage-b-models-compare.jpg) · [战斗像素飘字与 HUD 对照](visuals/pixel-combat-compare.jpg) · [标题/CG/手记/室内实拍合集](visuals/pixel-ui-title-compare.jpg) · [三号井探索实拍](visuals/depths-explore-showcase.jpg) · [首领整备与锻造实拍](visuals/depths-prep-showcase.jpg) · [沉桥与悬钟底层实拍](visuals/frost-rift-depths-showcase.jpg) · [灰烬海岸回信后续实拍](visuals/ash-harbor-followup-showcase.jpg) · [开场 CG 与三境大地图打磨实拍](visuals/polish-cg-map-showcase.jpg) · [战斗预览/打击层次与舆图打磨实拍](visuals/polish-combat-ui-showcase.jpg) · [主菜单「星辉典籍」模拟触控实拍](visuals/mobile-ui-menu-overhaul.jpg) · [城镇/战场与大字号弹窗模拟触控实拍](visuals/mobile-battle-town-overhaul.jpg) · 本机 R21 在 `dist/SteamDemo-20261214-r21/`，实拍图集在其 `Showcase/index.html`。试玩包和第三方模型库不在 Git 中。

## 已完成的可玩内容

- [x] **石桥至熔炉**　[石桥回信与护送](steam-demo-r5.md)、[双笼救援与回流阀](steam-demo-r6.md)、[归班牌](steam-demo-r10.md)、[凯恩二阶段破印](steam-demo-r11.md)。提前升笼的数量会改变熔炉支援次数。
- [x] **冰湖**　[听冰台调音](steam-demo-r7.md)、[沉桥航灯](steam-demo-r12.md)、[寒渊守望者与碎冰追击](steam-demo-r13.md)。胜利后可取信并重访。
- [x] **苍穹裂谷**　[双岛合印](steam-demo-r4.md)、[铁皮船](steam-demo-r8.md)、[龙息反制](steam-demo-r9.md)、[三口悬钟](steam-demo-r15.md)、[赤鬃与霜翎](steam-demo-r16.md)、[桥面光路与石板](steam-demo-r20.md)。主线和[独立试炼](steam-demo-r3.md)各自存档。
- [x] **战斗与队伍**　[五个战场的指令与队列](steam-demo-r14.md)、[五人手记](steam-demo-r17.md)、[专注暴击与直击减伤](steam-demo-r18.md)、[受击与待机动作](steam-demo-r19.md)。
- [x] **红铁镇室内 · 仅 R22 源码**　[第十盏灯](steam-demo-r22.md)四条线索、两种挂灯地点、救援后的九盏矿灯、巴尔多手记与饰品均可触发。

## 12 项进度表

每行只把已实现的部分列入成果。**待精修**表示已有可运行版本，视觉仍需返工。**待验证**表示还缺指定版本或设备的证据。**仅设计**表示新增需求尚未开发。按子项跟踪进度，避免用估算百分比替代验收。

| 编号与目标 | 状态 | 已完成范围 | 剩余工作与验收 |
| --- | --- | --- | --- |
| 01 场景与镜头 | 部分完成 | 石桥、红铁镇、矿道、熔炉、冰湖、裂谷及三境地下副本均已可运行；石桥与红铁镇补齐南侧前景灯柱动态镜头避让（`_fg_occluders`）；**移动端探索与战棋镜头自动拉近（`0.80×/0.84×`），实装真机双指捏合缩放、18px 单指防误触死区与左中单手 `＋/－` 缩放条** | 在真实手机上复核双指捏合手感、拉近后视野与远景景深层次 |
| 02 角色与 Boss | 部分完成 | 五人动作和立绘已接入并升级冷暖立体体积光；**星穹古龙瓦尔哈拉（38,044 面）、赤鬃晶卫（14,396 面）、霜翎晶卫（13,808 面）与寒渊守望者（28,622 面）全部完成高密平滑曲面重塑与无噪点锻钢/珠光着色器统一**，并超采样重绘双晶卫立绘（见[古龙近景对照](visuals/valhara-closeup-compare.jpg)与[晶卫/守望者同机位对照](visuals/stage-b-models-compare.jpg)，`sentinel_verify` 31/31、`valhara_verify` 200/200、`tide_verify` 60/60 全部 0 残留） | 随新试玩包做导出资源回归与真机近景复核 |
| 03 战斗与特效 | 部分完成 | 危险格、熔炉破印、冰潮打断、三响破息、专注、伤害预测，全五处战场像素飘字（`CombatPopup.gd`），护符/暴击/治疗预览实算 100% 同源，暴击星环与职业差异化命中特效，**五大战场新增 28px 轻触防抖、76px 屏幕空间合法格吸附、1.45× 角色身体点击热区与更大预测卡/指令字号**（`hud_verify` 桌面 113/113 + 手机宽屏 `HUD_TOUCH` 127/127、`polish_verify` 29/29、`sentinel_verify` 20/20、`valhara_verify` 200/200 全部 0 残留，见[城镇与战场触控实拍](visuals/mobile-battle-town-overhaul.jpg)） | 在真机复核点格吸附灵敏度，随新试玩包做导出资源回归 |
| 04 屏幕四周与弹窗 | 部分完成 | 全工程换装商用像素点阵双字体；**现已按「星辉典籍」双框卡片美学彻底重塑主菜单 `PartyMenuOverlay`（含旅团/装备/战技/背包四页卡片化、星盘水印、选中皇冠、双资源胶囊与 20–38px 大字号），全面提档 `BossPrepOverlay`/`CheckpointMenuOverlay`/`JourneyAtlas`/`TownInteriorController`/`DialogueStage` 字号与按钮热区；`scale.mobile` 升至 `1.45`，城镇放大互动条与四大菜单键并与右下圆钮及区域横幅零重叠**（`party_verify` 桌面/触控各 124/124、`lamp_verify` 触控 121/121、`journey_verify` 573/573、`depths_verify` 49/49、`depths_ext_verify` 71/71 全过 0 残留，见[主菜单重塑实拍](visuals/mobile-ui-menu-overhaul.jpg)与[城镇与弹窗实拍](visuals/mobile-battle-town-overhaul.jpg)） | 在真实手机屏幕（iOS/Android）复核 1.45× 物理字高与异形屏刘海安全区 |
| 05 剧情与选择 | 部分完成 | 回信、救援、白羽、铁皮船、祭坛选择、第十盏灯、沉桥冰洞抉择与悬钟守钟人残页相互关联；**现已补齐「灰烬海岸回信」双分支（`flare` / `lantern`）跨章后续对白（红铁镇巴尔多/冰湖托林/露娜/五人手记），并实测旧档迁移与全部重访/支线 0 重复发奖**（见[回信实拍](visuals/ash-harbor-followup-showcase.jpg)与[验证摘录](verification/story-audio-stage-c.txt)，`story_audio_verify` 50/50 0 残留） | 随下轮导出试玩包做完整多路线通关回归与真机复查 |
| 06 探索与成长 | 部分完成 | 已有采集、装备、强化、龙契、双岛与沉桥机关；**现已实装三号井、冰湖沉桥下层与裂谷悬钟底层三境可探索循环、单趟防刷采集、星陨铁强化抵扣、双环境防护护符锻造（熔核/霜晶）与冰洞抉择/守钟人秘室手记** | 随新试玩包做导出资源全线回归与真机实测 |
| 07 敌方 AI 与失败重试 | 部分完成 | 晶卫有近远程区别，凯恩与古龙会变阶段，已有多战场重试与撤退；**现已补齐四位首领门前安全点整备（防误触战前确认卡、交互石碑独立存档、战败退回门前保留战前收益不发未结奖励）** | 复测不同队伍强度、破局方式及战斗轮数，并在新试玩包复验全线重复挑战收益 |
| 08 音乐与反馈 | 部分完成 | 场景音乐、雨声与裂谷风声、敲击、悬钟和阶段切曲；全部 9 条 WAV 延展至 33.8s～63.5s 且首尾断层 `0.0000`，接入 `TRACK_TRIM_DB`/`AMBIENCE_TRIM_DB` 逐曲目响度配平、防叠音平滑切场与 `BgmManager`/`SfxManager` 退出防重启清理（`story_audio_verify` 48/48、`lamp_verify` 104/104 均 **0 ObjectDB 残留**，见[验证摘录](verification/story-audio-stage-c.txt)与[体验打磨摘录](verification/experience-polish.txt)） | 在真实扬声器与手机真机上人工试听全程动态音量 |
| 09 性能、存档与转场 | 部分完成 | R21 六条导出资源路线、R22 支线专项与三境/剧情/体验打磨 10 场隔离开发工程验收（1,350 项全绿）均 **0 报错 0 警告 0 ObjectDB 残留**（已定位并清零历史遗留的室内退出 4 个音频混音未排干残留）；已有分档、重载与转场修复 | 刷新 `bridge_route.gd` 适配新三境入口，随新试玩包复验导出 PCK 长时间重试、真机石桥到红铁镇黑屏与前后台恢复 |
| 10 试玩构建与发行 | 待验证 | R21 空导入缓存双平台构建、模型清单、校验与图集。单端 PCK 缩小 52.7% | R22 及后续版本暂缓导出（按用户指示聚焦开发）。两端实机、干净设备、素材许可与发布准备待打包阶段完成。详见 [R21 发行前问题](steam-demo-r21.md#发行前问题清单) |
| 11 标题页与 CG | 部分完成 | 标题页换装专属《碎星远征》金属星刃字标与中轴精排；**现已按 8.04s 实测视频时长校准古魔/七龙字幕时间轴、实装双层交叉叠化根除切镜黑帧、解除触控层与 CG 跳过按钮叠压、标题页新增零写档「✦ 回看序章」入口并支持 3D 运镜 `Esc` 跳过**，隔离验收标题→回看序章→七镜 CG 字幕→触控跳过→返回标题保原存档全闭环通过（`polish_verify` 37/37 0 残留，见[开场 CG 与大地图实拍](visuals/polish-cg-map-showcase.jpg)） | 在导出试玩包与真机实测整段开场音画连续播放与读档返回 |
| 12 地牢、副本与首领前整备 | 部分完成 | **三号井、冰湖「沉桥下层」与裂谷「悬钟底层」三境探索闭环已全部完成开发工程隔离验收**（覆盖单趟防刷采集、水位/风向机关与永久捷径、四位首领防误触门前整备卡、交互石碑回复/存档/护符锻造、战败退回门前/候船点与一次性秘室手记；`depths_verify` 桌面/触控 61×2 项与 `depths_ext_verify` 桌面/触控 79×2 项全部 0 错 0 残留，见[三号井实拍](visuals/depths-explore-showcase.jpg)、[整备实拍](visuals/depths-prep-showcase.jpg)与[沉桥与悬钟底层实拍](visuals/frost-rift-depths-showcase.jpg)） | 刷新 `bridge_route.gd` 主线自动输入，随下轮打包完成双端导出与真机实测 |

## 恢复开发后的顺序

下列首项为用户指定优先级，其余为建议顺序。任务编号对应上表。

- [x] **02 古龙精修（开发工程阶段完成）**　已对照[片头七龙镜头](../splatblade_godot/assets/videos/cg_myth_dragons.ogv)重构[模型生成器](../tools/build_valhara.py)、[模型](../splatblade_godot/assets/props/valhara.glb)（19 部件、38,044 面平滑法线）、[运行脚本](../splatblade_godot/scripts/AstralDragon3D.gd)、[材质](../splatblade_godot/shaders/valhara.gdshader)及[古龙立绘](../splatblade_godot/assets/portraits/portrait_dragon.png)，实现片头 CG、3D 实机、对白立绘与队列头像的星穹银白统一。隔离开发工程[古龙专项](../splatblade_godot/tools/valhara_verify.gd) 217 项全过（0 残留），同机位对照见[近景对照](visuals/valhara-closeup-compare.jpg)与[战术/二阶段对照](visuals/valhara-tactics-compare.jpg)。待随下轮构建一并做 PCK 导出验证。
- [ ] **09、10 核对本轮基线**　对包含 R22 的代码集中跑完整回归，在新目录导出双端，再跑六条 PCK 路线和室内专项。记录实际构建提交号。若已有新内容，按实际版本命名，避免把新包回填为历史 R22 成果。
- [x] **11、03、04 统一第一印象（开发工程阶段完成）**　已接入商用 SIL OFL 1.1 双点阵字体（[许可证目录](../splatblade_godot/assets/fonts/LICENSES/README.md)）、新建全五处战场像素飘字 [CombatPopup.gd](../splatblade_godot/scripts/CombatPopup.gd)，分层落地 HUD/菜单/装备/对白/手记/室内见闻/CG 字幕，并完成标题页专属字标与菜单/进场节奏精修。隔离开发工程六场景 635 项全过（0 残留），对照见[战斗飘字对照](visuals/pixel-combat-compare.jpg)、[六联实拍合集](visuals/pixel-ui-title-compare.jpg)与[验证摘录](verification/pixel-font-title.txt)。待补开场 CG 完整连续录像并随下轮构建做 PCK 与真机验证。
- [x] **12、01、06、07 完成三境地牢探索闭环（开发工程阶段完成）**　已落地红铁[三号井](../splatblade_godot/scenes/world/act1_red_iron_depths.tscn)、冰湖[沉桥下层](../splatblade_godot/scenes/world/act2_frostlake_underbridge.tscn)与裂谷[悬钟底层](../splatblade_godot/scenes/world/act_rift_bell_gallery.tscn)三处连续可探索空间，配齐通用防误触战前卡 [BossPrepOverlay.gd](../splatblade_godot/scripts/BossPrepOverlay.gd)、交互石碑 [CheckpointMenuOverlay.gd](../splatblade_godot/scripts/CheckpointMenuOverlay.gd)、星铁抵扣、双环境护符与一次性秘室手记。隔离开发工程 `depths_verify`（桌面/触控各 61 项）与 `depths_ext_verify`（桌面/触控各 79 项）及四项核心回归全过（0 残留），证据见[沉桥与悬钟底层实拍](visuals/frost-rift-depths-showcase.jpg)与[验证摘录](verification/frost-rift-depths.txt)。待打包前同步更新 `bridge_route.gd`。
- [x] **05、08 跨章节剧情收尾与音频无缝延展配平（开发工程阶段完成）**　已补齐灰烬海岸双分支回信跨章后续（[flare](../splatblade_godot/data/story/ash_harbor_reply_flare.json) / [lantern](../splatblade_godot/data/story/ash_harbor_reply_lantern.json)）、五人手记终章引子与全节点防重复发奖、R21 旧档兼容校验；已通过 [polish_audio_loops.py](../tools/polish_audio_loops.py) 将全部短循环 WAV 延展至 33.8s～63.5s 零断层并在 [BgmManager.gd](../splatblade_godot/scripts/BgmManager.gd) 落地逐曲目响度配平与退出释放。隔离开发工程 `story_audio_verify`（50/50 0 残留）及全套 7 项回归全部通过，证据见[验证摘录](verification/story-audio-stage-c.txt)与[回信实拍](visuals/ash-harbor-followup-showcase.jpg)。
- [ ] **09、10 发行前打包与真机复核**　待用户指示导出新试玩包时，适配 `bridge_route.gd`、构建双端发行包并做初次试玩者实机体验与素材许可核验。保留未解决问题，不自动发布。

## 设计要求

### 11　标题页与 CG 精修

- 标题页以《碎星远征》专属字标和清晰的主视觉为中心。用留白、远近层次、缓慢的云海和局部光影带出尺度感。菜单选中态、切换音、首次进入和读档返回都要利落。动效不能耽误操作。
- 连续审看标题、开场 CG、石桥第一帧和重要剧情过场。按镜头调整构图、人物表演、停顿、配乐和字幕时机。把片头的冠角、头脸、翼骨轮廓、鳞甲材质和主色与实机古龙近景、战术远景并排核对。
- 用实机连续录像验收从启动到获得控制权的体验，覆盖完整播放、跳过、重看和返回标题。检查音画衔接、字幕安全区和黑帧。

### 全局字体方向 · 对应第 3、4、11 项

依照用户提供的两张战斗参考，游戏中文、数字与标点采用方正清晰的像素点阵风格。先在裂谷同一镜头对比战斗飘字，再贯穿 HUD、菜单、物品、对白与 CG 字幕。

- 战斗文字用深色硬边和短投影。伤害用红色粗数字，机制触发用金色短词配星芒，弱点等提示用亮白。符号和用词也要能区分结果。多段命中时避开头脸、血条和落点。
- 菜单和 HUD 用中等字重，数字等宽。长对白、手记和字幕用更细密的点阵与宽松行距，减轻描边，保留复杂汉字的内部空隙。标题字标单独设计，与菜单共享像素细节。
- 核对字体商用及随包分发许可、简体中文覆盖和缺字回退。以桌面和触控的实际显示大小检查缩放发虚、跳动、截断和遮挡，保留同机位前后对照。

[裂谷「断线」字体样稿](visuals/rift-pixel-study.png) 为前期手绘概念样稿；现已在引擎中落地，实机对照见 [战斗像素飘字与 HUD 对照](visuals/pixel-combat-compare.jpg) 与 [标题/CG/手记/室内实拍合集](visuals/pixel-ui-title-compare.jpg)。

### 12　可探索的地牢、材料副本与 Boss 战前准备

- 红铁镇下井先到可步行的三号井。沿铁轨辨路，听管道回声，在上层栈桥和积水泵房之间选路。可绕行、采矿、开近道或原路回镇。抵达双笼前主动发起救援。
- 首通后开放定向采集和可重复委托。首领门前设置可辨识的安全点，能存档、回复、换装和折返。提示敌情并明确确认后才进战，失败能从门前重整。
- 场景建模参考 [Never’s End 官方展示](https://store.steampowered.com/app/1999930/)，重点研究地形剖面、建筑内部的光照层次和玩家能改变的环境。保留《碎星远征》的敲击信号、矿灯和机械结构。
- [三号井路线、材料用途、首领门前交互和验收方案](red-iron-depths.md) 同时覆盖冰湖、裂谷与旧存档衔接。

## 后续交接

完成一项后，把对应成果、仍缺的验收和版本号写回上表。保留历史版本说明。新记录写明代码提交、实际构建、测试环境、复现路径、证据和已知问题。若有多人接手，在这里标注负责的子项与改动文件，交接时说明未完成部分。

[仓库协作约定](../AGENTS.md) · [初版视觉设计](VISUAL_BIBLE.md) · [开场音频设计](OPENING_AUDIO_SPEC.md) · [2026-12-09 旧版计划](history/iteration-2026-12-09.md)。历史文件中的引擎版本、优先级与完成状态仅代表当时。
