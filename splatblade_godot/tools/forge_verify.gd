extends Node
## Run only in a disposable SplatSteamAudit_ copy with --fixed-fps 30.
var failures := 0
var checks := 0
var output := OS.get_environment("ROUTE_SHOTS")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image.save_png(output.path_join(label + ".png")) == OK, label)

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	await frames(3)
	get_tree().current_scene = null
	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	GameState.pending_prologue_intro = false
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = 1.45
	GameState.flags["town_arrived"] = true
	GameState.flags["bridge_reply"] = "lamp"
	for cleared in [false, true]:
		await town(cleared)
	await furnace()
	BgmManager.release_audio()
	await frames(15)
	print("FORGE_VERIFY checks=", checks, " failures=", failures)
	get_tree().quit(int(failures > 0))

func town(cleared: bool) -> void:
	GameState.flags["mine_cleared"] = cleared
	var scene := load("res://scenes/world/act1_red_iron_town.tscn").instantiate() as Node3D
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	await frames(10)
	var world := scene.get_node("TownEnvironment")
	var forge := world.get_node("GreatForge")
	var cart := world.get_node("OreLift/OreCart/ore_cart")
	check(cart.get_node("OreLoad").visible == not cleared, "ore")
	check(cart.get_node("DeckCover").visible == cleared, "cover")
	check(world.get_node("ShiftBell/CourtSeal").visible == not cleared, "seal")
	check(world.get_node("ShiftBell/ShiftTag").visible == cleared, "tag")
	check(is_equal_approx(forge.get_node("QuenchWater").position.y, 0.44), "waterline")
	for part in ["ToolRack", "Anvil", "QuenchTrough", "CoalPile", "Ingots"]:
		var prop := forge.get_node(part) as Node3D
		check(not RedIronTownBuilder.is_walkable(prop.global_position), "blocked " + part)
	check(RedIronTownBuilder.is_walkable(Vector3(-1.2, 0, -5.3)), "stairs")
	check(RedIronTownBuilder.is_walkable(Vector3(-4.5, 0, -0.2)), "plaza")
	var rig := scene.get_node("CameraRig")
	rig.focus_dialogue(Vector3(-7.18, 1.06, -3.06), -21, 19, 6.36, 36)
	await frames(34)
	await shot("yard_" + str(cleared))
	var fire := forge.get_node("HearthFire") as Sprite3D
	var smoke := forge.get_node("ChimneySmoke") as Sprite3D
	var fire_frame := fire.frame
	var smoke_frame := smoke.frame
	rig.focus_dialogue(Vector3(-6.8, 3.55, -4.4), 9, 10, 11.5, 40)
	await frames(34)
	check(fire.frame != fire_frame and smoke.frame != smoke_frame, "animated forge")
	check(forge.get_node("HearthEmbers").frame == fire.frame, "synchronised embers")
	await shot("chimney_" + str(cleared))
	get_tree().current_scene = null
	scene.queue_free()
	await frames(5)

func furnace() -> void:
	GameState.flags["mine_early_crews"] = 2
	var arena := load("res://scenes/world/act1_furnace_boss.tscn").instantiate() as Node3D
	# Skip the intro so the test does not tear down a pending dialogue.
	SceneTransition._battle_retry = true
	SceneTransition._pending_path = arena.scene_file_path
	get_tree().root.add_child(arena)
	get_tree().current_scene = arena
	var boss := arena.get_node("FurnaceBossManager") as FurnaceBossManager
	await frames(32)
	SceneTransition._battle_retry = false
	SceneTransition._pending_path = ""
	boss._camera_rig.clear_action_focus()
	boss._hud_root.show()
	boss.state = boss.BattleState.PLAYER_COMMAND
	boss._cross_center = Vector2i(5, 2)
	boss._refresh_crews()
	boss._call_crews()
	check(boss._interrupted and not boss._cooled and steam_count(boss) == 0, "interrupt")
	boss._refresh_crews()
	boss._call_crews()
	check(boss._cooled and steam_count(boss) == 8, "eight grates")
	await frames(11)
	await shot("steam")
	await frames(21)
	check(steam_count(boss) == 0, "steam cleanup")
	get_tree().current_scene = null
	arena.queue_free()
	await frames(8)

func steam_count(boss: Node) -> int:
	var count := 0
	for child in boss.get_children():
		if child is Sprite3D and child.texture.resource_path.ends_with("/grate_steam.png"):
			count += 1
	return count
