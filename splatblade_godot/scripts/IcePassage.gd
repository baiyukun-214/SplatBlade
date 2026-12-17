extends RefCounted
## The eastern mark on the old chart points to a submerged spine above a
## secondary strait. The chart and the rubbing are distinct discoveries.
const MARK := Vector3(5.17,-0.35,-8.82)
const BELL := Vector3(10.88,0.12,-8.97)
const SPAN := Rect2(5.41,-9.71,6.26,1.98)
const LEDGE := Rect2(9.72,-10.46,2.90,3.22)
const FRACTURES := [Vector2i(3,2),Vector2i(4,3)]
const TIDE_COLUMN := 8
const FISHER := "冰渔预报 · 第二潮沿右起第 2 列"
const CHART := "航图拓片 · 两只冰灵脚下有裂痕，普攻追击 +8"

static func choice() -> String:
	return str(GameState.depths_state.get("frost_choice",""))

static func raised() -> bool:
	return choice()=="treasure" and GameState.depths_state.get("frost_ridge_open",false)

static func read_chart() -> bool:
	return raised() and GameState.depths_state.get("frost_rubbing",false)

static func support() -> String:
	if read_chart():return CHART
	if choice()=="escort":return FISHER
	return ""

static func height(x: float) -> float:
	return lerpf(-0.35,0.12,clampf((x-5.6)/4.12,0.,1.))

static func mark_interaction(point: Vector3, radius: float) -> String:
	if choice()!="treasure":return ""
	if not raised() and point.distance_to(MARK)<radius:return "chart"
	if raised() and not read_chart() and point.distance_to(BELL)<radius:return "rubbing"
	return ""
