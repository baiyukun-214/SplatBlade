extends Node

# Persistent Global RPG State, Quest Tracker & Auto-Save / Manual Save Manager for SplatBlade (碎星远征)
# Registered as Autoload "GameState" in project.godot.

signal save_notice_changed(message: String)
signal autosave_completed(reason: String, timestamp: String)

const SAVE_PATH: String = "user://splatblade_save.json"
const AUTOSAVE_PATH: String = "user://splatblade_autosave.json"
const AUTOSAVE_INTERVAL_SEC: float = 60.0
const AUTOSAVE_COOLDOWN_SEC: float = 2.0

const SCENE_LABELS: Dictionary = {
	"m0_border_bridge.tscn": "边境石桥",
	"act1_red_iron_town.tscn": "红铁镇",
	"act1_town_interior.tscn": "红铁镇室内",
	"act1_red_iron_depths.tscn": "红铁三号井",
	"act1_red_iron_mine.tscn": "红铁下层矿道",
	"act1_furnace_boss.tscn": "红铁熔炉核心",
	"act2_frostlake_village.tscn": "霜冻之湖渡口",
	"act2_frostlake_underbridge.tscn": "霜冻之湖·沉桥下层",
	"act2_frostlake_battle.tscn": "霜冻之湖冰原",
	"act_wilderness_frontier.tscn": "苍穹裂谷·野外",
	"act_rift_bell_gallery.tscn": "苍穹裂谷·悬钟底层",
	"act_wilderness_battle.tscn": "苍穹裂谷·野战",
}

var gold: int = 240
var current_scene: String = "res://scenes/world/m0_border_bridge.tscn"
var interior_id: String = ""
var returning_by_lift := false
var town_return_pos: Vector3 = Vector3(0.0, 0.0, 2.0)
var pending_act1_battle: String = "act1_mine_rescue"
var wilderness_encounter_mode: String = "mob" # "mob" | "dragon_boss"
var trial_session := false
const TRIAL_PATH := "user://rift_preview.json"
var returning_to_rift := false
var wilderness_return_pos: Vector3 = Vector3(0.0, 0.0, 4.0)
var depths_entry_point: String = "lift" # "lift" | "shift_office" | "vent_shortcut" | "colossus_door" | "cage_lookout"
var battle_return_scene: String = ""
var battle_return_entry: String = ""
var depths_state: Dictionary = {}
var last_manual_save_time: String = ""
var saved_hero_pos: Vector3 = Vector3.ZERO
# A loaded position is a one-shot request for one specific scene. Saving the
# current party must never teleport it on a later, unrelated scene change.
var _resume_position_scene: String = ""
var autosave_enabled: bool = true
var last_autosave_time: String = ""
var _autosave_timer: float = 0.0
var _last_autosave_msec: int = -99999
var _last_tracked_scene: String = ""
var _session_started: bool = false
var pending_prologue_intro: bool = false
var prologue_replay_only: bool = false

const ITEM_CATALOG: Dictionary = {
	"star_iron": {
		"name": "星陨铁",
		"epithet": "巴尔多最爱的天外铁疙瘩",
		"category": "material",
		"rarity": "rare",
		"icon": "res://assets/icons/ach_perfect_forge.webp",
		"pixel_icon": "res://assets/icons/bag_star_iron.png",
		"sell_price": 35,
		"desc": "从苍穹裂谷坠落的星辰铁块，拿在手里沉甸甸的，暗灰表面隐约透出暖金色星芒脉动。唯有红铁镇大熔炉的烈火才能将它锻打成神兵。",
		"banter_speaker": "lyra",
		"banter_name": "莱拉",
		"banter_quote": "别拿它当枕头，艾什！上次你把星陨铁垫在睡袋底下，半夜差点把整顶帐篷磁化了。",
		"usage_short": "装备强化时 1 块抵 50 星币，或出售换取 35 星币",
		"obtain_short": "三号井矿脉采集 · 边境补给箱 · 裂谷星铁矿脉",
	},
	"dragon_scale": {
		"name": "古龙晶鳞",
		"epithet": "会自己哼歌的星辉鳞片",
		"category": "material",
		"rarity": "epic",
		"icon": "res://assets/icons/spell_chain_lightning.webp",
		"pixel_icon": "res://assets/icons/bag_dragon_scale.png",
		"sell_price": 90,
		"desc": "苍穹星龙瓦尔哈拉褪落的虹彩晶鳞，不同角度会折射出青蓝与鎏金双色辉光。凑近细听，似乎还能听见高空风穿云层的低鸣。",
		"banter_speaker": "ash",
		"banter_name": "艾什",
		"banter_quote": "每次把龙鳞放进背包，碎星残剑都会跟着轻轻震一下，像是在和老朋友打招呼。",
		"usage_short": "背包直接共鸣或龙坛强化【龙契降临】等级",
		"obtain_short": "裂谷悬钟底层采集 · 击败苍穹星龙 · 旷野高危魔物群掉落",
	},
	"frost_core": {
		"name": "裂谷霜晶核",
		"epithet": "自带冷气的便携小冰块",
		"category": "material",
		"rarity": "rare",
		"icon": "res://assets/icons/skill_silas_chill.webp",
		"pixel_icon": "res://assets/icons/bag_frost_core.png",
		"sell_price": 55,
		"desc": "凝结了霜湖极地星光的心形寒晶，握在掌心凉丝丝却绝不冻手。据说把碎屑撒进果汁里，盛夏也能喝出雪原的味道。",
		"banter_speaker": "luna",
		"banter_name": "露娜",
		"banter_quote": "别被它可爱的冰晶造型骗了——要是和星蚀熔核塞在同一个口袋里，背包会当场表演放烟花。",
		"usage_short": "背包锻造【霜晶御寒护符】，或出售换取 55 星币",
		"obtain_short": "冰湖沉桥下层冰洞采集 · 霜湖冰原战利品 · 裂谷结晶采集",
	},
	"molten_core": {
		"name": "星蚀熔核",
		"epithet": "摸一下就能煎蛋的火球",
		"category": "material",
		"rarity": "epic",
		"icon": "res://assets/icons/skill_bram_quake.webp",
		"pixel_icon": "res://assets/icons/bag_molten_core.png",
		"sell_price": 120,
		"desc": "击败星蚀熔岩巨像后留下的赤金火核，内部翻涌着永不熄灭的熔岩星火。哪怕裹上三层防火兽皮，依然能隔着背包暖热半个营地。",
		"banter_speaker": "baldo",
		"banter_name": "巴尔多",
		"banter_quote": "这成色自从接过师父的锤子起我就没见过！拿来锻大剑，劈开矿脉石壁跟切黄油似的！",
		"usage_short": "交班所或背包锻造【熔核抗蚀护符】，或出售换取 120 星币",
		"obtain_short": "三号井·熔核深窟击败【星蚀熔岩巨像】",
	},
	"stardew_vial": {
		"name": "星露回复瓶",
		"epithet": "米娅牌薄荷星光特调",
		"category": "consumable",
		"rarity": "common",
		"icon": "res://assets/icons/relic_stardew_vial.webp",
		"pixel_icon": "res://assets/icons/bag_stardew_vial.png",
		"sell_price": 25,
		"desc": "鼓鼓囊囊的圆腹玻璃瓶里装着清冽发光的碧蓝星露，瓶口还系着一枚小星星挂饰。喝下去先是微凉薄荷香，随后浑身疲惫一扫而空。",
		"banter_speaker": "mia",
		"banter_name": "米娅",
		"banter_quote": "这批我多加了半勺蜂蜜星露，再也不苦啦！艾什不许再趁我不注意偷偷倒给路边野花喝！",
		"usage_short": "全队恢复所有生命和 SP",
		"obtain_short": "红铁镇杂货铺购买 · 营地补给箱拾取",
	},
	"starlight_tea": {
		"name": "星光暖茶",
		"epithet": "冒着星星热气的守夜神器",
		"category": "consumable",
		"rarity": "common",
		"icon": "res://assets/icons/meal_starlight_tea.webp",
		"pixel_icon": "res://assets/icons/bag_starlight_tea.png",
		"sell_price": 20,
		"desc": "以红铁镇霜露星莓与晨露茶叶慢火冲泡的热茶，茶汤澄澈金黄，飘出的水汽总爱聚成小小的星点。最适合风雪夜里围着篝火小口啜饮。",
		"banter_speaker": "lyra",
		"banter_name": "莱拉",
		"banter_quote": "喝完这一杯，原本记不住的古代星纹咒式都清晰了三分——米娅，能不能再续半壶？",
		"usage_short": "全队成员各获得 40 点经验",
		"obtain_short": "旅馆歇脚赠礼 · 杂货商购入 · 营地烹茶",
	},
	"forge_roast": {
		"name": "余烬秘制烤肉",
		"epithet": "大熔炉副产物的巅峰之作",
		"category": "consumable",
		"rarity": "rare",
		"icon": "res://assets/icons/forge_roast.webp",
		"pixel_icon": "res://assets/icons/bag_forge_roast.png",
		"sell_price": 40,
		"desc": "趁锻造间隙用大熔炉余温炙烤的带骨厚切肉排，外皮焦糖般油亮，撒满红铁镇辛香草。切开瞬间肉汁四溢，香味能飘过整条铁匠街。",
		"banter_speaker": "mia",
		"banter_name": "米娅",
		"banter_quote": "巴尔多哥说这是用熔火锤余温烤出来的……虽然听起来很危险，但真的香到犯规了！",
		"usage_short": "全队状态拉满并获得 +80 旅团经验",
		"obtain_short": "红铁镇酒馆招牌菜 · 巴尔多铁匠铺秘赠",
	},
	"starberry": {
		"name": "霜露星莓",
		"epithet": "咬开会发出脆响的星星果",
		"category": "material",
		"rarity": "common",
		"icon": "res://assets/icons/ing_starberry.webp",
		"pixel_icon": "res://assets/icons/bag_starberry.png",
		"sell_price": 15,
		"desc": "生在边境枫林与矿道口的小巧五角星浆果，表皮泛着蓝紫微光。入口先是清脆微酸，尾调带着淡淡桂花甜香，是行军路上最受欢迎的零嘴。",
		"banter_speaker": "mia",
		"banter_name": "米娅",
		"banter_quote": "说好采两篮留着熬星光暖茶的，怎么走到半路就只剩一篮半了？……诶，我嘴角没沾紫色吧？",
		"usage_short": "可出售给商贩，换取星币",
		"obtain_short": "南岸枫林灌木采集 · 野外探索随机拾取",
	},
	"astral_compass": {
		"name": "碎星远征罗盘",
		"epithet": "偶尔会指向烤肉摊的古董",
		"category": "key",
		"rarity": "epic",
		"icon": "res://assets/icons/starlight_astrolabe.webp",
		"pixel_icon": "res://assets/icons/bag_astral_compass.png",
		"sell_price": 0,
		"desc": "艾什从不离身的黄铜星盘怀表，星蓝指针不指正北，而是永远遥指星辉脉络最浓郁的裂隙与古龙共鸣方位，表盖内侧刻着模糊的旅团徽记。",
		"banter_speaker": "ash",
		"banter_name": "艾什",
		"banter_quote": "它只在星辉强烈的地方发烫——如果它突然在怀里抖个不停，多半不是宝箱，就是大麻烦。",
		"usage_short": "感应星辉检查点与古龙共鸣方位（永久珍品）",
		"obtain_short": "序章自带信物 · 旅团队长传承遗物",
	},
	"red_iron_map": {
		"name": "红铁镇手绘舆图",
		"epithet": "边角沾满铁屑与炭印的宝藏图",
		"category": "key",
		"rarity": "rare",
		"icon": "res://assets/icons/ach_perfect_forge.webp",
		"pixel_icon": "res://assets/icons/bag_red_iron_map.png",
		"sell_price": 0,
		"desc": "熔火盾卫巴尔多亲手绘制并系上红绳蜡封的羊皮舆图，不仅标清了红铁镇四大街区与可入建筑，还在酒馆角落偷偷画了一只比熔炉还大的烤肉记号。",
		"banter_speaker": "baldo",
		"banter_name": "巴尔多",
		"banter_quote": "别嫌字迹糙，这图连矿道里哪块砖会塌我都标明白了——按图走，保准不迷路。",
		"usage_short": "解锁红铁镇街区地标与快速传送坐标（永久珍品）",
		"obtain_short": "抵达红铁镇后由熔火盾卫巴尔多赠予",
	},
}

