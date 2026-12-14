# 《碎星远征》字体商用许可与随包分发核验记录

本工程全局字体已切换为开源可商用像素点阵字库，允许随商业软件（Steam / macOS / Windows / 移动端）免费打包分发。

| 字体文件 | 来源与版本 | 许可证 | 商用与随包分发 | 游戏内用途 | 字形数 |
| --- | --- | --- | --- | --- | --- |
| `fusion_pixel_12px_mono.ttf` | TakWolf · Fusion Pixel Font (`v2026.11.10`, 12px Monospaced `zh_hans`) | **SIL OFL 1.1**（见 [fusion-pixel-OFL.txt](fusion-pixel-OFL.txt)） | 允许商用与随包分发（不可单独出售字体本身） | 战斗飘字（`pixel_combat.tres`）、HUD 与菜单（`pixel_ui.tres` / `classical_serif.tres`）、等宽数字与全局回退 | 37,939 |
| `chill_bitmap_16px.ttf` | Warren2060 · 寒蝉点阵体 16px (`v2.502`) | **SIL OFL 1.1** + GPLv2 字体嵌入例外（见 [chill-bitmap-License.txt](chill-bitmap-License.txt)） | 允许商用与随包分发（SIL OFL 1.1 覆盖编译字体） | 长对白、同行者手记、见闻与 CG 字幕（`pixel_story.tres`）及装饰符号回退 | 56,558 |

## 全项目字符覆盖核验（2026-12-14）
- 扫描范围：`splatblade_godot/scripts/**/*.gd`、`splatblade_godot/data/**/*.json`、`splatblade_godot/scenes/**/*.tscn`
- 唯一可见字符总计：1,786（其中非 ASCII 汉字与符号 1,693 个，已将 `GameState.gd` 中唯一彩色 emoji 替换为 `✦`）
- 联合覆盖率（主字库 + 回退链）：**1,786 / 1,786（100.0%）**，0 缺字。
