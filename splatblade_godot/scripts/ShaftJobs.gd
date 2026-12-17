extends RefCounted
## The guild dispatch, map objective, world interaction and payout use the same
## run record. Changing scenes or going through a battle never starts a new job.
const RAIL := "shaft_rail"
const TIDE := "shaft_tide"
const JOBS := [RAIL,TIDE]
const RAIL_STOPS := ["rail_start","rail_splice","rail_end"]
const SAMPLES := ["sample_east","sample_west"]
const LABELS := {
	"rail_start":"南泵房 · 修轨班", "rail_splice":"东轨 · 缺钉", "rail_end":"西轨 · 断枕",
	"sample_east":"东矿样", "sample_west":"西矿样", "quench":"交班所 · 淬火槽"
}
const PROMPTS := {
	"rail_start":"接应修轨工", "rail_splice":"合力钉牢东轨", "rail_end":"合力换上新枕木",
	"sample_east":"收取东矿样", "sample_west":"收取西矿样", "quench":"淬火交货"
}
const RAIL_BILL := {
	"flag":"shaft_rail_cleared","tag":"护送","title":"末班车的归路",
	"brief":"陪修轨工穿过南泵房，修好两处断轨。",
	"portrait":preload("res://assets/portraits/portrait_baldo.png"),
	"gold":180,"exp":90,"materials":{"star_iron":2}}
const TIDE_BILL := {
	"flag":"shaft_tide_cleared","tag":"采运","title":"熔河拾星",
	"brief":"低潮取样。带回两份，多得两块铁。",
	"portrait":preload("res://assets/icons/bag_star_iron.png"),
	"gold":140,"exp":80,"materials":{"star_iron":2}}

static func current(st: Dictionary) -> String:
	return st.active_run_tag if st.active_run_tag in JOBS and GameState.flags.get("mine_cleared",false) else ""

static func goal(st: Dictionary) -> String:
	match current(st):
		RAIL:
			if not st.pump_drained:return "pump_valve"
			return RAIL_STOPS[clampi(int(st.rail_stage),0,2)]
		TIDE:
			if int(st.ore_cargo)>0:return "quench"
			return "sample_east"
	return ""

static func objective(st: Dictionary) -> String:
	match goal(st):
		"pump_valve":return "修轨班 · 先在南泵房排水"
		"rail_start":return "沿旧轨找到泵房的修轨工"
		"rail_splice":return "陪修轨工向西走 · 钉牢东轨"
		"rail_end":return "陪修轨工走到西端 · 换枕木"
		"sample_east":return "沿交班所南沿向西 · 低潮取样"
		"quench":
			if st.ore_cargo==3:return "双份矿样 · 回交班所淬火"
			return "可回东侧淬火，或取另一份矿样"
	return ""

static func enabled(st: Dictionary, id: String) -> bool:
	if id in RAIL_STOPS:return goal(st)==id
	if current(st)!=TIDE:return false
	if id=="quench":return int(st.ore_cargo)>0
	return id in SAMPLES and (int(st.ore_cargo) & (1<<SAMPLES.find(id)))==0

static func payout(st: Dictionary, field: Control) -> void:
	var job := current(st)
	if job.is_empty():return
	if job==RAIL and st.rail_stage!=2:return
	if job==TIDE and int(st.ore_cargo)==0:return
	var bill: Dictionary = RAIL_BILL if job==RAIL else TIDE_BILL
	var iron := int(bill.materials.star_iron) + (2 if job==TIDE and st.ore_cargo==3 else 0)
	# Clear the run and add materials before the single checkpoint written by
	# grant_battle_rewards. No intermediate autosave with only half the reward.
	st.active_run_tag = "explore"
	st.ore_cargo = 0
	st.rail_stage = 0
	GameState.flags[bill.flag] = true
	GameState.set_item_count("star_iron",GameState.get_item_count("star_iron")+iron)
	var levels := GameState.grant_battle_rewards(bill.exp,bill.gold)
	field.reward("%s · 星陨铁 ×%d"%[bill.title,iron],bill.gold,bill.exp,levels)