const SHIFT_FACES := ["rel_shift_haven", "rel_shift_ember"]
const EQUIPMENT_CATALOG: Dictionary = {
	"rel_tenth_light": {
		"name": "学徒的灯扣", "slot": "relic", "rarity": "rare",
		"atk": 0, "hp": 0, "def": 0, "spd": 3, "crit": 5,
		"icon": "res://assets/icons/tenth_light.png",
		"desc": "巴尔多照着托姆的灯扣又打了一枚。这次，他把学徒的名字刻在了背面。",
	},
	"rel_shift_haven": {
		"name": "归班牌 · 归灯", "slot": "relic", "rarity": "rare",
		"atk": 0, "hp": 18, "def": 0, "spd": 0, "crit": 0,
		"icon": "res://assets/icons/shift_haven.png",
		"desc": "取自红铁矿车的铜牌。三道刻痕向下，指着回家的路。可回西炉翻面。",
	},
	"rel_shift_ember": {
		"name": "归班牌 · 添火", "slot": "relic", "rarity": "rare",
		"atk": 5, "hp": 0, "def": 0, "spd": 0, "crit": 0,
		"icon": "res://assets/icons/shift_ember.png",
		"desc": "铜牌背面有三道朝上的火纹，每一笔都是矿工亲手敲的。可回西炉翻面。",
	},
	"rel_molten_ward": {
		"name": "熔核抗蚀护符", "slot": "relic", "rarity": "epic",
		"atk": 0, "hp": 14, "def": 3, "spd": 0, "crit": 0,
		"icon": "res://assets/icons/skill_bram_quake.webp",
		"desc": "以星蚀熔核与星陨铁锻成的黑铁护符。每战首次抵挡熔岩灼烧，后续环境灼伤减半。",
	},
	"rel_frost_ward": {
		"name": "霜晶御寒护符", "slot": "relic", "rarity": "epic",
		"atk": 0, "hp": 10, "def": 2, "spd": 2, "crit": 0,
		"icon": "res://assets/icons/skill_silas_chill.webp",
		"desc": "以裂谷霜晶核与星陨铁嵌成的冰纹护符。在霜冻之湖遭遇冰潮时降低 35% 伤害。",
	},
	"wpn_star_blade": {
		"name": "碎星残剑", "slot": "weapon", "rarity": "rare",
		"atk": 6, "hp": 0, "def": 0, "spd": 2, "crit": 4,
		"icon": "res://assets/icons/warden_emberblade.webp",
		"desc": "艾什随身携带的古老星铁断剑，剑脊仍残留微弱的碎星辉光。",
	},
	"wpn_red_iron_blade": {
		"name": "红铁大剑", "slot": "weapon", "rarity": "epic",
		"atk": 11, "hp": 12, "def": 1, "spd": 0, "crit": 6,
		"icon": "res://assets/icons/rust_greatsword.webp",
		"desc": "红铁镇大熔炉精炼的重型赤铁剑，势大力沉，斩击威力显著提升。",
	},
	"wpn_sky_staff": {
		"name": "苍穹星杖", "slot": "weapon", "rarity": "rare",
		"atk": 5, "hp": 6, "def": 0, "spd": 2, "crit": 3,
		"icon": "res://assets/icons/starlight_astrolabe.webp",
		"desc": "镶嵌晨星晶体的元素法杖，能稳定引导雷霆与冰霜魔力。",
	},
	"wpn_thunder_staff": {
		"name": "雷纹星杖", "slot": "weapon", "rarity": "epic",
		"atk": 10, "hp": 10, "def": 1, "spd": 3, "crit": 8,
		"icon": "res://assets/icons/spell_chain_lightning.webp",
		"desc": "以苍穹雷晶锻刻符文的高阶法杖，大幅强化远程术法威力。",
	},
	"wpn_ember_lantern": {
		"name": "余烬星灯", "slot": "weapon", "rarity": "rare",
		"atk": 4, "hp": 10, "def": 1, "spd": 1, "crit": 2,
		"icon": "res://assets/icons/relic_star_lantern_charm.webp",
		"desc": "米娅的祈祷提灯，灯火温暖柔和，能驱散星蚀侵染。",
	},
	"wpn_baldo_hammer": {
		"name": "红铁战锤", "slot": "weapon", "rarity": "rare",
		"atk": 9, "hp": 16, "def": 2, "spd": -1, "crit": 3,
		"icon": "res://assets/icons/bram_warhammer.webp",
		"desc": "熔火盾卫巴尔多亲手锻造的赤红符文重锤，锤芯蓄着红铁炉火，兼具破甲与护身之能。",
	},
	"wpn_frost_bow": {
		"name": "霜林苍弓", "slot": "weapon", "rarity": "epic",
		"atk": 10, "hp": 6, "def": 0, "spd": 4, "crit": 10,
		"icon": "res://assets/icons/skill_lyra_bolt.webp",
		"desc": "霜冻之湖冷杉木制成的长弓，箭矢自带寒霜穿透之力。",
	},
	"arm_traveler_leather": {
		"name": "旅团皮甲", "slot": "armor", "rarity": "common",
		"atk": 0, "hp": 12, "def": 2, "spd": 2, "crit": 0,
		"icon": "res://assets/icons/status_shield.webp",
		"desc": "轻便耐穿的边境远征皮甲，适合长途跋涉与近身格斗。",
	},
	"arm_red_iron_mail": {
		"name": "红铁锁子甲", "slot": "armor", "rarity": "rare",
		"atk": 1, "hp": 26, "def": 5, "spd": 1, "crit": 0,
		"icon": "res://assets/icons/armor_citadel_chainmail.webp",
		"desc": "以红铁细环编织的轻型锁甲，防护出众且不碍闪避。",
	},
	"arm_starweave_robe": {
		"name": "星纹法袍", "slot": "armor", "rarity": "rare",
		"atk": 2, "hp": 16, "def": 4, "spd": 2, "crit": 3,
		"icon": "res://assets/icons/skill_sera_aegis.webp",
		"desc": "织入银星丝线的术师长袍，可微幅增幅元素法术并抵御寒流。",
	},
	"arm_ember_cloak": {
		"name": "余烬绒斗篷", "slot": "armor", "rarity": "common",
		"atk": 0, "hp": 18, "def": 3, "spd": 1, "crit": 0,
		"icon": "res://assets/icons/skill_sera_sanctuary.webp",
		"desc": "内衬暖绒的旅人斗篷，抵御边境暮风与矿道潮气。",
	},
	"arm_forge_plate": {
		"name": "熔炉重铠", "slot": "armor", "rarity": "epic",
		"atk": 0, "hp": 36, "def": 7, "spd": -1, "crit": 0,
		"icon": "res://assets/icons/skill_bram_shield.webp",
		"desc": "厚重的赤铁锻钢护甲，是前排盾卫的坚实壁垒。",
	},
	"rel_border_charm": {
		"name": "边境护符", "slot": "relic", "rarity": "common",
		"atk": 2, "hp": 8, "def": 1, "spd": 1, "crit": 2,
		"icon": "res://assets/icons/relic_star_lantern_charm.webp",
		"desc": "边境守望者代代相传的青铜护身符，带来稳健的攻防加成。",
	},
	"rel_morningstar_crest": {
		"name": "晨星纹章", "slot": "relic", "rarity": "rare",
		"atk": 3, "hp": 10, "def": 1, "spd": 2, "crit": 5,
		"icon": "res://assets/icons/relic_morningstar_seal.webp",
		"desc": "星辉学院颁发的鎏金徽章，令术法与剑技更为凌厉。",
	},
	"rel_stardew_flask": {
		"name": "星露吊坠", "slot": "relic", "rarity": "common",
		"atk": 0, "hp": 16, "def": 2, "spd": 1, "crit": 0,
		"icon": "res://assets/icons/relic_stardew_vial.webp",
		"desc": "封存着一滴纯净星露的水晶坠饰，显著提升佩带者生命上限。",
	},
	"rel_forge_mirror": {
		"name": "熔炉护心镜", "slot": "relic", "rarity": "epic",
		"atk": 3, "hp": 22, "def": 3, "spd": 0, "crit": 4,
		"icon": "res://assets/icons/starlight_oath_ring.webp",
		"desc": "以高纯度星陨铁打磨的护心铜镜，兼具高额体力与攻击增幅。",
	},
	"rel_gale_feather": {
		"name": "雪鸮羽坠", "slot": "relic", "rarity": "rare",
		"atk": 4, "hp": 10, "def": 1, "spd": 4, "crit": 6,
		"icon": "res://assets/icons/skill_lyra_bolt.webp",
		"desc": "霜林雪鸮的银羽吊坠，令每一次出手更加迅疾精准。",
	},
}

var dragon_pact_level: int = 0
var owned_equipment: Array[String] = []
var materials: Dictionary = {
	"star_iron": 2,
	"dragon_scale": 0,
	"frost_core": 0,
	"molten_core": 0,
}
var bag_items: Dictionary = {
	"stardew_vial": 3,
	"starlight_tea": 2,
	"forge_roast": 1,
	"starberry": 2,
	"astral_compass": 1,
}

