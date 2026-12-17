# GLM 5.4 第三批 · 红铁镇大锻炉两侧道具

2026-12-16 · 独立模型已验收，见[验证记录](verification/red-iron-forge-props.md)和[隔离工程对照](visuals/red-iron-forge-props-godot.png)。场景接入与真机待验。以下保留原交付要求。

## 画面目标

只做右侧的铁砧连木墩、左侧的石砌淬火槽两件独立 3D 道具。参考[红铁镇抵达图集](visuals/mobile-bridge-arrival.jpg)第二排左图的比例与[炉火样片](visuals/red-iron-hearth-loop.gif)的色调。手机远景要一眼分辨两件道具，近看能认出敲打、炭灰和水渍留下的痕迹。保留炉口作为画面最亮处。

| 资产 | 外形与材质 | 与现有场景的衔接 |
| --- | --- | --- |
| `anvil.glb` | 砧面平整、收腰、底脚外扩，尖端朝 +X。砧面留一条窄亮磨痕，侧面用蓝黑锻铁。木墩有分瓣端纹、旧铁箍与少量纵裂 | 砧面离地约 0.68 m，木墩高约 0.44 m、底径约 0.72 m。整件以木墩底面中心为原点 |
| `quench_trough.glb` | 厚石槽，做出真实内腔、内壁和槽底。口沿有局部磕损，靠水一圈颜色较深，保持大块明暗关系 | 现有外轮廓宽 1.02 m、深 0.68 m、高 0.54 m 左右。内腔匹配约 0.88 × 0.54 m 的水面，给出建议水位与水面尺寸，水位应低于槽沿。槽底外侧中心为原点 |

使用米制、+Y 朝上、+Z 朝向广场，长边沿 X，根节点无位移、旋转或缩放。两件资产分别导出，勿烘焙场景坐标、动态灯光、地面阴影或水面。可用顶点色或内嵌小贴图表现材质。减少高光与均匀噪点，优先通过轮廓和倒角体现厚度。

## 交付与自检

1. 在 `tools/red-iron-forge-props/` 放可复现的生成脚本及必要源文件。两份自包含 GLB 输出到 `artifacts/red-iron-forge-props/`。该目录已被 Git 忽略，另一台机器应能从源文件重新生成。使用原创素材。
2. 在 `docs/visuals/red-iron-forge-props.png` 放两件成品的正面、斜俯视和手机小尺寸预览。直接用导出的模型渲染，标明「离线模型预览 · 非游戏截图」。重点检查砧头轮廓、槽口厚度及内腔。
3. 在 `docs/verification/red-iron-forge-props.md` 记录复现命令、依赖、来源、预览链接。重新读取 GLB，报告实际包围盒、三角面数、材质数、文件大小、法线和缺面检查结果，以及槽内建议水位。记录仍需引擎核对的项目。

## 协作边界

只写上述四处。只读参考 [RedIronTownBuilder.gd](../splatblade_godot/scripts/RedIronTownBuilder.gd) 中 `_build_central_great_forge()` 和 `STATIC_OBSTACLES`。铁砧与水槽当前相对炉体的落点分别为 `(2.2, 0, 0.9)` 和 `(-2.3, 0, 0.9)`。Codex 负责替换原方块、调整[水面](../splatblade_godot/assets/materials/quench_water.tres)高度、炉体、火光、碰撞和手机画幅验证。无需启动 Godot。保留其他协作者的改动，不提交、不推送。交付两件后停止，等待评审。
