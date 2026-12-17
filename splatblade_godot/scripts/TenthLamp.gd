extends RefCounted

## A page belongs to the room, even when its caption changes after the rescue.
const ROOMS := {"tavern":"余烬灯笼旅店", "smithy":"红铁铁匠铺", "workshop":"加雷斯蒸汽工坊",
	"guild_hall":"自由同盟议事厅", "miner_hall":"红铁矿工公会"}
const CLUES := {
	"tavern":["旅店账本", "账上多了一份汤", "柜台下夹着一张油渍斑斑的欠条。\n「夜班送汤九份。另加一份，不要葱。算在巴尔多账上。」\n玛莎在旁边画了盏小灯。这样的一行字，每年今夜都有。"],
	"smithy":["铁匠铺手记", "师弟的铜扣", "“小托姆总把灯挂歪。我替他改了个扣子。那天塌方，他把灯递给了最后一个爬上来的人。”\n纸角印着一个黑指印。“还有一件事没来得及教他。怎么把名字打在铜上。”"],
	"workshop":["工坊图纸", "风管里的拍子", "图纸边上画着一截铜管和两排点。\n「一声北笼，两声南笼。要是听见三声，拿汤的大婶就在上头，记得敲回去。」\n落款是一盏歪歪扭扭的矿灯。"],
	"guild_hall":["议事厅沙盘", "沙盘下的旧名单", "把沙盘上的小井架提起来，底下垫着一页五年前的出勤簿。\n最末一格写着「托姆，学徒」。名字旁没有回镇的勾，只有九个深浅不一的指印。"]
}
const TOKEN := "rel_tenth_light"

static func count() -> int:
	var total := 0
	for id in CLUES:
		if GameState.flags.get("lamp_note_"+id, false): total += 1
	return total

static func ready() -> bool:
	return not GameState.trial_session and GameState.flags.get("mine_cleared",false) and count()==CLUES.size() and not placed()

static func placed() -> bool:
	return GameState.flags.get("tenth_lamp","") in ["hall","lift"]

static func mark(id: String) -> bool:
	if GameState.trial_session or not CLUES.has(id) or GameState.flags.get("lamp_note_"+id,false): return false
	GameState.flags["lamp_note_"+id] = true
	GameState.auto_save("第十盏灯 · "+str(CLUES[id][0]),true)
	return true

static func hint() -> String:
	if placed(): return "灯已挂在"+("东井口" if GameState.flags.tenth_lamp=="lift" else "矿工公会")
	for key in CLUES:
		if not GameState.flags.get("lamp_note_"+key,false):
			return "寻找"+str(CLUES[key][0])
	return "去矿工公会找梅婶" if ready() else "等井下的两队人回家"

static func objective(room: String) -> String:
	if CLUES.has(room) and not GameState.flags.get("lamp_note_"+room,false):
		return "第十盏灯   %d / 4    ·    查看%s" % [count(), CLUES[room][0]]
	if room=="miner_hall" and ready(): return "第十盏灯    ·    和梅婶商量挂灯的地方"
	return "第十盏灯   %d / 4    ·    %s" % [count(),hint()]

static func choose(where: String) -> bool:
	if not ready() or where not in ["hall","lift"] or GameState.interior_id!="miner_hall": return false
	GameState.flags.tenth_lamp = where
	if TOKEN not in GameState.owned_equipment: GameState.owned_equipment.append(TOKEN)
	GameState.auto_save("第十盏灯 · "+("东井口" if where=="lift" else "公会"),true)
	return true

static func mei() -> String:
	if placed():
		if GameState.flags.tenth_lamp=="lift":
			return "东井口多了一盏歪歪的小灯。晚班的人下井前，都会伸手让它晃一下。\n“你听，”梅婶举起汤勺。风管里轻轻响了三声。"
		return "梅婶在公会的长桌边添了把凳子。灯就挂在桌边，巴尔多伸手扶了两次，还是歪的。\n“算了，”他拉开凳子坐了下来，“这小子就爱这么挂。”"
	if not GameState.flags.get("mine_cleared",false):
		return "梅婶把汤一碗碗排开。“五个人先爬回来了，还有九个在下面。你们要是下井，听见管子响，就敲回去。”\n她又取了一只带豁口的小碗。“这一份，年年都留。”"
	if not ready():
		return "“九个人都回来了。可你看，这盏灯的铜扣上怎么连个名字都没有？”\n梅婶捧着一盏灯。巴尔多背过身去，假装在数墙上的牌子。"
	return "“这回的九个人，跟当年按指印的，是同一批。”\n巴尔多在铜扣上敲下「托姆」两个字。梅婶把灯交给你。“井口能照路，公会里能陪大伙儿吃饭。你说，挂哪儿好？”"

static func after_mine() -> String:
	var line: String = ["巴尔多把最后一笼接上来的时候，汤都凉了。","先回来的那队把汤热了两遍，才等到另一笼。","两队人都赶去了阀房。梅婶只好把锅抬过去。"][clampi(int(GameState.flags.get("mine_early_crews",0)),0,2)]
	return "九个名字旁，刚刚添了九个勾。\n"+line+"\n名册最底下，留着一个没有编号的空钩。"