var flags: Dictionary = {
	"prologue_won": false,
	"baldo_met": false,
	"red_iron_map_unlocked": false,
	"spy_ambush_cleared": false,
	"vent_swarm_cleared": false,
	"colossus_bounty_cleared": false,
	"mine_cleared": false,
	"act1_boss_cleared": false,
	"luna_met": false,
	"act2_frostlake_cleared": false,
	"dragon_pact_unlocked": false,
	"wild_dragon_defeated": false,
}

# Quest states: "available" | "active" | "ready" | "completed"
var quests: Dictionary = {}
var party: Dictionary = {}

# Subtle corner Auto-Save Toast UI
var _toast_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween

# Device preference. Loading a different campaign must not undo it.
const EFFECTS_PATH := "user://combat_display.cfg"
enum CutinMode { FULL, BRIEF, OFF }
enum PixelWorldMode { PIXEL_1_5X, PIXEL_2X, OFF }
var cutin_mode: int = CutinMode.FULL
var pixel_world_mode: int = PixelWorldMode.PIXEL_1_5X
var low_flash := false

func read_low_flash() -> bool:
	var prefs := ConfigFile.new()
	if not FileAccess.file_exists(EFFECTS_PATH) or prefs.load(EFFECTS_PATH)!=OK:
		return false
	return prefs.get_value("display","low_flash",false)==true

func read_cutin_mode() -> int:
	var prefs := ConfigFile.new()
	if FileAccess.file_exists(EFFECTS_PATH) and prefs.load(EFFECTS_PATH) == OK:
		var value: Variant = prefs.get_value("display", "cutin_mode", CutinMode.FULL)
		if value is int and value in CutinMode.values():
			return value
	return CutinMode.FULL

func _save_display_option(key: String, value: Variant) -> bool:
	var prefs := ConfigFile.new()
	if FileAccess.file_exists(EFFECTS_PATH) and prefs.load(EFFECTS_PATH) != OK:
		return false
	prefs.set_value("display", key, value)
	return prefs.save(EFFECTS_PATH) == OK

func set_cutin_mode(value: int) -> bool:
	if value not in CutinMode.values() or not _save_display_option("cutin_mode", value):
		return false
	cutin_mode = value
	return true

func read_pixel_world_mode() -> int:
	var prefs := ConfigFile.new()
	if FileAccess.file_exists(EFFECTS_PATH) and prefs.load(EFFECTS_PATH) == OK:
		var value: Variant = prefs.get_value("display", "pixel_world_mode", PixelWorldMode.PIXEL_1_5X)
		if value is int and value in PixelWorldMode.values():
			return value
	return PixelWorldMode.PIXEL_1_5X

func set_pixel_world_mode(value: int) -> bool:
	if value not in PixelWorldMode.values() or not _save_display_option("pixel_world_mode", value):
		return false
	pixel_world_mode = value
	return true

func cycle_pixel_world_mode() -> int:
	var next_mode: int = (pixel_world_mode + 1) % PixelWorldMode.size()
	set_pixel_world_mode(next_mode)
	return pixel_world_mode

func pixel_world_mode_label() -> String:
	match pixel_world_mode:
		PixelWorldMode.PIXEL_2X: return "复古像素 2×"
		PixelWorldMode.PIXEL_1_5X: return "细腻像素 1.5×"
		_: return "经典高清"

func set_low_flash(value: bool) -> bool:
	if not _save_display_option("low_flash", value):
		return false
	low_flash = value
	return true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	low_flash = read_low_flash()
	cutin_mode = read_cutin_mode()
	pixel_world_mode = read_pixel_world_mode()
	reset_new_game(false)
	_build_autosave_toast()

func _process(delta: float) -> void:
	var cur: Node = get_tree().current_scene
	if cur == null:
		return
	var sf: String = cur.scene_file_path
	if sf == "" or sf.begins_with("res://tools/"):
		return

	# Detect scene changes & auto-save on entering any non-title scene
	if sf == "res://scenes/title/title_screen.tscn":
		if sf != _last_tracked_scene:
			prologue_replay_only = false
			# Starting or continuing marks the session before the title fade.
			# Clear it on arrival only, never on subsequent frames.
			_session_started = false
		_last_tracked_scene = sf
		_autosave_timer = 0.0
		return
	if prologue_replay_only:
		_last_tracked_scene = sf
		_autosave_timer = 0.0
		return
	if sf != _last_tracked_scene:
		_last_tracked_scene = sf
		# Place the party before a checkpoint at the default spawn can trigger.
		_apply_saved_hero_pos_if_needed()
		if not sf.ends_with("m0_border_bridge.tscn"):
			_session_started = true
			if _is_safe_resume_scene(sf):
				current_scene = sf
			call_deferred("auto_save", "切换场景", _is_safe_resume_scene(sf))
		_autosave_timer = 0.0

	# Periodic background auto-save during active gameplay
	if autosave_enabled and _session_started:
		_autosave_timer += delta
		if _autosave_timer >= AUTOSAVE_INTERVAL_SEC:
			_autosave_timer = 0.0
			auto_save("定时自动存档")

func _is_safe_resume_scene(sf: String) -> bool:
	return sf in [
		"res://scenes/world/m0_border_bridge.tscn",
		"res://scenes/world/act1_red_iron_town.tscn",
		"res://scenes/world/act1_red_iron_depths.tscn",
		"res://scenes/world/act2_frostlake_village.tscn",
		"res://scenes/world/act2_frostlake_underbridge.tscn",
		"res://scenes/world/act_wilderness_frontier.tscn",
		"res://scenes/world/act_rift_bell_gallery.tscn",
	]

func get_safe_resume_scene() -> String:
	# Older saves may point at Kain's arena even after the rewards were paid.
	if current_scene.ends_with("act1_furnace_boss.tscn") and flags.get("act1_boss_cleared", false):
		return "res://scenes/world/act2_frostlake_village.tscn"
	if current_scene.ends_with("m0_border_bridge.tscn") and flags.get("prologue_won",false):
		return "res://scenes/world/act1_red_iron_town.tscn"
	if _is_safe_resume_scene(current_scene) and ResourceLoader.exists(current_scene):
		return current_scene
	if current_scene.contains("frostlake"):
		return "res://scenes/world/act2_frostlake_village.tscn"
	if current_scene.contains("wilderness"):
		return "res://scenes/world/act_wilderness_frontier.tscn"
	if current_scene.contains("act1"):
		return "res://scenes/world/act1_red_iron_town.tscn"
	return "res://scenes/world/m0_border_bridge.tscn"

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if autosave_enabled and _session_started:
			_write_save_file(AUTOSAVE_PATH, "退出自动存档", false)

func mark_session_started() -> void:
	_session_started = true

func _build_autosave_toast() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 40
	add_child(_toast_layer)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -181
	_toast_panel.offset_right = 181
	_toast_panel.offset_top = 18
	_toast_panel.offset_bottom = 65
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.05, 0.10, 0.88)
	st.border_color = Color(0.95, 0.80, 0.44, 0.84)
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	_toast_panel.add_theme_stylebox_override("panel", st)
	_toast_panel.visible = false
	_toast_layer.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	_toast_lbl.add_theme_font_size_override("font_size", 22)
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_toast_lbl.add_theme_font_override("font", load("res://assets/fonts/classical_serif.tres") as Font)
	_toast_panel.add_child(_toast_lbl)

func route_save_notice(in_folio: bool) -> void:
	_toast_layer.visible = not in_folio
	if in_folio:
		save_notice_changed.emit(_toast_lbl.text if _toast_panel.visible else "")

func _show_autosave_toast(msg: String) -> void:
	if _toast_panel == null or not is_instance_valid(_toast_panel):
		return
	if _toast_tween != null:
		_toast_tween.kill()
	if MobileTouchOverlay.mobile_active:
		_toast_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_toast_panel.position = Vector2(MobileTouchOverlay._pad_left, 133)
		# Keep the compact badge for quick saves. Checkpoints also need room
		# for the recovery result, including the final save confirmation.
		var safe_width := get_viewport().get_visible_rect().size.x-MobileTouchOverlay._pad_left-MobileTouchOverlay._pad_right
		var font := _toast_lbl.get_theme_font("font")
		var measured := font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,_toast_lbl.get_theme_font_size("font_size"))
		var panel_margin := _toast_panel.get_theme_stylebox("panel").get_minimum_size().x
		var desired := maxf(265.,ceilf(measured.x+panel_margin+16.))
		_toast_panel.size = Vector2(minf(desired,maxf(1.,safe_width*.60)),46.)
		_toast_lbl.clip_text = true
		_toast_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_toast_panel.offset_left = -181
		_toast_panel.offset_right = 181
		_toast_panel.offset_top = 18
		_toast_panel.offset_bottom = 65
		_toast_lbl.clip_text = false
	_toast_lbl.text = msg
	save_notice_changed.emit(msg)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.20)
	_toast_tween.tween_interval(1.65)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_toast_panel.hide)
	_toast_tween.tween_callback(save_notice_changed.emit.bind(""))

func _live_hero_position() -> Array:
	var cur := get_tree().current_scene
	if cur == null:
		return []
	# Wilderness combat resumes at the same altar or encounter, even if a
	# periodic or background save replaces the pre-battle snapshot.
	if cur.scene_file_path.ends_with("act_wilderness_battle.tscn") and current_scene.ends_with("act_wilderness_frontier.tscn"):
		var point := WildernessFrontierBuilder.safe_landing(wilderness_return_pos)
		return [point.x,point.y,point.z]
	if cur.scene_file_path.ends_with("act2_frostlake_battle.tscn") and current_scene==battle_return_scene and battle_return_entry=="sanctuary":
		return [9.8,.45,.4]
	if cur.scene_file_path.ends_with("act1_red_iron_mine.tscn") or cur.scene_file_path.ends_with("act1_furnace_boss.tscn"):
		if current_scene == battle_return_scene and battle_return_scene.ends_with("act1_red_iron_depths.tscn") and RedIronDepthsBuilder.ENTRY_POSITIONS.has(battle_return_entry):
			var landing: Vector3 = RedIronDepthsBuilder.ENTRY_POSITIONS[battle_return_entry]
			return [landing.x, landing.y, landing.z]
		return []
	if not _is_safe_resume_scene(cur.scene_file_path):
		return []
	if cur.scene_file_path == _resume_position_scene:
		return [saved_hero_pos.x, saved_hero_pos.y, saved_hero_pos.z]
	var hero := cur.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	if not hero: return []
	if cur.scene_file_path.ends_with("m0_border_bridge.tscn"):
		if flags.get("prologue_won",false): return []
		if hero.in_tactics: return [-5.33,0,.15]
	var pos:=hero.global_position
	return [pos.x,pos.y,pos.z]

