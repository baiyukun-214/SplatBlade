#!/usr/bin/env python3
"""Build and install the current Godot checkout with the local Xcode account."""

import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time


SOURCE = Path(__file__).resolve().parents[1] / "splatblade_godot"
BUNDLE_ID = "com.baiyk.splatblade"
# Godot.app still holds 4.7.2 for the main branch; this checkout needs the 4.8 installed beside it.
GODOT = os.environ.get("SPLATBLADE_GODOT") or next(
    (path for path in ("/Applications/Godot 4.8.app/Contents/MacOS/Godot",
                       "/Applications/Godot.app/Contents/MacOS/Godot") if Path(path).is_file()),
    "/Applications/Godot.app/Contents/MacOS/Godot")
XCODE_ENV = dict(os.environ, DEVELOPER_DIR=os.environ.get(
    "DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer",
))


def engine_version():
    """The editor's version, after checking that it is the one this checkout targets."""
    version = subprocess.check_output([GODOT, "--version"], text=True).strip()
    features = re.search(r'^config/features=PackedStringArray\("([\d.]+)"',
                         (SOURCE / "project.godot").read_text(), re.MULTILINE)
    if not features or version.split(".")[:2] != features.group(1).split(".")[:2]:
        raise RuntimeError(
            f"This checkout targets Godot {features.group(1) if features else '?'}, "
            f"but {GODOT} is {version}. Point SPLATBLADE_GODOT at the matching editor.")
    return version


def run_step(label, command, log_path, check_godot_errors=False):
    started = time.monotonic()
    print(f"{label}…", flush=True)
    with log_path.open("w") as log:
        result = subprocess.run(command, env=XCODE_ENV, stdout=log, stderr=subprocess.STDOUT)
    if result.returncode or (check_godot_errors and re.search(
        r"^(?:SCRIPT )?ERROR:", log_path.read_text(errors="replace"), re.MULTILINE,
    )):
        raise RuntimeError(f"{label} failed. See {log_path}")
    print(f"{label}: {time.monotonic() - started:.1f}s", flush=True)


def signing_team():
    team = os.environ.get("SPLATBLADE_IOS_TEAM")
    if not team:
        project = Path.home() / "Downloads/SplatBlade-iOS/SplatBlade.xcodeproj/project.pbxproj"
        if project.is_file():
            teams = set(re.findall(r'DEVELOPMENT_TEAM\s*=\s*"?([A-Z0-9]{10})"?\s*;', project.read_text()))
            team = next(iter(teams)) if len(teams) == 1 else None
    if not team or not re.fullmatch(r"[A-Z0-9]{10}", team):
        raise RuntimeError("Set SPLATBLADE_IOS_TEAM to the Team ID from your signed Xcode project.")
    return team


def device_command(*arguments, timeout=12):
    result = subprocess.run(
        ["xcrun", "devicectl", *arguments, "--timeout", str(timeout), "--json-output", "-"],
        env=XCODE_ENV, capture_output=True, text=True,
    )
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or "Xcode could not communicate with the iPhone.")
    return json.loads(result.stdout)["result"]


def paired_iphone():
    devices = device_command("list", "devices")["devices"]
    phones = [
        device for device in devices
        if device.get("hardwareProperties", {}).get("productType", "").startswith("iPhone")
        and device.get("connectionProperties", {}).get("pairingState") == "paired"
    ]
    if len(phones) != 1:
        raise RuntimeError("Connect one paired iPhone and unlock it.")
    return phones[0]


def installed_build(device_id):
    apps = device_command(
        "device", "info", "apps", "--device", device_id,
        "--filter", f"bundleIdentifier == '{BUNDLE_ID}'",
    )["apps"]
    return apps[0]["bundleVersion"] if apps else None


def next_build(*versions):
    numbers = [(1, 0, 0)]
    for version in versions:
        if version:
            parts = tuple(int(part) for part in version.split("."))
            numbers.append((parts + (0, 0))[:3])
    major, minor, patch = max(numbers)
    carry, patch = divmod(patch + 1, 100)
    carry, minor = divmod(minor + carry, 100)
    return f"{major + carry}.{minor}.{patch}"


def sync_import_settings(stage, manifest):
    # Godot rewrites sidecars to point at iOS textures. Refresh only changed source sidecars.
    previous = json.loads(manifest.read_text()) if manifest.exists() else {}
    current = {}
    for directory, dirs, files in os.walk(SOURCE):
        dirs[:] = [name for name in dirs if name not in (".godot", "captures")]
        for name in files:
            if not name.endswith(".import"):
                continue
            source = Path(directory) / name
            relative = source.relative_to(SOURCE).as_posix()
            current[relative] = hashlib.sha256(source.read_bytes()).hexdigest()
            destination = stage / relative
            if previous.get(relative) != current[relative] or not destination.exists():
                shutil.copy2(source, destination)

    for relative in previous.keys() - current.keys():
        (stage / relative).unlink(missing_ok=True)
    manifest.write_text(json.dumps(current))


