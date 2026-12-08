#!/usr/bin/env python3
"""
Synthesizes 6 seamless-looping retro-orchestral HD-2D BGM tracks (16-bit stereo WAV, 22050 Hz)
for SplatBlade (碎星远征) into splatblade_godot/assets/audio/.

Tracks:
  1. bgm_title_bridge.wav  — Dusk Border Bridge & Title Screen (D Major, Lute + Flute + Warm Strings)
  2. bgm_red_iron_town.wav — Red Iron Town (G Major, Folk Woodwind + Plucked Strings + Anvil Pulse)
  3. bgm_town_interior.wav — Tavern / Smithy Interior (F Major, 3/4 Hearth Harp Waltz + Cello)
  4. bgm_tactics_battle.wav — Tactical Combat (D Minor, Staccato Strings + Brass + Snare March)
  5. bgm_boss_kain.wav     — Act I Boss: Captain Kain (E Minor, Fast Ostinato + Epic Brass + Timpani)
  6. bgm_frostlake.wav     — Act II: Frostlake (A Minor, Crystalline Celesta + Aurora Pad + Wind Flute)
"""

import math
import os
import struct
import wave

SR = 22050
OUT_DIR = os.path.join(os.getcwd(), "splatblade_godot", "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)


def midi_to_hz(m):
    return 440.0 * (2.0 ** ((m - 69) / 12.0))


def synth_note_flute(buf_l, buf_r, start_s, dur_s, midi, vol=0.18, pan=0.0):
    freq = midi_to_hz(midi)
    n0 = int(start_s * SR)
    n_len = int(dur_s * SR)
    total = len(buf_l)
    gl = vol * math.cos((pan + 1.0) * math.pi * 0.25)
    gr = vol * math.sin((pan + 1.0) * math.pi * 0.25)
    for i in range(n_len):
        t = i / SR
        frac = i / max(n_len, 1)
        env = min(1.0, t / 0.045) * min(1.0, (dur_s - t) / 0.08)
        vib = 1.0 + 0.004 * math.sin(2.0 * math.pi * 5.2 * t)
        ph = 2.0 * math.pi * freq * vib * t
        s = (0.72 * math.sin(ph) + 0.20 * math.sin(2.0 * ph) + 0.08 * math.sin(3.0 * ph)) * env
        idx = (n0 + i) % total
        buf_l[idx] += s * gl
        buf_r[idx] += s * gr


def synth_note_pluck(buf_l, buf_r, start_s, dur_s, midi, vol=0.16, pan=0.0):
    freq = midi_to_hz(midi)
    n0 = int(start_s * SR)
    n_len = int(dur_s * SR)
    total = len(buf_l)
    gl = vol * math.cos((pan + 1.0) * math.pi * 0.25)
    gr = vol * math.sin((pan + 1.0) * math.pi * 0.25)
    for i in range(n_len):
        t = i / SR
        env = min(1.0, t / 0.008) * math.exp(-t * 4.8)
        ph = 2.0 * math.pi * freq * t
        s = (0.60 * math.sin(ph) + 0.28 * math.sin(2.0 * ph) + 0.12 * math.sin(3.0 * ph)) * env
        idx = (n0 + i) % total
        buf_l[idx] += s * gl
        buf_r[idx] += s * gr


def synth_note_bell(buf_l, buf_r, start_s, dur_s, midi, vol=0.14, pan=0.0):
    freq = midi_to_hz(midi)
    n0 = int(start_s * SR)
    n_len = int(dur_s * SR)
    total = len(buf_l)
    gl = vol * math.cos((pan + 1.0) * math.pi * 0.25)
    gr = vol * math.sin((pan + 1.0) * math.pi * 0.25)
    for i in range(n_len):
        t = i / SR
        env = min(1.0, t / 0.004) * math.exp(-t * 3.6)
        ph = 2.0 * math.pi * freq * t
        s = (0.65 * math.sin(ph) + 0.25 * math.sin(2.0 * ph) + 0.10 * math.sin(4.02 * ph)) * env
        idx = (n0 + i) % total
        buf_l[idx] += s * gl
        buf_r[idx] += s * gr


def synth_note_pad(buf_l, buf_r, start_s, dur_s, midi, vol=0.10, pan=0.0):
    freq = midi_to_hz(midi)
    n0 = int(start_s * SR)
    n_len = int(dur_s * SR)
    total = len(buf_l)
    gl = vol * math.cos((pan + 1.0) * math.pi * 0.25)
    gr = vol * math.sin((pan + 1.0) * math.pi * 0.25)
    for i in range(n_len):
        t = i / SR
        env = min(1.0, t / 0.25) * min(1.0, (dur_s - t) / 0.30)
        ph1 = 2.0 * math.pi * freq * t
        ph2 = 2.0 * math.pi * (freq * 1.003) * t
        s = (0.45 * math.sin(ph1) + 0.35 * math.sin(ph2) + 0.15 * math.sin(2.0 * ph1)) * env
        idx = (n0 + i) % total
        buf_l[idx] += s * gl
        buf_r[idx] += s * gr


def synth_note_brass(buf_l, buf_r, start_s, dur_s, midi, vol=0.16, pan=0.0):
    freq = midi_to_hz(midi)
    n0 = int(start_s * SR)
    n_len = int(dur_s * SR)
    total = len(buf_l)
    gl = vol * math.cos((pan + 1.0) * math.pi * 0.25)
    gr = vol * math.sin((pan + 1.0) * math.pi * 0.25)
    for i in range(n_len):
        t = i / SR
        env = min(1.0, t / 0.03) * min(1.0, (dur_s - t) / 0.06)
        ph = 2.0 * math.pi * freq * t
        # Warm brassy saw-like harmonic series (5 harmonics)
        s = (
            0.52 * math.sin(ph)
            + 0.26 * math.sin(2.0 * ph)
            + 0.14 * math.sin(3.0 * ph)
            + 0.08 * math.sin(4.0 * ph)
        ) * env
        idx = (n0 + i) % total
        buf_l[idx] += s * gl
        buf_r[idx] += s * gr


def synth_drum(buf_l, buf_r, start_s, kind="kick", vol=0.22):
    n0 = int(start_s * SR)
    dur_s = 0.18 if kind == "kick" else 0.11
    n_len = int(dur_s * SR)
    total = len(buf_l)
    seed = 12345
    for i in range(n_len):
        t = i / SR
        if kind == "kick":
            f = 125.0 * math.exp(-t * 22.0) + 42.0
            s = math.sin(2.0 * math.pi * f * t) * math.exp(-t * 14.0)
        elif kind == "anvil":
            s = (
                0.5 * math.sin(2.0 * math.pi * 920.0 * t)
                + 0.35 * math.sin(2.0 * math.pi * 1480.0 * t)
                + 0.15 * math.sin(2.0 * math.pi * 2310.0 * t)
            ) * math.exp(-t * 24.0)
        else:
            # Snare/hat filtered pseudo-noise
            seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
            noise = (seed / 0x3FFFFFFF) - 1.0
            s = (noise * 0.65 + math.sin(2.0 * math.pi * 210.0 * t) * 0.35) * math.exp(-t * 28.0)
        idx = (n0 + i) % total
        buf_l[idx] += s * vol
        buf_r[idx] += s * vol


def save_wav(filename, buf_l, buf_r):
    peak = max(max(abs(x) for x in buf_l), max(abs(x) for x in buf_r), 0.001)
    scale = min(0.86 / peak, 1.0)
    out_path = os.path.join(OUT_DIR, filename)
    frames = bytearray(len(buf_l) * 4)
    for i in range(len(buf_l)):
        lv = max(-32767, min(32767, int(buf_l[i] * scale * 32767)))
        rv = max(-32767, min(32767, int(buf_r[i] * scale * 32767)))
        struct.pack_into("<hh", frames, i * 4, lv, rv)
    with wave.open(out_path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(frames)
    print(f"Synthesized {filename} ({len(buf_l)/SR:.2f}s, {len(frames)//1024} KB)")


def build_title_bridge():
    # D Major, 8 bars @ 112 BPM (4/4) -> ~17.14s seamless loop
    beat = 60.0 / 112.0
    total_s = 32 * beat
    n = int(total_s * SR)
    bl, br = [0.0] * n, [0.0] * n
    chords = [
        [50, 57, 62, 66], [47, 54, 59, 62], [43, 50, 55, 59], [45, 52, 57, 61],
        [50, 57, 62, 66], [42, 49, 54, 57], [43, 50, 55, 59], [45, 52, 57, 64],
    ]
    for bar, ch in enumerate(chords):
        t0 = bar * 4 * beat
        for note in ch:
            synth_note_pad(bl, br, t0, 4 * beat, note, vol=0.09, pan=-0.2)
        # Gentle lute arpeggio
        arp = [ch[0], ch[1], ch[2], ch[3], ch[2], ch[1], ch[3], ch[2]]
        for step, note in enumerate(arp):
            synth_note_pluck(bl, br, t0 + step * 0.5 * beat, 0.75 * beat, note + 12, vol=0.11, pan=0.25 if step % 2 == 0 else -0.25)

    melody = [
        (0, 1.5, 74), (1.5, 0.5, 76), (2, 1.0, 78), (3, 1.0, 81),
        (4, 2.0, 78), (6, 1.0, 76), (7, 1.0, 74),
        (8, 1.5, 71), (9.5, 0.5, 74), (10, 2.0, 76),
        (12, 3.0, 73), (15, 1.0, 76),
        (16, 1.5, 74), (17.5, 0.5, 76), (18, 1.0, 78), (19, 1.0, 81),
        (20, 2.0, 85), (22, 2.0, 81),
        (24, 1.5, 79), (25.5, 0.5, 78), (26, 1.0, 76), (27, 1.0, 74),
        (28, 3.5, 74),
    ]
    for st, d, m in melody:
        synth_note_flute(bl, br, st * beat, d * beat, m, vol=0.20, pan=0.05)
    save_wav("bgm_title_bridge.wav", bl, br)


def build_red_iron_town():
    # G Major, 8 bars @ 118 BPM (4/4), lively folk-blacksmith town theme
    beat = 60.0 / 118.0
    total_s = 32 * beat
    n = int(total_s * SR)
    bl, br = [0.0] * n, [0.0] * n
    chords = [
        [43, 50, 55, 59], [48, 55, 60, 64], [50, 57, 62, 66], [43, 50, 55, 59],
        [40, 47, 52, 55], [48, 55, 60, 64], [45, 52, 57, 60], [50, 57, 62, 66],
    ]
    for bar, ch in enumerate(chords):
        t0 = bar * 4 * beat
        synth_note_pad(bl, br, t0, 4 * beat, ch[0], vol=0.10, pan=0.0)
        synth_note_pad(bl, br, t0, 4 * beat, ch[2], vol=0.08, pan=-0.3)
        for b in range(4):
            synth_note_pluck(bl, br, t0 + b * beat, 0.5 * beat, ch[b % len(ch)] + 12, vol=0.13, pan=0.3 if b % 2 else -0.3)
            if b in (0, 2):
                synth_drum(bl, br, t0 + b * beat, "kick", vol=0.12)
            if b == 3 and bar % 2 == 1:
                synth_drum(bl, br, t0 + b * beat, "anvil", vol=0.07)

    melody = [
        (0, 1.0, 79), (1, 0.5, 81), (1.5, 0.5, 79), (2, 1.0, 76), (3, 1.0, 74),
        (4, 1.5, 76), (5.5, 0.5, 79), (6, 2.0, 72),
        (8, 1.0, 74), (9, 0.5, 76), (9.5, 0.5, 78), (10, 1.0, 81), (11, 1.0, 78),
        (12, 3.0, 79), (15, 1.0, 74),
        (16, 1.0, 76), (17, 1.0, 79), (18, 1.0, 83), (19, 1.0, 79),
        (20, 1.5, 81), (21.5, 0.5, 79), (22, 2.0, 76),
        (24, 1.0, 72), (25, 1.0, 76), (26, 1.0, 79), (27, 1.0, 76),
        (28, 3.5, 74),
    ]
    for st, d, m in melody:
        synth_note_flute(bl, br, st * beat, d * beat, m, vol=0.19, pan=-0.05)
    save_wav("bgm_red_iron_town.wav", bl, br)


def build_town_interior():
    # F Major, 3/4 cozy tavern/smithy waltz, 8 bars @ 92 BPM
    beat = 60.0 / 92.0
    total_s = 24 * beat
    n = int(total_s * SR)
    bl, br = [0.0] * n, [0.0] * n
    chords = [
        [41, 48, 53, 57], [46, 53, 58, 62], [48, 55, 60, 64], [41, 48, 53, 57],
        [38, 45, 50, 53], [46, 53, 58, 62], [43, 50, 55, 58], [48, 55, 60, 64],
    ]
    for bar, ch in enumerate(chords):
        t0 = bar * 3 * beat
        synth_note_pad(bl, br, t0, 3 * beat, ch[0], vol=0.11, pan=-0.1)
        synth_note_pluck(bl, br, t0, 0.8 * beat, ch[0] + 12, vol=0.14, pan=-0.2)
        synth_note_pluck(bl, br, t0 + beat, 0.8 * beat, ch[1] + 12, vol=0.11, pan=0.2)
        synth_note_pluck(bl, br, t0 + beat, 0.8 * beat, ch[2] + 12, vol=0.10, pan=0.25)
        synth_note_pluck(bl, br, t0 + 2 * beat, 0.8 * beat, ch[3] + 12, vol=0.10, pan=0.15)

    melody = [
        (0, 2.0, 69), (2, 1.0, 72),
        (3, 2.0, 74), (5, 1.0, 72),
        (6, 2.0, 76), (8, 1.0, 72),
        (9, 3.0, 69),
        (12, 1.5, 74), (13.5, 0.5, 72), (14, 1.0, 69),
        (15, 2.0, 70), (17, 1.0, 69),
        (18, 2.0, 67), (20, 1.0, 69),
        (21, 3.0, 72),
    ]
    for st, d, m in melody:
        synth_note_bell(bl, br, st * beat, d * beat, m, vol=0.14, pan=-0.1)
        synth_note_flute(bl, br, st * beat, d * beat, m, vol=0.12, pan=0.1)
    save_wav("bgm_town_interior.wav", bl, br)


def build_tactics_battle():
    # D Minor, 8 bars @ 126 BPM (4/4), tactical march with staccato strings & heroic brass
    beat = 60.0 / 126.0
    total_s = 32 * beat
    n = int(total_s * SR)
    bl, br = [0.0] * n, [0.0] * n
    bass_prog = [38, 38, 46, 48, 38, 41, 43, 45]
    for bar, root in enumerate(bass_prog):
        t0 = bar * 4 * beat
        for step in range(8):
            st = t0 + step * 0.5 * beat
            synth_note_pluck(bl, br, st, 0.35 * beat, root + (12 if step % 2 == 1 else 0), vol=0.15, pan=-0.2)
        for b in range(4):
            synth_drum(bl, br, t0 + b * beat, "kick" if b in (0, 2) else "snare", vol=0.18 if b in (0, 2) else 0.12)
            if b == 3:
                synth_drum(bl, br, t0 + (b + 0.5) * beat, "snare", vol=0.09)

    melody = [
        (0, 1.0, 69), (1, 0.5, 70), (1.5, 0.5, 69), (2, 1.0, 65), (3, 1.0, 62),
        (4, 1.5, 69), (5.5, 0.5, 72), (6, 2.0, 74),
        (8, 1.0, 70), (9, 1.0, 74), (10, 1.0, 72), (11, 1.0, 69),
        (12, 3.0, 72), (15, 1.0, 69),
        (16, 1.0, 74), (17, 0.5, 76), (17.5, 0.5, 77), (18, 1.0, 76), (19, 1.0, 74),
        (20, 1.5, 72), (21.5, 0.5, 74), (22, 2.0, 69),
        (24, 1.0, 67), (25, 1.0, 70), (26, 1.0, 69), (27, 1.0, 65),
        (28, 3.5, 69),
    ]
    for st, d, m in melody:
        synth_note_brass(bl, br, st * beat, d * beat, m, vol=0.18, pan=0.12)
    save_wav("bgm_tactics_battle.wav", bl, br)


def build_boss_kain():
    # E Minor, 8 bars @ 138 BPM (4/4), intense rival boss theme
    beat = 60.0 / 138.0
    total_s = 32 * beat
    n = int(total_s * SR)
    bl, br = [0.0] * n, [0.0] * n
    bass_prog = [40, 40, 48, 47, 40, 43, 45, 47]
    for bar, root in enumerate(bass_prog):
        t0 = bar * 4 * beat
        synth_note_pad(bl, br, t0, 4 * beat, root + 12, vol=0.10, pan=0.0)
        for step in range(8):
            st = t0 + step * 0.5 * beat
            offs = 0 if step % 4 == 0 else (7 if step % 2 == 1 else 12)
            synth_note_pluck(bl, br, st, 0.28 * beat, root + offs, vol=0.16, pan=-0.35 if step % 2 == 0 else 0.35)
        for b in range(4):
            synth_drum(bl, br, t0 + b * beat, "kick", vol=0.22)
            synth_drum(bl, br, t0 + (b + 0.5) * beat, "snare", vol=0.14)

    melody = [
        (0, 1.5, 76), (1.5, 0.5, 79), (2, 1.0, 78), (3, 1.0, 76),
        (4, 1.5, 74), (5.5, 0.5, 76), (6, 2.0, 71),
        (8, 1.0, 72), (9, 1.0, 76), (10, 1.0, 79), (11, 1.0, 81),
        (12, 3.0, 78), (15, 1.0, 79),
        (16, 1.0, 83), (17, 0.5, 81), (17.5, 0.5, 79), (18, 1.0, 78), (19, 1.0, 76),
        (20, 1.5, 79), (21.5, 0.5, 78), (22, 2.0, 74),
        (24, 1.0, 72), (25, 1.0, 74), (26, 1.0, 76), (27, 1.0, 78),
        (28, 3.5, 76),
    ]
    for st, d, m in melody:
        synth_note_brass(bl, br, st * beat, d * beat, m, vol=0.20, pan=0.08)
        synth_note_flute(bl, br, st * beat, d * beat, m + 12, vol=0.08, pan=-0.15)
    save_wav("bgm_boss_kain.wav", bl, br)


def build_frostlake():
    # A Minor, 8 bars @ 102 BPM (4/4), crystalline aurora snowfield
    beat = 60.0 / 102.0
    total_s = 32 * beat
    n = int(total_s * SR)
    bl, br = [0.0] * n, [0.0] * n
    chords = [
        [45, 52, 57, 60], [41, 48, 53, 57], [48, 55, 60, 64], [43, 50, 55, 59],
        [45, 52, 57, 60], [38, 45, 50, 53], [41, 48, 53, 57], [40, 47, 52, 56],
    ]
    for bar, ch in enumerate(chords):
        t0 = bar * 4 * beat
        for note in ch:
            synth_note_pad(bl, br, t0, 4 * beat, note, vol=0.09, pan=0.0)
        # Shimmering ice-crystal celesta bells
        for step in range(4):
            synth_note_bell(bl, br, t0 + step * beat, 1.4 * beat, ch[step % len(ch)] + 24, vol=0.11, pan=-0.4 if step % 2 == 0 else 0.4)

    melody = [
        (0, 2.0, 76), (2, 1.0, 79), (3, 1.0, 81),
        (4, 2.5, 77), (6.5, 1.5, 76),
        (8, 2.0, 72), (10, 1.0, 74), (11, 1.0, 76),
        (12, 3.5, 74),
        (16, 1.5, 81), (17.5, 0.5, 83), (18, 1.0, 84), (19, 1.0, 81),
        (20, 2.0, 77), (22, 2.0, 74),
        (24, 2.0, 76), (26, 1.0, 74), (27, 1.0, 72),
        (28, 3.5, 71),
    ]
    for st, d, m in melody:
        synth_note_flute(bl, br, st * beat, d * beat, m, vol=0.18, pan=0.0)
    save_wav("bgm_frostlake.wav", bl, br)


if __name__ == "__main__":
    build_title_bridge()
    build_red_iron_town()
    build_town_interior()
    build_tactics_battle()
    build_boss_kain()
    build_frostlake()
    print("All 6 HD-2D BGM tracks synthesized successfully.")
