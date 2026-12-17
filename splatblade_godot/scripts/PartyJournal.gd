extends RefCounted
## Rebuild the folio from the run's milestones. Reading never writes to a save.
const ORIGINS := {
	"ash": ["补过的披风", "我习惯走在第一个。米娅在我的披风上缝了一粒白扣，说这样起雾的时候，后面的人就知道该往哪儿走。"],
	"lyra": ["空白的谱纸", "他们都说雷声太响，没法记谱。可你留心听，先是窗纸轻轻动了一下，然后才轮到天上。"],
	"mia": ["灯芯", "出门前我剪了五根灯芯。艾什说三根就够了。可要是路上遇见把灯弄丢的人呢？"],
	"baldo": ["左手的老茧", "我认得镇上每一把锤子的声音。学徒下手太急，师傅落锤前总要停一下，等铁自己发亮。"],
	"luna": ["白羽", "白羽从来不肯落在我的左肩。那是祖母惯常伸手接它的地方。走了那么远，它还替她留着。"],
}
const BRIDGE := {
	"bell": {
		"ash": "我举手叫大家停下，桥下却又响了一声。莱拉趴在石栏边听了好久，我就替她提着披风。",
		"lyra": "我把钟声记在谱纸上。第四行多了一个音。我擦掉它，桥底又替我填了回来。",
		"mia": "钟声盖过了河水。等它停下来，我才发觉牵着我的那只小手，已经没那么凉了。",
	},
	"lamp": {
		"ash": "有人把灯举过头顶，水面上便多出一座桥。我跟在那座桥旁边，头一回走在米娅后面。",
		"lyra": "灯影在河面上碎成一串亮点。每亮一下，石栏里就有一丝颤音。我用手指记下了拍子。",
		"mia": "对岸那盏灯跟着我晃。我故意画了个圈，它也画了个圈。隔那么远，我都听见有人在笑。",
	},
}
const MINE := {
	"ash": "升降机停稳，我还攥着绳子。直到有人拍我的手背，说，小伙子，该松手了。",
	"lyra": "井下的敲击先走铁轨，再走石头。同一句平安，我听见了两遍。",
	"mia": "上来的人个个都说自己没事。我让他们帮我捧着灯，谁的手抖，就先给谁裹毯子。",
	"baldo": "今天点名，连请了假的老约克都来了。他说，少应一声，怕我又跳到井里去找。",
}
const ICE := {
	"ash": "冰上连脚步都有回声。我试着把步子放慢，终于听全了身后那四个人的脚步。",
	"lyra": "我在谱纸背面画下冰裂的纹路。一笔一笔连起来，正好是塔底那片倒过来的星空。",
	"mia": "白羽把一小块冰衔进我的灯罩。冰化了，灯没灭。露娜说，这是它送给新朋友的见面礼。",
	"baldo": "冰层开裂的声音，跟铁水入模时很像。我差点就喊了声起炉。还好，只有那只鸮听见。",
	"luna": "我隔着冰喊了一声祖母。回声传回来时，少了最后一个音。白羽落到我肩头，轻轻补上了。",
}
const VOW := {
	"lantern": {
		"ash": "石面暖得像人的手心。我回敲了一下。要是有人在那头等，就别让它等到天黑了。",
		"lyra": "石头每轮先响一下。谱纸上我留了两个空位，把笔递给米娅。剩下的，我们一人写一个。",
		"mia": "我把灯放在石面上。每响一下，灯芯就挺直一点。原来发着抖也能好好地回话。",
		"baldo": "敲石头可不能用蛮力。贴着石面，手腕轻轻一送。听，它照着我的节拍敲回来了。",
		"luna": "白羽在我掌心啄了一下，催我回话。我把耳朵贴上去，能听见山那边有一颗心。",
	},
	"flare": {
		"ash": "我把第三道火朝天空送去。等它落下，我想让对面看清楚，举火的人还站在这儿。",
		"lyra": "第三道火升起来，云上亮出一行金色的鳞。这样的光，该用什么墨水才能留下？",
		"mia": "我从灯里分出一簇火。它越飞越高，直到和天上的星星一般大小。",
		"baldo": "举火时我习惯朝后瞧一眼。以前是怕炉火太烈护不住身后的同伴，今天回头一看，他们全稳稳站在我旁边。",
		"luna": "白羽追着火光飞了一圈。它飞得那么高，落回来时，翅膀上还挂着云。",
	},
}
const DRAGON := {
	"ash": "古龙低下头来。我伸手碰了碰它胸口的灯，回头看时，大家都在。",
	"lyra": "三口钟静下来以后，古龙哼了一小段曲子。最后一行谱纸，终于有地方落笔了。",
	"mia": "我问它，这么大的灯，换一次灯芯要多久？它想了很久，答我，等一个人回来那么久。",
	"baldo": "它把爪子搁到我跟前。我翻遍了工具袋，才想明白，老家伙只是想跟我握个手。",
	"luna": "白羽落在古龙的角上，像一小片没化的雪。我喊它回家，两个家伙一起转过头来。",
}

