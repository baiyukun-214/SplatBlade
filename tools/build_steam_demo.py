"""Local macOS/Windows demo build. Never edits the player's project or user directory."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile
import json
import re

if __package__:
    from .demo_assets import selection, write_manifest, check_inventory
else:
    from demo_assets import selection, write_manifest, check_inventory

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "splatblade_godot"
PRESETS = {"mac": ("macOS", "macOS/SplatBlade Demo.app"),
           "windows": ("Windows Desktop", "Windows/SplatBladeDemo.exe")}


def preset(index, name):
    values = f"""
[preset.{index}]
name="{name}"
platform="{name}"
runnable=true
advanced_options=true
custom_features="steam_demo"
export_filter="all_resources"
include_filter="data/*.json,data/story/*.json,*.json"
exclude_filter="tools/*,captures/*,gemini_refs/*,assets/*/raw_*.jpg"
export_path=""
script_export_mode=2

[preset.{index}.options]
custom_template/debug=""
custom_template/release=""
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc={str(name=="macOS").lower()}
"""
    if name == "macOS":
        return values + """
binary_format/architecture="universal"
application/bundle_identifier="com.baiyk.splatblade.demo"
application/short_version="0.1.0"
application/version="0.1.0"
application/icon="res://assets/app_icon.png"
codesign/codesign=1
notarization/notarization=0
"""
    return values + """
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="/Applications/Godot 4.8.app/Contents/MacOS/Godot")
    parser.add_argument("--out", type=Path, default=ROOT/"dist"/"SteamDemo")
    parser.add_argument("--targets", nargs="+", choices=list(PRESETS), default=list(PRESETS))
    parser.add_argument("--full-model-pack", action="store_true", help="Include the complete local GLB libraries")
    parser.add_argument("--cache", type=Path, help="Optional pre-imported Godot 4.8 project")
    args = parser.parse_args()
    if not subprocess.check_output([args.godot,"--version"], text=True).startswith("4.8."):
        raise SystemExit("Install Godot 4.8 and its release templates or specify --godot")
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if not (GAME/"assets"/"models"/"village").is_dir():
        raise SystemExit("The local village model pack is missing.")
    for target in args.targets:
        dest = out / PRESETS[target][1]
        if dest.exists() or dest.with_suffix(".pck").exists():
            raise SystemExit("Choose an unused output directory with --out.")
    _, omitted = selection(GAME, args.full_model_pack)
    manifest = out / "model-inputs.json"
    write_manifest(GAME, manifest, args.full_model_pack)

    def omitted_files(directory, names):
        return [name for name in names if Path(directory) / name in omitted]

    with tempfile.TemporaryDirectory(prefix="splat-demo-") as tmp:
        stage = Path(tmp)
        for folder in ["scripts", "shaders", "scenes", "assets", "data"]:
            shutil.copytree(GAME/folder, stage/folder, ignore=omitted_files if folder == "assets" else None)
        check_inventory(stage, json.loads(manifest.read_text()), strict=True)
        config = (GAME/"project.godot").read_text()
        config, count = re.subn(r'^config/name=.*$', 'config/name="SplatBlade Demo"', config, flags=re.M)
        if count != 1:
            raise RuntimeError("Could not isolate demo saves")
        config = config.replace("[display]", "[display]\n\nwindow/size/window_width_override=1440\nwindow/size/window_height_override=810")
        if "mac" in args.targets:
            config = config.replace("[rendering]", "[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\ntextures/vram_compression/import_s3tc_bptc=true")
        # The editor initializes the custom GUI font before its importer runs.
        # Bootstrap with the engine font, then restore the exact project setting
        # for export. Only the disposable staging copy changes.
        project = stage / "project.godot"
        project.write_text(re.sub(r'^theme/custom_font=.*$', '', config, flags=re.M))
        (stage/"export_presets.cfg").write_text("".join(preset(i, PRESETS[t][0]) for i,t in enumerate(args.targets)))
        if args.cache:
            shutil.copytree(args.cache/".godot"/"imported",stage/".godot"/"imported")
        engine = [args.godot, "--headless", "--path", str(stage)]

        def run(label, command):
            log = out / (label+".log")
            print(label, flush=True)
            with log.open("w") as stream:
                status = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, cwd=stage)
            errors = [line for line in log.read_text(errors="replace").splitlines() if "ERROR:" in line]
            if status.returncode or errors:
                raise RuntimeError(str(log)+"\n"+"\n".join(errors[:8]))

        run("import", engine+["--import"])
        project.write_text(config)
        run("validate", engine+["--import"])
        for key in args.targets:
            name, path = PRESETS[key]
            dest = out/path
            dest.parent.mkdir(parents=True, exist_ok=True)
            run(key, engine+["--export-release",name,str(dest)])
            if not dest.exists():
                raise RuntimeError(f"Export did not produce {dest}")
            print(dest, flush=True)


if __name__ == "__main__":
    main()