func _apply_saved_hero_pos_if_needed() -> void:
	if _resume_position_scene.is_empty(): return
	var target:=_resume_position_scene
	_resume_position_scene=""
	var cur:=get_tree().current_scene
	if cur==null or cur.scene_file_path!=target or interior_id!="" or not _is_safe_resume_scene(target):
		return
	var hero: Hd2dHeroController = cur.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	if hero != null:
		var bx: Vector2 = hero.bridge_bounds_x
		var bz: Vector2 = hero.bridge_bounds_z
		var point := Vector3(
			clampf(saved_hero_pos.x, bx.x + 0.5, bx.y - 0.5),
			0.0,
			clampf(saved_hero_pos.z, bz.x + 0.5, bz.y - 0.5)
		)
		if cur.scene_file_path.ends_with("act1_red_iron_town.tscn") and flags.get("prologue_won",false) and not flags.get("town_arrived",false):
			point=Vector3(0,0,2)
		if cur.scene_file_path.ends_with("act_wilderness_frontier.tscn"):
			point = WildernessFrontierBuilder.safe_landing(point)
		elif cur.scene_file_path.ends_with("act1_red_iron_depths.tscn"):
			point = RedIronDepthsBuilder.safe_landing(point)
		elif cur.scene_file_path.ends_with("act2_frostlake_underbridge.tscn"):
			point = FrostlakeUnderbridgeBuilder.safe_landing(point)
		elif cur.scene_file_path.ends_with("act_rift_bell_gallery.tscn"):
			point = RiftBellGalleryBuilder.safe_landing(point)
		elif cur.scene_file_path.ends_with("m0_border_bridge.tscn"):
			if not flags.get("prologue_guard_examined",false): point.x=maxf(point.x,-2.1)
		hero.travel_to_landmark(point)

## A self-contained party for the local demo's second title-screen entry.
func enter_trial_session() -> void:
	reset_new_game(false)
	trial_session=true
	pending_prologue_intro=false
	prologue_replay_only=false
	_session_started=true
	if not load_game():
		for id: String in party:
			party[id].recruited=true
			party[id].level=4
			party[id].cur_hp=get_hero_max_hp(id)
		for key: String in ["prologue_won","baldo_met","mine_cleared","act1_boss_cleared","luna_met","act2_frostlake_cleared"]:
			flags[key]=true
	current_scene="res://scenes/world/act_wilderness_frontier.tscn"

func reset_new_game(save_after: bool = false) -> void:
	returning_by_lift = false
	trial_session=false
	returning_to_rift=false
	wilderness_encounter_mode="mob"
	gold = 240
	current_scene = "res://scenes/world/m0_border_bridge.tscn"
	interior_id = ""
	_resume_position_scene = ""
	depths_entry_point = "lift"
	battle_return_scene = ""
	battle_return_entry = ""
	last_manual_save_time = ""
	depths_state = _default_depths_state()
	dragon_pact_level = 0
	materials = {
		"star_iron": 2,
		"dragon_scale": 0,
		"frost_core": 0,
	}
	bag_items = {
		"stardew_vial": 3,
		"starlight_tea": 2,
		"forge_roast": 1,
		"starberry": 2,
		"astral_compass": 1,
	}
	flags = {
		"prologue_won": false,
		"baldo_met": false,
		"mine_cleared": false,
		"act1_boss_cleared": false,
		"luna_met": false,
		"act2_frostlake_cleared": false,
	}
	quests = {
		"mq_mine": {
			"type": "main",
			"title": "主线 · 封锁的红铁矿道",
			"desc": "向西侧熔炉旁的巴尔多打听消息，沿铁轨向东乘升降机，营救下层矿道的工人。",
			"status": "active",
			"reward_gold": 350,
			"reward_exp": 260,
		},
		"mq_boss": {
			"type": "main",
			"title": "主线 · 熔炉深处的猎星队长",
			"desc": "从红铁镇广场的升降机深入熔炉核心，追上猎星队长凯恩。",
			"status": "available",
			"reward_gold": 600,
			"reward_exp": 420,
		},
		"mq_frostlake": {
			"type": "main",
			"title": "第二章主线 · 霜冻之湖的守林人",
			"desc": "抵达极光笼罩的霜冻之湖，与苍风游侠【露娜】会合，击退冰面上的星蚀冰灵。",
			"status": "available",
			"reward_gold": 520,
			"reward_exp": 380,
		},
		"sq_valve": {
			"type": "side",
			"title": "支线 · 遗落的黄铜气压阀",
			"desc": "帮蒸汽工匠加雷斯在西侧铁匠铺木箱旁找回掉落的黄铜气压阀。",
			"status": "available",
			"reward_gold": 150,
			"reward_exp": 80,
		},
		"sq_berry": {
			"type": "side",
			"title": "支线 · 余烬炖汤的星莓",
			"desc": "替旅店老板娘玛莎在广场西南花丛采摘一篮新鲜的霜露星莓。",
			"status": "available",
			"reward_gold": 120,
			"reward_exp": 60,
		},
		"sq_spy": {
			"type": "side",
			"title": "支线 · 王都密探的密函",
			"desc": "替铁腕统帅瓦格纳在东侧旅店木桶后搜出王都密探藏匿的蜡封密函。",
			"status": "available",
			"reward_gold": 220,
			"reward_exp": 120,
		},
	}
	owned_equipment = [
		"wpn_star_blade", "wpn_red_iron_blade", "wpn_sky_staff", "wpn_thunder_staff",
		"wpn_ember_lantern", "wpn_baldo_hammer", "wpn_frost_bow",
		"arm_traveler_leather", "arm_red_iron_mail", "arm_starweave_robe", "arm_ember_cloak", "arm_forge_plate",
		"rel_border_charm", "rel_morningstar_crest", "rel_stardew_flask", "rel_forge_mirror", "rel_gale_feather",
	]
	party = {
		"ash": {
			"id": "ash",
			"name": "艾什",
			"role": "碎星剑士",
			"sword_path": "star",
			"recruited": true,
			"level": 1,
			"exp": 0,
			"base_hp": 62,
			"base_atk": 12,
			"base_def": 6,
			"weapon_name": "碎星残剑",
			"weapon_icon": "res://assets/icons/warden_emberblade.webp",
			"weapon_level": 0,
			"relic_name": "边境护符",
			"equipped": {"weapon": "wpn_star_blade", "armor": "arm_traveler_leather", "relic": "rel_border_charm"},
			"skill_desc": "碎星斩(击退) · 奥义：星陨断空斩",
		},
		"lyra": {
			"id": "lyra",
			"name": "莱拉",
			"role": "元素术师",
			"recruited": true,
			"level": 1,
			"exp": 0,
			"base_hp": 42,
			"base_atk": 9,
			"base_def": 4,
			"weapon_name": "苍穹星杖",
			"weapon_icon": "res://assets/icons/starlight_astrolabe.webp",
			"weapon_level": 0,
			"relic_name": "晨星纹章",
			"equipped": {"weapon": "wpn_sky_staff", "armor": "arm_starweave_robe", "relic": "rel_morningstar_crest"},
			"skill_desc": "苍雷术(远程) · 奥义：天穹极雷葬",
		},
		"mia": {
			"id": "mia",
			"name": "米娅",
			"role": "星光咏者",
			"recruited": true,
			"level": 1,
			"exp": 0,
			"base_hp": 40,
			"base_atk": 6,
			"base_def": 4,
			"weapon_name": "余烬星灯",
			"weapon_icon": "res://assets/icons/relic_star_lantern_charm.webp",
			"weapon_level": 0,
			"relic_name": "星露吊坠",
			"equipped": {"weapon": "wpn_ember_lantern", "armor": "arm_ember_cloak", "relic": "rel_stardew_flask"},
			"skill_desc": "星光愈合 · 奥义：星穹圣光降临",
		},
		"baldo": {
			"id": "baldo",
			"name": "巴尔多",
			"role": "重装锻造盾卫",
			"recruited": false,
			"level": 2,
			"exp": 0,
			"base_hp": 76,
			"base_atk": 10,
			"base_def": 9,
			"weapon_name": "红铁战锤",
			"weapon_icon": "res://assets/icons/bram_warhammer.webp",
			"weapon_level": 0,
			"relic_name": "熔炉护心镜",
			"equipped": {"weapon": "wpn_baldo_hammer", "armor": "arm_forge_plate", "relic": ""},
			"skill_desc": "裂地重锤(击退) · 奥义：熔岩锻魂破",
		},
		"luna": {
			"id": "luna",
			"name": "露娜",
			"role": "苍风游侠",
			"recruited": false,
			"level": 3,
			"exp": 0,
			"base_hp": 52,
			"base_atk": 11,
			"base_def": 5,
			"weapon_name": "霜林苍弓",
			"weapon_icon": "res://assets/icons/skill_lyra_bolt.webp",
			"weapon_level": 0,
			"relic_name": "雪鸮羽坠",
			"equipped": {"weapon": "wpn_frost_bow", "armor": "", "relic": "rel_gale_feather"},
			"skill_desc": "贯霜长箭(远程狙击) · 奥义：苍风雪鸮星雨",
		},
	}
	if save_after:
		_session_started = true
		# Starting another journey must not overwrite the player's stone save.
		_write_save_file(AUTOSAVE_PATH, "新的远征", false)

func get_quest_status(qid: String) -> String:
	if not quests.has(qid):
		return "available"
	return str(quests[qid].get("status", "available"))

func set_quest_status(qid: String, new_status: String) -> void:
	if quests.has(qid):
		quests[qid]["status"] = new_status
		auto_save("任务进度")

func complete_side_quest(qid: String) -> Array[String]:
	if not quests.has(qid):
		return []
	if str(quests[qid]["status"]) == "completed":
		return []
	quests[qid]["status"] = "completed"
	var g: int = int(quests[qid].get("reward_gold", 100))
	var e: int = int(quests[qid].get("reward_exp", 50))
	return grant_battle_rewards(e, g, false)

func get_hero_equipped_id(hero_id: String, slot: String) -> String:
	if not party.has(hero_id):
		return ""
	var eq: Dictionary = party[hero_id].get("equipped", {}) as Dictionary
	return str(eq.get(slot, ""))

func get_equipment_owner(equip_id: String) -> String:
	for hid: String in party.keys():
		var eq: Dictionary = party[hid].get("equipped", {}) as Dictionary
		for slot: String in eq.keys():
			if str(eq[slot]) == equip_id:
				return hid
	return ""

