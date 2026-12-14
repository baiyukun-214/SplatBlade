"""Render the paired Rift themes, reusing the project's standard-library instruments."""
import math
import random
import runpy
from pathlib import Path

bank = runpy.run_path(str(Path(__file__).with_name("generate-bgm.py")))
sr = bank["SR"]


def theme(combat):
    # 16 bars of 6/8. The three syllables D-A-E recur at half speed over the islands.
    beat = .25 if combat else .375
    n = round(16*6*beat*sr)
    left, right = [0.]*n, [0.]*n
    harmony = [(38,45,53,64),(34,41,50,57),(36,43,52,62),(33,40,50,55),
               (38,45,53,60),(41,48,57,64),(31,43,50,58),(33,40,49,55),
               (34,41,53,57),(36,43,52,55),(38,45,53,64),(41,48,55,57),
               (31,43,53,58),(34,41,53,62),(33,40,50,57),(33,40,49,55)]
    tune = [(74,69,76),(74,0,65),(67,72,76),(74,0,69),
            (69,74,77),(79,0,76),(74,70,67),(69,0,73),
            (74,77,81),(79,0,76),(77,76,74),(72,69,65),
            (67,70,74),(77,0,74),(76,74,69),(73,0,0)]

    def note(kind, start, length, key, gain, pan):
        bank["synth_note_"+kind](left,right,start*beat,length*beat,key,gain,pan)

    for i, (bass, fifth, third, color) in enumerate(harmony):
        t = i*6
        note("pad", t-.22+96 if not i else t-.22, 7.4,bass,.216,0)
        for k, pitch in enumerate((fifth, third, color)):
            note("pad", t+.18*k, 7.1, pitch,.094,(-.4,.28,.52)[k])
        for j, pitch in enumerate(tune[i]):
            if not pitch:
                continue
            base = t+(0,1.5,3)[j]
            note("bell",base,4,pitch,.091 if combat else .138,-.26)
            if i%4 in [0,2] or i>7:
                note("brass" if combat else "flute",base,1.37 if j!=2 else 2.63,
                     pitch-12,.113 if combat else .08,.14)
        for j, pitch in enumerate((bass+12,fifth+12,third+12,fifth+12,color,third+12)):
            note("pluck",t+j,2.9,pitch,.168 if combat else .079,.38*(-1)**j)
        if combat:
            for j in (0,3,5) if i%4!=3 else (0,2,3,4,5):
                bank["synth_drum"](left,right,(t+j)*beat,"kick",.26 if j in [0,3] else .14)
                note("brass",t+j,.84,bass+12,.12,0.)
            for j in [1.5,4.5,5.5]:
                bank["synth_drum"](left,right,(t+j)*beat,"snare",.053)
            if i%4==0:
                bank["synth_drum"](left,right,t*beat,"anvil",.086)
    # Early reflections and cross-channel answers wrap over the loop boundary.
    for delay, gain in [(.095,.139),(.263,.118),(beat*1.5,.124),(.84,.069)]:
        d = round(delay*sr)
        prev_l,prev_r = left[:],right[:]
        for j in range(n):
            left[j] += prev_r[j-d]*gain
            right[j] += prev_l[j-d]*gain
    bank["save_wav"]("bgm_valhara.wav" if combat else "bgm_rift.wav",left,right)


def wind():
    rng = random.Random(92)
    n = 16*sr
    channels = []
    for channel in (0,1):
        data = []
        low=high=0.
        for i in range(n):
            t = math.tau*i/n
            x = rng.uniform(-1.,1.)
            low += .029*(x-low)
            high += .005*(low-high)
            gust = .52+.29*math.sin(3*t+channel*.42)+.12*math.sin(7*t)
            air = .014*math.sin(3520*t+.8*math.sin(t*2))+.009*math.sin(5291*t)
            data.append((gust*(low-high)+air)*min(1.,i/4000,(n-i)/4000))
        channels.append(data)
    bank["save_wav"]("amb_rift.wav",*channels)


if __name__ == "__main__":
    theme(False)
    theme(True)
    wind()
