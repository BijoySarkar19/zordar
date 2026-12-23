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


def low_pass(samples, start, end=None, ring=0.2):
    """Removes the harsh top, closing from one pitch to another like a synth."""
    end = start if end is None else end
    low = band = 0.0
    out, count = [], len(samples)
    for i, x in enumerate(samples):
        cut = start * (end / start) ** (i / count)
        f = 2 * math.sin(math.pi * min(cut, RATE / 7) / RATE)
        low += f * band
        band += f * (x - low - (1 - ring) * band)
        out.append(low)
    return out


def warm(samples, drive=1.6):
    """Rounds off the peaks, which makes a sound fuller without being louder."""
    return [math.tanh(x * drive) for x in samples]


def room(samples, size=0.03, amount=0.25, tail=0.35):
    """A short echo, so a sound seems to happen somewhere."""
    out = list(samples) + [0.0] * int(tail * RATE)
    dry = list(out)
    for scale, gain in ((1.0, 0.72), (1.37, 0.66), (1.79, 0.6), (2.23, 0.52)):
        step = int(size * scale * RATE)
        line, dull = [0.0] * step, 0.0
        for i, x in enumerate(dry):
            back = line[i % step]
            dull = dull * 0.45 + back * 0.55
            line[i % step] = x + dull * gain
            out[i] += back * amount
    fade = int(0.08 * RATE)
    for i in range(fade):
        out[-1 - i] *= i / fade
    return out


def notes(pitches, gap, length, **kind):
    return mix(*[(i * gap, tone(length, p, **kind)) for i, p in enumerate(pitches)])


def bell(pitch, length, volume=1.0):
    """A soft, glassy note for menus and good news."""
    return mix(
        (0, tone(length, pitch, decay=4.5, volume=volume)),
        (0, tone(length * 0.7, pitch * 2.0, decay=7, volume=volume * 0.35)),
        (0, tone(length * 0.35, pitch * 3.01, decay=9, volume=volume * 0.18)),
    )


def chime(pitches, gap, length, volume=1.0):
    return room(mix(*[(i * gap, bell(p, length, volume)) for i, p in enumerate(pitches)]), 0.041, 0.16, 0.4)


def blaster(length, high, low, weight, body=6.0, seed=1):
    """A bright snap, a falling beam and a low thump. Clearly a toy laser."""
    beam = low_pass(
        mix((0, tone(length, high, low, "saw", body)), (0, tone(length, high * 1.012, low * 1.01, "saw", body, volume=0.8))),
        6000, 500, 0.45,
    )
    snap = low_pass(noise(0.035, 0.1, 8, 0.7, seed), 7000, 2000)
    thump = tone(length * 0.9, 190, 48, "sine", 5, volume=weight)
    return room(warm(mix((0, beam), (0, snap), (0, thump))), 0.023, 0.13, 0.22)


def click(pitch, seed=1, volume=1.0):
    """One small mechanical movement."""
    return mix(
        (0, low_pass(noise(0.03, 0.1, 9, volume, seed), 5200, 1500, 0.5)),
        (0, tone(0.045, pitch, pitch * 0.7, "triangle", 8, volume=volume * 0.5)),
    )