func _get_equip_stat_sum(hero_id: String, stat_key: String) -> int:
	if not party.has(hero_id):
		return 0
	var eq: Dictionary = party[hero_id].get("equipped", {}) as Dictionary
	var total: int = 0
	for slot: String in ["weapon", "armor", "relic"]:
		var eid: String = str(eq.get(slot, ""))
		if eid != "" and EQUIPMENT_CATALOG.has(eid):
			total += int((EQUIPMENT_CATALOG[eid] as Dictionary).get(stat_key, 0))
	return total

# The tag exists once. Turning it over keeps the wearer's identity, including
# a deliberately empty slot. Older saves acquire it through the same cart.
func shift_tag() -> String:
	for id: String in SHIFT_FACES:
		if id in owned_equipment: return id
	return ""

func turn_shift_tag(id: String) -> bool:
	if trial_session or not flags.get("mine_cleared", false) or id not in SHIFT_FACES:
		return false
	var previous := shift_tag()
	if previous == id: return false
	var wearer := ""
	if previous.is_empty():
		if party.get("baldo",{}).get("recruited",false) and get_hero_equipped_id("baldo","relic").is_empty():
			wearer = "baldo"
		owned_equipment.append(id)
	else:
		wearer = get_equipment_owner(previous)
		owned_equipment[owned_equipment.find(previous)] = id
	if not wearer.is_empty():
		party[wearer].equipped.relic = id
		_sync_hero_equip_labels(wearer)
	auto_save("红铁镇 · 归班牌", true)
	return true

func equip_item(hero_id: String, equip_id: String) -> String:
	if equip_id == "rel_tenth_light" and equip_id not in owned_equipment:
		return "先替梅婶挂好第十盏灯"
	if equip_id in SHIFT_FACES and equip_id not in owned_equipment:
		return "请先在西炉的矿车旁翻面"
	if not party.has(hero_id) or not EQUIPMENT_CATALOG.has(equip_id):
		return "无法装备该物品"
	var meta: Dictionary = EQUIPMENT_CATALOG[equip_id] as Dictionary
	var slot: String = str(meta.get("slot", "weapon"))
	var prev_owner: String = get_equipment_owner(equip_id)
	if prev_owner != "" and prev_owner != hero_id:
		var peq: Dictionary = party[prev_owner].get("equipped", {}) as Dictionary
		peq[slot] = ""
		party[prev_owner]["equipped"] = peq
		_sync_hero_equip_labels(prev_owner)
	var eq: Dictionary = party[hero_id].get("equipped", {}) as Dictionary
	eq[slot] = equip_id
	party[hero_id]["equipped"] = eq
	_sync_hero_equip_labels(hero_id)
	auto_save("更换装备")
	return "✓ " + str(party[hero_id]["name"]) + " 已装备【" + str(meta["name"]) + "】！"

func unequip_slot(hero_id: String, slot: String) -> String:
	if not party.has(hero_id):
		return ""
	var eq: Dictionary = party[hero_id].get("equipped", {}) as Dictionary
	var old_id: String = str(eq.get(slot, ""))
	if old_id == "":
		return "该栏位未装备物品"
	eq[slot] = ""
	party[hero_id]["equipped"] = eq
	_sync_hero_equip_labels(hero_id)
	auto_save("卸下装备")
	return "已卸下【" + str(EQUIPMENT_CATALOG.get(old_id, {}).get("name", old_id)) + "】"

func _sync_hero_equip_labels(hero_id: String) -> void:
	if not party.has(hero_id):
		return
	var eq: Dictionary = party[hero_id].get("equipped", {}) as Dictionary
	var wid: String = str(eq.get("weapon", ""))
	var rid: String = str(eq.get("relic", ""))
	party[hero_id]["weapon_name"] = str(EQUIPMENT_CATALOG[wid]["name"]) if (wid != "" and EQUIPMENT_CATALOG.has(wid)) else "未装备"
	party[hero_id]["relic_name"] = str(EQUIPMENT_CATALOG[rid]["name"]) if (rid != "" and EQUIPMENT_CATALOG.has(rid)) else "未装备"

func get_hero_max_hp(id: String) -> int:
	if not party.has(id):
		return 50
	var h: Dictionary = party[id]
	var lv: int = int(h["level"])
	var wlv: int = int(h["weapon_level"])
	return int(h["base_hp"]) + (lv - 1) * 8 + wlv * 8 + _get_equip_stat_sum(id, "hp")

func get_hero_atk(id: String) -> int:
	if not party.has(id):
		return 12
	var h: Dictionary = party[id]
	var lv: int = int(h["level"])
	var wlv: int = int(h["weapon_level"])
	return int(h["base_atk"]) + (lv - 1) * 3 + wlv * 4 + _get_equip_stat_sum(id, "atk")

func get_hero_def(id: String) -> int:
	if not party.has(id):
		return 4
	var h: Dictionary = party[id]
	var lv: int = int(h["level"])
	return int(h.get("base_def", 5)) + (lv - 1) * 2 + _get_equip_stat_sum(id, "def")

func get_hero_spd(id: String) -> int:
	if not party.has(id):
		return 10
	var base_map: Dictionary = {"ash": 13, "lyra": 12, "mia": 11, "baldo": 8, "luna": 16}
	var lv: int = int(party[id]["level"])
	return int(base_map.get(id, 10)) + (lv - 1) + _get_equip_stat_sum(id, "spd")

func get_hero_crit(id: String) -> int:
	if not party.has(id):
		return 8
	var base_map: Dictionary = {"ash": 12, "lyra": 10, "mia": 6, "baldo": 6, "luna": 16}
	var lv: int = int(party[id]["level"])
	return clampi(int(base_map.get(id, 8)) + (lv - 1) + _get_equip_stat_sum(id, "crit"), 0, 95)

func get_hero_power(id: String) -> int:
	if not party.has(id):
		return 0
	return get_hero_max_hp(id) + get_hero_atk(id) * 4 + get_hero_def(id) * 3 + get_hero_spd(id) * 2 + get_hero_crit(id)

func preview_equip_delta(hero_id: String, equip_id: String) -> Dictionary:
	var zero: Dictionary = {"hp": 0, "atk": 0, "def": 0, "spd": 0, "crit": 0, "power": 0}
	if not party.has(hero_id) or not EQUIPMENT_CATALOG.has(equip_id):
		return zero
	var next_meta: Dictionary = EQUIPMENT_CATALOG[equip_id] as Dictionary
	var slot: String = str(next_meta.get("slot", "weapon"))
	var cur_id: String = get_hero_equipped_id(hero_id, slot)
	if cur_id == equip_id:
		return zero
	var cur_meta: Dictionary = EQUIPMENT_CATALOG.get(cur_id, {}) as Dictionary
	var d_hp: int = int(next_meta.get("hp", 0)) - int(cur_meta.get("hp", 0))
	var d_atk: int = int(next_meta.get("atk", 0)) - int(cur_meta.get("atk", 0))
	var d_def: int = int(next_meta.get("def", 0)) - int(cur_meta.get("def", 0))
	var d_spd: int = int(next_meta.get("spd", 0)) - int(cur_meta.get("spd", 0))
	var d_crit: int = int(next_meta.get("crit", 0)) - int(cur_meta.get("crit", 0))
	var d_pow: int = d_hp + d_atk * 4 + d_def * 3 + d_spd * 2 + d_crit
	return {"hp": d_hp, "atk": d_atk, "def": d_def, "spd": d_spd, "crit": d_crit, "power": d_pow}

func auto_equip_best(hero_id: String) -> String:
	if not party.has(hero_id):
		return "无法自动配装"
	var changed: int = 0
	for slot: String in ["weapon", "armor", "relic"]:
		var cur_id: String = get_hero_equipped_id(hero_id, slot)
		var best_id: String = cur_id
		var best_score: int = -9999
		if cur_id != "" and EQUIPMENT_CATALOG.has(cur_id):
			var cm: Dictionary = EQUIPMENT_CATALOG[cur_id] as Dictionary
			best_score = int(cm.get("hp", 0)) + int(cm.get("atk", 0)) * 4 + int(cm.get("def", 0)) * 3 + int(cm.get("spd", 0)) * 2 + int(cm.get("crit", 0))
		for eid: String in owned_equipment:
			var m: Dictionary = EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
			if m.is_empty() or str(m.get("slot", "")) != slot:
				continue
			var owner: String = get_equipment_owner(eid)
			if owner != "" and owner != hero_id:
				continue
			var sc: int = int(m.get("hp", 0)) + int(m.get("atk", 0)) * 4 + int(m.get("def", 0)) * 3 + int(m.get("spd", 0)) * 2 + int(m.get("crit", 0))
			if sc > best_score:
				best_score = sc
				best_id = eid
		if best_id != "" and best_id != cur_id:
			equip_item(hero_id, best_id)
			changed += 1
	if changed == 0:
		return "✓ " + str(party[hero_id]["name"]) + " 当前已是空闲军械库中的最优配装！"
	return "★ 已为 " + str(party[hero_id]["name"]) + " 自动换装 " + str(changed) + " 件高阶装备！"

func get_hero_skills(id: String) -> Array[Dictionary]:
	const Paths := preload("res://scripts/SkillPaths.gd")
	match id:
		"ash":
			return [
				Paths.equipped(id),
				{"name": "星陨断空斩", "cost": "3◆ 奥义", "icon": "res://assets/icons/skill_ash_meteor.webp", "desc": "跃空陨落重劈，主目标与周围溅射"},
			]
		"lyra":
			return [
				Paths.equipped(id),
				{"name": "天穹极雷葬", "cost": "3◆ 奥义", "icon": "res://assets/icons/spell_chain_lightning.webp", "desc": "召唤星穹落雷轰击全体敌军"},
			]
		"mia":
			return [
				Paths.equipped(id),
				{"name": "星穹圣光降临", "cost": "3◆ 奥义", "icon": "res://assets/icons/skill_sera_sanctuary.webp", "desc": "为全体在场队友恢复生命，并各回复 1 SP。冰湖可恢复 48 点生命。"},
			]
		"baldo":
			return [
				Paths.equipped(id),
				{"name": "熔岩锻魂破", "cost": "3◆ 奥义", "icon": "res://assets/icons/skill_bram_quake.webp", "desc": "以最近的敌人为中心，重击周围 2 格内的敌人并尝试击退。"},
			]
		"luna":
			return [
				Paths.equipped(id),
				{"name": "苍风雪鸮星雨", "cost": "3◆ 奥义", "icon": "res://assets/icons/skill_kael_rain.webp", "desc": "霜羽从高处落下，逐个命中全场敌人。在冰湖可引发碎冰。"},
			]
	return []