const BELL_NOTE := {
	"ash": "守钟人把退潮与顺风的节拍刻在铅纸背面。原来我们走的每条捷径，早有人替后来者留好了抓手。",
	"lyra": "残页里夹着半段未写完的铜钟谱，落款写着：『风停时走桥，风起时听钟』。我替它补上了休止符。",
	"mia": "守钟人在最末一行画了一盏很小的灯，旁边注着：『给怕黑的检修学徒』。看完心里一下子暖了起来。",
	"baldo": "老工匠的手艺骗不了人，悬钟绞轮的齿牙打磨得比镇上磨坊还细。这是打算让它再转一百年呐。",
	"luna": "残页提到大雪前曾有白羽停在铜钟顶上。祖母年轻时，或许真的来过这座浮岛背面。",
}

const ASH_HARBOR_FOLLOWUP := {
	"flare": {
		"ash": "巴尔多认出铜标上的冷凿缺口，是师父故交、灰烬港老锁匠柯尔的手艺。等整备齐全，我们就去叩开那扇门。",
		"lyra": "从石桥到裂谷再回到红铁镇，每一道信号都接上了线。我把「灰烬港老锁匠」记在谱纸新的一页。",
		"mia": "听见岸上真的有前辈旧识活着，巴尔多哥眼角也松快了不少。我也想亲眼看看灰烬港的防风灯。",
		"baldo": "十年没见，柯尔前辈居然还留着我当年跟着师父打的冷凿。下次见着他，先敲三下铁锤再替师父敬酒！",
		"luna": "连白羽都知道南边的海风换了方向。灰烬海岸那头，肯定还有没说完的旧事。",
	},
	"lantern": {
		"ash": "湿纸上那只歪歪扭扭的小船，原来是老锁匠柯尔的暗记。一盏灯能引回来一条新路，值了。",
		"lyra": "渡船回敲了三下，巴尔多也认出了落款。这一趟远征的下一段旋律，已经响起来了。",
		"mia": "巴尔多哥说柯尔前辈最爱给夜航水手打防潮铜锁。我要把借出去的那段灯芯的故事也讲给他听。",
		"baldo": "前辈一辈子不肯写字，偏爱画小船。好在咱们把船接靠岸了，我也替师父放了心。",
		"luna": "巷口第三盏防风灯——像祖母留过的信一样，只要肯细看，总会找到接应的人。",
	},
}

static func _note(title: String, body: String, mood := "") -> Dictionary:
	return {"title":title, "body":body, "mood":mood}