def deploy(cache, build_only, force_native, godot_version):
    phone = None if build_only else paired_iphone()
    device_id = phone["identifier"] if phone else None
    current_build = installed_build(device_id) if phone else None
    last_build = cache / "build-number"
    build = next_build(current_build, last_build.read_text().strip() if last_build.exists() else None)
    stage = cache / "project"
    stage.mkdir(exist_ok=True)
    run_step("Sync Godot files", [
        "rsync", "-a", "--delete", "--exclude=/.godot/", "--exclude=/captures/",
        "--exclude=.DS_Store", "--exclude=*.import", "--exclude=/project.godot", "--exclude=/export_presets.cfg",
        f"{SOURCE}/", f"{stage}/",
    ], cache / "sync.log")
    sync_import_settings(stage, cache / "import-settings.json")

    config = (SOURCE / "project.godot").read_text()
    icon = re.search(r'^config/icon="res://([^"]+)"', config, re.MULTILINE)
    if not icon:
        raise RuntimeError("Set config/icon in project.godot before exporting to iOS.")
    icon_path = stage / icon.group(1)
    if re.search(r"^textures/vram_compression/import_etc2_astc\s*=", config, re.MULTILINE):
        config = re.sub(r"^textures/vram_compression/import_etc2_astc.*$", "textures/vram_compression/import_etc2_astc=true", config, flags=re.MULTILINE)
    else:
        config = config.replace("[rendering]\n", "[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\n", 1)
    (stage / "project.godot").write_text(config)

    preset = f"""[preset.0]
name="iOS"
platform="iOS"
runnable=true
export_filter="all_resources"
include_filter="data/*.json"
exclude_filter="assets/sprites/raw_*.jpg,assets/portraits/raw_*.jpg,assets/textures/raw_*.jpg,assets/models/nature/DeadTree_*,assets/models/nature/PalmTree_*,assets/models/nature/Textures/*"

[preset.0.options]
application/app_store_team_id="{signing_team()}"
application/bundle_identifier="{BUNDLE_ID}"
application/short_version="1.0.0"
application/export_project_only=true
application/export_method_debug=1
icons/icon_1024x1024="res://{icon.group(1)}"
"""
    (stage / "export_presets.cfg").write_text(preset)
    native_inputs = hashlib.sha256(config.encode() + preset.encode() + godot_version.encode())
    native_inputs.update(icon_path.read_bytes())
    for relative in ("ios", "addons"):
        for path in sorted((stage / relative).rglob("*")):
            if path.is_file():
                native_inputs.update(path.relative_to(stage).as_posix().encode())
                native_inputs.update(path.read_bytes())
    native = cache / f"xcode-{native_inputs.hexdigest()[:16]}"
    godot = [GODOT, "--headless", "--path", str(stage)]
    if not (stage / ".godot/editor").is_dir():
        # A first scan creates the font cache, which Godot tries to read before importing.
        run_step("Prepare Godot import cache", [*godot, "--editor", "--import"], cache / "import.log")
    if force_native or not (native / "SplatBlade.xcodeproj/project.pbxproj").is_file():
        with tempfile.TemporaryDirectory(prefix="export-", dir=cache) as folder:
            export = Path(folder) / "SplatBlade"
            export.mkdir()
            run_step("Export Xcode project", [*godot, "--export-debug", "iOS", str(export / "SplatBlade.ipa")],
                     cache / "export.log", check_godot_errors=True)
            if native.exists():
                native.rename(Path(folder) / "Previous")
            export.rename(native)
    else:
        with tempfile.TemporaryDirectory(prefix="pack-", dir=cache) as folder:
            pack = Path(folder) / "SplatBlade.pck"
            run_step("Export iOS game data", [*godot, "--export-pack", "iOS", str(pack)],
                     cache / "export.log", check_godot_errors=True)
            pack.replace(native / pack.name)

    derived = cache / "DerivedData"
    destination = f"id={phone['hardwareProperties']['udid']}" if phone else "generic/platform=iOS"
    run_step("Build and sign in Xcode", [
        "xcodebuild", "-project", str(native / "SplatBlade.xcodeproj"), "-scheme", "SplatBlade",
        "-configuration", "Debug", "-destination", destination, "-destination-timeout", "20",
        "-derivedDataPath", str(derived), "-allowProvisioningUpdates",
        f"CURRENT_PROJECT_VERSION={build}", "build",
    ], cache / "xcode.log")
    app = derived / "Build/Products/Debug-iphoneos/SplatBlade.app"
    subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
    info = plistlib.loads((app / "Info.plist").read_bytes())
    if (info.get("CFBundleIdentifier"), info.get("CFBundleVersion")) != (BUNDLE_ID, build):
        raise RuntimeError("The signed app has an unexpected bundle identifier or build number.")
    last_build.write_text(build)
    print(f"Signed build {build}: {app}", flush=True)
    if phone:
        install_started = time.monotonic()
        device_command("device", "install", "app", "--device", device_id, str(app), timeout=120)
        if installed_build(device_id) != build:
            raise RuntimeError(f"Could not verify installed build {build}.")
        print(f"Install and verify: {time.monotonic() - install_started:.1f}s", flush=True)
        device_command("device", "process", "launch", "--device", device_id, BUNDLE_ID, timeout=25)
        print(f"Launched {build} on iPhone.", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-only", action="store_true", help="Sign the build on the Mac.")
    parser.add_argument("--full", action="store_true", help="Regenerate the native Xcode project.")
    args = parser.parse_args()
    godot_version = engine_version()
    checkout = hashlib.sha256(os.fsencode(SOURCE)).hexdigest()[:12]
    # Each engine version gets its own stage: the import cache under .godot/ does not carry over.
    release = ".".join(godot_version.split(".")[:2])
    cache = Path.home() / "Library/Caches/SplatBlade" / f"ios-{checkout}-{release}"
    cache.mkdir(parents=True, exist_ok=True)
    with (cache / "deploy.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise RuntimeError("An iOS build is already running for this checkout.") from None
        started = time.monotonic()
        deploy(cache, args.build_only, args.full, godot_version)
        print(f"Total elapsed: {time.monotonic() - started:.1f}s", flush=True)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, subprocess.SubprocessError, ValueError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