func get_forge_cost(id: String) -> int:
	if not party.has(id):
		return 999
	var wlv: int = int(party[id]["weapon_level"])
	return 100 + wlv * 80

func get_forge_iron_plan(id: String) -> Dictionary:
	var full_gold: int = get_forge_cost(id)
	if not party.has(id):
		return {"full_gold": full_gold, "iron_use": 0, "gold_cost": full_gold, "discount": 0}
	var wlv: int = int(party[id]["weapon_level"])
	var max_iron: int = 1 if wlv < 2 else 2
	var iron_use: int = mini(get_item_count("star_iron"), max_iron)
	var discount: int = iron_use * 50
	var gold_cost: int = maxi(0, full_gold - discount)
	return {"full_gold": full_gold, "iron_use": iron_use, "gold_cost": gold_cost, "discount": discount}

func forge_upgrade_weapon(id: String, use_iron: bool = false) -> bool:
	if not party.has(id):
		return false
	var wlv: int = int(party[id]["weapon_level"])
	if wlv >= 5:
		return false
	var cost: int = get_forge_cost(id)
	var iron_need: int = 0
	if use_iron:
		var plan := get_forge_iron_plan(id)
		cost = int(plan.gold_cost)
		iron_need = int(plan.iron_use)
		if iron_need <= 0:
			return false
	if gold < cost or get_item_count("star_iron") < iron_need:
		return false
	gold -= cost
	if iron_need > 0:
		set_item_count("star_iron", get_item_count("star_iron") - iron_need)
	party[id]["weapon_level"] = wlv + 1
	auto_save("星铁锻造" if iron_need > 0 else "武器锻造", true)
	return true

func craft_ward_relic(relic_id: String) -> Dictionary:
	if relic_id in owned_equipment:
		return {"ok": false, "message": "已锻造过这枚护符（唯一饰品）"}
	var recipe := {}
	match relic_id:
		"rel_molten_ward":
			recipe = {"molten_core": 1, "star_iron": 2}
		"rel_frost_ward":
			recipe = {"frost_core": 2, "star_iron": 2}
		_:
			return {"ok": false, "message": "未知的护符配方"}
	for mat_id: String in recipe.keys():
		if get_item_count(mat_id) < int(recipe[mat_id]):
			var mname: String = str(ITEM_CATALOG.get(mat_id, {}).get("name", mat_id))
			return {"ok": false, "message": "材料不足：需要 %s ×%d" % [mname, int(recipe[mat_id])]}
	for mat_id: String in recipe.keys():
		set_item_count(mat_id, get_item_count(mat_id) - int(recipe[mat_id]))
	owned_equipment.append(relic_id)
	var rname: String = str(EQUIPMENT_CATALOG[relic_id]["name"])
	auto_save("锻造护符 · " + rname, true)
	return {"ok": true, "message": "✦ 锻造完成：【%s】已存入军械库饰品栏！" % rname}

func _default_depths_state() -> Dictionary:
	return {
		"run_id": 1,
		"visited": false,
		"fork_seen": false,
		"pipe_answered": false,
		"rescue_entry": "",
		"bridge_lowered": false,
		"pump_drained": false,
		"vent_ladder_dropped": false,
		"tom_mark_seen": false,
		"tool_chest_opened": false,
		"patrol_diverted": false,
		"lights_cut": false,
		"roster_read": false,
		"shop_dry": false,
		"seam_dry": false,
		"fitter_safe": false,
		"harvested_nodes": [],
		"active_run_tag": "explore",
		"rail_stage": 0,
		"ore_cargo": 0,
		"patrol_mastery": false,
		"frost_run_id": 1,
		"frost_visited": false,
		"frost_lantern_lit": false,
		"frost_sluice_lowered": false,
		"frost_shortcut_open": false,
		"frost_choice": "",
		"frost_ridge_open": false,
		"frost_rubbing": false,
		"frost_cache_opened": false,
		"frost_harvested_nodes": [],
		"rift_run_id": 1,
		"rift_visited": false,
		"rift_catwalk_linked": false,
		"rift_secret_note_found": false,
		"rift_bell_cache_opened": false,
		"rift_harvested_nodes": [],
	}

func ensure_depths_state() -> Dictionary:
	if depths_state.is_empty():
		depths_state = _default_depths_state()
	var defaults := _default_depths_state()
	for k: String in defaults.keys():
		if not depths_state.has(k):
			depths_state[k] = defaults[k]
	for arr_key: String in ["harvested_nodes", "frost_harvested_nodes", "rift_harvested_nodes"]:
		if typeof(depths_state[arr_key]) != TYPE_ARRAY:
			depths_state[arr_key] = []
	return depths_state

func begin_depths_run(entry: String = "lift", run_tag: String = "explore", reset_run: bool = true) -> void:
	var st := ensure_depths_state()
	depths_entry_point = entry
	st["visited"] = true
	if reset_run:
		st["run_id"] = int(st.get("run_id", 1)) + 1
		st["harvested_nodes"] = []
		st.patrol_mastery = st.patrol_mastery or st.patrol_diverted or st.lights_cut
		st["patrol_diverted"] = false
		st["lights_cut"] = false
		st["rescue_entry"] = ""
		st["active_run_tag"] = run_tag
		st.rail_stage = 0
		st.ore_cargo = 0

func rescue_entries() -> Array[String]:
	var st := ensure_depths_state()
	var options: Array[String] = []
	if st.patrol_diverted or st.lights_cut:
		options.append("north")
	if st.pump_drained:
		options.append("south")
	if options.is_empty():
		options.append("center")
	return options

func rescue_entry() -> String:
	var options := rescue_entries()
	var selected := str(depths_state.rescue_entry)
	return selected if selected in options else options[0]

func has_harvested_depths_node(node_id: String) -> bool:
	var st := ensure_depths_state()
	return node_id in (st["harvested_nodes"] as Array)

func harvest_depths_node(node_id: String, gains: Dictionary) -> String:
	var st := ensure_depths_state()
	var harvested: Array = st["harvested_nodes"] as Array
	if node_id in harvested:
		return ""
	harvested.append(node_id)
	st["harvested_nodes"] = harvested
	var parts: Array[String] = []
	for k: String in gains.keys():
		var amt: int = int(gains[k])
		if amt <= 0:
			continue
		set_item_count(k, get_item_count(k) + amt)
		parts.append(str(ITEM_CATALOG.get(k, {}).get("name", k)) + "×" + str(amt))
	auto_save("矿脉采集", true)
	return "、".join(parts)

func queue_pier_arrival(after_retreat := false) -> void:
	# Use the same placement path as a loaded game, before the arrival save.
	_resume_position_scene = "res://scenes/world/act2_frostlake_village.tscn"
	saved_hero_pos = Vector3(11.5,0,-6.65) if after_retreat else Vector3(11.4,0,-1.36)

func begin_frost_underbridge_run(entry: String = "stairs", reset_run: bool = true) -> void:
	var st := ensure_depths_state()
	depths_entry_point = entry
	st["frost_visited"] = true
	if bool(flags.get("causeway_lit", false)):
		st["frost_lantern_lit"] = true
	if reset_run:
		st["frost_run_id"] = int(st.get("frost_run_id", 1)) + 1
		st["frost_harvested_nodes"] = []

func has_harvested_frost_node(node_id: String) -> bool:
	var st := ensure_depths_state()
	return node_id in (st["frost_harvested_nodes"] as Array)

func harvest_frost_node(node_id: String, gains: Dictionary) -> String:
	var st := ensure_depths_state()
	var harvested: Array = st["frost_harvested_nodes"] as Array
	if node_id in harvested:
		return ""
	harvested.append(node_id)
	st["frost_harvested_nodes"] = harvested
	var parts: Array[String] = []
	for k: String in gains.keys():
		var amt: int = int(gains[k])
		if amt <= 0:
			continue
		set_item_count(k, get_item_count(k) + amt)
		parts.append(str(ITEM_CATALOG.get(k, {}).get("name", k)) + "×" + str(amt))
	auto_save("冰洞采晶", true)
	return "、".join(parts)

func begin_rift_bell_run(entry: String = "ladder", reset_run: bool = true) -> void:
	var st := ensure_depths_state()
	depths_entry_point = entry
	st["rift_visited"] = true
	if reset_run:
		st["rift_run_id"] = int(st.get("rift_run_id", 1)) + 1
		st["rift_harvested_nodes"] = []

func has_harvested_rift_node(node_id: String) -> bool:
	var st := ensure_depths_state()
	return node_id in (st["rift_harvested_nodes"] as Array)

func harvest_rift_node(node_id: String, gains: Dictionary) -> String:
	var st := ensure_depths_state()
	var harvested: Array = st["rift_harvested_nodes"] as Array
	if node_id in harvested:
		return ""
	harvested.append(node_id)
	st["rift_harvested_nodes"] = harvested
	var parts: Array[String] = []
	for k: String in gains.keys():
		var amt: int = int(gains[k])
		if amt <= 0:
			continue
		set_item_count(k, get_item_count(k) + amt)
		parts.append(str(ITEM_CATALOG.get(k, {}).get("name", k)) + "×" + str(amt))
	auto_save("悬钟采鳞", true)
	return "、".join(parts)

func set_battle_return(scene_path: String, entry: String = "") -> void:
	battle_return_scene = scene_path
	battle_return_entry = entry

func clear_battle_return() -> void:
	battle_return_scene = ""
	battle_return_entry = ""

func has_hero_relic(hero_id: String, relic_id: String) -> bool:
	return get_hero_equipped_id(hero_id, "relic") == relic_id

func grant_battle_rewards(exp_gain: int, gold_gain: int, recruit_baldo: bool = false, recruit_luna: bool = false) -> Array[String]:
	gold += gold_gain
	if recruit_baldo and party.has("baldo"):
		party["baldo"]["recruited"] = true
		if quests.has("mq_mine"):
			quests["mq_mine"]["status"] = "completed"
		if quests.has("mq_boss") and str(quests["mq_boss"]["status"]) == "available":
			quests["mq_boss"]["status"] = "active"
	if recruit_luna and party.has("luna"):
		party["luna"]["recruited"] = true
		if quests.has("mq_frostlake"):
			quests["mq_frostlake"]["status"] = "completed"
	var level_ups: Array[String] = []
	for id: String in party.keys():
		var h: Dictionary = party[id]
		if not bool(h["recruited"]):
			continue
		h["exp"] = int(h["exp"]) + exp_gain
		while int(h["exp"]) >= int(h["level"]) * 120:
			h["exp"] = int(h["exp"]) - int(h["level"]) * 120
			h["level"] = int(h["level"]) + 1
			level_ups.append(str(h["name"]) + " Lv." + str(h["level"]))
	auto_save("战果结算",true)
	return level_ups

