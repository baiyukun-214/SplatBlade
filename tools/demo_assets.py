"""Source manifest for the local Steam demo. Never moves files in the worktree."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
import argparse
import json
import re
import struct
from urllib.parse import unquote, urlsplit


GAME = Path(__file__).resolve().parents[1] / "splatblade_godot"
LIBRARIES = ("nature", "medieval")
REFERENCE = re.compile(r"\b(?:nature|medieval)/(?:[\w.-]+/)*[\w.-]+\.(?:glb|png|jpe?g|webp|bin)\b")


def references(game):
    """The bridge and town store paths relative to assets/models in literal arrays."""
    sources = [game / "project.godot"]
    for root in ("scripts", "shaders", "scenes", "data", "assets"):
        sources.extend(p for p in (game / root).rglob("*")
                       if p.suffix in (".gd", ".gdshader", ".tscn", ".tres", ".json"))
    result = {}
    for source in sorted(sources):
        for ref in REFERENCE.findall(source.read_text(encoding="utf8")):
            result.setdefault(ref, set()).add(str(source.relative_to(game)))
    return {ref: sorted(users) for ref, users in sorted(result.items())}


def glb_files(path, root):
    """Read just the JSON chunk. Embedded images have no filesystem dependency."""
    with path.open("rb") as stream:
        header = stream.read(20)
        if len(header) != 20:
            raise ValueError(f"Truncated GLB: {path}")
        signature, version, length, size, chunk = struct.unpack("<4sIII4s", header)
        if ((signature, version, chunk) != (b"glTF", 2, b"JSON")
                or length != path.stat().st_size or size > length - 20):
            raise ValueError(f"Invalid GLB: {path}")
        data = json.loads(stream.read(size))
    for kind in ("images", "buffers"):
        for row in data.get(kind, []):
            uri = row.get("uri")
            if not uri or uri.startswith("data:"):
                continue
            parts = urlsplit(uri)
            filename = unquote(parts.path)
            target = (path.parent / filename).resolve()
            if (parts.scheme or parts.netloc or Path(filename).is_absolute()
                    or not target.is_relative_to(root.resolve())):
                raise ValueError(f"Non-project dependency: {path} -> {uri}")
            if not target.is_file():
                raise ValueError(f"Missing GLB dependency: {path} -> {uri}")
            yield root / target.relative_to(root.resolve())


def dependencies(game, refs, full):
    assets = game / "assets"
    models = assets / "models"
    needed = {models / name for name in refs}
    for path in assets.rglob("*.glb"):
        if (not full and path.parent in [models / lib for lib in LIBRARIES]
                and path not in needed):
            continue
        needed.update(glb_files(path, assets))
    return needed


def selection(game, full=False):
    models = game / "assets/models"
    refs = references(game)
    missing = sorted(ref for ref in refs if not (models / ref).is_file())
    if missing:
        raise ValueError("Missing required models: " + ", ".join(missing))
    if not any(ref.endswith(".glb") for ref in refs) and not full:
        raise ValueError("No model paths found. Check loader changes or use --full-model-pack.")
    needed = dependencies(game, refs, full)
    skip = set()
    if not full:
        for library in LIBRARIES:
            directory = models / library
            # Godot may persist extracted embedded images as <stem>_*.png.
            # Retain these for selected models. Literal and URI links take priority.
            stems = sorted((p.stem for p in directory.glob("*.glb")), key=len, reverse=True)
            for path in directory.rglob("*"):
                if not path.is_file():
                    continue
                source = path.with_suffix("") if path.suffix == ".import" else path
                if source in needed:
                    continue
                if source.parent == directory / "Textures" and source.suffix == ".png":
                    skip.add(path)
                elif source.parent == directory:
                    if source.suffix == ".glb":
                        skip.add(path)
                    elif source.suffix == ".png":
                        owner = next((s for s in stems if source.name.startswith(s + "_")), None)
                        if owner and directory / (owner + ".glb") not in needed:
                            skip.add(path)
    return refs, skip


def inventory(game, full=False):
    refs, skip = selection(game, full)
    groups, byte_counts, local_only = Counter(), Counter(), []
    for path in sorted((game / "assets").rglob("*")):
        if not path.is_file() or path in skip or path.name == ".DS_Store":
            continue
        key = path.relative_to(game / "assets")
        group = "/".join(key.parts[:2]) if key.parts[0] == "models" else key.parts[0]
        size = path.stat().st_size
        byte_counts[group] += size
        groups[group] += 1
        if key.parts[0] == "models":
            local_only.append({"path": str(key), "bytes": size,
                               "sha256": sha256(path.read_bytes()).hexdigest()})
    return {"policy": "full" if full else "referenced_glb",
            "static_glb_paths": {k: v for k, v in refs.items() if k.endswith(".glb")},
            "other_paths": {k: v for k, v in refs.items() if not k.endswith(".glb")},
            "excluded_glb_count": sum(p.suffix == ".glb" for p in skip),
            "excluded_source_bytes": sum(p.stat().st_size for p in skip),
            "staged_source_bytes": byte_counts, "staged_file_counts": groups,
            "model_sources": local_only}


def check_inventory(game, doc, strict=False):
    errors = []
    if strict:
        expected = {row["path"] for row in doc["model_sources"]}
        for path in (game / "assets/models").rglob("*"):
            key = str(path.relative_to(game / "assets"))
            if path.is_file() and path.name != ".DS_Store" and key not in expected:
                errors.append("Unexpected " + key)
    for row in doc["model_sources"]:
        path = game / "assets" / row["path"]
        if not path.is_file():
            errors.append("Missing " + row["path"])
        elif path.stat().st_size != row["bytes"] or sha256(path.read_bytes()).hexdigest() != row["sha256"]:
            errors.append("Changed " + row["path"])
    if errors:
        raise ValueError(f"{len(errors)} source differences\n" + "\n".join(errors[:12]))


def write_manifest(game, path, full=False):
    data = inventory(game, full)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    print(f"{len(data['static_glb_paths'])} referenced GLBs, "
          f"{data['excluded_glb_count']} library GLBs omitted, "
          f"{data['excluded_source_bytes'] / 1048576:.1f} MiB source reduction", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--write", type=Path)
    action.add_argument("--check", type=Path)
    parser.add_argument("--full-model-pack", action="store_true")
    args = parser.parse_args()
    if args.write:
        write_manifest(GAME, args.write, args.full_model_pack)
    else:
        report = json.loads(args.check.read_text())
        check_inventory(GAME, report)
        print(f"Verified {len(report['model_sources'])} local model inputs")
