"""用短促的滑音和气流噪声合成七种非语言反应声。只使用 Python 标准库。"""
from math import exp, pi, sin, tanh
from pathlib import Path
from random import Random
import struct
import wave

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / 'Resources' / 'Voice'
# 每次发声的起点、长度、起始频率、结束频率、气声、力度。
EFFECTS = {
    'hit': [(0, .13, 880, 130, .25, 1), (.075, .15, 305, 106, .12, .55)],
    'howl': [(0, .16, 349, 221, .02, .8), (.18, .14, 426, 280, .02, .8),
             (.36, .19, 525, 361, .08, .85), (.57, .60, 467, 808, .1, 1)],
    'laugh': [(i * .132, .115, 740 - 44*i, 374 - 22*i, .075, 1-.1*i) for i in range(5)],
    'cry': [(0, .39, 486, 806, .1, .86), (.35, .54, 788, 290, .09, .94),
            (1, .26, 540, 240, .13, .54)],
    'giggle': [(0, .135, 503, 811, .025, .72), (.145, .17, 756, 516, .05, .68)],
    'gaga': [(0, .16, 422, 250, .046, 1), (.205, .185, 494, 242, .06, .82)],
    'yelp': [(0, .13, 262, 897, .1, .98), (.115, .25, 895, 287, .07, .7)]
}


def render(name, calls):
    rng = Random(name)
    buf = [0.] * (int(RATE * max(t+d for t, d, *_ in calls)) + 8)
    for start, length, hz1, hz2, air, gain in calls:
        phase = 0.
        for k in range(int(RATE * length)):
            t = k / RATE
            p = t / length
            f = hz2 + (hz1-hz2)*(1-p)**1.7
            phase += 2*pi*f*(1 + .049*sin(t*49))/RATE
            envelope = (1-exp(-t*170))*max(0, 1-p**2)**1.6
            throat = sin(phase) + .39*sin(2*phase) + .25*sin(3*phase)
            sample = tanh(throat*1.6) + air*rng.uniform(-1, 1)
            buf[int(start*RATE)+k] += gain*envelope*sample
    with wave.open(str(OUT / (name+'.wav')), 'wb') as wav:
        wav.setparams((1, 2, RATE, 0, 'NONE', ''))
        wav.writeframes(b''.join(struct.pack('<h', round(x*10400)) for x in buf))


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for key, effects in EFFECTS.items():
        render(key, effects)