# Track the actual panel lifetime, including fade-out and scene removal.
func register_exploration_modal(panel: Control) -> void:
	panel.visibility_changed.connect(func() -> void:
		if panel.is_visible_in_tree():
			panel.add_to_group("exploration_modal")
		elif panel.is_in_group("exploration_modal"):
			panel.remove_from_group("exploration_modal")
	)

func exploration_blocked() -> bool:
	return get_tree().has_group("exploration_modal")

# R3 stored power and harvest together. Keep the first activation across battles.
func rift_powered(west: bool) -> bool:
	var id := "iron" if west else "scale"
	return flags.get("rift_aligned",false) or flags.get("rift_power_"+id,false) or flags.get("rift_vein_"+id,false)

func skiff_available() -> bool:
	return not trial_session and flags.get("lake_note_claimed",false) and party.get("luna",{}).get("recruited",false) and not flags.has("rift_skiff")

func pact_damage() -> int:
	return 38 + maxi(1,dragon_pact_level)*8 + (12 if flags.get("rift_beacon","")=="flare" else 0)

func pact_heal() -> int:
	return 40 if flags.get("rift_beacon","")=="lantern" else 25

func pact_description() -> String:
	return "敌阵 %d 伤害   ·   全队恢复 %d HP、1 SP，获得两轮龙威" % [pact_damage(),pact_heal()]

func rift_beacon_target() -> String:
	if not flags.get("rift_aligned",false): return ""
	return rift_shore()

# The echo panel can preview the coast before the three notes commit the seal.
func rift_shore() -> String:
	if not flags.get("wild_dragon_defeated",false) or flags.has("rift_beacon"):
		return ""
	match flags.get("rift_answer",""):
		"flare": return "vein_iron"
		"lantern": return "vein_scale"
	return ""

func rift_echo_effect() -> String:
	match rift_shore():
		"vein_iron": return "回西岛，点燃海岸的引航火"
		"vein_scale": return "回东岛，把灯借给迷航的渡船"
	return "试炼首轮封住晶卫护盾"

func get_active_objective() -> String:
	if current_scene.ends_with("act_rift_bell_gallery.tscn"):
		var dst := ensure_depths_state()
		if not bool(dst.get("rift_catwalk_linked", false)):
			return "北道避风或直过中桥   ·   转东绞轮"
		if not bool(dst.get("rift_secret_note_found", false)):
			return "东台向北进秘室   ·   找守钟人残页"
		return "南栈桥回西梯   ·   可回访挑战顺风渡桥"
	if current_scene.ends_with("act2_frostlake_underbridge.tscn"):
		var dst := ensure_depths_state()
		var scene := get_tree().current_scene
		var lead := scene.get_node_or_null("Party/HeroAsh") as Node3D if scene else null
		if lead and scene.scene_file_path==current_scene and lead.global_position.x>=6.4 and lead.global_position.z>=-2.8:
			if flags.get("act2_frostlake_cleared",false):
				return "沿桥向西采矿   ·   南侧浮梯返回渡口"
			return "北侧整备上湖   ·   南侧浮梯回村"
		if not bool(dst.get("frost_lantern_lit", false)) and not bool(flags.get("causeway_lit", false)):
			return "在西岸桥墩点亮水下航灯，照出水下旧路"
		if not bool(dst.get("frost_sluice_lowered", false)):
			return "向东去候船点   ·   可开水闸探冰洞"
		if str(dst.get("frost_choice", "")) == "":
			return "向东去候船点   ·   北侧冰洞有人求救"
		if dst.frost_choice=="treasure" and not dst.frost_rubbing:
			return "沿冰脊向东拓下旧钟冰纹" if dst.frost_ridge_open else "旧航图 · 冰洞东壁找铜标"
		return "回中岛向东 · 候船点整备后踏上冰湖"
	if current_scene.ends_with("act_wilderness_frontier.tscn"):
		if skiff_available():
			var hero:=get_tree().current_scene.get_node_or_null("Party/HeroAsh") as Node3D if get_tree().current_scene else null
			if hero and hero.global_position.z>3.35:return "北上祭坛   ·   可先在东栏陪露娜还船"
		if not rift_beacon_target().is_empty(): return rift_echo_effect()
		if flags.get("rift_aligned",false):
			if flags.has("rift_beacon") and not flags.has("ash_harbor_followup"):
				return "可回红铁镇找巴尔多打听灰烬港老锁匠，或再战古龙"
			return "再战古龙，收集晶鳞强化龙契" if flags.has("rift_beacon") else "北上回应古龙，首轮护盾已破"
		var west := rift_powered(true)
		var east := rift_powered(false)
		if west and east: return "回到中央星盘，奏出三响"
		if west or east: return "向东拨动冰晶仪" if west else "向西启动星铁绞轮"
		if flags.get("wild_dragon_defeated",false): return "启动两翼机关，接通海岸的灯"
		return "向北回应古龙，或调查两翼浮岛"
	if current_scene.ends_with("act1_red_iron_depths.tscn"):
		var dst := ensure_depths_state()
		if not bool(flags.get("mine_cleared", false)):
			if dst.bridge_lowered:
				return "过断桥，到西侧观察台救人"
			if dst.pump_drained:
				return "沿露出的旧轨向西，去双笼观察台"
			if dst.patrol_diverted or dst.lights_cut:
				return "沿栈桥向西，在尽头下坡救人"
			return "去双笼救人   ·   北走栈桥，南开水阀"
		var assignment := preload("res://scripts/ShaftJobs.gd").objective(dst)
		if not assignment.is_empty():return assignment
		match dst.active_run_tag:
			"act1_ore_run": return "护送星铁号 · 去交班所西侧扳道"
			"act1_vent_swarm": return "清剿矿虫   ·   前往北侧通风井"
			"act1_colossus_bounty": return "讨伐巨像   ·   从交班所向西"
		if not bool(flags.get("act1_boss_cleared", false)):
			return "在交班所整备，向东挑战凯恩"
		if not dst.vent_ladder_dropped:
			return "北栈桥深处还有一架近道爬梯"
		if not dst.pump_drained or not dst.tool_chest_opened:
			return "调查南泵房里的工具箱"
		if not dst.fitter_safe:
			return "南泵房 · 去分流台放水，找工具间的维修工" if not dst.shop_dry else "南泵房 · 到金灯下接应维修工"
		if not dst.roster_read:
			return "从北栈桥爬上检修梁，查换班记录"
		if not dst.seam_dry:
			return "南泵房 · 在分流台抽干低位矿床"
		if not has_harvested_depths_node("caldera_vein"):
			return "交班所以西   ·   趁退潮采星陨铁"
		return "自由探索   ·   升降机可返回红铁镇"
	if bool(flags.get("act2_frostlake_cleared", false)):
		if current_scene.ends_with("act2_frostlake_village.tscn") and not flags.get("lake_note_claimed",false):
			return "露娜已入队   ·   听冰台上落了一封信"
		return "露娜已入队，可在行程中探索三境"
	if current_scene.ends_with("act2_frostlake_village.tscn"):
		if not flags.get("luna_met",false):return "去村东的湖岸找露娜"
		if not flags.has("lake_tone"):return "到东侧栈桥出发   ·   可先在听冰台调音"
		return "沿东侧栈桥走到尽头，踏上冰湖"

	if bool(flags.get("act1_boss_cleared", false)):
		return "在「行程」前往霜冻之湖，寻找露娜"
	if bool(flags.get("mine_cleared", false)):
		if shift_tag().is_empty():
			return "升降机直达交班所迎战凯恩 · 可先去西炉领归班牌"
		return "乘升降机前往红铁交班所整备，再入熔炉迎战凯恩"
	if bool(flags.get("baldo_met", false)):
		return "沿铁轨向东，乘升降机下三号井救人"
	if bool(flags.get("prologue_won", false)) or current_scene.ends_with("act1_red_iron_town.tscn"):
		return "到广场西侧的熔炉旁找巴尔多"
	if bool(flags.get("prologue_resonance_seen", false)):
		return "向西突围，护送米娅过桥"
	if bool(flags.get("prologue_guard_examined", false)):
		return "沿石栏向西，寻找渡口铜钟"
	return "查看西边石栏旁的伤兵"

func get_scene_label(scene_path: String = "") -> String:
	var target: String = scene_path if scene_path != "" else current_scene
	return str(SCENE_LABELS.get(target.get_file(), "艾瑟兰大陆"))

func has_save() -> bool:
	return FileAccess.file_exists(AUTOSAVE_PATH) or FileAccess.file_exists(SAVE_PATH)

