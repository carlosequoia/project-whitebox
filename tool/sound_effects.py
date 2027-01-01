"""Regenerate Strataxon's short PCM effects from the bundled relay recording.
Run python tool/sound_effects.py from the project root. No third party tools.
"""
from array import array
from math import exp, pi, sin
from pathlib import Path
import random
import sys
import wave

RATE = 24000
OUT = Path('assets/sounds')
OUT.mkdir(parents=True, exist_ok=True)


def pcm(samples):
    if sys.byteorder != 'little':
        samples.byteswap()
    return samples


def save(name, samples, level):
    peak = max(map(abs, samples))
    data = array('h', (round(value * level * 32767 / peak) for value in samples))
    with wave.open(str(OUT / (name + '.wav')), 'wb') as wav:
        wav.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        wav.writeframes(pcm(data).tobytes())


def source():
    with wave.open(str(OUT / 'relay.wav'), 'rb') as wav:
        assert wav.getparams()[:3] == (1, 2, RATE)
        return pcm(array('h', wav.readframes(wav.getnframes())))


relay = source()
randomizer = random.Random(9900)


def effect(name, length, *events, level=.54):
    """Mix delayed resonances, filtered air, sweeps and relay transients."""
    samples = [0.] * round(RATE * length)
    for delay, duration, start, end, gain in events:
        phase = air = 0.
        offset = round(delay * RATE)
        count = min(round(duration * RATE), len(samples) - offset)
        for i in range(count):
            x = i / count
            t = i / RATE
            if start == 0:
                index = int(i * end)
                if index >= len(relay):
                    break
                value = relay[index] / 16384
            elif start < 0:
                air += (randomizer.uniform(-1, 1) - air) * end
                value = air * sin(pi * x) ** 2
            else:
                phase += 2 * pi * (start + (end - start) * x) / RATE
                value = (sin(phase) + .09 * sin(2.01 * phase)) * exp(-3.9*x)
            samples[offset+i] += (value * gain * min(1, t * 600)
                                  * min(1, (count-i) / (RATE * .009)))
    save(name, samples, level)


effect('startup', 1.5, (0,.2,0,1,.95), (.06,.55,-1,.19,.22),
       (.085,.48,158,988,.32), (.34,.24,0,.8,.4), (.44,.86,660,661,.53),
       (.45,.71,1321,1319,.09), (.51,.99,992,990,.19))
effect('tap', .052, (0,.052,0,2,.9), (0,.044,650,410,.38), level=.34)
effect('toggle', .096, (0,.058,0,2,.6), (.037,.059,0,1.4,1))
effect('select', .108, (0,.071,0,1.3,.38), (.003,.105,1035,895,.44))
effect('reset', .23, (0,.115,555,400,.42), (.075,.155,795,795,.5))
effect('open', .16, (0,.16,-1,.21,.38), (.01,.15,380,870,.22), level=.31)
effect('close', .15, (0,.15,-1,.19,.31), (0,.14,610,280,.27), level=.29)
effect('focus', .22, (0,.22,-1,.15,.32), (0,.205,240,640,.14), level=.32)
effect('lift', .37, (0,.2,0,.72,.86), (.025,.32,465,1060,.38), (.09,.28,-1,.32,.24))
effect('expand', .48, (0,.38,-1,.17,.43),
       *((i*.094,.165,0,.7+i*.22,.63) for i in range(4)))
effect('lock', .265, (0,.2,0,.75,.6), (.095,.17,0,1,1), (.1,.15,280,135,.58))
effect('ccd', .26, (0,.25,322,734,.43), (.07,.18,792,790,.2))
effect('core', .26, (0,.23,696,1435,.36), (.06,.2,1040,1042,.31))
effect('fetch', .066, (0,.066,1370,1040,.49), level=.31)
effect('decode', .126, (0,.056,775,920,.4), (.058,.068,1035,1110,.32), level=.33)
for name, hz in [('l1',1170),('l2',865),('l3',595)]:
    effect(name,.122,(0,.122,hz,hz*.99,.7),(.003,.065,hz*2,hz*2,.1),level=.39)
effect('miss', .177, (0,.177,536,182,.7),(.018,.14,-1,.17,.27),level=.39)
effect('ram', .298, (0,.298,258,456,.6),(.09,.15,516,640,.26),level=.37)
effect('fabric', .19, (0,.19,-1,.5,.28), (.018,.17,525,1444,.16),level=.32)
effect('execute', .087, (0,.087,424,331,.9), (0,.034,0,2,.45),level=.33)
effect('writeback', .127, (0,.082,624,748,.5), (.046,.081,0,1.9,.72),level=.35)
effect('retire', .14, (0,.089,0,1.75,.6), (.009,.13,700,691,.62),level=.37)
effect('predict', .16, (0,.16,815,879,.7), (.053,.09,1220,1219,.34),level=.4)
effect('flush', .293, (0,.29,-1,.36,.41), (0,.158,920,326,.27),(.075,.215,605,160,.25))
effect('error', .265, (0,.11,325,269,.62),(.118,.147,296,216,.59))
effect('correct', .31, (0,.206,731,732,.56),(.083,.224,1096,1098,.41))
effect('complete', .75, (0,.26,522,526,.35),(.094,.27,784,782,.45),(.202,.544,1048,1046,.35))
effect('heat', .38, (0,.38,-1,.08,.56), (0,.38,193,255,.19),level=.26)
effect('pulse', .235, (0,.212,282,214,.3),(.044,.19,531,521,.08),level=.26)
effect('invalidate', .147, (0,.111,-1,.54,.63), (.032,.115,0,1.45,.64), level=.34)
effect('ack', .102, (0,.042,0,2.2,.54), (.048,.054,0,1.8,.77), level=.35)
effect('wait', .125, (0,.07,0,.85,.35), (0,.125,285,250,.5), level=.29)