static func entries(hero: String) -> Array[Dictionary]:
	var f := GameState.flags
	var notes: Array[Dictionary] = [_note(ORIGINS[hero][0], ORIGINS[hero][1])]
	if not GameState.trial_session:
		var reply := str(f.get("bridge_reply", ""))
		if BRIDGE.has(reply) and BRIDGE[reply].has(hero):
			notes.append(_note("石桥 · 鸣钟" if reply == "bell" else "石桥 · 举灯", BRIDGE[reply][hero], "smile" if reply == "lamp" else "sad"))
		if hero == "lyra" and GameState.depths_state.get("roster_read", false):
			notes.append(_note("检修梁 · 第十栏", "每次换班，九个人挨个按手印。第十栏的纸都磨透了，他们还把那盏歪灯描了一遍。墨是今天的。","sad"))
		if hero == "ash" and GameState.depths_state.get("fitter_safe", false):
			notes.append(_note("泵房 · 不肯松手", "我以为他在水里攥着什么宝贝。拉上来一看，半把扳手。他说剩下半把在徒弟兜里，两半合起来，才好跟师傅交差。","smile"))
		if hero == "mia" and GameState.depths_state.get("pipe_answered", false):
			notes.append(_note("三号井 · 趁汤还热", "艾什敲到第二下，管子那头就静了。我以为绳子断了。第三下才落，那边抢着喊，汤先别凉。原来他们都屏着气在数。", "smile"))
		if f.get("mine_cleared", false) and MINE.has(hero):
			var title := "矿井 · 收工"
			if f.has("mine_early_crews"):
				title = ["矿井 · 迟来的应答", "矿井 · 先升一笼", "矿井 · 双笼齐升"][clampi(int(f.mine_early_crews), 0, 2)]
			notes.append(_note(title, MINE[hero], "smile"))
			var tag := GameState.shift_tag()
			if hero == "baldo" and tag != "":
				var haven := tag == "rel_shift_haven"
				notes.append(_note("铜牌 · 归灯" if haven else "铜牌 · 添火",
					"把归灯这面朝外。工头每天收齐了牌子才肯熄灯，今晚，换我给他留盏灯。" if haven else "添火这面有道豁口。那年我打坏了第一块铁，师傅拿它给我刻了这块牌。"))
		if f.get("tenth_lamp","") in ["hall","lift"] and hero == "baldo":
			var at_lift: bool = f.tenth_lamp=="lift"
			notes.append(_note("第十盏灯 · "+("井口" if at_lift else "长桌"),
				"夜班的孩子进井前碰了碰灯，灯在风里摇了好一阵。那小子要是看见了，一定得意得很。" if at_lift else "梅婶给我盛的汤里没有葱。我爱吃葱，托姆才不吃。我没告诉她。", "smile" if at_lift else "sad"))
		if f.get("act1_boss_cleared", false) and MINE.has(hero):
			match f.get("kain_counter", ""):
				"valve":
					notes.append(_note("熔炉 · 回流", "炉底传来开阀的声音，十字火印跟着熄了。隔着那么厚的铁板，我还是忍不住朝他们挥了挥手。", "smile"))
				"ash", "baldo":
					var who := "我" if f.kain_counter == hero else str(GameState.party[f.kain_counter].name)
					notes.append(_note("熔炉 · 破印", "%s把凯恩逼离了火印。只差一步，那两道火光就要合拢了。现在闭上眼，还看得见那一线亮。" % who, "determined"))
		if f.get("causeway_lit", false) and hero in ["mia","luna"]:
			notes.append(_note("沉桥 · 第三盏灯", "桥上亮起第三盏灯，我把手里的灯吹熄了一会儿。露娜看着水底，那儿也亮了三盏。" if hero == "mia" else "第三盏灯亮起时，我在冰面上数了两遍。祖母，桥下的灯一盏都没少。", "smile"))
		var dst := GameState.ensure_depths_state()
		var frost_choice := str(dst.get("frost_choice", ""))
		if frost_choice == "escort" and hero in ["mia", "luna"]:
			notes.append(_note("沉桥下层 · 护送冰渔",
				"老渔夫的手冻得通红，还是先把包里的热茶塞给我。护送他回到候船点时，水底的灯都跟着暖了一分。" if hero == "mia" else "冰洞塌方前我们先把老人接了出来。渡口的人都记得每一盏替他们亮过的航灯。", "smile"))
		elif frost_choice == "treasure" and hero in ["ash", "luna"]:
			notes.append(_note("沉桥下层 · 冰洞旧藏",
				"旧船棺里封着渡口前辈留下的霜晶与星铁。托林后来循着航灯把迷路冰渔接回了岸，大家总算都平安。" if hero == "ash" else "冰洞深处藏着旧日守湖人的补给箱。霜晶核冷得刺骨，打成护符却正好替同伴挡住冰潮。", "determined"))
		if hero in ["ash","luna"] and preload("res://scripts/IcePassage.gd").read_chart():
			notes.append(_note("沉桥下层 · 旧钟拓片","航图的东边多了一列针脚。白羽带我们走过那道冰脊，旧钟上的两道裂纹，正好落在守湖人的脚边。","determined"))
		if f.get("act2_frostlake_cleared", false):
			var tone := str(f.get("lake_first_tone", ""))
			notes.append(_note({"harbor":"冰湖 · 归巢", "echo":"冰湖 · 回潮"}.get(tone, "冰湖 · 破冰"), ICE[hero], "smile"))
		elif f.get("lake_tone","") in ["harbor","echo"] and hero == "lyra":
			notes.append(_note("听冰台 · 试音", "归巢的尾音朝下落，像倦鸟收起翅膀。" if f.lake_tone == "harbor" else "回潮要等一拍。等水自己涌上来，铜管才会唱出最后一声。"))
		if f.get("lake_note_claimed", false) and hero == "luna":
			notes.append(_note("祖母的信", "我认得信纸上那道折痕。祖母把它折成船，在我洗头发的小木盆里放过。我要去南桥东栏找找看。"))
		if f.get("rift_skiff", "") in ["chime","veil"] and hero == "luna":
			var veil: bool = f.rift_skiff == "veil"
			notes.append(_note("铁皮船 · 白羽" if veil else "铁皮船 · 铜铃",
				"白羽拔了一根翎毛给我。它扭头装作不疼的样子，跟祖母把最后一件棉衣塞给我的时候一模一样。" if veil else "我小时候嫌吵，拆了铃舌。原来这些年，有人一天也没落下地摇着那只哑铃铛。"))
	var vow := str(f.get("rift_answer", ""))
	if VOW.has(vow):
		notes.append(_note("裂谷 · 守灯" if vow == "lantern" else "裂谷 · 举火", VOW[vow][hero], "determined" if vow == "flare" else ""))
	if (f.get("rift_bell_note_found", false) or bool(GameState.ensure_depths_state().get("rift_secret_note_found", false))) and BELL_NOTE.has(hero):
		notes.append(_note("悬钟底层 · 守钟人残页", BELL_NOTE[hero], "smile"))
	if f.get("wild_dragon_defeated", false):
		notes.append(_note("瓦尔哈拉 · 应誓", DRAGON[hero], "smile"))
		if f.get("rift_beacon", "") == "lantern" and hero in ["mia","ash"]:
			notes.append(_note("东岛 · 船靠岸了", "船上回敲了第三下。我把那张湿纸摊在膝头，等墨迹干透。灰烬港，找修锁的。", "smile"))
		if f.get("rift_beacon", "") == "flare" and hero in ["lyra","ash"]:
			notes.append(_note("西岛 · 铜标", "铜标在绳索上转个不停。终于看清了背面的字。到了灰烬港，得先去找那个修锁的人。", "determined"))
		var harbor_done := str(f.get("ash_harbor_followup", ""))
		if ASH_HARBOR_FOLLOWUP.has(harbor_done) and ASH_HARBOR_FOLLOWUP[harbor_done].has(hero):
			notes.append(_note("灰烬海岸 · 旧识回信", ASH_HARBOR_FOLLOWUP[harbor_done][hero], "smile"))
	return notes
