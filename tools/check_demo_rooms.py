"""Check staged GLBs and visit Red Iron Town rooms using an exported pack."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

if __package__:
    from .replay_steam_demo import BOOT
else:
    from replay_steam_demo import BOOT

DRIVER = """extends Node
var output := OS.get_environment("ROUTE_SHOTS")
var errors := 0

func check(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        print("FAIL ", label)

func wait_frames(count: int) -> void:
    for i in count: await get_tree().process_frame

func photo(key: String) -> void:
    if output.is_empty(): return
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    check(image.save_png(output.path_join(key + ".png")) == OK, key + " photo")

func check_model(path: String) -> void:
    var scene := load("res://assets/models/" + path) as PackedScene
    check(scene != null, path)
    if not scene: return
    var inst := scene.instantiate()
    var meshes := inst.find_children("*", "MeshInstance3D", true, false)
    if inst is MeshInstance3D: meshes.append(inst)
    var surfaces := 0
    var textures := 0
    for mesh: MeshInstance3D in meshes:
        if not mesh.mesh: continue
        for i in mesh.mesh.get_surface_count():
            surfaces += 1
            var mat := mesh.get_active_material(i) as BaseMaterial3D
            if mat and mat.albedo_texture and mat.albedo_texture.get_width() > 0:
                textures += 1
    print("MODEL ", path, " surfaces=", surfaces, " textured=", textures)
    check(surfaces > 0 and textures > 0, path + " geometry or texture")
    inst.free()

func _ready() -> void:
    await wait_frames(3)
    var paths: Array = JSON.parse_string(OS.get_environment("MODEL_LIST"))
    for path in paths: check_model(path)
    GameState.reset_new_game(false)
    GameState.autosave_enabled = false
    GameState.pending_prologue_intro = false
    GameState.flags.town_arrived = true
    GameState.flags.prologue_won = true
    for room: String in ["tavern", "smithy", "workshop", "guild_hall", "miner_hall"]:
        GameState.interior_id = room
        var err := get_tree().change_scene_to_file("res://scenes/world/act1_town_interior.tscn")
        check(err == OK, room)
        if err != OK: continue
        await get_tree().scene_changed
        await wait_frames(38)
        var ctrl = get_tree().current_scene.get_node("TownInteriorController")
        check(ctrl.has_node("RoomProps"), room + " props")
        await photo(room)
        var count := 0
        for item in ctrl._interactables:
            if item.kind != "lore": continue
            ctrl._activate_interactable(item)
            await wait_frames(9)
            check(ctrl._reading and ctrl._lore_panel.visible and not ctrl._hero.input_enabled, room + " reading")
            if count == 0: await photo(room + "_story")
            ctrl._close_lore_modal()
            check(not ctrl._reading and ctrl._hero.input_enabled, room + " exit")
            count += 1
        check(count > 0, room + " missing lore")
        print("ROOM ", room, " lore=", count, " spots=", ctrl._interactables.size())
    await wait_frames(10)
    print("PACK_ROOMS models=", paths.size(), " rooms=5 errors=", errors)
    get_tree().quit(int(errors != 0))
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("--capture", type=Path)
    parser.add_argument("--godot", default="/Applications/Godot 4.8.app/Contents/MacOS/Godot")
    args = parser.parse_args()
    manifest = json.loads((args.build / "model-inputs.json").read_text())
    models = list(manifest["static_glb_paths"])
    pack = (args.build / "Windows/SplatBladeDemo.pck").resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix="audit-") as folder:
        home = Path(folder).resolve()
        route, boot = home / "rooms.gd", home / "boot.gd"
        boot.write_text(BOOT)
        route.write_text(DRIVER)
        env = dict(os.environ, HOME=str(home), CFFIXED_USER_HOME=str(home),
                   XDG_DATA_HOME=str(home / "data"), MODEL_LIST=json.dumps(models),
                   ROUTE_SCRIPT=str(route), ROUTE_SHOTS="")
        command = [args.godot, "--main-pack", str(pack), "--script", str(boot),
                   "--fixed-fps", "30", "--audio-driver", "Dummy", "--quit-after", "1000"]
        if args.capture:
            args.capture.mkdir(parents=True, exist_ok=False)
            env["ROUTE_SHOTS"] = str(args.capture.resolve())
            command.extend(["--resolution", "1600x900"])
        else:
            command.append("--headless")
        run = subprocess.run(command, cwd=home, env=env, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, text=True, timeout=120)
        print(run.stdout, end="")
        if run.returncode or "ERROR:" in run.stdout or (
                f"PACK_ROOMS models={len(models)} rooms=5 errors=0" not in run.stdout):
            raise SystemExit("Failed demo room or GLB validation")


if __name__ == "__main__":
    main()
