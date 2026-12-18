# 《碎星远征》Steam Demo 开发进度与交接

**2026-12-17 · 长期目标已暂停 · 移动端试玩体验**　`upgrade/godot-4.8` · [Godot 4.8 工程](../splatblade_godot/project.godot) · iPhone 15 Pro 已安装并启动 Debug 1.0.12（`50559ab` 加本地改动）。移动端试玩反馈来自 Debug 1.0.11（`01c590c`），包括地图内容、穿模、指引、UI 和剧情问题。暂缓音频、发行和打包。

**长期目标追加 · 2026-12-16**　优先把[场景与人物精修、战技树与转职、技能特效](mobile-playability-audit.md#长期目标追加)纳入 M2–M4 每区验收。以《永无之尽 Never’s End》的场景和人物风格为参考，保留《碎星远征》原创设计。已落地三号井两轮精修、五人转职与第二层战技专精，后续逐人逐区推进。能走通、能释放技能只算功能通过，美术效果另行验收。

**先读 [移动端审查与 M1–M4 计划](mobile-playability-audit.md)**　[行走和遮挡图集](visuals/mobile-audit-play.jpg) · [界面和任务图集](visuals/mobile-audit-ui.jpg) · [复现步骤与日志](verification/mobile-playability-01c590c.txt)。本次在五人转职动作与战技页重播验收后停止。M1–M4 尚未全部完成，待用户恢复后再继续。

| 阶段 | 状态 | 目标与证据 |
| --- | --- | --- |
| 移动端审查 | 已完成抽查 | 对照 `a2496b7..01c590c` 六次提交。隔离开发工程 Mobile / Metal、1.45 倍模拟触控复现沙盘穿模、轻推全速、下井漏引导、采尽矿点占用互动、任务遮挡与回访错指。未新做真机验收 |
| M1 行走和触控 | 已实现首批，待真机 | [摇杆连续走路、室内与矿井阻挡、首入与回访、手势分流](verification/mobile-m1-route.txt)。南北各走到双笼。已补目标切换、五战场旋转与双指模拟，待真机、复杂拐角和场景遮挡复查 |
| M2 场景和 UI | 部分完成 | [模拟触控图集](visuals/mobile-m1-route.jpg)。常驻菜单收起，行动键合并，危险状态与任务分离，战斗卡不再越界。[三号井前后对照](visuals/mobile-m2-mine.jpg)和[手机四页菜单](visuals/mobile-m2-party.jpg)已完成首轮。[三号井精修第一轮](visuals/mobile-shaft-slate.jpg)、井下指路和[矿车、工具箱、闸门](visuals/mobile-shaft-fixtures.jpg)已验证。仍需人物原创帧、镇上及其他地图地标、弹窗和真机读字复核 |
| M3 红铁镇样板 | 两条跨章路线已测 | 回敲铜管、分岔标识、战前选路与[双笼两种开局](visuals/mobile-m3-rescue.jpg)已通过模拟检查。[三种救援结算与凯恩支援](visuals/mobile-m3-crew.jpg)已分段验证。[检修梁、沉没工具间、南笼便桥](visuals/mobile-branch-walk.jpg)模拟两种顺序通过。[修轨护送](visuals/mobile-guild-jobs.jpg)和[低潮采运](visuals/mobile-tide-job.jpg)连续回访通过。[星铁号](visuals/mobile-ore-run.jpg)与[失败重试](visuals/mobile-ore-retry.jpg)已测。[双笼至熔炉](visuals/mobile-foundry-route.jpg)和[凯恩至冰湖](visuals/mobile-foundry-lake.jpg)已连续模拟两条路线，待补零提前救援、自然团灭和真机 |
| M2–M4 转职和技能演出 | 五人两层已实现，待精修 | [艾什](visuals/mobile-sword-paths.jpg) · [莱拉与米娅](visuals/mobile-spell-paths.jpg) · [巴尔多与露娜](visuals/mobile-front-paths.jpg)。5 个基础战技、10 个进阶分支。[双笼演出](visuals/mobile-spell-impact.jpg) · [冰湖演出](visuals/mobile-front-impact.jpg)。[第二层十种专精](visuals/mobile-specialization.jpg)已实装，见[瞄准](visuals/mobile-forms-aim.jpg)和[命中图集](visuals/mobile-forms-impact.jpg)。[十招半速回放](visuals/mobile-skill-reel.mp4) · [起势与命中](visuals/mobile-skill-motion.jpg)。战前直达战技树，已精修奔雷网、群星雷篆、断层锤和霜棘丛。追加[贯日箭、长明灯、天幕祷歌](visuals/mobile-ice-magic.jpg)与[三招全景和近景慢放](visuals/mobile-ice-magic.mp4)。新增[石桥碎星斩与苍雷术同帧对照](visuals/mobile-bridge-strikes.jpg)和[半速回放](visuals/mobile-bridge-strikes.mp4)。[低闪光开关](visuals/mobile-low-flash.jpg)在石桥复核。已补[回月轮、炉心壁和连城盾](visuals/mobile-vanguard.jpg)及[三招半速回放](visuals/mobile-vanguard.mp4)。十种专精各有一次针对性精修。[双岛龙契两种召唤](visuals/mobile-rift-pact.mp4)已做模拟回放。五人十套职业动作已接入[战技页重播](visuals/mobile-job-preview.jpg)和[战斗](visuals/mobile-job-actions.mp4)。其他地图与真机帧耗待验 |
| M4 逐区验证 | 石桥、冰湖及裂谷两种结局已分段测过 | [标题到石桥护送](visuals/mobile-bridge-escort.jpg)、[红铁镇抵达与重载](visuals/mobile-bridge-arrival.jpg)两种回信均从新游戏走到接三号井任务。 [凯恩、碎冰、断线和龙契](visuals/mobile-spell-encounters.jpg)分段抽测。凯恩战后连续走至露娜，归班牌两面各有对白。从已见露娜的村口另起两线，完成[沉桥排水与冰脊](visuals/mobile-ice-passage.jpg)、[冰潮预报或旧钟裂痕、回村取信](visuals/mobile-ice-branches.jpg)。[浮梯返村与再入场](visuals/mobile-ice-revisit.jpg)两线已测。[直接上湖、战败和撤回](visuals/mobile-ice-retreat.jpg)两处入口已测。[悬钟底层两路及回访](visuals/mobile-rift-gallery.jpg)、[古龙首轮与直接挑战](visuals/mobile-rift-chime.jpg)、[半速回放](visuals/mobile-rift-chime.mp4)已测。[六场记录](verification/mobile-rift-gallery.txt)。[无铜铃断线与守灯结局](visuals/mobile-rift-oath.jpg)两种横屏打到祭坛重返，[实测记录](verification/mobile-rift-oath.txt)。[龙息实战](visuals/mobile-rift-flare.jpg)、[半速回放](visuals/mobile-rift-flare.mp4)、[战败重试到举火结局](visuals/mobile-rift-retry.jpg)和标题继续均通过两种画幅模拟。短屏退出有 1 个对象残留。[古龙与开场 CG 对照](visuals/mobile-valhara.jpg)、[出场慢放](visuals/mobile-valhara.mp4)、[裂谷实战](visuals/mobile-valhara-route.jpg)已补。[双岛合印](visuals/mobile-rift-islands.jpg)及[回信与云舟靠岸](visuals/mobile-rift-beacons.jpg)两线已测。手机转场和后台实测待做 |

## 历史开发基线

已合入古龙精修（`0695a2b`）、像素字体与标题（`6fb6dfd`）、三号井和整备（`b9cf4f4`）、两处地下区域与剧情（`ae63862`）、体验打磨（`12b6c42`）、手机触控与主菜单（`01c590c`）。下表保留各版本当时的验证记录。历史专项通过仅说明对应检查项通过，手机上新发现的问题以上方审查为准。

## 当前可以交付什么

| 基线 | 已完成并核对的内容 | 不能据此认定的内容 |
| --- | --- | --- |
| [R21 本地试玩包](steam-demo-r21.md) | macOS、Windows 已导出。开发引擎加载导出 PCK 模拟输入，6 条主线路线共 1,273 项检查通过。24 个模型和 5 个室内完成加载检查 | 不含《第十盏灯》、新版银白古龙与像素点阵字体。未在两端发行程序上人工全程通关。室内专项退出报告 2 个 ObjectDB 残留 |
| [R22 开发版](steam-demo-r22.md) | 5 间室内改造、《第十盏灯》、灯扣饰品和分支手记已提交。桌面与模拟触控各 121 项专项检查通过 | 未完成本版全流程回归、重新导出及手机真机验证 |
| 古龙精修开发版（已提交 `0695a2b`） | 对照片头七龙 CG 重做星穹银白古龙 3D 模型（平滑法线、19 关节、38,044 面）、无噪点叠鳞与珠光星座翼着色器、全新银白立绘；顺手修补 `BgmManager`/`SfxManager` 退出清理、`SceneTransition` 预编译白名单、`CombatFocus` 暴击护甲公式与星辉石碑浮标防遮挡。隔离开发工程 `valhara_verify` 217 项全过且 0 ObjectDB 残留，`rift_run` 0 报错通过 | 仅通过开发工程隔离专项，尚未重新导出双端试玩包、未跑完整六条主线 PCK 回归与真机实测；无头 Dummy 音频驱动下室内立即退出仍存在混音线程排干竞态告警 |
| 像素字体 + 飘字 + 标题精修开发版（已提交 `6fb6dfd`） | 全工程换装 SIL OFL 1.1 商用点阵双字体（Fusion Pixel 12px Mono + 寒蝉点阵体 16px，许可证随包入库，1,786 字符 100% 覆盖 0 缺字）；新建屏幕像素对齐 `CombatPopup` 覆盖全部五处战场（8 向硬边、短投影、金色星芒机制词、粗红伤害、避开头脸血条）；对白/手记/室内见闻/CG 字幕分层启用 16px 细密点阵与宽松行距；标题页换装专属《碎星远征》金属星刃字标、修复星剑指针与流金底线遮挡、精调留白与进场/出发节奏。隔离开发工程六场景 635 项检验全过（0 残留）、资产单测 8/8 通过 | 仅通过开发工程隔离验证，尚未重新导出双端试玩包、未在手机真机实测字号，也尚未完成开场 CG 全分镜音画连续录像与读档返回完整录屏验收 |
| ABC 三阶段综合开发版（已提交 `ae63862`） | **A 阶段**：新建冰湖「沉桥下层」与裂谷「悬钟底层」完整探索闭环（航灯旧路、水闸降水位露冰洞、霜晶核/古龙晶鳞单趟防刷、冰洞抉择与霜晶护符锻造、10s 风向周期与避风石壁、永久防风栈桥与守钟人秘室一次性手记）；**B 阶段**：赤鬃（14,396 面）、霜翎（13,808 面）、寒渊守望者（28,622 面）全面平滑重塑+超采样立绘+无噪点锻钢着色器，升级角色体积光并补齐石桥/红铁镇前景镜头避让；**C 阶段**：补齐灰烬海岸回信双分支跨章后续（红铁镇巴尔多/冰湖托林/露娜/五人手记/旧档与重访防重），9 条 WAV 全部延展至 33.8s～63.5s 且首尾接缝 `0.0000`，接入逐曲目 RMS 响度配平与退出清理。隔离开发工程 8 场专项/回归共 678 项全过 + 资源单测 8/8 OK | 仅通过开发工程隔离验证，尚未重新导出双端试玩包、未跑真机验证；`bridge_route.gd` 需在打包前适配新三境入口 |
| 体验细节深度打磨版（已提交 `12b6c42`） | **03 战斗**：熔炉「熔核护符」、冰湖「霜晶护符」、`CombatFocus` 与石桥/裂谷治疗预览实算 100% 同源；全五战场补齐暴击星环与镜头微推，苍穹裂谷补齐近战前冲回位与全员差异化命中特效，加宽凯恩血条板根治等宽点阵裁字；**04 弹窗与地图**：`JourneyAtlas` 支持三境地下呼出返程与全线新支线手记、`TownMinimapOverlay` 适配触控安全区/音效/右键与触控关闭并消除东区标牌叠压、`FieldPerimeter`/`FieldHud` 补全悬停重绘与裂谷悬钟入口标；**11 开场 CG**：按 8.04s 实测时长校准古魔/七龙字幕时间轴、新增双层交叉叠化防黑帧、解除触控层与 CG 跳过按钮叠压、标题页新增零写档「✦ 回看序章」与 3D 运镜 `Esc` 跳过；**09 清理**：加固 `BgmManager` 退出防重启护栏并清零 `lamp_verify` 历史 4 个 ObjectDB 残留。隔离开发工程 10 场验证共 1,350 项 + 资产单测 8/8 全过，0 报错 0 残留 | 仅通过开发工程隔离验证，尚未重新导出双端试玩包与手机真机实测；`bridge_route.gd` 需在打包前同步适配新三境入口 |
| 手机触控大升级与菜单视觉重塑版（R24 开发版） | **01 镜头与缩放**：`scale.mobile` 提至 `1.45`、移动端探索/战棋镜头自动拉近（`0.80×/0.84×`）、真机双指捏合缩放、18px 单指防误触死区与左中单手 `＋/－` 缩放条；**03 战场触控**：五大战场统一 28px 轻触防抖、76px 屏幕合法格吸附、1.45× 角色身体点击热区、屏蔽模拟鼠标双发并放大预测卡与行动指令字号；**04 菜单与全弹窗**：`PartyMenuOverlay` 重构为「星辉典籍」双线切角鎏金外框+立体卡片+胶囊徽章+星盘水印+选中皇冠与大字号（20–38px），`BossPrepOverlay`/`CheckpointMenuOverlay`/`JourneyAtlas`/`TownInteriorController`/`DialogueStage` 全面放大字号与按钮热区；城镇探索修复折叠任务栏吞菜单键、放大四大菜单键与互动条并实现与右下「互动/疾跑」圆钮及区域横幅零重叠。隔离开发工程 11 场桌面与模拟触控验证共 1,551 项 + 资产单测 8/8 全过，0 报错 0 警告 0 残留 | 用户已在 iPhone 试玩，存在穿模、标识和菜单可读性问题。1.45 倍模拟复现遮挡。双指捏合和点格仍待定向真机复验，见 [M1 / M2](mobile-playability-audit.md) |

[查看 R21/R22 日志摘录](verification/r21-r22.txt) · [查看古龙精修验证摘录](verification/valhara-refine.txt) · [查看像素字体与标题验证摘录](verification/pixel-font-title.txt) · [查看三号井与门前整备验证摘录](verification/red-iron-depths.txt) · [查看沉桥与悬钟底层验证摘录](verification/frost-rift-depths.txt) · [查看阶段 B 视觉精修摘录](verification/visual-stage-b.txt) · [查看阶段 C 剧情音频验证摘录](verification/story-audio-stage-c.txt) · [查看体验细节打磨验证摘录](verification/experience-polish.txt) · [查看手机触控与菜单重塑验证摘录](verification/mobile-ui-overhaul.txt) · [古龙近景同机位对照](visuals/valhara-closeup-compare.jpg) · [古龙战术与二阶段同机位对照](visuals/valhara-tactics-compare.jpg) · [晶卫与守望者同机位对照](visuals/stage-b-models-compare.jpg) · [战斗像素飘字与 HUD 对照](visuals/pixel-combat-compare.jpg) · [标题/CG/手记/室内实拍合集](visuals/pixel-ui-title-compare.jpg) · [三号井探索实拍](visuals/depths-explore-showcase.jpg) · [首领整备与锻造实拍](visuals/depths-prep-showcase.jpg) · [沉桥与悬钟底层实拍](visuals/frost-rift-depths-showcase.jpg) · [灰烬海岸回信后续实拍](visuals/ash-harbor-followup-showcase.jpg) · [开场 CG 与三境大地图打磨实拍](visuals/polish-cg-map-showcase.jpg) · [战斗预览/打击层次与舆图打磨实拍](visuals/polish-combat-ui-showcase.jpg) · [主菜单「星辉典籍」模拟触控实拍](visuals/mobile-ui-menu-overhaul.jpg) · [城镇/战场与大字号弹窗模拟触控实拍](visuals/mobile-battle-town-overhaul.jpg) · 本机 R21 在 `dist/SteamDemo-20261214-r21/`，实拍图集在其 `Showcase/index.html`。试玩包和第三方模型库不在 Git 中。

## 已完成的可玩内容

- [x] **石桥至熔炉**　[石桥回信与护送](steam-demo-r5.md)、[双笼救援与回流阀](steam-demo-r6.md)、[归班牌](steam-demo-r10.md)、[凯恩二阶段破印](steam-demo-r11.md)。提前升笼的数量会改变熔炉支援次数。
- [x] **冰湖**　[听冰台调音](steam-demo-r7.md)、[沉桥航灯](steam-demo-r12.md)、[寒渊守望者与碎冰追击](steam-demo-r13.md)。胜利后可取信并重访。
- [x] **苍穹裂谷**　[双岛合印](steam-demo-r4.md)、[铁皮船](steam-demo-r8.md)、[龙息反制](steam-demo-r9.md)、[三口悬钟](steam-demo-r15.md)、[赤鬃与霜翎](steam-demo-r16.md)、[桥面光路与石板](steam-demo-r20.md)。主线和[独立试炼](steam-demo-r3.md)各自存档。
- [x] **战斗与队伍**　[五个战场的指令与队列](steam-demo-r14.md)、[五人手记](steam-demo-r17.md)、[专注暴击与直击减伤](steam-demo-r18.md)、[受击与待机动作](steam-demo-r19.md)。
- [x] **红铁镇室内 · 仅 R22 源码**　[第十盏灯](steam-demo-r22.md)四条线索、两种挂灯地点、救援后的九盏矿灯、巴尔多手记与饰品均可触发。

## 12 项进度表

**本轮复核**　[冰湖双线和专精演出](verification/mobile-ice-passage.txt)覆盖 01 / 03 / 04 / 05 / 06 / 09 的部分内容。01 / 03 / 04 已完成首批修正和模拟触控复验，详见页首。05 / 06 / 12 已接通[双笼救援至凯恩二阶段、冰湖会面](verification/mobile-foundry-route.txt)，07 / 09 已分段复测[护车、失败重试与退回门前](verification/mobile-ore-run.txt)，待真机回归。[本批环境与证据](verification/mobile-m2-m3.txt)。08 / 10 暂缓。02 / 11 保留已有成果。下表「剩余工作」中的历史构建任务暂不执行。

每行只把已实现的部分列入成果。**待精修**表示已有可运行版本，视觉仍需返工。**待验证**表示还缺指定版本或设备的证据。**仅设计**表示新增需求尚未开发。按子项跟踪进度，避免用估算百分比替代验收。

| 编号与目标 | 状态 | 已完成范围 | 剩余工作与验收 |
| --- | --- | --- | --- |
| 01 场景与镜头 | 部分完成 | 石桥、红铁镇、矿道、熔炉、冰湖、裂谷及三境地下副本均已可运行；石桥与红铁镇补齐南侧前景灯柱动态镜头避让（`_fg_occluders`）；**移动端探索与战棋镜头自动拉近（`0.80×/0.84×`），实装真机双指捏合缩放、18px 单指防误触死区与左中单手 `＋/－` 缩放条**。三号井完成轨枕、回水管、井架和吊笼改造，调整前景避让与移动端雾效，细化矿车、箱盖、闸门和熔河。冰湖沉桥增加退水镜头、冰脊、旧钟台、可开箱盖和候船亭遮挡避让。石桥增加渡口木阶、系绳、桥沿排水与雨湿石面，限制米娅的撤离落点 | 继续检查斜角遮挡、复杂地形碰撞和其余场景地标 |
| 02 角色与 Boss | 部分完成 | 五人动作和立绘已接入并升级冷暖立体体积光；**星穹古龙瓦尔哈拉（移动端精修后 39,384 面）、赤鬃晶卫（14,396 面）、霜翎晶卫（13,808 面）与寒渊守望者（28,622 面）全部完成高密平滑曲面重塑与无噪点锻钢/珠光着色器统一**，并超采样重绘双晶卫立绘（见[古龙近景对照](visuals/valhara-closeup-compare.jpg)与[晶卫/守望者同机位对照](visuals/stage-b-models-compare.jpg)，`sentinel_verify` 31/31、`valhara_verify` 200/200、`tide_verify` 60/60 全部 0 残留） | [海岸回信与召唤实测](visuals/mobile-rift-beacons.jpg)已补，需复核转镜翼尖及真机近景 |
| 03 战斗与特效 | 部分完成 | [余烬航标和归航灯芯](visuals/mobile-rift-pact.mp4)已分开演出。危险格、熔炉破印、冰潮打断、三响破息、专注、伤害预测，全五处战场像素飘字（`CombatPopup.gd`），护符/暴击/治疗预览实算 100% 同源，暴击星环与职业差异化命中特效，**五大战场新增 28px 轻触防抖、76px 屏幕空间合法格吸附、1.45× 角色身体点击热区与更大预测卡/指令字号**（`hud_verify` 桌面 113/113 + 手机宽屏 `HUD_TOUCH` 127/127、`polish_verify` 29/29、`sentinel_verify` 20/20、`valhara_verify` 200/200 全部 0 残留，见[城镇与战场触控实拍](visuals/mobile-battle-town-overhaul.jpg)）。模拟触控五战场手势复验，双笼北侧一格、南侧两格可升笼。[五人战技树首层、十个分支与部分实战](verification/mobile-party-skills.txt)已测。[十种专精与前后排选取](verification/mobile-skill-forms.txt)已分段复测。[十招慢放](visuals/mobile-skill-reel.mp4)覆盖预设战局。十种专精已分三批精修。贯日箭按远近顺序命中，米娅两种护盾各有起势。回月轮分击邻敌，炉心壁自护，连城盾按实际受护者展开。古龙横列和十字龙息沿红格逐格结算。石桥另改两招，碎星斩沿击退方向出锋，苍雷术从杖尖引雷。地面冲击波边缘收束。支持降低电光、镜头震动和碎屑密度 | 其余角色专属起势、密集战况可读性、真机点格复核、战后与失败重试 |
| 04 屏幕四周与弹窗 | 部分完成 | 全工程换装商用像素点阵双字体；**现已按「星辉典籍」双框卡片美学彻底重塑主菜单 `PartyMenuOverlay`（含旅团/装备/战技/背包四页卡片化、星盘水印、选中皇冠、双资源胶囊与 20–38px 大字号），全面提档 `BossPrepOverlay`/`CheckpointMenuOverlay`/`JourneyAtlas`/`TownInteriorController`/`DialogueStage` 字号与按钮热区；`scale.mobile` 升至 `1.45`，城镇放大互动条与四大菜单键并与右下圆钮及区域横幅零重叠**（`party_verify` 桌面/触控各 124/124、`lamp_verify` 触控 121/121、`journey_verify` 573/573、`depths_verify` 49/49、`depths_ext_verify` 71/71 全过 0 残留，见[主菜单重塑实拍](visuals/mobile-ui-menu-overhaul.jpg)与[城镇与弹窗实拍](visuals/mobile-battle-town-overhaul.jpg)）。手机使用独立的装备、战技、旅团、背包四页布局，探索常驻按钮已收起，双笼战前可选入场点。战前装备、战技菜单均返回原卡，升降机分列两种去处。冰湖战前显示五人，可为客座露娜选战技。石桥提示跟随可达格，预报取消和走位撤销分步执行 | 任务定位、其余弹窗与真机安全区、字高和热区 |
| 05 剧情与选择 | 部分完成 | 回信、救援、白羽、铁皮船、祭坛选择、第十盏灯、沉桥冰洞抉择与悬钟守钟人残页相互关联；**现已补齐「灰烬海岸回信」双分支（`flare` / `lantern`）跨章后续对白（红铁镇巴尔多/冰湖托林/露娜/五人手记），并实测旧档迁移与全部重访/支线 0 重复发奖**（见[回信实拍](visuals/ash-harbor-followup-showcase.jpg)与[验证摘录](verification/story-audio-stage-c.txt)，`story_audio_verify` 50/50 0 残留）。下井可回敲，观察台对白读铜管与路线，救援后回井显示空架，西炉矿工读首笼与回敲记录，归班牌两面影响抵达冰湖的对白。冰渔与旧钟影响守望者战前对白、白羽来信和手记。石桥亮灯、鸣钟在抵达对白和巴尔多讲述中分别回应 | 复验第十盏灯联动与米娅手记，继续丰富支路剧情 |
| 06 探索与成长 | 部分完成 | 已有采集、装备、强化、龙契、双岛与沉桥机关；**现已实装三号井、冰湖沉桥下层与裂谷悬钟底层三境可探索循环、单趟防刷采集、星陨铁强化抵扣、双环境防护护符锻造（熔核/霜晶）与冰洞抉择/守钟人秘室手记**。推车或排水改变双笼战首回合出生格，均验证了对应金盘触控升笼。检修梁、泵房分流与五人战技强化已接入。新增护送修轨、低潮取矿与星铁号护车，可重复交付。修轨后护车多一层车甲。双笼救援后可选五人第二层专精。冰洞选路解锁第二潮预报或旧钟拓片追击。浮梯回村实走托林两种提示，返程可继续使用选好的贯日箭 | [裂谷双岛灯火和回信](verification/mobile-rift-islands.txt)已测，待复核委托平衡与独立试炼 |
| 07 敌方 AI 与失败重试 | 部分完成 | 晶卫有近远程区别，凯恩与古龙会变阶段，已有多战场重试与撤退；**现已补齐四位首领门前安全点整备（防误触战前确认卡、交互石碑独立存档、战败退回门前保留战前收益不发未结奖励）**。星铁号两种实际失败、重试与带伤交货已通过模拟触控。双笼、巨像、凯恩另用注入团灭复测。冰湖两处入口各有两次自然战败，验证重试、取消主动撤回和退回相应出发点。裂谷两种画幅实测自然战败、重试或退回祭坛再挑战与标题续玩 | 复测不同队伍强度、破局方式及战斗轮数，并在新试玩包复验全线重复挑战收益 |
| 08 音乐与反馈 | 部分完成 | 场景音乐、雨声与裂谷风声、敲击、悬钟和阶段切曲；全部 9 条 WAV 延展至 33.8s～63.5s 且首尾断层 `0.0000`，接入 `TRACK_TRIM_DB`/`AMBIENCE_TRIM_DB` 逐曲目响度配平、防叠音平滑切场与 `BgmManager`/`SfxManager` 退出防重启清理（`story_audio_verify` 48/48、`lamp_verify` 104/104 均 **0 ObjectDB 残留**，见[验证摘录](verification/story-audio-stage-c.txt)与[体验打磨摘录](verification/experience-polish.txt)） | 在真实扬声器与手机真机上人工试听全程动态音量 |
| 09 性能、存档与转场 | 部分完成 | R21 六条导出资源路线、R22 支线专项与三境/剧情/体验打磨 10 场隔离开发工程验收（1,350 项全绿）均 **0 报错 0 警告 0 ObjectDB 残留**（已定位并清零历史遗留的室内退出 4 个音频混音未排干残留）；已有分档、重载与转场修复。模拟触控往返交班所与井下，核对升降塔落点与本趟进度读回。护送失败可回交班所继续本趟，胜利后回镇可重接。新游戏、石桥胜利和自动领取舆图保留手动档，战时模拟暂停可读回伏击前，跨章档可读回抵达对白 | 刷新 `bridge_route.gd` 适配新三境入口，随新试玩包复验导出 PCK 长时间重试、真机石桥到红铁镇黑屏与前后台恢复 |
| 10 试玩构建与发行 | 待验证 | R21 空导入缓存双平台构建、模型清单、校验与图集。单端 PCK 缩小 52.7% | R22 及后续版本暂缓导出（按用户指示聚焦开发）。两端实机、干净设备、素材许可与发布准备待打包阶段完成。详见 [R21 发行前问题](steam-demo-r21.md#发行前问题清单) |
| 11 标题页与 CG | 部分完成 | 标题页换装专属《碎星远征》金属星刃字标与中轴精排；**现已按 8.04s 实测视频时长校准古魔/七龙字幕时间轴、实装双层交叉叠化根除切镜黑帧、解除触控层与 CG 跳过按钮叠压、标题页新增零写档「✦ 回看序章」入口并支持 3D 运镜 `Esc` 跳过**，隔离验收标题→回看序章→七镜 CG 字幕→触控跳过→返回标题保原存档全闭环通过（`polish_verify` 37/37 0 残留，见[开场 CG 与大地图实拍](visuals/polish-cg-map-showcase.jpg)）。手机标题页的回看、存档和低闪光入口已按安全区分开排列 | 在导出试玩包与真机实测整段开场音画连续播放与读档返回 |
| 12 地牢、副本与首领前整备 | 部分完成 | **三号井、冰湖「沉桥下层」与裂谷「悬钟底层」三境探索闭环已全部完成开发工程隔离验收**（覆盖单趟防刷采集、水位/风向机关与永久捷径、四位首领防误触门前整备卡、交互石碑回复/存档/护符锻造、战败退回门前/候船点与一次性秘室手记；`depths_verify` 桌面/触控 61×2 项与 `depths_ext_verify` 桌面/触控 79×2 项全部 0 错 0 残留，见[三号井实拍](visuals/depths-explore-showcase.jpg)、[整备实拍](visuals/depths-prep-showcase.jpg)与[沉桥与悬钟底层实拍](visuals/frost-rift-depths-showcase.jpg)）。修正采尽交互、下井与回访提示，双路线可切换和取消。双笼到凯恩两条连续实战检查通过 | 继续跑全探、零提前救援和自然战败，更新主线自动输入 |

## 历史开发顺序与暂缓项

保留当时的验收清单供追溯。当前执行顺序见页首的移动端计划。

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

- **2026-12-17 · iPhone 安装 Debug 1.0.12**　从 `upgrade/godot-4.8` 的 `50559ab` 工作区构建，包含当时的本地标题与序章 CG、场景和可燃路障改动。Godot 4.8 导出，经 Xcode 签名后覆盖安装至 iPhone 15 Pro（iOS 27.2.1）。`devicectl` 核对构建号 1.0.12，启动后复查 SplatBlade 进程仍在运行。安装与核验 15.6 秒，部署共 62.0 秒。下一步在手机上验收片头、触控和石桥到红铁镇转场。

- **2026-12-17 · 3× 复古《永无之尽》像素管线实装 + 新版 26 岁巴尔多换装 + 城镇 NPC 抠图清洗（开发工程隔离实机验收通过）**
  - **已完成部分**：
    1. **全场景《永无之尽》像素化渲染管线实装（已按实拍精调至 1.5× 黄金默认）**：新增双层轻量着色器 [pixel_world_outline.gdshader](../splatblade_godot/shaders/pixel_world_outline.gdshader)（3D 纯 Alpha 1px 智能深度轮廓与凸棱微高光，零 `screen_tex` 拷贝、不遮挡炉火/粒子）与 [pixel_world_post2d.gdshader](../splatblade_godot/shaders/pixel_world_post2d.gdshader)（`CanvasLayer(0)` 像素栅格与通透夜蓝暖金剧场色调，HUD 保持 100% 锐利）；注册全局 Autoload [PixelWorldStyle.gd](../splatblade_godot/scripts/PixelWorldStyle.gd)（自动跳过标题页/片头 CG，接管所有 3D 场景，按 `F9` 或 `GameState.pixel_world_mode` 在 `细腻像素 1.5×（默认 540p 基准）/ 复古像素 2×（405p 基准）/ 经典高清` 间持久化切换；见清晰度对照 [pixel_clarity_2x_vs_1_5x.jpg](visuals/pixel_clarity_2x_vs_1_5x.jpg)）；调顺 [act1_red_iron_town.tscn](../splatblade_godot/scenes/world/act1_red_iron_town.tscn) 剧场光照（`FillLight 0.96→0.52`、`dof_blur_amount 0.068→0.020`）。
    2. **新版 26 岁「熔火盾卫 巴尔多」探索精灵与半身立绘正式换装**：基于定妆样稿 [baldo_redesign_concept.jpg](visuals/baldo_redesign_concept.jpg) 与同框定妆实测 [baldo_redesign_party_lineup_v2.png](visuals/baldo_redesign_party_lineup_v2.png)，替换 [hero_baldo.png](../splatblade_godot/assets/sprites/hero_baldo.png)（`80×80`、42 色洁净商业像素、二值 Alpha、脚底 4px 锁定）与 `512×512` 发丝级抠像立绘（`portrait_baldo.png` / `_determined` / `_smile`）。
    3. **14 张城镇 NPC 精灵抠图杂边清洗**：对 `npc_mechanic / wagner / gareth / martha / lorin / merchant / townswoman / guard / mercenary / atie`（含 4 套 `*_walk.png`）统一执行二值 Alpha 去毛边、孤立噪点剔除与 44 色无抖动像素色板收束。
  - **实际测试环境与证据**：macOS M3 / Godot 4.8 stable / Mobile Metal / `1440×810` / 隔离开发工程 `SplatSteamAudit_PixelV1` + 独立用户目录，跑通实机验收 `PIXEL_LIVE_VERIFY checks=12 failures=0`（0 报错、0 ObjectDB 残留），实拍成果见 [2×2 实机总图](visuals/pixel_style_live_showcase.jpg)、[新版巴尔多对话实机](visuals/baldo_dialogue_live_3x.png)、[边境石桥 3× 复古像素实机](visuals/border_bridge_live_3x.png)；`python3 -B -m unittest tools.test_demo_assets tools.test_job_actions` 10/10 全绿。
  - **未完成部分与下一步**：
    - 巴尔多战斗 6 帧动作与两套转职精灵仍保留旧图以维持 10/10 动作单测通过，待下一轮按新版 26 岁形象统一重绘；
    - 3D 场景内的 `Label3D` 标注在 3× 像素栅格下会随之粗颗粒化，后续可考虑转为屏幕空间微标签保持清秀可读；
    - 尚未在 iPhone 真机实测、未导出试玩包、未提交/未推送 Git。

- **2026-12-17 · 50 小时史诗剧情总规划、36 位魔幻 Boss 与第一批次文本接入（已落盘）**　按用户最新指示完成全作 50 小时体量剧情体系拓展与逐章排期，并将第一批次（Ch.00–Ch.04）纯文本焕新接入开发工程：
  - **已完成文档**：四重世界观反转与八大休闲生态总纲 [STORY_BIBLE.md](STORY_BIBLE.md)、六龙碎身护领龙 24 碎寻宝图鉴 [DRAGON_SHARDS_ATLAS.md](DRAGON_SHARDS_ATLAS.md)、全 26 章剧情/地图/战棋/副本/玩法逐章接入蓝图 [CHAPTER_PRODUCTION_PLAN.md](CHAPTER_PRODUCTION_PLAN.md)、12 主角定妆（含 26 岁英武疤面新版巴尔多设计样稿 [baldo_redesign_concept.jpg](visuals/baldo_redesign_concept.jpg)）与五大宿敌中盘名场面 [CHARACTER_BIBLE.md](CHARACTER_BIBLE.md)、36 位独立剧情魔幻 Boss 与敌人复用表 [ENEMY_ROSTER.md](ENEMY_ROSTER.md)、第一批次修订剧本 [STORY_BATCH1_REWRITE.md](STORY_BATCH1_REWRITE.md)、三幕样章剧本（[灰烬港](STORY_ACT2_ASH_HARBOR_PILOT.md) / [沉没旧王城](STORY_ACT3_SUNKEN_CAPITAL.md) / [七龙归位与后日谈](STORY_ACT5_FINALE.md)）及场景视觉升级心法 [SCENE_CRAFT_GUIDE.md](SCENE_CRAFT_GUIDE.md)。
  - **已接入工程文本**：同步刷新 11 个剧情 JSON 与 6 个关联 GDScript（`PartyJournal.gd`、`GameState.gd`、`TenthLamp.gd`、`TownNpcController.gd`、`FrostlakeNpcController.gd`、`TownInteriorController.gd`）实现巴尔多全量年轻化（旧称呼清零）；`act1_boss_victory.json` 接入 Ch.02 卢西安×塞蕾娜王都密室切镜；`wilderness_dragon_victory*.json` 接入六龙碎身寻碎大钩子；预置 Ch.03 梅尔与「霜铃白鹿」Story DSL JSON（`act1_ch03_waystation_*.json`）。
  - **验证环境与证据**：macOS 本地 Python 3 校验全部 39 个 `data/story/*.json` 语法合法、全工程巴尔多旧老龄称呼 0 残留、`python3 -B -m unittest tools.test_demo_assets` 8/8 通过。未启动 Godot 跑实机验证，未替换巴尔多新立绘/像素小人，未提交或推送 Git。
  - **下一步**：先从头启动门面场景视觉打磨（按 [SCENE_CRAFT_GUIDE.md](SCENE_CRAFT_GUIDE.md) 建立首张标杆场景的布光/景深/配色范式），再结合逐章接入蓝图从第一批次（含新版巴尔多立绘/小人与 Ch.03 残星驿站）稳步推进。

- **2026-12-17 · 三线集成收尾，优化暂停**　已整合移动端地图、战技、触控和菜单，Sprite Forge 人物与敌人、五人奥义、凯恩及连续片头 CG，ZCode 四批道具与环境特效。红铁镇六件 GLB 和四张图集已接入，清井前后矿车互斥，水面降至 0.44 米，调整工具架、铁锭、煤堆占地和回声亮条。以[集成实拍](visuals/forge-integrated.jpg)和[复测记录](verification/forge-integrated.txt)为准，下面的“未接入”仅描述历史阶段。Mac Godot 4.8 隔离开发工程，待 iPhone 实测、完整流程与性能复核。未打包或发布。Sprite Forge 的独立工具仓库、原始运行缓存与备份保留本地，项目包含导出脚本、制作帧、元数据和游戏成品。

- **2026-12-17 · 红铁镇第四批独立模型通过，建议摆位需调整**　ZCode 交付[矿车、煤堆、铁锭与工具架](task-red-iron-yard-props.md)。Codex 复跑 [346/346 检查](verification/red-iron-yard-props.md)，在 [Godot 4.8 隔离开发副本](visuals/red-iron-yard-props-godot.jpg)试摆并手动切换两种车况。工具架陷入楼梯，煤堆、铁锭占用可走位置，回声亮条与轮面对穿。正式接入时重排炉侧、补阻挡、设置车况互斥并调整亮条终点。未改主工程，未跑完整剧情和 iPhone 实测，长期目标保持暂停。

- **2026-12-17 · 凯恩登场、猎星断罪斩与四名队员收招已接入开发工程**　Codex 已将 Gemini 的两段原片与五套精灵接入石桥和冰湖相关脚本，校正凯恩 F5、莱拉 F4 与巴尔多镜头。隔离 Godot 4.8 Mobile / Metal 在 1560×720 和 1280×720 下完成奥义专项及点灯、鸣钟过桥至红铁镇重载。模拟触控，路线对白由鼠标事件推进。两路均观测到凯恩 F0–7、F4 命中定格。[22 秒游戏实录](visuals/kain-ultimate-live.mp4) · [关键帧](visuals/kain-ultimate-live.jpg) · [文件、验证与余项](verification/kain-ultimate-live.md)。下方离线记录为接入前状态。待核对原片标记、夜雨和镜像肩甲，待 iPhone 实测解码、触控及切后台。长期目标保持暂停。

- **2026-12-17 · 凯恩八帧素材已交付，石桥实测仍使用旧演出**　Codex 在隔离 Godot 4.8 Mobile / Metal 开发工程、1560×720 模拟触控布局、完整档脚本触发奥义。[当前游戏截图](visuals/boss-kain-runtime-audit.jpg)及[80 帧观察记录](verification/boss-kain-runtime-audit.txt)确认立绘横幅、普通攻击 F0 → F3 → 待机。Gemini [离线样片](visuals/boss-kain-ultimate-comparison.mp4)的新图可重建。接入前需校正 F5 横向锚点和切回朝向，见[核查说明](verification/boss-kain-cutin-review.md)。本次未改游戏，未测 iPhone，长期目标保持暂停。

- **2026-12-17 · 凯恩两条 Flow 原片已离线试剪，尚未接入**　Codex 在 macOS 解码 216 帧，核对[登场 4 秒](visuals/boss-kain-intro-96f.mp4)及[奥义 28 帧](visuals/boss-kain-ultimate-28f.mp4)。[两种横屏试排](visuals/boss-kain-flow-review.jpg)显示短屏字卡叠到红电。后续按[实际 F79 姿势与选段记录](verification/boss-kain-cutin-review.md)衔接突进，复核夜雨、源片角标及字卡。保留原片，未修改游戏，未运行 Godot 或真机，长期目标保持暂停。

- **2026-12-16 · 凯恩 CG 原画已离线复核，待试片**　Gemini 交付[设定与四张首尾帧](visuals/boss-kain-cinematics-preview.jpg)。Codex 在 macOS 解码并做[两种横屏试排及脚本接帧对照](visuals/boss-kain-cutin-review.jpg)。五张源图均有固定四角星。建议先核对导出，再按[修订提示词](verification/boss-kain-cutin-review.md)试一条奥义。登场待统一披风风向与石桥夜雨，接入时需处理低姿态切回 F0 的跳变。未生成视频，未改游戏、未运行 Godot 或真机，长期目标保持暂停。

- **2026-12-16 · 红铁镇第四批任务单已准备，待用户转交 ZCode**　[广场矿车、煤堆、铁锭与工具架](task-red-iron-yard-props.md)只做独立 GLB 与离线预览。范围为 `tools/red-iron-yard-props/`、同名产物目录、预览图及验证记录。矿车保留清井前后两种状态，三号井可推矿车另行处理。本次仅核对轨距、挂点和现有剧情分支，四件未验收，未改游戏工程，长期目标保持暂停。

- **2026-12-16 · 四人奥义收招已交付离线样片，尚未接入**　Codex 在 macOS 重建第二批，解码像素与元数据一致。[米娅与莱拉逐帧复核](visuals/ultimate-return-casters-review.png)中米娅可用，莱拉 F4 的杖尾干扰脚位识别，[向右平移 6 px 试排](visuals/ultimate-return-lyra-anchor.png)已记录。待修正该帧，接入时补石桥 F4–5、同步巴尔多冲击波，复测四人三档演出。[交接与样片](task-ultimate-return-sprites.md)已更新。未改游戏或 Gemini 素材，未运行 Godot 或真机，长期目标保持暂停。

- **2026-12-16 · 红铁镇第三批独立模型验收通过，尚未接入城镇**　GLM 5.4 交付[铁砧木墩与石砌淬火槽](visuals/red-iron-forge-props.png)。Codex 复跑 [Node 22 检查 175/175](verification/red-iron-forge-props.md)，并用 [Godot 4.8 隔离工程对照](visuals/red-iron-forge-props-godot.png)核对材质、灯影和水位。后续接入先避开旗杆遮挡与槽体嵌入炉台，水面降至 0.44 米，复查贴图过滤和高光。[烟柱建议试装尺寸](verification/red-iron-plumes.md#第三批复核烟柱尺寸)修订为约 2.0 × 3.4 米。未修改游戏工程，未测 iPhone，长期目标保持暂停。

- **2026-12-16 · 露娜与巴尔多奥义收招已离线复核，未接入**　Gemini 已交[样片](visuals/ultimate-return-pilot.mp4)及两套精灵。Codex 在 macOS 临时目录重建，解码像素一致。[逐帧与战斗待机对照](visuals/ultimate-return-review.png)显示露娜可用，巴尔多按 14 fps 匀速预览时触地火花早约 0.14 秒。待 Codex 接入时同步冲击波并检查回待机脚位，未运行 Godot 或真机。[复核记录及莱拉、米娅下一批建议](task-ultimate-return-sprites.md)已整理，待用户转交。长期目标保持暂停。

- **2026-12-16 · 五人奥义已接入开发工程，待 iPhone 实测**　Codex 在石桥及高低差战场共用的特写中加入五段动画，露娜使用新版。标题页可切换完整、精简和关闭。[模拟触控实战录像](visuals/ultimate-cutins-mobile.mp4) · [五人及标题页截图](visuals/ultimate-cutins-mobile.jpg) · [验证与复测方法](verification/ultimate-cutins.md)。隔离 Godot 4.8 Mobile / Metal 两种横屏各通过 68 项检查，另有 422 帧录制检查。五战场无头触控回归 30、60 固定帧率各通过 138 项。待真机验证首次解码、帧耗及连续施放，原片固定四角星仍在。本次单项结束，长期目标保持暂停。

- **2026-12-16 · 露娜第二版奥义起手通过离线审查**　Codex 核对新版 `30f69031` 全部 96 帧缩图与关键帧，[当前立绘与战斗待机](visuals/ult-flow-luna-review.jpg)均已采用高马尾。[F42–69 静音试剪](visuals/ult-flow-luna-28f.mp4)保留展翅与霜箭成阵，[复核记录](verification/ult-flow-review.md)已更新。首版五人合辑仍含旧露娜。待确认右下角固定四角星及切回战场时机，未接入 Godot、未测真机。长期目标保持暂停。

- **2026-12-16 · 五人奥义原片已离线审查**　Codex 完成[选镜与交接建议](verification/ult-flow-review.md)、[立绘与精灵对照](visuals/ult-flow-contact.jpg)和[每人 28 帧的静音试剪](visuals/ult-flow-28f.mp4)。五条视频共 480 帧完整解码，试剪 140 帧已与源片选段逐帧比对。建议米娅、巴尔多先做样板，艾什、莱拉保留起势，露娜待 Gemini 核对短发与高马尾设定。五条均有固定四角星标记待确认。未改原片，未接入 Godot，未做真机验证。长期目标保持暂停。

- **2026-12-16 · 红铁镇第二批离线验收通过，第三批尚未派发**　GLM 5.4 已交付[烟柱与炉栅蒸汽样片](visuals/red-iron-plumes-preview.mp4)。Codex 在 Node 22.17.1 复跑[验证](verification/red-iron-plumes.md)，143/143 通过。抵达镜头仅露烟根，[八格离线遮挡对照](visuals/red-iron-plumes-occlusion.png)提示须保护后排人物与血条。未接入 Godot，未测真机。下一批[铁砧与淬火槽](task-red-iron-forge-props.md)待用户转交，仅交独立模型、源文件和离线预览。Codex 后续负责炉体、材质、灯光、道具与特效接入、碰撞和横屏验收。长期目标保持暂停。

- **2026-12-16 · 寒渊守望者默认切换新版像素精灵 & 全员 5 人 10 套新版转职动作收尾验收已通过（未提交）**　响应用户确认与下方「角色收尾」复核意见完成全链路收尾：
  1. **补齐「奔雷网」右缘留白并通过全套 Python 资产单测**：调整 [build_lyra_pilots_and_ash_ult.py](../tools/sprite_forge_work/build_lyra_pilots_and_ash_ult.py) 使 `hero_lyra_job_chain.png`（`1200×112`, `200×112`）右缘留白 ≥ 2px；配合 [build_all_job_actions.py](../tools/sprite_forge_work/build_all_job_actions.py) 导出其余 4 人 8 套新版转职精灵（全员 `6` 帧互异、`48` 色、二值 Alpha `[0,255]`、`base_height=80`、脚底锁定、分支第 2/3 帧剪影差 `581~1625 > 480`），更新 [test_job_actions.py](../tools/test_job_actions.py) 与 [JobActionProbe.gd](../splatblade_godot/tools/JobActionProbe.gd)。运行 `python3 -B -m unittest tools.test_job_actions tools.test_demo_assets` 全部通过（`10/10` + `8/8`）。
  2. **寒渊守望者默认切换新版 `128×128` 像素精灵（保留 `SPLAT_WARDEN_SPRITE=0` 3D 对照路径）**：更新 [FrostWarden.gd](../splatblade_godot/scripts/FrostWarden.gd)（`use_pixel_sprite=true`）、[FrostlakeTacticsManager.gd](../splatblade_godot/scripts/FrostlakeTacticsManager.gd)（潮汐劈砍后回归待机）与 [bridge_route.gd](../splatblade_godot/tools/bridge_route.gd)。无环境变量覆盖下实测 `DEFAULT_WARDEN sprite_vis=true sprite_mode=true tex=boss_frost_warden_combat_idle.png`。
  3. **实机对照与隔离渲染全量回归**：全员 5 人 20 格实机对照见 [all10-job-actions-render.jpg](visuals/all10-job-actions-render.jpg)（另有 [warden-3d-vs-sprite.jpg](visuals/warden-3d-vs-sprite.jpg)、[lyra-ash-pilots-render.jpg](visuals/lyra-ash-pilots-render.jpg)），证据摘录见 [pilot-sprite-review.txt](verification/pilot-sprite-review.txt)。Godot 4.8 Mobile/Metal（`1560×720`）隔离副本 `SplatSteamAudit_All10` 下 `skill_forms_verify`（`980/980`，覆盖战技页预览、十招实战尺寸、脚底、回位与艾什 `hero_ash_ultimate.png`）、`tide_verify`（`60/60`，验证默认像素守望者冰湖蓄力、三种潮调与碎冰打断）、`poses_verify`（`82/82`）、`hud_verify`（`113/113`）、`valhara_verify`（`200/200`）全部 0 报错 0 残留通过。
  - **未完成与说明**：未扩大至第三批角色；`warden_verify.gd` 仍保留 3D 模型专项检查（`verts/3==7890` 未改）；未做 iPhone 真机；未提交/未推送 Git。

- **2026-12-16 · 五人新版动作离线复核与下一步分工**　长期目标保持暂停。以下是本次工作区的检查结果，早期的莱拉样板与默认 3D 记录仅供对照。
  - **Gemini · 角色收尾**　[五人新版对照](visuals/party-forms-refresh.png)与[旧版对照](visuals/sprite-review-party.png)均取第 4 帧。按 [sprite_sheets.json](../splatblade_godot/data/sprite_sheets.json) 用 Pillow 核对 10 条转职动作共 60 帧，每套六帧均不同，逻辑高度 80，脚下留白 4 px。初测「奔雷网」「贯日箭」第 4 帧右侧留白均为 0 px。新版帧宽分别为 200 和 204 px，复测右侧留白分别为 0 和 11 px。运行 `python3 -B -m unittest -v tools.test_job_actions` 仅「奔雷网」留白未通过。按[生成脚本](../tools/sprite_forge_work/build_lyra_pilots_and_ash_ult.py)的法杖位置计算，电弧末端 x=207，超出当前格宽。保持动作居中时，帧宽 224 px 预计可留 4 px，待重新导出后验证。[守望者](../splatblade_godot/scripts/FrostWarden.gd)已默认启用像素形象，`SPLAT_WARDEN_SPRITE=0` 保留 3D 对照。待在隔离开发工程确认默认出场、选中、蓄力、受击与退场，以及十招在战技页和实战中的尺寸、脚底与回位。本次未启动 Godot，未做 iPhone 验收。
  - **GLM 5.4 · 第二批进行中**　[烟囱与炉栅蒸汽](task-red-iron-plumes.md)已有 [离线工具](../tools/red-iron-plumes/)，待核对图集、视频和验证记录。沿用原任务，无需重复派发。
  - **Codex · 建议下一步，尚未开工**　先做[红铁镇广场大锻炉](../splatblade_godot/scripts/RedIronTownBuilder.gd)一处。加深炉膛，区分砖石、锻铁与积灰，接入已验收的[炉火与余烬](visuals/red-iron-hearth-loop.gif)，协调旧火星与局部暖光。用 1560×720 和 1280×720 两种模拟横屏对比抵达时的同机位和绕炉近景，检查人物遮挡、碰撞、指路标记与帧耗。熔炉战场冷却蒸汽另行验收。

- **2026-12-16 · 审核三项修复与可灵版露娜受击已完成验收（未提交）**　响应 [sprite-review.md](verification/sprite-review.md) 与用户可灵生成视频完成四项交付：
  1. **露娜可灵版受击**：从 `kling_20261216_VIDEO_2D_pixel_a_3707_0.mp4` 读回 1x 像素并导出新版 [hero_luna_hurt.png](../splatblade_godot/assets/sprites/hero_luna_hurt.png)（`520×84`，4 帧、48 色、二值 Alpha、无拉弓且带雪鸮受惊腾飞回肩）。
  2. **莱拉两套新版转职样板**：新建 [build_lyra_pilots_and_ash_ult.py](../tools/sprite_forge_work/build_lyra_pilots_and_ash_ult.py) 导出 [hero_lyra_job_chain.png](../splatblade_godot/assets/sprites/hero_lyra_job_chain.png)（`984×112`，前指日轮杖+青雷电弧）与 [hero_lyra_job_brand.png](../splatblade_godot/assets/sprites/hero_lyra_job_brand.png)（`720×120`，高举日轮杖+紫金星篆阵），按 `base_height=80` 登记至 `sprite_sheets.json` 并适配 [JobActionProbe.gd](../splatblade_godot/tools/JobActionProbe.gd)（未扩大至其余四人，其余八张旧版转职图及第三批单位未动）。
  3. **艾什新版专属奥义**：导出 [hero_ash_ultimate.png](../splatblade_godot/assets/sprites/hero_ash_ultimate.png)（`912×96`，6 帧，48 色，高举集星→俯冲扫斩→金色星陨突刺），`skill_forms_verify` 已实测 `JOB_DEFAULT ash hero_ash_attack.png hero_ash_ultimate.png restored=true` 不再回退普攻。
  4. **寒渊守望者 3D vs 像素同机位对比**：在 [FrostWarden.gd](../splatblade_godot/scripts/FrostWarden.gd) 保留默认 3D 模型并增加 `use_pixel_sprite` / `SPLAT_WARDEN_SPRITE=1` 对比路径（验证了蓄力边缘光、冰晶冠、点选 `(2,2)`、`hp_y=2.34`、打断受击与 `cinder_fade=1.0` 退场），补充 [FrostlakeTacticsManager.gd](../splatblade_godot/scripts/FrostlakeTacticsManager.gd) 潮汐劈砍后回归待机。实机渲染对比见 [守望者 3D 与像素对照](visuals/warden-3d-vs-sprite.jpg) 与 [莱拉艾什露娜实机对照](visuals/lyra-ash-pilots-render.jpg)，日志摘录见 [pilot-sprite-review.txt](verification/pilot-sprite-review.txt)。
  - **实际测试环境与结果**：Godot 4.8 Mobile/Metal（`1560×720`）实拍两轮 + `skill_forms_verify`（`980/980`，0 残留）、`poses_verify`（`82/82`，0 残留）、`hud_verify`（`113/113`，0 残留）、`valhara_verify`（`200/200`，0 残留）、`tools.test_demo_assets`（`8/8`）。未完成项：待用户确认莱拉样板及守望者选用 3D 或像素精灵后再决定是否推广到巴尔多/米娅/艾什/露娜转职与适配 `tools/test_job_actions.py`；未扩大第三批角色；未做 iPhone 真机；未提交/未推送 Git。

- **2026-12-16 · 待转交 GLM 5.4**　已准备[烟囱与炉栅蒸汽任务单](task-red-iron-plumes.md)和[取景标注](visuals/red-iron-plumes-brief.png)。范围为 `tools/red-iron-plumes/`、独立产物目录、预览视频与验证记录。两套动画尚未交付，未接入引擎。长期目标保持暂停。

- **2026-12-16 · 两批精灵复核，部分通过**　以下 Gemini 记录为素材和无头测试交付。Codex 在隔离开发工程核对 37 条、210 帧。[冰湖场景截图](visuals/sprite-review-lake.jpg)显示五名主角及两名敌人使用新动作，守望者的精灵被隐藏，实际仍显示 3D 模型。[五人对照](visuals/sprite-review-party.png)显示转职时切回旧造型，另有艾什奥义选图回退。详见[复测与返修建议](verification/sprite-review.md)。旧版职业动作验证记录只代表当时版本。未做真机复验，长期目标继续暂停。

- **2026-12-16 · 两批 8 单位精灵动作接入与旧缩放清理已完成（未提交）**　完成冰湖 3 单位（12 条动作）与主角团 5 人（25 条动作）共 37 条 1x 像素动作条（48 色、二值 Alpha）及 5 张 80×80 底图接入；升级 `TacticsSpriteAnimator.gd`、`Hd2dHeroController.gd` 并通过 `splatblade_godot/data/sprite_sheets.json` 支持非正方形扩格与脚底锚定，移除 `cell_scale()`、`block_legacy_chibi` 及 7 张备份完毕的旧代 128/256 主角遗留图（保留全部 10 张 `hero_*_job_*.png`），同步更新 `poses_verify.gd`、`journey_verify.gd`。实际测试环境：Godot 4.8 开发工程隔离副本 `SplatSteamAudit_Final`（`--headless`）下 `batch2_all8_probe`（108/108，确认 8 单位全由精灵表驱动 0 退化）、`poses_verify`（82/82）、`journey_verify`（573/573）、`hud_verify`（113/113）、`valhara_verify`（200/200）及 `tools.test_demo_assets`（8/8）全部通过（0 报错 0 残留）。未完成与说明：Grok 额度上限前已产出 `hero_luna_hurt` 的 `hurt_v2` 4 帧过渡版（432×96，护胸垂弓+雪鸮惊起）并已验证通过，`hurt_v3` 输入图已预置待按需替换；`tools/test_job_actions.py` 仍校验旧底图生成字节未改动；未做 iPhone 真机复验、未提交/未推送。

- **2026-12-16 · 红铁镇大锻炉离线样片已验收**　GLM 5.4 交付[炉火与余烬](task-red-iron-hearth.md)。Codex 复验图集、[两秒循环](visuals/red-iron-hearth-loop.gif)和[19 秒视频](visuals/red-iron-hearth-preview.mp4)，修复视频导出链接问题后 [Node 22 离线检查 49 项通过](verification/red-iron-hearth.md#codex-离线验收)。未接入 Godot，游戏画面未变。后续在引擎内调炭床暖光、核对转镜遮挡与原有火星，再做手机验收。长期目标保持暂停。

- **2026-12-16 · 独立协作已验收**　GLM 5.4 修复 [PixelFX 通用图集离线生成](task-pixelfx-bake.md)与链接写入问题，Codex 补齐缺图测试。Node 22.17.1 下[最终 91 项检查通过](verification/pixelfx-bake.md#最终验收)，5 张图集共 44 帧与 `01c590c` 逐字节一致。工具任务已结束，未替换游戏素材。新技能的视觉与手机表现待后续单独验收。冰湖素材由 Gemini 处理，长期目标保持暂停。

- **2026-12-16 · 停在五人职业动作与战技页重播**　[战斗前后对照](visuals/mobile-job-actions.jpg) · [十招半速回放](visuals/mobile-job-actions.mp4) · [战技页图集](visuals/mobile-job-preview.jpg) · [双画幅日志](verification/mobile-job-actions.txt)。每人两个职业分支，共十套六帧动作。分支与对应专精共用姿势，专精保留各自的独立命中特效。修复手指按住目标时鼠标移动清空预报，以及短屏存档提示换行。隔离开发副本 Mobile / Metal，双笼与冰湖两种画幅模拟触控各 1,082 项通过，含存图和重复检查。未做 iPhone 验收。
- **本次涉及文件**　`tools/draw_job_actions.py`、`tools/test_job_actions.py`、`hero_*_job_*.png`、TacticsSpriteAnimator、SkillPaths、JobActionPreview、PartyTouchPages、PartyMenuOverlay、MobileTouchOverlay、三个战斗管理器、JobActionProbe 与技能专项。**长期目标已暂停**。下方记录中的后续事项均保留为待办。未完成项包括其他战场低闪光、独立试炼、转镜遮挡、此前裂谷短屏偶发退出残留及手机帧耗。

- **2026-12-16 · M2–M4 双岛与龙契**　[五场 814 项](verification/mobile-rift-islands.txt)，含存图和重复检查。已胜古龙预设，长屏先西后东、短屏反向。实走机关、星盘、两处船灯回信，标题继续回对应岛。另起巡游遭遇各施放一次龙契，已测低闪光守灯和普通举火。另测跳过回信、基础龙契、旅团和战斗 HUD。涉及 WildernessController、WildernessFrontierBuilder、RiftEcho、RiftResonator、RiftHarbor、剧情标记、GameState、PartyTouchPages、WildernessBattleManager、Hd2dCombatVfx、RiftPactVfx 和配套着色器。下一步复核转镜时翼尖和吊架遮挡、独立试炼及各职业起势。上轮短屏退出偶发残留仍待定位，未做手机复验。

- **2026-12-16 · M2 / M4 星穹古龙**　[两种画幅对照片头、出场、战棋与二阶段](visuals/mobile-valhara.jpg)及[七场记录](verification/mobile-valhara.txt)。重塑后掠角、眼窝、颈背和翼骨。翼膜按指骨间距染色，保留星点和胸灯。短屏入场镜头稍后移，出场、二阶段和立誓时收起缩放键，存档提示按字宽显示。改动涉及 build_valhara.py、test_valhara.py、valhara.glb、valhara.gdshader、AstralDragon3D、WildernessBattleManager、Hd2dCameraRig、MobileTouchOverlay、GameState 和 valhara_verify。已核对 19 部件与重复重建。守灯和举火均重新打通。短屏举火退出仍有一项残留。下批继续检查祭坛转镜与双岛回访，以及角色动作和场景材质。待真机复验，未打包、未推送。

- **2026-12-16 · M2–M4 前排专精**　[三场 1,780 项检查](verification/mobile-vanguard.txt)，含截图与重复项。双笼预设阵型中，回月轮分别命中三人，炉心壁自护，连城盾援护艾什并保留较强的旧盾。命中镜头避开前后排重叠，伤害数字移到敌人外侧。改动集中在 SwordVfx、SpellVfx、VanguardVfx、forge_guard、ElevationTacticsManager、CombatPopup 和 skill_forms_verify。两种画幅各跑全部十种专精并复测五处 HUD。真机低帧、其他镜头角度、人物独立动作和奥义仍待继续。

- **2026-12-16 · M4 裂谷举火**　[七场 1,542 项检查及两次退出复核](verification/mobile-rift-flare.txt)。Godot 4.8 开发副本，Apple M3，Mobile / Metal，1.45 倍模拟触控。1560×720 和 1280×720 从祭坛走到横列与十字吐息、第八轮自然战败、重新获胜、举火结局、回标题与继续旅途。修正高低格命中、同屏飘字、撤回确认与战中快照。涉及 WildernessBattleManager、RiftBattleHud、WorksRetry、ValharaBreath、valhara_stream、GameState、CombatPopup、rift_flare_verify 和 rift_gallery_verify。短屏退出有一个 RefCounted 残留，关闭连续录帧仍复现。未做真机测试、打包或推送。

- **2026-12-16 · M4 裂谷探索和守灯**　[背风道、东绞轮、残页与回访](verification/mobile-rift-gallery.txt)和[奔雷网断线与守灯结局](verification/mobile-rift-oath.txt)已有独立记录。涉及 RiftBellGallery、WildernessBattleManager、古龙战场、鸣星与龙契。先对照片头精修古龙头冠与翼膜，复查吊架转镜和双岛回访。以上与旧阶段重测项不累加。

- **2026-12-16 · 冰湖两处入口与自然战败**　[5 场 542 项检查](verification/mobile-ice-retreat.txt)，含存图。隔离开发工程 Godot 4.8 Mobile / Metal，Apple M3，模拟触控。长屏直接上湖、短屏沉桥护送，两线都实测自然战败、撤回、再次出战、重试和主动撤回确认。复测红铁镇重试、五战场 HUD、冰湖拓钟线获胜回村。涉及 FrostlakeTacticsManager、WorksRetry、GameState、ice_passage_verify 与 ice_retreat_verify。继续裂谷背风路与战技打磨，待核对未拓钟返村、选目标时撤回和真机。

- **2026-12-16 · M4 冰湖浮梯与再入场**　[3 场 406 项检查](verification/mobile-ice-revisit.txt)，含存图。隔离开发工程 Godot 4.8 Mobile / Metal，Apple M3，1.45 倍模拟触控。1560×720 取航图、1280×720 护送冰渔。取消战前卡后经浮梯返村找托林，重新从候船点出战，实战胜利回村取信。保留露娜专精，矿点按趟刷新，漂流箱未重复发奖。涉及 FrostlakeUnderbridgeBuilder / Controller、FrostlakeNpcController、GameState 和 ice_passage_verify。村口直接上湖、战败撤退与裂谷路线待做。未做真机和打包。

- **2026-12-16 · 低闪光与首战回归**　[最新 5 场共 1,134 项检查](verification/mobile-low-flash.txt)，含存图，和下条石桥记录存在重跑，不累加。Mobile / Metal 隔离开发工程，1.45 倍模拟触控。长屏点开低闪光，短屏重启后读到开启，再点关恢复。两场都走完凯恩演出并复验两份存档。复测回看序章、五人十专精及五个战场 HUD。涉及 TitleScreenController、TitleFxLayer、GameState、StoryDialogueManager、Hd2dCameraRig、Hd2dCombatVfx、BridgeTacticsManager、TacticsSpriteAnimator、bridge_crossing_verify。默认关闭，设置写入独立 combat_display.cfg。其余地图的低闪光、角色动作、冰湖捷径、裂谷与真机检查待做。

- **2026-12-16 · M4 石桥首战、转场与两招演出**　[4 场共 486 项检查](verification/mobile-bridge-crossing.txt)，含录帧存图。Godot 4.8 Mobile / Metal，Apple M3 隔离开发工程，1.45 倍模拟触控。1560×720 亮灯、1280×720 鸣钟，均实走至巴尔多。修正自动写档覆盖手动档、标题淡出误清会话、撤离越界与冲击波方边。涉及 BridgeTacticsManager、BridgeEscortGuide、BridgeBattleDock、BridgeReply、BorderRiver、GameState、TownMinimapOverlay、三段剧情、SwordVfx、SpellVfx、Hd2dCombatVfx、两处着色器与 bridge_crossing_verify。下批继续冰湖回访、裂谷风路、低闪光和人物动作。真机黑屏、系统前后台和帧耗待验。未打包或推送。

- **2026-12-16 · M4 沉桥与三招演出**　[8 场共 2,174 项检查](verification/mobile-ice-passage.txt)，含存图和逐目标检查。隔离工程 Godot 4.8 Mobile / Metal，Apple M3，1.45 倍模拟触控。1560×720 取航图，1280×720 护送，两场由已见露娜的村口走到白羽回信。重放冰脊和战中快照，确认手动档未改。涉及 IcePassage、Frostlake 系列、LakeTide、GameState、StoryDialogueManager、两段 act2 剧情、PartyJournal、两处菜单、SkillPaths、SpellCombat / SpellVfx、SunFeather、PrayerVfx、战斗管理器和着色器。新增 ice_passage_verify，扩展 skill_forms_verify、depths_ext_verify 和 bridge_route。下一步衔接石桥连续转场、冰湖捷径返程与裂谷试炼。继续专属角色动作、低闪光与场景精修。未做新真机测试、打包或推送。

- **2026-12-16 · M3 跨章实战与技能演出**　[八场 1,971 项检查](verification/mobile-foundry-route.txt)，含存图和布局检查。Apple M3 隔离开发工程 Mobile / Metal，1.45 倍模拟触控。两种屏宽从预置观察台连续打通双笼与凯恩，回镇换牌，抵达冰湖与露娜会面。涉及 BossPrepOverlay、PartyMenuOverlay、TownNpcController、三号井与冰湖控制器、GameState、战斗管理器、StoryDialogueManager、act2_arrival、SpellCombat / SpellVfx 与两个着色器。新增 foundry_route_verify，扩展 works_retry_verify 和 skill_forms_verify。预置战局录制[五人十招慢放](visuals/mobile-skill-reel.mp4)。下一批做冰湖水位与支线后果、角色动作、低闪光和真机验证。待补零提前救援的连续路线、自然团灭、进程重启。尚未打包或推送。

- **2026-12-16 · M3 星铁号与重试**　[移动渲染六场 1,079 项](verification/mobile-ore-run.txt)。两种宽度下从告示板走到交班所，分别实战车毁和超时，验证重新挑战、退回门前、完好与带伤到站、回镇重接。双笼、巨像、凯恩另做注入团灭的重试和撤退。涉及 `OreRun`、`GuildBoard`、`TownNpcController`、`GameState`、`RedIronDepthsBuilder/Controller`、`ElevationTacticsManager`、`WorksRetry` 与 `ore_run/works_retry/shaft_jobs_verify`。保留移动端 SSAO 和体积雾兼容提示。后续继续双笼回镇至凯恩和冰湖的连续实战、场景和人物精修。暂未真机复核或测进程重启。

- **2026-12-16 · 战技树第二层与前后排点选**　[隔离工程 8 场 2,048 项](verification/mobile-skill-forms.txt)。五人各增加两种可逆专精，按住预览，在原有战技键释放。涉及 `SkillPaths`、`SwordPaths`、`SpellCombat`、`SpellPreview`、`SpellVfx`、`SwordVfx`、`spell_sigil`、旅团菜单、四个战斗管理器、十枚图标和 `skill_forms_verify`。修正身体点选落入后排地格、贯穿未算高地增程。两种宽度均使用预设战局分段测试。后续补职业动作、低闪光、失败重试和独立试炼，继续精修人物与地貌。未新做真机验证。

- **2026-12-16 · 三号井回访与场景细节**　[隔离开发工程六场 716 项](verification/mobile-shaft-jobs.txt)。Mobile / Metal，1.45 倍模拟触控，两种横屏。涉及 `GuildBoard`、`ShaftJobs`、`TownNpcController`、`RedIronDepthsBuilder/Controller`、`shaft_surface`、`GameState`、`SkillPaths`、`ElevationTacticsManager` 与两项行走专项。预置救援完成后连续走通修轨、回镇、两趟采运。修复熔河中央挡路、升降机回镇落点和跨趟破甲强化丢失。未测手机、进程重启和主线全程。后续继续保矿车、重试与跨章转场。

- **2026-12-16 · 五人战技树首层**　[隔离开发工程 11 场 1,822 项](verification/mobile-party-skills.txt)。Godot 4.8 Mobile / Metal，1560×720 和 1280×720，1.45 倍模拟触控。四名队员新加八个分支，复测艾什两招。涉及 `SkillPaths`、`SpellCombat`、`SpellPreview`、`SpellVfx`、`spell_sigil`、`CombatFocus`、四个战斗管理器、`RiftBattleHud`、战技页、矿井与沉桥互动和八个 `path_*` 图标。实测连锁、雷印、群护、急救、破甲、嘲讽、远射、禁移与龙契。修正裂谷长预报截字和龙契面板丢失。详情与数值见[各分支与待办](mobile-playability-audit.md#长期目标追加)。后续继续三号井箱体与闸门、积水和人物姿态，推进重复委托、战败重试、凯恩全程和第二层专精。当前保留 SSAO 与体积雾兼容提示。未安装手机、未验收连续战役。

- **2026-12-16 · M2 场景、M3 两支路与技能第一轮**　[隔离验证七场 643 项](verification/mobile-shaft-skills.txt)。开发工程 Mobile / Metal，上述截图均为模拟触控。井下地貌与材质涉及 `RedIronDepthsBuilder`、`shaft_surface` 与 `shaft_slate`，支路涉及 `ShaftBranches`、`ShaftGuide`、`SumpSelector`。战技涉及 `SwordPaths`、`SwordVfx`、`PartyTouchPages`、各战斗控制器。已复核菜单切换、隔离档读回、战技预报与双笼实际结算。角色新帧、转职演出、多层技能树与真机帧耗未验证。莱拉、米娅等首层及部分跨场景验证见上方新记录。地图继续处理箱体、闸门、积水边缘和人物脚下投影。保持协作者触控、头像与部署改动。

- **2026-12-16 · M3 救援后果**　[回镇与支援图集](visuals/mobile-m3-crew.jpg)。追加 `crew_route_verify` 125 项、复跑 `depths_verify` 67 项通过。分别打出提前升 0 / 1 / 2 笼，回镇领取归班牌。再从交班所进入凯恩战，支援可用次数相符。仍需完整走回升降机、重试、击败凯恩及跨章回归。见[日志尾部](verification/mobile-m2-m3.txt)。

- **2026-12-16 · M2 手机界面和三号井，M3 双笼首回合**　工作区基于 `01c590c`。隔离开发工程 Godot 4.8 Mobile / Metal，1.45 倍模拟触控和按键，五场共 912 项通过，含两种宽度的菜单检查。三号井内连续走路，确认战前存档与剧情，实际点金盘升起对应吊笼。救援后回访用了设置完成标志的单独测试，尚未连打到凯恩和真机复验。详见[日志与测试边界](verification/mobile-m2-m3.txt)。

- **2026-12-16 · M1 补测**　三号井多个可用目标支持一键切换。移动模拟行走 54 项、战棋 152 项通过。五战场覆盖拖动、捏合两种抬指顺序及后续点格移动。首轮曾有一次查看裂谷晶卫失败，重跑通过，继续跟踪。[日志尾部](verification/mobile-m1-route.txt)

- **2026-12-16 · M1 首批和 M2 探索界面**　工作区已实现，基于 `01c590c`，保留本地触控与头像改动。隔离工程 1560×720、Mobile / Metal 七项专项合计 1,167 项检查通过（含截图与几何检查），见[摘要](verification/mobile-m1-route.txt)。手机目前仍为旧版。移动渲染器对 SSAO、体积雾发出兼容性警告。继续完善可读性、场景和战术选择。

- **2026-12-15 · 用户试玩后审查**　手机部署已完成，用户已试玩。当前仅完成[移动端审查和下一步计划](mobile-playability-audit.md)，没有发布或修改游戏。下条是部署时的记录。

- **2026-12-15 · iPhone 真机部署**　从 `upgrade/godot-4.8` 的 `01c590c` 用 Godot 4.8 导出 iOS Debug 构建 `1.0.11`。通过 USB 安装到 iPhone 15 Pro（iOS 27.2.1），`devicectl device info apps` 已核对构建号，安装与验证耗时 15.7 秒。首次启动被 iOS 安全校验拒绝，本地签名和描述文件复核后，重试启动成功。下一步在真机上实际操作双指捏合、战棋点格吸附及弹窗按钮，记录横屏下的体验。

完成一项后，把对应成果、仍缺的验收和版本号写回上表。保留历史版本说明。新记录写明代码提交、实际构建、测试环境、复现路径、证据和已知问题。若有多人接手，在这里标注负责的子项与改动文件，交接时说明未完成部分。

[仓库协作约定](../AGENTS.md) · [初版视觉设计](VISUAL_BIBLE.md) · [开场音频设计](OPENING_AUDIO_SPEC.md) · [2026-12-09 旧版计划](history/iteration-2026-12-09.md)。历史文件中的引擎版本、优先级与完成状态仅代表当时。