func get_latest_save_summary() -> String:
	var latest_path: String = _pick_latest_save_path()
	if latest_path == "":
		return ""
	var raw: String = FileAccess.get_file_as_string(latest_path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var d: Dictionary = parsed as Dictionary
	var sc: String = str(d.get("current_scene", ""))
	var label: String = get_scene_label(sc)
	var tag: String = "自动" if latest_path == AUTOSAVE_PATH else "手动"
	return label + " · " + tag

func auto_save(reason: String = "自动存档", checkpoint := false) -> void:
	if not autosave_enabled or prologue_replay_only:
		return
	var now_ms: int = Time.get_ticks_msec()
	if not checkpoint and now_ms - _last_autosave_msec < int(AUTOSAVE_COOLDOWN_SEC * 1000.0):
		return
	_last_autosave_msec = now_ms
	_write_save_file(AUTOSAVE_PATH, reason, true)

func save_game() -> bool:
	var ok := _write_save_file(SAVE_PATH, "手动存档", false)
	if ok:
		var dt: Dictionary = Time.get_datetime_dict_from_system()
		last_manual_save_time = "%02d:%02d:%02d" % [int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]
	return ok

func save_manual_checkpoint(reason: String = "星辉石碑") -> Dictionary:
	var ok_manual := _write_save_file(SAVE_PATH, reason, false)
	var ok_auto := _write_save_file(AUTOSAVE_PATH, reason, true)
	var ok := ok_manual or ok_auto
	var t_str := last_autosave_time
	if ok:
		var dt: Dictionary = Time.get_datetime_dict_from_system()
		t_str = "%02d:%02d:%02d" % [int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]
		if ok_manual:
			last_manual_save_time = t_str
	return {"ok": ok, "time": t_str}

func save_pre_battle_snapshot(reason: String) -> bool:
	_last_autosave_msec = -99999
	return _write_save_file(AUTOSAVE_PATH, reason, false)

func restore_and_save_at_checkpoint(checkpoint_name: String = "星辉石碑") -> Dictionary:
	var hp_healed := 0
	var sp_healed := 0
	for id: String in party.keys():
		var h: Dictionary = party[id]
		if not bool(h.get("recruited", false)):
			continue
		var max_hp := get_hero_max_hp(id)
		var cur_hp := int(h.get("cur_hp", max_hp))
		var cur_sp := int(h.get("cur_sp", 4))
		hp_healed += maxi(0, max_hp - cur_hp)
		sp_healed += maxi(0, 4 - cur_sp)
		h["cur_hp"] = max_hp
		h["cur_sp"] = 4
	_last_autosave_msec = -99999
	var saved := save_manual_checkpoint(checkpoint_name)
	if bool(saved.ok):
		_show_autosave_toast(checkpoint_name + "  ·  全队回复并存档")
	return {
		"ok": bool(saved.ok),
		"hp_healed": hp_healed,
		"sp_healed": sp_healed,
		"time": str(saved.time),
	}

func restore_full_party_status(checkpoint_name: String = "星辉检查点") -> void:
	for id: String in party.keys():
		var h: Dictionary = party[id]
		h["cur_hp"] = get_hero_max_hp(id)
		h["cur_sp"] = 4
	# Explicit checkpoint restores must save even when the periodic timer is off.
	_last_autosave_msec = -99999
	if _write_save_file(AUTOSAVE_PATH, "检查点：" + checkpoint_name, false):
		_show_autosave_toast(checkpoint_name + "  ·  全队已恢复并存档")

func get_item_count(item_id: String) -> int:
	if materials.has(item_id):
		return int(materials.get(item_id, 0))
	return int(bag_items.get(item_id, 0))

func set_item_count(item_id: String, amt: int) -> void:
	var clamped: int = maxi(0, amt)
	if materials.has(item_id):
		materials[item_id] = clamped
	else:
		bag_items[item_id] = clamped

func add_materials(gains: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in gains.keys():
		var amt: int = int(gains[k])
		if amt <= 0:
			continue
		set_item_count(k, get_item_count(k) + amt)
		var label: String = str(ITEM_CATALOG.get(k, {}).get("name", k))
		parts.append(label + "×" + str(amt))
	auto_save("素材收获")
	return "、".join(parts)

func use_bag_item(item_id: String) -> String:
	var count: int = get_item_count(item_id)
	if count <= 0:
		return "数量不足"
	if item_id == "stardew_vial":
		set_item_count(item_id, count - 1)
		restore_full_party_status("使用星露回复瓶")
		return "✓ 使用了【星露回复瓶】，全队 HP / SP 已恢复至满状态！"
	elif item_id == "starlight_tea":
		set_item_count(item_id, count - 1)
		var ups: Array[String] = grant_battle_rewards(40, 0, false, false)
		return "✓ 饮用【星光暖茶】，全队获得 +40 EXP" + ("（升级：" + "、".join(ups) + "）" if not ups.is_empty() else "！")
	elif item_id == "forge_roast":
		set_item_count(item_id, count - 1)
		restore_full_party_status("享用余烬烤肉")
		var ups: Array[String] = grant_battle_rewards(80, 0, false, false)
		return "✓ 享用【余烬秘制烤肉】，全队状态回满并获得 +80 EXP" + ("（升级：" + "、".join(ups) + "）" if not ups.is_empty() else "！")
	elif item_id == "dragon_scale":
		if upgrade_dragon_pact():
			return "✦ 消耗古龙晶鳞，【龙契降临】已强化至 Lv." + str(dragon_pact_level) + "！"
		if not bool(flags.get("dragon_pact_unlocked", false)):
			return "需先在苍穹裂谷击败星穹古龙解锁【龙契降临】"
		var need: int = dragon_pact_level * 2
		return "龙契强化需要古龙晶鳞×" + str(need) + "（最高 Lv.5）"
	elif item_id == "molten_core":
		var res := craft_ward_relic("rel_molten_ward")
		return str(res.message)
	elif item_id == "frost_core":
		var res := craft_ward_relic("rel_frost_ward")
		return str(res.message)
	return "该物品无法直接使用"

func sell_bag_item(item_id: String) -> String:
	var meta: Dictionary = ITEM_CATALOG.get(item_id, {}) as Dictionary
	var price: int = int(meta.get("sell_price", 0))
	if price <= 0 or get_item_count(item_id) <= 0:
		return "该物品不可出售"
	set_item_count(item_id, get_item_count(item_id) - 1)
	gold += price
	auto_save("背包出售", true)
	return "✓ 出售【" + str(meta.get("name", item_id)) + "】×1，获得 +" + str(price) + " 星币！"

func unlock_dragon_pact() -> void:
	flags["dragon_pact_unlocked"] = true
	if dragon_pact_level < 1:
		dragon_pact_level = 1
	restore_full_party_status("古龙共鸣")

func upgrade_dragon_pact() -> bool:
	if not bool(flags.get("dragon_pact_unlocked", false)):
		return false
	var need: int = dragon_pact_level * 2
	if int(materials.get("dragon_scale", 0)) < need or dragon_pact_level >= 5:
		return false
	materials["dragon_scale"] = int(materials["dragon_scale"]) - need
	dragon_pact_level += 1
	auto_save("龙契强化", true)
	return true

func _write_save_file(path: String, reason: String, show_toast: bool) -> bool:
	var ts := Time.get_unix_time_from_system()
	var ts_unix: int = int(ts)
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var ts_str: String = "%02d:%02d:%02d" % [int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]
	var payload: Dictionary = {
		"saved_at_unix": ts_unix,
		"saved_at_millis": int(ts*1000.),
		"saved_at_text": ts_str,
		"reason": reason,
		"gold": gold,
		"current_scene": current_scene,
		"hero_pos": _live_hero_position(),
		"dragon_pact_level": dragon_pact_level,
		"owned_equipment": owned_equipment,
		"materials": materials,
		"bag_items": bag_items,
		"depths_state": ensure_depths_state(),
		"flags": flags,
		"quests": quests,
		"party": party,
	}
	var is_auto := path==AUTOSAVE_PATH
	if trial_session: path=TRIAL_PATH
	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f==null:
		_show_autosave_toast("无法创建存档，请检查磁盘空间")
		return false
	f.store_string(JSON.stringify(payload,"\t"))
	f.flush()
	var result := f.get_error()
	f.close()
	if result!=OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path),ProjectSettings.globalize_path(path))!=OK:
		_show_autosave_toast("未能保存，原存档仍保留")
		return false

	if is_auto:
		last_autosave_time = ts_str
		autosave_completed.emit(reason, ts_str)
		if show_toast and reason!="切换场景":
			_show_autosave_toast("已存档   ·   " + reason)
	return true

func _pick_latest_save_path() -> String:
	if trial_session: return TRIAL_PATH if FileAccess.file_exists(TRIAL_PATH) else ""
	var has_auto: bool = FileAccess.file_exists(AUTOSAVE_PATH)
	var has_manual: bool = FileAccess.file_exists(SAVE_PATH)
	if has_auto and has_manual:
		var t_auto: int = _read_save_unix(AUTOSAVE_PATH)
		var t_manual: int = _read_save_unix(SAVE_PATH)
		return AUTOSAVE_PATH if t_auto >= t_manual else SAVE_PATH
	if has_auto:
		return AUTOSAVE_PATH
	if has_manual:
		return SAVE_PATH
	return ""

func _read_save_unix(path: String) -> int:
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_DICTIONARY:
		return int(parsed.get("saved_at_millis",int(parsed.get("saved_at_unix",0))*1000))
	return 0

func load_game() -> bool:
	var path: String = _pick_latest_save_path()
	if path == "":
		return false
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed as Dictionary
	# Missing fields in an older campaign must not inherit a previous trial's roster.
	var keep_trial := trial_session
	reset_new_game(false)
	trial_session=keep_trial
	gold = int(d.get("gold", 240))
	current_scene = str(d.get("current_scene", "res://scenes/world/m0_border_bridge.tscn"))
	dragon_pact_level = int(d.get("dragon_pact_level", 0))
	if d.has("owned_equipment") and typeof(d["owned_equipment"]) == TYPE_ARRAY:
		owned_equipment.clear()
		for eq_id: Variant in (d["owned_equipment"] as Array):
			var sid: String = str(eq_id)
			if EQUIPMENT_CATALOG.has(sid) and not owned_equipment.has(sid):
				owned_equipment.append(sid)
	if d.has("materials") and typeof(d["materials"]) == TYPE_DICTIONARY:
		for mk: String in (d["materials"] as Dictionary).keys():
			materials[mk] = int(d["materials"][mk])
	if d.has("bag_items") and typeof(d["bag_items"]) == TYPE_DICTIONARY:
		for bk: String in (d["bag_items"] as Dictionary).keys():
			bag_items[bk] = int(d["bag_items"][bk])
	if d.has("hero_pos") and typeof(d["hero_pos"]) == TYPE_ARRAY and (d["hero_pos"] as Array).size() == 3:
		var hp: Array = d["hero_pos"] as Array
		saved_hero_pos = Vector3(float(hp[0]), float(hp[1]), float(hp[2]))
		_resume_position_scene = current_scene
	if d.has("flags") and typeof(d["flags"]) == TYPE_DICTIONARY:
		for fk: String in (d["flags"] as Dictionary).keys():
			flags[fk] = d["flags"][fk]
	depths_state = _default_depths_state()
	if d.has("depths_state") and typeof(d["depths_state"]) == TYPE_DICTIONARY:
		for dk: String in (d["depths_state"] as Dictionary).keys():
			depths_state[dk] = d["depths_state"][dk]
		if not (d["depths_state"] as Dictionary).has("fork_seen"):
			depths_state["fork_seen"] = bool(depths_state.visited)
		ensure_depths_state()
	elif bool(flags.get("mine_cleared", false)):
		# Legacy save migration: previously cleared mine unlocks south Shift Office & direct shortcut
		depths_state["visited"] = true
		depths_state["fork_seen"] = true
		depths_state["bridge_lowered"] = true
		depths_state["pump_drained"] = true
	if d.has("quests") and typeof(d["quests"]) == TYPE_DICTIONARY:
		for qk: String in (d["quests"] as Dictionary).keys():
			if quests.has(qk):
				var saved_quest: Dictionary = d["quests"][qk]
				if qk in ["mq_mine", "mq_boss"]:
					saved_quest["desc"] = quests[qk]["desc"]
				quests[qk] = saved_quest
	if d.has("party") and typeof(d["party"]) == TYPE_DICTIONARY:
		for pk: String in (d["party"] as Dictionary).keys():
			if party.has(pk) and typeof(d["party"][pk]) == TYPE_DICTIONARY:
				for field: String in (d["party"][pk] as Dictionary).keys():
					party[pk][field] = d["party"][pk][field]
			else:
				party[pk] = d["party"][pk]
	_session_started = true
	return true
