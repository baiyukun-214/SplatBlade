#!/usr/bin/env python3
"""Frames the rendered design screens and adds numbered callouts.

Reads screenshots_verify/design/screens/*.png (2532x1170, the iPhone's own resolution at the
project's 1.32 mobile canvas scale; rendered by tools/design_sheets.tscn in the Godot project)
and writes one annotated sheet per screen into screenshots_verify/design.

    python3 tools/compose_design_sheets.py
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SCREENS = ROOT / "screenshots_verify" / "design" / "screens"
OUT = ROOT / "screenshots_verify" / "design"
FONT_FILE = ROOT / "splatblade_godot" / "assets" / "fonts" / "classical_serif.ttf"
# Titles use the game's serif; the small annotation text reads better in the system sans.
SANS_FILE = Path("/System/Library/Fonts/Hiragino Sans GB.ttc")
NO_LINE_START = "。，、）；：」』】%"

# Logical canvas of the phone: a 2532x1170 window at display/window/stretch/scale.mobile = 1.32.
CANVAS_W, CANVAS_H = 1770.45, 818.18

BG = (17, 19, 25)
INK = (240, 234, 220)
MUTED = (170, 176, 190)
GOLD = (240, 207, 122)
GOLD_DIM = (184, 152, 86)
BADGE_INK = (22, 19, 12)

TAB = ("页签", "四个页签放在最上面一行：28px 字（约 13pt）、64px 高，当前页金色高亮。")
BACK = ("返回与货币", "「返回」136×60（约 65×29pt），固定在顶栏右上角，不占用底部系统手势区；旁边是星币与星陨铁。")
SWITCH = ("切换角色", "头像 84px，当前角色带金边和皇冠，用两侧箭头切换。")
HERO = ("角色卡", "立绘、名字与职业、等级与战力、经验条、龙契状态。")
FOOT = ("底部提示", "一行操作说明，24px。")

SHEETS = [
    {
        "out": "01_探索界面_设计稿.png",
        "screen": "explore.png",
        "overline": "碎星远征 · 手机界面设计稿",
        "title": "探索界面（非战斗）",
        "subtitle": "左上队伍 · 右上任务与功能入口 · 右下操作 · 底部情境提示",
        "callouts": [
            ("队伍面板", "三名队员的头像、名字、HP／SP，下面一行是星币与星陨铁。整块可点，打开「编队」。", (668, 24)),
            ("任务面板", "「当前位置 + 完整任务文本」，最多两行，不再截断。点一下折叠成「任务」标签，再点展开。", (1748, 26)),
            ("功能入口", "背包、编队、装备、传送。图标 88px（约 42pt），带文字标签。", (1352, 184)),
            ("小地图", "城镇地图解锁后出现在右下角，显示所在街区；点开全图，可在全图上快速传送。", (1536, 566)),
            ("互动／疾跑", "互动 108px、疾跑 90px（按住疾跑）。出现小地图时两枚按钮自动左移让位。", (1400, 580)),
            ("情境交互提示", "靠近 NPC、宝箱或门口时出现在底部中间，写明动作和对象，整条可点。", (572, 722)),
            ("虚拟摇杆", "平时隐藏。左手在左半屏按下时在指尖处出现，松手消失。", (322, 480)),
        ],
    },
    {
        "out": "02_菜单_装备配置_设计稿.png",
        "screen": "equip.png",
        "overline": "碎星远征 · 手机界面设计稿（提案）",
        "title": "菜单 · 装备配置",
        "subtitle": "左侧角色与属性 · 右侧当前装备与可选装备",
        "callouts": [
            TAB + ((82, 98),),
            BACK + ((1752, 102),),
            SWITCH + ((506, 110),),
            HERO + ((34, 209),),
            ("属性面板", "五项属性用 22–30px 大字显示。点选右侧装备时，绿色 ▲ 与红色 ▼ 实时显示增减。", (34, 589)),
            ("当前装备", "武器、护具、饰品三行，每行 92px 高：图标、名称、加成。点一行即切换要更换的部位。", (1738, 388)),
            ("一键最强／熔炉强化", "两个主按钮 64px 高，平分一整行。", (704, 449)),
            ("可选装备", "每页 2 件大卡片（约 290×92pt）：名称、稀有度、持有者、加成和「装备」按钮都在卡上。左右箭头翻页。", (692, 566)),
            FOOT + ((1740, 794),),
        ],
    },
    {
        "out": "03_菜单_技能奥义_设计稿.png",
        "screen": "skills.png",
        "overline": "碎星远征 · 手机界面设计稿（提案）",
        "title": "菜单 · 技能奥义",
        "subtitle": "左侧角色 · 右侧该角色的战技与奥义",
        "callouts": [
            TAB + ((82, 98),),
            BACK + ((1752, 102),),
            SWITCH + ((506, 110),),
            HERO + ((34, 209),),
            ("战技与奥义", "每张卡：大图标、类型标签、名称 38px、消耗、一句说明。奥义卡用金色底与战技区分。", (1726, 172)),
            ("战斗定位", "当前武器锻造等级，以及去哪里强化。", (34, 589)),
            FOOT + ((1740, 794),),
        ],
    },
    {
        "out": "04_菜单_编队总览_设计稿.png",
        "screen": "party.png",
        "overline": "碎星远征 · 手机界面设计稿（提案）",
        "title": "菜单 · 编队总览",
        "subtitle": "三张角色卡并排 · 底部旅团总览",
        "callouts": [
            TAB + ((82, 98),),
            BACK + ((1752, 102),),
            ("角色卡", "每人一张（约 270×260pt）：立绘、名字、职业、战力、HP／EXP 条、四项属性、武器与饰品。", (168, 112)),
            ("快捷按钮", "「更换装备」「强化」直接进入该角色的对应界面，64px 高。", (1728, 640)),
            ("旅团总览", "总战力、出战人数与职业、龙契状态。", (1722, 728)),
            FOOT + ((1740, 794),),
        ],
    },
    {
        "out": "05_菜单_远征背包_设计稿.png",
        "screen": "bag.png",
        "overline": "碎星远征 · 手机界面设计稿（提案）",
        "title": "菜单 · 远征背包",
        "subtitle": "左侧物品格 · 右侧物品详情",
        "callouts": [
            TAB + ((82, 98),),
            BACK + ((1752, 102),),
            ("分类筛选", "全部、锻造素材、补给消耗、贵重珍品，每个按钮 226×60。", (1026, 134)),
            ("收录统计", "已收录种类与总件数。", (1400, 192)),
            ("物品格", "每行 3 个大格子（约 154×74pt）：图标 96px、名字 26px、数量角标；放不下时上下滑动。", (34, 190)),
            ("物品详情", "大图标、名称 36px、稀有度／持有／估值、说明、旅团吐槽、用途与获取。", (1724, 190)),
            ("使用／出售", "底部两个主按钮，60px 高；不可用的置灰。", (1022, 724)),
            FOOT + ((1740, 794),),
        ],
    },
]

SPEC = "逻辑画布 1770×818（iPhone 2532×1170）· 正文不小于 26px ≈ 12pt · 标题 34–38px ≈ 16–18pt · 按钮高不小于 60px ≈ 29pt · 点击区不小于 88px ≈ 42pt"


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_FILE), size)


def sans(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    if SANS_FILE.exists():
        return ImageFont.truetype(str(SANS_FILE), size, index=2 if bold else 0)  # W6 / W3
    return font(size)


def wrap(draw: ImageDraw.ImageDraw, text: str, fnt: ImageFont.FreeTypeFont, max_w: int) -> list[str]:
    lines: list[str] = []
    for para in text.split("\n"):
        line = ""
        for ch in para:
            # Closing punctuation never starts a line; it stays with the character before it.
            if not line or draw.textlength(line + ch, font=fnt) <= max_w or ch in NO_LINE_START:
                line += ch
            else:
                lines.append(line)
                line = ch
        lines.append(line)
    return lines


def phone(screen: Image.Image, width: int) -> tuple[Image.Image, float, int]:
    scale = width / screen.width
    size = (width, round(screen.height * scale))
    bezel = 26
    scr = screen.resize(size, Image.LANCZOS)
    frame = Image.new("RGBA", (size[0] + bezel * 2, size[1] + bezel * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle([0, 0, frame.width - 1, frame.height - 1], radius=96, fill=(9, 10, 14), outline=(52, 56, 68), width=3)
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=60, fill=255)
    frame.paste(scr, (bezel, bezel), mask)
    return frame, scale, bezel


def badge(canvas: Image.Image, center: tuple[int, int], number: int, radius: int = 25) -> None:
    d = ImageDraw.Draw(canvas)
    x, y = center
    d.ellipse([x - radius - 3, y - radius - 1, x + radius + 3, y + radius + 5], fill=(0, 0, 0, 110))
    d.ellipse([x - radius, y - radius, x + radius, y + radius], fill=GOLD, outline=BADGE_INK, width=4)
    fnt = font(radius + 4)
    label = str(number)
    d.text((x, y - 1), label, font=fnt, fill=BADGE_INK, anchor="mm")


def compose(sheet: dict) -> Path:
    screen = Image.open(SCREENS / sheet["screen"]).convert("RGB")
    phone_w = 2300
    frame, scale, bezel = phone(screen, phone_w)

    margin, top = 70, 196
    notes_w = 720
    width = margin + frame.width + 60 + notes_w + margin
    # The sheet grows with the notes, so the last one never runs under the spec bar.
    probe = ImageDraw.Draw(Image.new("RGB", (8, 8)))
    notes_h = 0
    for _, body, _ in sheet["callouts"]:
        notes_h += 60 + len(wrap(probe, body, sans(27), notes_w - 60)) * 38 + 20
    height = max(top + frame.height, top + 4 + notes_h) + 112
    canvas = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(canvas)

    # Title block.
    d.text((margin, 40), sheet["overline"], font=font(27), fill=GOLD_DIM)
    d.text((margin, 76), sheet["title"], font=font(62), fill=INK)
    over = d.textbbox((0, 0), sheet["overline"], font=font(27))
    title_box = d.textbbox((0, 0), sheet["title"], font=font(62))
    d.text((margin + title_box[2] + 36, 76 + (title_box[3] - title_box[1]) - 52), sheet["subtitle"], font=font(29), fill=MUTED)
    _ = over
    d.line([margin, 168, width - margin, 168], fill=(48, 52, 64), width=2)

    # Phone with a soft shadow.
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [margin + 14, top + 26, margin + frame.width + 14, top + frame.height + 26], radius=100, fill=(0, 0, 0, 150))
    canvas.paste(Image.alpha_composite(canvas.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(26))).convert("RGB"))
    canvas.paste(frame, (margin, top), frame)

    # Callouts: a numbered pin on the screen, the matching note in the right column. Pins are
    # given in logical canvas units, so they follow the screen whatever size it is drawn at.
    pin_scale = scale * (screen.width / CANVAS_W)
    notes_x = margin + frame.width + 60
    y = top + 4
    for i, (title, body, (cx, cy)) in enumerate(sheet["callouts"], start=1):
        badge(canvas, (round(margin + bezel + cx * pin_scale), round(top + bezel + cy * pin_scale)), i)
        badge(canvas, (notes_x + 23, y + 24), i, radius=23)
        d.text((notes_x + 60, y + 2), title, font=sans(34, True), fill=INK)
        lines = wrap(d, body, sans(27), notes_w - 60)
        for j, line in enumerate(lines):
            d.text((notes_x + 60, y + 58 + j * 38), line, font=sans(27), fill=MUTED)
        y += 60 + len(lines) * 38 + 20

    # Size spec along the bottom.
    d.rounded_rectangle([margin, height - 92, width - margin, height - 30], radius=14, fill=(25, 28, 37))
    d.text((margin + 22, height - 77), "规格", font=sans(25, True), fill=GOLD)
    d.text((margin + 86, height - 77), SPEC, font=sans(25), fill=MUTED)

    out = OUT / sheet["out"]
    canvas.save(out, optimize=True)
    return out


def compose_comparison() -> Path:
    now = Image.open(SCREENS / "current_equip.png").convert("RGB")
    new = Image.open(SCREENS / "equip.png").convert("RGB")
    phone_w = 1540
    f_now, _, _ = phone(now, phone_w)
    f_new, _, _ = phone(new, phone_w)
    margin, top = 70, 214
    width = margin * 2 + f_now.width + 70 + f_new.width
    height = top + f_now.height + 420
    canvas = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(canvas)
    d.text((margin, 40), "碎星远征 · 菜单手机布局 · 现状与提案对比", font=font(27), fill=GOLD_DIM)
    d.text((margin, 76), "同一台 iPhone 的真实分辨率，同样的缩放", font=font(62), fill=INK)
    d.line([margin, 168, width - margin, 168], fill=(48, 52, 64), width=2)

    d.text((margin, 176), "现状：当前实现", font=sans(32, True), fill=MUTED)
    canvas.paste(f_now, (margin, top), f_now)
    x2 = margin + f_now.width + 70
    d.text((x2, 176), "提案：手机布局", font=sans(32, True), fill=GOLD)
    canvas.paste(f_new, (x2, top), f_new)

    y = top + f_new.height + 40
    notes = [
        ("字号", "正文从 13–17px（手机上约 6–8pt）放大到 24–30px（约 11–14pt），标题 34–38px。"),
        ("点击区", "现状按钮高 36–44px（约 17–21pt）；提案的按钮不小于 60px（约 29pt）。"),
        ("版面", "现状把当前装备、角色属性、候选装备挤在同一列，加成文字缩成一行小字；提案把属性移到角色卡下方，候选装备用大卡片。"),
        ("取舍", "一屏信息量减少（候选装备由每页 3 件改为 2 件），换来字号和点击区加大。"),
    ]
    for i, (title, body) in enumerate(notes, start=1):
        col = (i - 1) % 2
        row = (i - 1) // 2
        x = margin + col * (width // 2 - 20)
        yy = y + row * 132
        badge(canvas, (x + 23, yy + 24), i, radius=23)
        d.text((x + 60, yy + 2), title, font=sans(32, True), fill=INK)
        for j, line in enumerate(wrap(d, body, sans(26), width // 2 - 150)):
            d.text((x + 60, yy + 46 + j * 37), line, font=sans(26), fill=MUTED)

    out = OUT / "06_菜单_现状对比.png"
    canvas.save(out, optimize=True)
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for path in [compose(sheet) for sheet in SHEETS] + [compose_comparison()]:
        print(path)


if __name__ == "__main__":
    main()
