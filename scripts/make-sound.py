#!/usr/bin/env python3
"""Writes Eidos's sounds into sounds/. All are synthesised here."""
import math, random, struct, wave
from pathlib import Path

RATE, TAU = 48000, 2 * math.pi
OUT = Path(__file__).resolve().parent.parent / "sounds"


def save(name, samples, level=0.35, fade=0.08):
    # A short fade at the end avoids a click.
    tail = int(RATE * fade)
    for i in range(tail):
        samples[-1 - i] *= i / tail
    peak = max(map(abs, samples))
    with wave.open(str(OUT / name), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", int(s / peak * level * 32767)) for s in samples))


def notes(length, score, voice, attack=0.004):
    """score: (start, pitch, loudness). voice(pitch, age) gives one note's sound."""
    samples = []
    for i in range(int(RATE * length)):
        t = i / RATE
        samples.append(sum(gain * min(1.0, (t - start) / attack) * voice(pitch, t - start)
                           for start, pitch, gain in score if t >= start))
    return samples


def lofi():
    """Two soft, slightly wobbly electric-piano notes."""
    random.seed(7)
    samples, low = [], 0.0
    for i in range(int(RATE * 1.4)):
        t = i / RATE
        value = 0.0
        for start, pitch in [(0.00, 523.25), (0.16, 783.99)]:  # C5, then G5
            age = t - start
            if age < 0:
                continue
            envelope = min(1.0, age / 0.018) * math.exp(-age * 4.2)
            phase = TAU * pitch * age + 0.9 * math.sin(TAU * 4.5 * age)  # tape wobble
            value += envelope * (math.sin(phase) + 0.22 * math.sin(2 * phase) + 0.06 * math.sin(3 * phase)
                                 + 0.35 * math.sin(phase / 2))
        value += random.uniform(-1, 1) * 0.012 * math.exp(-t * 3)  # a little dust
        low += 0.28 * (value - low)  # low-pass, for warmth
        samples.append(low * min(1.0, (1.4 - t) / 0.2))
    return samples


def partials(parts):
    """A voice made of (frequency multiple, loudness, fade speed)."""
    return lambda pitch, age: sum(a * math.exp(-age * d) * math.sin(TAU * pitch * m * age) for m, a, d in parts)


def pop(pitch, age):
    """A bubble: the pitch slides up quickly and stops."""
    phase = TAU * pitch * (age + 0.9 * (age + 0.03 * (math.exp(-age / 0.03) - 1)))
    return math.exp(-age * 28) * math.sin(phase)


def shutter():
    """A camera: two short, soft clicks, the second a little lower."""
    random.seed(11)
    samples, low = [], 0.0
    for i in range(int(RATE * 0.22)):
        t = i / RATE
        value = 0.0
        for start, pitch, gain in [(0.000, 2400.0, 0.8), (0.075, 1700.0, 1.0)]:
            age = t - start
            if age >= 0:
                value += gain * min(1.0, age / 0.001) * math.exp(-age * 90) * (
                    random.uniform(-1, 1) + 0.5 * math.sin(TAU * pitch * age))
        low += 0.45 * (value - low)  # takes the harsh edge off
        samples.append(low)
    return samples


glass = partials([(1, 1.0, 5.0), (2.76, 0.35, 9.0), (5.4, 0.12, 16.0)])
wood = partials([(1, 1.0, 11.0), (3.99, 0.28, 30.0), (9.2, 0.05, 60.0)])
bell = partials([(1, 1.0, 3.2), (2.0, 0.30, 4.5), (3.0, 0.10, 7.0), (1.003, 0.5, 3.2)])

save("notification.wav", lofi(), fade=0)   # fades out by itself
save("glass.wav", notes(1.1, [(0.00, 1318.5, 0.9), (0.11, 1760.0, 1.0)], glass), 0.30)
save("shutter.wav", shutter(), 0.40, 0.03)
save("pop.wav", notes(0.35, [(0.00, 330.0, 1.0)], pop), 0.40)
save("marimba.wav", notes(0.8, [(0.00, 587.3, 1.0), (0.10, 739.99, 0.9), (0.20, 880.0, 1.0)], wood), 0.40)
save("chime.wav", notes(1.6, [(0.00, 659.25, 1.0), (0.14, 830.6, 0.8), (0.28, 987.8, 0.9)], bell, 0.012), 0.32)
