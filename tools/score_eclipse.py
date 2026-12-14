"""Render Kain's 32-bar second movement in E minor with the game's synth bank."""
from score_rift import bank, sr


def render():
    # 120 bpm. Three unequal blows of the mine bell against the academy march.
    step = .25
    count = 32 * 8
    n = round(count * sr * step)
    l, r = [0.] * n, [0.] * n

    def note(voice, pos, duration, pitch, level, pan=0.):
        bank["synth_note_" + voice](l, r, (pos % count) * step, duration * step,
                                    pitch, level, pan)

    def drum(at, voice, level):
        bank["synth_drum"](l, r, at * step, voice, level)

    chords = [(40, 47, 55, 62), (36, 43, 52, 59), (38, 45, 54, 60),
              (35, 42, 51, 57), (33, 40, 48, 55), (31, 38, 47, 54),
              (36, 43, 52, 57), (35, 42, 51, 59)]
    sections = [(0, 1, 2, 3, 0, 5, 6, 3), (4, 5, 1, 2, 4, 6, 3, 3),
                (1, 5, 4, 0, 1, 2, 3, 3), (0, 2, 1, 3, 4, 0, 6, 3)]
    lines = [
        [(76, 71, 78), (79, 76, 71), (74, 69, 72), (71, 75, 0),
         (76, 71, 78), (79, 83, 81), (79, 76, 69), (71, 0, 75)],
        [(69, 72, 76), (74, 71, 67), (72, 76, 79), (78, 74, 0),
         (76, 72, 69), (72, 71, 69), (66, 71, 75), (78, 0, 0)],
        [(79, 76, 72), (71, 0, 74), (76, 72, 69), (67, 0, 71),
         (72, 76, 79), (81, 78, 74), (78, 75, 71), (75, 0, 78)],
        [(83, 79, 76), (81, 78, 74), (79, 76, 72), (75, 71, 0),
         (76, 72, 69), (71, 67, 64), (69, 72, 76), (78, 75, 71)]]
    for i in range(32):
        section, bar = divmod(i, 8)
        quiet = section == 2
        start = i * 8
        bass, fifth, third, color = chords[sections[section][bar]]
        for k, key in enumerate((bass, fifth, third, color)):
            note("pad", start-.25+.09*k, 9.1, key, (.19, .105, .10, .07)[k],
                 (0., -.48, .33, .58)[k])
        for j, pitch in enumerate(lines[section][bar]):
            if not pitch:
                continue
            at = start + (0, 3, 6)[j]
            note("flute" if quiet else "brass", at, 2.6 if j != 2 else 1.82,
                 pitch-12, .116, -.18)
            if quiet or not bar % 2 or section == 3:
                note("bell", at, 4.8, pitch, .105 if quiet else .074, .24)
        for k, key in enumerate((bass, fifth, third, bass+12, color, third, fifth, third)):
            if quiet and k % 2:
                continue
            note("pluck", start+k, 2.15, key+12, .096 if quiet else .139, .44*(-1)**k)
        if not quiet or bar >= 6:
            for j in ([0, 3, 6] if bar % 4 != 3 else [0, 2, 3, 5, 6, 7]):
                drum(start+j, "kick", .27 if j in (0, 6) else .18)
                note("brass", start+j, .85, bass, .14)
            for j in (2, 6, 7.5) if bar % 2 else (2, 6):
                drum(start+j, "snare", .065)
            if bar in (0, 4):
                for j in (0, 3, 6):
                    drum(start+j, "anvil", .11 if not j else .075)
    for seconds, gain in ((.073, .16), (.157, .11), (.375, .12), (.713, .075)):
        delay = round(seconds*sr)
        a, b = l[:], r[:]
        for k in range(n):
            l[k] += b[k-delay]*gain
            r[k] += a[k-delay]*gain
    bank["save_wav"]("bgm_eclipse.wav", l, r)


if __name__ == "__main__":
    render()
