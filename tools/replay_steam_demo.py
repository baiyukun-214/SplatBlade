#!/usr/bin/env python3
"""Drive a local Godot 4.8 Steam Demo PCK with input events and a fresh save directory."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BOOT = '''extends SceneTree
func _initialize() -> void:
	call_deferred("start_route")
func start_route() -> void:
	var home:=OS.get_environment("CFFIXED_USER_HOME")
	print("PACK_PATH ",OS.get_user_data_dir()," feature=",OS.has_feature("steam_demo"))
	if not OS.has_feature("steam_demo") or not home.get_file().begins_with("audit-") or not OS.get_user_data_dir().begins_with(home+"/"):
		quit(4)
		return
	var code:=GDScript.new()
	code.source_code=FileAccess.get_file_as_string(OS.get_environment("ROUTE_SCRIPT"))
	if code.reload()!=OK:
		quit(5)
		return
	var driver:Node=code.new()
	root.add_child(driver)
'''


def script():
    # QA scripts are excluded from release builds. Compile the external play driver
    # after the pack's own autoloads register. Keep only the input helpers from
    # the legacy walkthrough, which has its own startup and cache reset routines.
    folder = ROOT / "splatblade_godot/tools"
    base = (folder / "play_prologue_battle.gd").read_text()
    route = (folder / "bridge_route.gd").read_text()
    source = (
        base[:base.index("func _ready")]
        + route[route.index("var branch"):]
        + "\n"
        + base[base.index("func _take_hero_turn"):base.index("func _wipe_shader_cache")]
        + base[base.index("func _tap_accept"):base.index("func _shot(")]
    )
    guard = 'not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_")'
    if source.count(guard) != 1 or "func _wipe_shader_cache" in source:
        raise ValueError("Recheck the isolation guard in the route driver")
    return source.replace(guard, 'not OS.get_user_data_dir().begins_with(OS.get_environment("CFFIXED_USER_HOME")+"/")')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    parser.add_argument("--godot", default="/Applications/Godot 4.8.app/Contents/MacOS/Godot")
    parser.add_argument("--reply", choices=("bell", "lamp"), default="bell")
    parser.add_argument("--through-foundry", action="store_true", help="Continue through both Act I battles to Frostlake")
    parser.add_argument("--campaign", choices=("lantern", "flare"),
                        help="Continue through Act I, Frostlake and the dragon, then reload")
    parser.add_argument("--shift", choices=("haven", "ember"), help="Collect a shift tag before the furnace")
    parser.add_argument("--skiff", choices=("veil", "chime"), help="Return the little boat before the altar")
    parser.add_argument("--causeway", action="store_true", help="Light the old ferry road before crossing")
    parser.add_argument("--tone", choices=("harbor", "echo"), help="Optional Frostlake tuning on campaign runs")
    parser.add_argument("--crews", type=int, choices=(0, 1, 2), default=2,
                        help="How many cages to raise before the last enemy falls")
    parser.add_argument("--verbose", action="store_true", help="Include resource and shutdown diagnostics")
    parser.add_argument("--capture", type=Path, help="New screenshot directory. Default runs headless.")
    args = parser.parse_args()
    if args.causeway and not args.campaign:
        parser.error("--causeway requires --campaign")
    if args.skiff and not args.campaign:
        parser.error("--skiff requires --campaign")
    if args.tone and not args.campaign:
        parser.error("--tone requires --campaign")
    if args.shift and not (args.campaign or args.through_foundry):
        parser.error("--shift requires --campaign or --through-foundry")
    if args.campaign:
        args.through_foundry = True
    engine = args.godot
    if not subprocess.check_output([engine, "--version"], text=True).startswith("4.8."):
        raise SystemExit("Godot 4.8 required")
    pack = args.pack.resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix="audit-") as root:
        home = Path(root).resolve()
        route = home / "route.gd"
        route.write_text(script())
        boot = home / "boot.gd"
        boot.write_text(BOOT)
        capture = ""
        if args.capture:
            args.capture.mkdir(parents=True, exist_ok=False)
            capture = str(args.capture.resolve())
        env = dict(os.environ, HOME=str(home), CFFIXED_USER_HOME=str(home),
                   XDG_DATA_HOME=str(home / "data"), BRIDGE_REPLY=args.reply,
                   LIGHT_ROAD="1" if args.causeway else "0", SHIFT_FACE=args.shift or "", SKIFF_GIFT=args.skiff or "", RIFT_ANSWER=args.campaign or "", LAKE_TONE=args.tone or "", RESCUE_CREWS=str(args.crews),
                   ROUTE_SHOTS=capture, ROUTE_SCRIPT=str(route), THROUGH_FOUNDRY="1" if args.through_foundry else "0")
        command = [engine, "--main-pack", str(pack), "--script", str(boot),
                   "--fixed-fps", "30", "--audio-driver", "Dummy", "--quit-after", "30000"]
        if args.verbose:
            command.append("--verbose")
        if not capture:
            command.append("--headless")
        run = subprocess.run(command, cwd=home, env=env, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, text=True, timeout=360)
        print(run.stdout, end="")
        if (run.returncode or "ROUTE_DONE " + args.reply not in run.stdout
                or "failed=0" not in run.stdout or "ERROR:" in run.stdout
                or (args.through_foundry and f"WORKS_END boss=true won=true calls={args.crews}" not in run.stdout)
                or (args.causeway and "ROAD_ROUTE lit=true" not in run.stdout)
                or (args.shift and f"SHIFT_ROUTE face={args.shift} " not in run.stdout)
                or (args.campaign and f"ICE_POST_DONE tone={args.tone or ''} " not in run.stdout)
                or (args.campaign and f"CAMPAIGN_INPUT_DONE {args.campaign}" not in run.stdout)
                or (args.campaign and f"ROUTE_MENU_EXIT {args.reply}" not in run.stdout)
                or run.stdout.count("ROUTE_RESUME ") != (2 if args.reply == "bell" else 0) + 2 * bool(args.campaign)):
            raise SystemExit("Incomplete demo walkthrough")


if __name__ == "__main__":
    main()
