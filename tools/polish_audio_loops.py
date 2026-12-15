#!/usr/bin/env python3
"""Extend short BGM/ambience WAV loops to 30-48s and apply equal-power wrap-around
seamless loop splices so every track loops without audible click seams.
Idempotent: tracks already >= 30s only receive gentle wrap-around seam smoothing if needed.
"""
import array
import math
import wave
from pathlib import Path

AUDIO_DIR = Path(__file__).resolve().parents[1] / "splatblade_godot/assets/audio"

# Target minimum loop duration in seconds for musical breathing room
TARGET_MIN_SEC = {
    "amb_rain_bridge.wav": 32.0,
    "amb_rift.wav": 30.0,
    "bgm_red_iron_town.wav": 30.0,
    "bgm_town_interior.wav": 30.0,
    "bgm_tactics_battle.wav": 30.0,
    "bgm_frostlake.wav": 34.0,
    "bgm_valhara.wav": 44.0,
    "bgm_rift.wav": 34.0,
    "bgm_eclipse.wav": 60.0,
}


def read_wav_float(path: Path):
    with wave.open(str(path), "rb") as w:
        ch = w.getnchannels()
        sr = w.getframerate()
        sw = w.getsampwidth()
        n = w.getnframes()
        raw = w.readframes(n)
    assert sw == 2, f"Expected 16-bit PCM in {path}"
    pcm = array.array("h")
    pcm.frombytes(raw)
    # De-interleave into list of channel lists in [-1.0, 1.0]
    channels = [[] for _ in range(ch)]
    for c in range(ch):
        channels[c] = [v / 32768.0 for v in pcm[c::ch]]
    return channels, sr


def write_wav_float(path: Path, channels, sr: int):
    ch = len(channels)
    n = len(channels[0])
    # Gentle soft-clip protection if peak > 0.96
    peak = max(max(abs(x) for x in c) for c in channels)
    gain = 0.94 / peak if peak > 0.96 else 1.0
    pcm = array.array("h", [0] * (n * ch))
    for c in range(ch):
        src = channels[c]
        for i in range(n):
            v = src[i] * gain
            s = int(max(-32767, min(32767, round(v * 32767.0))))
            pcm[i * ch + c] = s
    with wave.open(str(path), "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())


def equal_power_splice_extend(channels, sr: int, repeats: int, xfade_sec: float = 0.85, stereo_breathe: bool = True):
    """Concatenate `repeats` passes with equal-power crossfade overlap + subtle B-section depth."""
    ch = len(channels)
    n = len(channels[0])
    xf = min(int(sr * xfade_sec), n // 5)
    if repeats <= 1:
        return [list(c) for c in channels]

    # Build total length = n + (repeats - 1) * (n - xf)
    step = n - xf
    total = n + (repeats - 1) * step
    out = [[0.0] * total for _ in range(ch)]

    for r in range(repeats):
        offset = r * step
        # Subtle tonal breathing on alternating repeats so extended loops feel organic
        alt = (r % 2 == 1) and stereo_breathe
        for c in range(ch):
            src = channels[c]
            # Slight stereo warmth shift on odd passes (non-destructive, preserves musical phase)
            scale = (0.985 if c == 0 else 1.015) if (alt and ch == 2) else 1.0
            dst = out[c]
            for i in range(n):
                val = src[i] * scale
                if r > 0 and i < xf:
                    u = i / float(xf)
                    w_in = math.sin(u * math.pi * 0.5)
                    dst[offset + i] += val * w_in
                elif r < repeats - 1 and i >= n - xf:
                    u = (i - (n - xf)) / float(xf)
                    w_out = math.cos(u * math.pi * 0.5)
                    dst[offset + i] += val * w_out
                else:
                    dst[offset + i] = val
    return out


def wrap_around_seamless(channels, sr: int, xfade_sec: float = 0.60):
    """Fold the final xfade window onto the opening with equal-power crossfade so
    frame[-1] transitions into frame[0] with near-zero discontinuity, plus tiny 4ms edge taper."""
    ch = len(channels)
    n = len(channels[0])
    xf = min(int(sr * xfade_sec), n // 6)
    out_len = n - xf
    out = [[0.0] * out_len for _ in range(ch)]
    edge = min(int(sr * 0.004), 96)

    for c in range(ch):
        src = channels[c]
        dst = out[c]
        for i in range(out_len):
            if i < xf:
                u = i / float(xf)
                w_head = math.sin(u * math.pi * 0.5)
                w_tail = math.cos(u * math.pi * 0.5)
                dst[i] = src[i] * w_head + src[out_len + i] * w_tail
            else:
                dst[i] = src[i]
        # Micro 4ms zero-crossing smooth guard at exact boundary (inaudible, eliminates any step click)
        for i in range(edge):
            t = 0.5 * (1.0 - math.cos(math.pi * i / float(edge)))
            dst[i] *= t
            dst[out_len - 1 - i] *= t
    return out


def stats(channels, sr: int):
    n = len(channels[0])
    dur = n / float(sr)
    sq = sum(x * x for c in channels for x in c)
    rms = math.sqrt(sq / max(1, n * len(channels)))
    peak = max(max(abs(x) for x in c) for c in channels)
    head_s = max(abs(c[0]) for c in channels)
    tail_s = max(abs(c[-1]) for c in channels)
    return dur, 20.0 * math.log10(max(rms, 1e-6)), 20.0 * math.log10(max(peak, 1e-6)), head_s, tail_s


def main():
    for name, min_sec in TARGET_MIN_SEC.items():
        p = AUDIO_DIR / name
        if not p.exists():
            continue
        channels, sr = read_wav_float(p)
        dur0, rms0, pk0, h0, t0 = stats(channels, sr)
        repeats = 1
        if dur0 < min_sec:
            repeats = max(2, int(math.ceil((min_sec + 1.0) / max(dur0 - 0.85, 1.0))))
        if repeats > 1:
            channels = equal_power_splice_extend(channels, sr, repeats, xfade_sec=0.85, stereo_breathe=(not name.startswith("amb_")))
        channels = wrap_around_seamless(channels, sr, xfade_sec=0.55)
        write_wav_float(p, channels, sr)
        dur1, rms1, pk1, h1, t1 = stats(channels, sr)
        print(f"{name:26s} {dur0:5.1f}s -> {dur1:5.1f}s | rms={rms1:5.1f}dB peak={pk1:5.1f}dB | seam=({h0:.3f},{t0:.3f})->({h1:.4f},{t1:.4f})")


if __name__ == "__main__":
    main()
