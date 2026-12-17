"""Bake the reviewed 24 fps Flow takes for Godot. Needs FFmpeg with libtheora."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "splatblade_godot/assets/videos/ultimate"
# Source suffix, zero-based first frame. Each cut ends just before the in-game hit.
CUTS = {
    "ash": ("2c06a7b5", 4),
    "lyra": ("e31de3c6", 21),
    "mia": ("8738a9e5", 21),
    "baldo": ("fb66090d", 47),
    "luna": ("30f69031", 42),
}


def inspect(path):
    data = subprocess.check_output([
        "ffprobe", "-v", "error", "-count_frames", "-show_streams", "-of", "json", path
    ])
    return json.loads(data)["streams"]


def main():
    TARGET.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=TARGET) as tmp:
        for hero, (suffix, start) in CUTS.items():
            source, = (ROOT / "tools/ult_raw").glob(f"*_{suffix}.mp4")
            movie = Path(tmp) / (hero + ".ogv")
            subprocess.run([
                os.environ.get("FFMPEG", "ffmpeg"), "-v", "error", "-xerror",
                "-i", source, "-map", "0:v:0", "-an", "-map_metadata", "-1",
                "-vf", f"trim=start_frame={start}:end_frame={start + 28},setpts=PTS-STARTPTS",
                "-r", "24", "-c:v", "libtheora", "-q:v", "9", "-pix_fmt", "yuv420p", movie
            ], check=True)
            stream, = inspect(movie)
            if (stream["codec_name"], stream["width"], stream["height"],
                    stream["r_frame_rate"], stream["nb_read_frames"]) != (
                    "theora", 1280, 720, "24/1", "28"):
                raise ValueError(f"Unexpected format for {movie.name}")
            print(hero, suffix, start, start + 27, movie.stat().st_size)
        for movie in Path(tmp).glob("*.ogv"):
            movie.replace(TARGET / movie.name)


if __name__ == "__main__":
    main()