SOUNDS = {
    # Laser-like on purpose, so nobody mistakes them for a real gun.
    "rifle": blaster(0.22, 1900, 230, 0.7),
    "smg": blaster(0.12, 2300, 480, 0.4, 5.0, 2),
    "shotgun": blaster(0.38, 950, 70, 1.3, 5.5, 3),
    "sniper": room(warm(mix(
        (0, blaster(0.6, 3000, 90, 1.1, 5.0, 4)),
        (0.05, low_pass(tone(0.6, 520, 70, "saw", 3.5, volume=0.5), 2400, 200)),
    )), 0.047, 0.2, 0.5),
    "reload": room(mix((0, click(900, 5)), (0.17, click(620, 6, 0.8)), (0.2, tone(0.1, 380, 720, "triangle", 5, volume=0.3)), (0.33, click(1250, 7, 1.2))), 0.017, 0.12, 0.12),
    # Back, then forward, to put the next shot in.
    "pump": room(mix(
        (0, low_pass(noise(0.09, 0.3, 3, 0.5, 23), 1200, 3200)),
        (0.06, click(520, 24, 1.1)),
        (0.2, low_pass(noise(0.08, 0.3, 3, 0.5, 25), 3000, 1100)),
        (0.27, click(760, 26, 1.3)),
    ), 0.019, 0.14, 0.14),
    "bolt": room(mix(
        (0, click(1350, 27, 0.8)),
        (0.1, low_pass(noise(0.11, 0.2, 3, 0.45, 28), 1600, 4400)),
        (0.2, click(800, 29)),
        (0.38, low_pass(noise(0.11, 0.2, 3, 0.45, 30), 4200, 1500)),
        (0.49, click(980, 31)),
        (0.6, click(1500, 32, 1.1)),
    ), 0.019, 0.14, 0.16),
    "empty": click(420, 8, 0.7),
    "swap": room(mix((0, low_pass(noise(0.14, 0.4, 3, 0.4, 9), 900, 4200)), (0.11, click(1000, 10))), 0.017, 0.12, 0.12),
    "pickup": chime([659, 880, 1319], 0.07, 0.24),
    "pin": room(mix((0, click(1500, 11, 0.8)), (0.02, tone(0.4, 3050, 3020, decay=7, volume=0.45)), (0.02, tone(0.3, 4610, 4600, decay=9, volume=0.25))), 0.019, 0.15, 0.25),
    "tick": mix((0, click(1700, 12, 0.7)), (0, tone(0.05, 1480, 1400, "sine", 7, volume=0.6))),
    "blast": room(warm(mix(
        (0, low_pass(noise(1.0, 0.2, 5, 1.6, 13), 3800, 110, 0.3)),
        (0, tone(0.9, 150, 28, "sine", 3.5, volume=1.4)),
        (0, tone(0.12, 900, 90, "saw", 6, volume=0.5)),
    ), 2.2), 0.061, 0.24, 0.6),
    # A wet cartoon splat, then a bright ring that says it was the head.
    "hit_head": room(mix(
        (0, click(2100, 14)),
        (0, low_pass(noise(0.2, 0.25, 5, 1.5, 21), 2600, 260, 0.55)),
        (0.02, tone(0.13, 420, 90, "sine", 4, volume=0.9)),
        (0.07, low_pass(noise(0.12, 0.3, 6, 0.8, 22), 1500, 350, 0.6)),
        (0.05, bell(1976, 0.2, 0.7)),
        (0.11, bell(2637, 0.3, 0.8)),
    ), 0.019, 0.12, 0.2),
    "hit_body": mix((0, click(1300, 15)), (0.005, bell(1319, 0.18, 0.9))),
    "hit_limb": mix((0, click(900, 16, 0.8)), (0.005, bell(880, 0.14, 0.7))),
    "hurt": warm(mix((0, low_pass(tone(0.26, 260, 85, "saw", 5), 1800, 250, 0.4)), (0, low_pass(noise(0.12, 0.4, 6, 0.7, 17), 2200, 300)), (0, tone(0.2, 110, 50, "sine", 4)))),
    "heal": chime([392, 523, 659, 784], 0.1, 0.45),
    "low": mix((0, low_pass(tone(0.13, 92, 55, "sine", 4), 400)), (0.18, low_pass(tone(0.16, 82, 48, "sine", 4, volume=0.75), 400))),
    "eliminated": room(low_pass(notes([392, 311, 233], 0.16, 0.5, shape="saw", decay=4.5, volume=0.8), 2600, 350, 0.35), 0.053, 0.22, 0.5),
    "knockout": room(mix((0, click(1700, 18)), (0.0, bell(1047, 0.25)), (0.08, bell(1319, 0.25)), (0.16, bell(2093, 0.5))), 0.037, 0.18, 0.4),
    "respawn": room(mix((0, low_pass(tone(0.6, 160, 880, "saw", 1.5, 0.12, 0.5), 500, 4200, 0.4)), (0.42, bell(1047, 0.4, 0.8))), 0.043, 0.18, 0.35),
    "count": room(bell(587, 0.22), 0.029, 0.14, 0.18),
    "start": room(mix((0, bell(1175, 0.7)), (0, bell(1760, 0.6, 0.6)), (0, tone(0.3, 140, 50, "sine", 4, volume=0.8))), 0.047, 0.2, 0.45),
    "minute": chime([988, 988], 0.22, 0.3),
    "win": chime([523, 659, 784, 1047, 1319], 0.12, 0.7),
    "loss": chime([440, 392, 349, 262], 0.19, 0.6),
    "draw": chime([440, 494, 440], 0.17, 0.5),
    "tap": mix((0, tone(0.05, 1050, 1250, "sine", 7, volume=0.6)), (0, low_pass(noise(0.012, 0.1, 8, 0.3, 19), 4000))),
    "open": low_pass(noise(0.22, 0.3, 2.5, 0.5, 20), 500, 3600, 0.3),
    "warning": room(mix((0, bell(740, 0.24)), (0.17, bell(587, 0.34))), 0.029, 0.15, 0.25),
}

# How loud each sound feels beside the others, from 0 to 1.
QUIET = {"tap": 0.35, "open": 0.3, "tick": 0.6, "empty": 0.5, "swap": 0.6, "reload": 0.65, "pump": 0.65, "bolt": 0.6, "count": 0.6, "hit_limb": 0.7, "low": 0.8}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, samples in SOUNDS.items():
        peak = max(abs(s) for s in samples)
        data = [int(s / peak * 0.88 * QUIET.get(name, 1) * 32767) for s in samples]
        with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
            f.setparams((1, 2, RATE, 0, "NONE", ""))
            f.writeframes(struct.pack(f"<{len(data)}h", *data))
    size = sum(p.stat().st_size for p in OUT.glob("*.wav"))
    print(f"{len(SOUNDS)} sounds, {size / 1000:.0f} KB")


if __name__ == "__main__":
    main()
