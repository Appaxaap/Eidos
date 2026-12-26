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


def tape(length, score, dust=0.0, warmth=0.22, seed=3):
    """Lo-fi: soft wobbly keys behind a muffled filter, with a little crackle.
    score: (start, pitch, loudness, fade speed)."""
    random.seed(seed)
    samples, low = [], 0.0
    for i in range(int(RATE * length)):
        t = i / RATE
        value = 0.0
        for start, pitch, gain, decay in score:
            age = t - start
            if age >= 0:
                phase = TAU * pitch * age + 0.8 * math.sin(TAU * 5.0 * age)  # tape wobble
                value += gain * min(1.0, age / 0.008) * math.exp(-age * decay) * (
                    math.sin(phase) + 0.25 * math.sin(2 * phase) + 0.3 * math.sin(phase / 2))
        value += random.uniform(-1, 1) * dust * math.exp(-t * 4)
        if dust and random.random() < 0.0012:  # a speck on the record
            value += random.choice((-1, 1)) * dust * 14 * math.exp(-t * 4)
        low += warmth * (value - low)
        samples.append(low)
    return samples


def melody(length, score, voice, attack=0.004):
    """Like notes(), but each note is only worked out while it can be heard."""
    samples = [0.0] * int(RATE * length)
    for start, pitch, gain, lasts in score:
        first = int(RATE * start)
        for i in range(first, min(len(samples), first + int(RATE * lasts))):
            age = (i - first) / RATE
            samples[i] += gain * min(1.0, age / attack, (lasts - age) / 0.01) * voice(pitch, age)
    return samples


def square(pitch, age):
    """An old game console: a square wave, its corners rounded off a little."""
    return sum(math.sin(TAU * pitch * n * age) / n for n in (1, 3, 5, 7)) * math.exp(-age * 3)


def digital(pitch, age):
    """A bedside alarm clock."""
    return math.sin(TAU * pitch * age) + 0.45 * math.sin(TAU * pitch * 3 * age) + 0.2 * math.sin(TAU * pitch * 5 * age)


def hammer(pitch, age):
    """An old bell with two gongs, struck twenty times a second."""
    strike = age % 0.05
    side = 1.0 if int(age / 0.05) % 2 else 1.12
    return math.exp(-strike * 26) * sum(a * math.sin(TAU * pitch * side * m * age) for m, a in ((1, 1.0), (2.4, 0.6), (4.1, 0.35)))


def ping(pitch, age):
    """A submarine: one long note that dies away with an echo."""
    return sum(g * math.exp(-(age - d) * 3.4) * math.sin(TAU * pitch * (age - d)) for d, g in ((0, 1.0), (0.32, 0.4), (0.64, 0.18)) if age >= d)


kalimba = partials([(1, 1.0, 4.5), (2.0, 0.18, 7.0), (5.6, 0.16, 26.0), (0.5, 0.12, 5.0)])

glass = partials([(1, 1.0, 5.0), (2.76, 0.35, 9.0), (5.4, 0.12, 16.0)])
wood = partials([(1, 1.0, 11.0), (3.99, 0.28, 30.0), (9.2, 0.05, 60.0)])
bell = partials([(1, 1.0, 3.2), (2.0, 0.30, 4.5), (3.0, 0.10, 7.0), (1.003, 0.5, 3.2)])

save("notification.wav", lofi(), fade=0)   # fades out by itself
save("glass.wav", notes(1.1, [(0.00, 1318.5, 0.9), (0.11, 1760.0, 1.0)], glass), 0.30)
save("shutter.wav", shutter(), 0.40, 0.03)
# Lo-fi sounds for screenshots.
save("lofi-tape.wav", tape(0.45, [(0.00, 180.0, 1.0, 45.0), (0.07, 659.25, 0.7, 11.0)], 0.05), 0.40, 0.05)
save("lofi-keys.wav", tape(0.8, [(0.00, 349.23, 0.8, 5.0), (0.02, 440.0, 0.7, 5.0), (0.04, 659.25, 0.6, 5.0)], 0.012), 0.34, 0.15)
save("lofi-vinyl.wav", tape(0.6, [(0.00, 130.8, 1.0, 14.0), (0.09, 392.0, 0.5, 9.0)], 0.09, 0.14, 21), 0.42, 0.1)
save("lofi-drop.wav", tape(0.55, [(0.00, 783.99, 0.8, 12.0), (0.09, 523.25, 1.0, 8.0)], 0.008, 0.3), 0.34, 0.08)
save("pop.wav", notes(0.35, [(0.00, 330.0, 1.0)], pop), 0.40)
save("marimba.wav", notes(0.8, [(0.00, 587.3, 1.0), (0.10, 739.99, 0.9), (0.20, 880.0, 1.0)], wood), 0.40)
save("chime.wav", notes(1.6, [(0.00, 659.25, 1.0), (0.14, 830.6, 0.8), (0.28, 987.8, 0.9)], bell, 0.012), 0.32)
# The timer: louder, and each makes one round of a sound that repeats.
save("timer-clock.wav", melody(1.0, [(0.12 * n, 1046.5, 1.0, 0.07) for n in range(4)], digital, 0.002), 0.75, 0.01)
save("timer-bell.wav", melody(2.6, [(0.0, 1480.0, 1.0, 1.7)], hammer, 0.002), 0.75, 0.05)
save("timer-sunrise.wav", melody(3.6, [(0.22 * n, pitch, 0.6 + 0.05 * n, 2.0) for n, pitch in enumerate(
    (523.25, 659.25, 783.99, 987.77, 1174.66, 987.77, 1318.51))], kalimba), 0.8, 0.3)
save("timer-marimba.wav", melody(2.0, [(start, pitch, 1.0, 0.7) for start, pitch in (
    (0.0, 587.3), (0.15, 880.0), (0.3, 739.99), (0.45, 1174.66), (0.75, 880.0), (0.9, 1174.66))], wood), 0.85, 0.1)
save("timer-arcade.wav", melody(1.7, [(0.09 * n, pitch, 1.0, 0.12) for n, pitch in enumerate(
    (523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.51, 1567.98))] + [(0.8, 1046.5, 1.0, 0.1), (0.92, 1567.98, 1.0, 0.45)], square, 0.002), 0.65, 0.05)
save("timer-radar.wav", melody(1.8, [(0.13 * n, 740.0 * 2 ** (n / 6), 0.5 + 0.1 * n, 0.3) for n in range(6)], bell), 0.8, 0.1)
save("timer-sonar.wav", melody(2.6, [(0.0, 932.33, 1.0, 2.5)], ping, 0.01), 0.8, 0.2)
save("timer-lofi.wav", tape(3.2, [(0.00, 261.63, 0.8, 2.6), (0.03, 329.63, 0.7, 2.6), (0.06, 493.88, 0.6, 2.6), (0.60, 783.99, 0.5, 4.0),
    (0.90, 659.25, 0.5, 4.0), (1.60, 220.0, 0.8, 2.6), (1.63, 261.63, 0.7, 2.6), (1.66, 392.0, 0.6, 2.6), (2.20, 659.25, 0.5, 4.0), (2.50, 587.33, 0.5, 4.0)], 0.01, 0.3), 0.8, 0.3)
