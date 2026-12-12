#!/usr/bin/env python3
"""Synthesises Beatdown's short sound effects into assets/audio/sfx/.

Everything is generated from oscillators and noise; nothing is sampled.
Usage: python3 tools/generate_sfx.py   (needs numpy)
"""
import os
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")
rng = np.random.default_rng(20)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def env(n, attack=0.005, release=0.05):
    e = np.ones(n)
    a, r = max(1, int(SR * attack)), max(1, int(SR * release))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def lowpass(x, alpha):
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += alpha * (v - acc)
        y[i] = acc
    return y


def save(name, x, peak=0.85):
    x = x / max(1e-9, np.abs(x).max()) * peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def tone(freq, sec, shape="sine"):
    x = t(sec)
    if shape == "saw":
        return 2 * ((x * freq) % 1) - 1
    if shape == "square":
        return np.sign(np.sin(2 * np.pi * freq * x))
    return np.sin(2 * np.pi * freq * x)


def tick():
    x = t(0.06)
    return np.sin(2 * np.pi * 1400 * x) * np.exp(-x * 90)


def hit():
    x = t(0.12)
    return (np.sin(2 * np.pi * 220 * x * (1 + np.exp(-x * 60))) + 0.3 * rng.standard_normal(len(x))) * np.exp(-x * 38)


def perfect():
    a = tone(880, 0.09) * np.exp(-t(0.09) * 25)
    b = tone(1318.5, 0.22) * np.exp(-t(0.22) * 16)
    return np.concatenate([a, b])


def miss():
    x = t(0.16)
    return tone(140, 0.16, "square") * np.exp(-x * 22) * 0.6


def horn():
    sec = 0.9
    x = sum(tone(f, sec, "saw") for f in (233.1, 234.6, 349.2, 350.9, 466.2))
    return lowpass(x, 0.35) * env(len(x), 0.02, 0.18)


def scratch():
    sec = 0.34
    x = t(sec)
    sweep = 600 + 2200 * np.abs(np.sin(np.pi * x / sec * 2))
    phase = np.cumsum(2 * np.pi * sweep / SR)
    n = lowpass(rng.standard_normal(len(x)), 0.5)
    return (np.sin(phase) * 0.6 + n * 0.7) * env(len(x), 0.004, 0.05) * (0.5 + 0.5 * np.abs(np.sin(np.pi * x / sec * 2)))


def crowd():
    sec = 1.8
    x = t(sec)
    n = lowpass(rng.standard_normal(len(x)), 0.18) - lowpass(rng.standard_normal(len(x)), 0.02)
    swell = np.minimum(x / 0.25, 1) * np.exp(-np.maximum(x - 0.5, 0) * 2.2)
    flutter = 0.75 + 0.25 * np.sin(2 * np.pi * 7 * x + rng.random() * 6)
    return n * swell * flutter


def arp(freqs, step, shape="sine"):
    parts = []
    for i, f in enumerate(freqs):
        sec = step * (2.5 if i == len(freqs) - 1 else 1)
        parts.append((tone(f, sec, shape) + 0.4 * tone(f * 2, sec)) * np.exp(-t(sec) * 7) * env(int(SR * sec)))
    return np.concatenate(parts)


def main():
    save("tick", tick(), 0.6)
    save("hit", hit(), 0.7)
    save("perfect", perfect(), 0.7)
    save("miss", miss(), 0.5)
    save("horn", horn())
    save("scratch", scratch())
    save("crowd", crowd())
    save("win", arp([523.25, 659.25, 783.99, 1046.5], 0.11))
    save("lose", arp([392.0, 329.63, 261.63, 196.0], 0.14))
    for f in sorted(os.listdir(OUT)):
        print(f, os.path.getsize(os.path.join(OUT, f)))


if __name__ == "__main__":
    main()
