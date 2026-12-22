#!/usr/bin/env python3
"""Make every ZORDAR sound from scratch, as small mono WAV files.

Run it after changing a recipe: python3 scripts/make_sounds.py
Only the standard library is used, and nothing is sampled from anywhere.
"""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "app" / "assets" / "sounds"


def tone(length, start, end=None, shape="sine", decay=5.0, attack=0.004, volume=1.0):
    """A note that slides from one pitch to another and fades away."""
    end = start if end is None else end
    out, phase = [], 0.0
    count = int(length * RATE)
    for i in range(count):
        t = i / count
        phase += (start * (end / start) ** t) / RATE
        x = phase % 1
        wave_ = {
            "sine": math.sin(2 * math.pi * x),
            "square": 0.6 if x < 0.5 else -0.6,
            "saw": 1.2 * x - 0.6,
            "triangle": 4 * abs(x - 0.5) - 1,
        }[shape]
        fade = math.exp(-decay * t) * min(1, i / (attack * RATE)) * min(1, (count - i) / 60)
        out.append(wave_ * fade * volume)
    return out


def noise(length, smooth=0.5, decay=6.0, volume=1.0, seed=1):
    """A hiss. A higher `smooth` makes it duller."""
    rng, last, out = random.Random(seed), 0.0, []
    count = int(length * RATE)
    for i in range(count):
        last = last * smooth + rng.uniform(-1, 1) * (1 - smooth)
        fade = math.exp(-decay * i / count) * min(1, (count - i) / 60)
        out.append(last * fade * volume / (1 - smooth) ** 0.5)
    return out


def mix(*parts):
    """Each part is (start time in seconds, samples)."""
    length = max(int(at * RATE) + len(s) for at, s in parts)
    out = [0.0] * length
    for at, samples in parts:
        begin = int(at * RATE)
        for i, value in enumerate(samples):
            out[begin + i] += value
    return out


def notes(pitches, gap, length, **kind):
    return mix(*[(i * gap, tone(length, p, **kind)) for i, p in enumerate(pitches)])


SOUNDS = {
    # Laser-like on purpose, so nobody mistakes them for a real gun.
    "rifle": mix((0, tone(0.16, 1500, 260, "saw", 6)), (0, noise(0.05, 0.3, 7, 0.5))),
    "smg": mix((0, tone(0.09, 1900, 520, "square", 6)), (0, noise(0.03, 0.2, 7, 0.4))),
    "shotgun": mix((0, tone(0.3, 700, 70, "saw", 6)), (0, noise(0.24, 0.6, 6, 0.9))),
    "sniper": mix((0, tone(0.5, 2600, 120, "saw", 6)), (0.02, tone(0.45, 1300, 60, "sine", 4, volume=0.8))),
    "reload": mix((0, noise(0.05, 0.3, 8, 0.7)), (0.16, tone(0.08, 420, 700, "square", 5, volume=0.5)), (0.28, noise(0.06, 0.2, 8, 0.9, 2))),
    "empty": mix((0, noise(0.03, 0.1, 9, 0.6)), (0, tone(0.05, 240, 180, "square", 7, volume=0.4))),
    "swap": mix((0, tone(0.1, 480, 960, "triangle", 4)), (0.09, noise(0.04, 0.2, 9, 0.6))),
    "pickup": notes([660, 880, 1320], 0.06, 0.16, shape="triangle", decay=5),
    "pin": mix((0, tone(0.3, 3100, 2900, "sine", 8)), (0.05, tone(0.25, 4200, 4100, "sine", 9, volume=0.5))),
    "tick": tone(0.05, 1750, 1500, "square", 8, volume=0.6),
    "blast": mix((0, noise(0.9, 0.86, 5, 1.0, 3)), (0, tone(0.7, 170, 32, "sine", 4))),
    "hit_head": mix((0, tone(0.14, 1800, 2400, "square", 6, volume=0.7)), (0.06, tone(0.16, 2700, 2700, "sine", 6))),
    "hit_body": tone(0.12, 900, 1200, "square", 6, volume=0.8),
    "hit_limb": tone(0.09, 620, 760, "triangle", 6),
    "hurt": mix((0, tone(0.2, 300, 110, "saw", 5)), (0, noise(0.1, 0.7, 6, 0.6, 4))),
    "heal": notes([392, 494, 587, 784], 0.09, 0.3, shape="sine", decay=4),
    "low": mix((0, tone(0.12, 95, 60, "sine", 4)), (0.17, tone(0.14, 85, 52, "sine", 4, volume=0.8))),
    "eliminated": notes([523, 392, 262], 0.13, 0.34, shape="saw", decay=5, volume=0.8),
    "knockout": notes([784, 1047, 1568], 0.07, 0.24, shape="square", decay=5, volume=0.6),
    "respawn": tone(0.45, 220, 990, "triangle", 2.5),
    "count": tone(0.12, 660, 660, "square", 5, volume=0.6),
    "start": mix((0, tone(0.5, 990, 990, "square", 4, volume=0.5)), (0, tone(0.5, 1320, 1320, "sine", 4, volume=0.7))),
    "minute": notes([880, 880], 0.2, 0.16, shape="triangle", decay=4),
    "win": notes([523, 659, 784, 1047], 0.13, 0.42, shape="triangle", decay=3.5),
    "loss": notes([440, 392, 330, 262], 0.17, 0.42, shape="triangle", decay=3.5),
    "draw": notes([440, 440, 494], 0.17, 0.34, shape="triangle", decay=3.5),
    "tap": tone(0.04, 900, 1100, "sine", 6, volume=0.5),
    "warning": notes([740, 554], 0.16, 0.2, shape="square", decay=3, volume=0.7),
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, samples in SOUNDS.items():
        peak = max(abs(s) for s in samples)
        data = [int(s / peak * 0.85 * 32767) for s in samples]
        with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
            f.setparams((1, 2, RATE, 0, "NONE", ""))
            f.writeframes(struct.pack(f"<{len(data)}h", *data))
    size = sum(p.stat().st_size for p in OUT.glob("*.wav"))
    print(f"{len(SOUNDS)} sounds, {size / 1000:.0f} KB")


if __name__ == "__main__":
    main()
