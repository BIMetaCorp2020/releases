#!/usr/bin/env python3
"""Synthesize the BEATDOWN instrumental loops entirely in code.

Usage (from the repository root):

    python3 tools/generate_loops.py            # render every track
    python3 tools/generate_loops.py rap_01 ... # render only the given ids

Writes one file per track to ``assets/audio/<id>.wav`` (16-bit PCM, mono,
32 kHz).  Nothing is sampled or downloaded: every sound is built from
oscillators and noise with numpy and written with the stdlib ``wave`` module.

Every file is an exactly bar-aligned, seamless loop:

* length = round(bars * 4 * 60 / bpm * 32000) samples;
* every event is mixed into a circular buffer (``Song.put`` wraps with modulo
  indexing), so anything that rings past the end is folded into the start;
* bus effects (filters, reverb, echo, sidechain) are computed circularly
  (FFT based), so they have no start-up transient at the loop point;
* there is no fade in/out.

Output is deterministic: each track has its own seeded RNG, so re-running the
script produces byte-identical files.

Layout: TRACKS table -> helpers (pitch, envelopes, oscillators, filters,
effects) -> drum and instrument voices -> Song (circular sequencer) -> one
render function per style -> mastering -> main().
"""

import os
import sys
import time
import wave

import numpy as np

SR = 32000
PEAK_DB = -1.0          # peak target for every file
TARGET_RMS_DB = -12.5   # loudness target the limiter aims for

# id, title, style, bpm, key, bars
TRACKS = [
    ("rap_01", "Concrete Halo", "boombap", 90, "A minor", 4),
    ("rap_02", "Night Shift", "trap", 140, "F minor", 8),
    ("rap_03", "Cold Corner", "drill", 142, "C# minor", 8),
    ("rap_04", "Lowrider Sun", "gfunk", 94, "G minor", 4),
    ("rap_05", "Tower Block", "grime", 140, "E minor", 8),
    ("rap_06", "Crate Digger", "boombap", 86, "D minor", 4),
    ("rnb_01", "Velvet Hours", "neosoul", 78, "Eb major", 4),
    ("rnb_02", "After Midnight", "slowjam", 64, "Ab major", 4),
    ("rnb_03", "Pager Love", "newjack", 96, "F minor", 4),
    ("rnb_04", "Glass Garden", "altrnb", 110, "B minor", 4),
    ("rnb_05", "Sunday Linen", "neosoul", 84, "D major", 4),
    ("rnb_06", "Candle Wax", "slowjam", 68, "C minor", 4),
    ("rock_01", "Basement Riot", "punk", 176, "E", 8),
    ("rock_02", "Iron Cathedral", "metal", 150, "D", 8),
    ("rock_03", "Rain City", "grunge", 112, "F#", 4),
    ("rock_04", "Highway Saint", "classic", 124, "A", 4),
    ("rock_05", "Feedback Loop", "grunge", 104, "G", 4),
    ("rock_06", "Three Chords", "punk", 168, "A", 8),
    ("edm_01", "Laser Cathedral", "house", 124, "A minor", 8),
    ("edm_02", "Wobble Engine", "dubstep", 140, "F minor", 8),
    ("edm_03", "Concrete Pulse", "techno", 132, "D minor", 8),
    ("edm_04", "Liquid Sky", "dnb", 174, "G minor", 8),
    ("edm_05", "Sunrise Protocol", "house", 126, "C minor", 8),
    ("edm_06", "Gravity Well", "dubstep", 145, "E minor", 8),
]

# ---------------------------------------------------------------------------
# Pitch helpers
# ---------------------------------------------------------------------------

NOTE_PC = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5,
           "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10,
           "Bb": 10, "B": 11}
MINOR = (0, 2, 3, 5, 7, 8, 10)
MAJOR = (0, 2, 4, 5, 7, 9, 11)


def mtof(m):
    """MIDI note number -> Hz (A4 = 69 = 440 Hz)."""
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=float) - 69.0) / 12.0)


def note_to_midi(name):
    """'A4' -> 69, 'C#2' -> 37, 'Eb3' -> 51."""
    i = 2 if len(name) > 2 and name[1] in "#b" else 1
    return 12 * (int(name[i:]) + 1) + NOTE_PC[name[:i]]


def note_hz(name):
    """Note name -> Hz."""
    return float(mtof(note_to_midi(name)))


# ---------------------------------------------------------------------------
# Envelopes
# ---------------------------------------------------------------------------

def adsr(n, a=0.005, d=0.1, s=0.7, r=0.05):
    """Linear ADSR over exactly n samples (the release is always included)."""
    n = max(int(n), 2)
    na, nd = max(1, int(a * SR)), max(1, int(d * SR))
    nr = max(1, min(int(r * SR), n // 2))
    body = n - nr
    e = np.concatenate([np.linspace(0, 1, na, endpoint=False),
                        np.linspace(1, s, nd, endpoint=False),
                        np.full(max(body - na - nd, 0), s)])[:body]
    return np.concatenate([e, np.linspace(e[-1], 0, nr)])


def fade_out(x, secs=0.004):
    """Force the tail of a one-shot to zero so it can never click."""
    k = min(len(x), max(2, int(secs * SR)))
    x[-k:] *= np.linspace(1, 0, k)
    return x


def attack(x, secs=0.001):
    k = min(len(x), max(2, int(secs * SR)))
    x[:k] *= np.linspace(0, 1, k)
    return x


def norm(x, peak=1.0):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


# ---------------------------------------------------------------------------
# Oscillators (band-limited with polyBLEP)
# ---------------------------------------------------------------------------

def _phase(f, n, ph0=0.0):
    """Phase in cycles for a constant or per-sample frequency."""
    if np.ndim(f) == 0:
        return ph0 + f * np.arange(n) / SR
    return ph0 + np.cumsum(f) / SR


def sine(f, n, ph0=0.0):
    return np.sin(2 * np.pi * _phase(f, n, ph0))


def saw(f, n, ph0=0.0):
    p = _phase(f, n, ph0) % 1.0
    dt = np.broadcast_to(np.asarray(f, dtype=float) / SR, p.shape)
    y = 2.0 * p - 1.0
    m = p < dt
    t = p[m] / dt[m]
    y[m] -= t + t - t * t - 1.0
    m = p > 1.0 - dt
    t = (p[m] - 1.0) / dt[m]
    y[m] -= t * t + t + t + 1.0
    return y


def square(f, n, pw=0.5, ph0=0.0):
    return saw(f, n, ph0) - saw(f, n, ph0 + pw)


# ---------------------------------------------------------------------------
# Filters.  Biquad / one-pole transfer functions are evaluated on the FFT
# bins, which is fully vectorized.  With circular=True the buffer is treated
# as periodic (exactly what a looping bus needs); otherwise the signal is
# zero padded so the causal tail does not wrap.
# ---------------------------------------------------------------------------

def biquad(kind, fc, q=0.7071, gain_db=0.0):
    """RBJ cookbook coefficients (b, a) for 'lp', 'hp', 'bp', 'peak'."""
    w0 = 2 * np.pi * min(fc, 0.49 * SR) / SR
    c, al = np.cos(w0), np.sin(w0) / (2 * q)
    if kind == "lp":
        b = [(1 - c) / 2, 1 - c, (1 - c) / 2]
        a = [1 + al, -2 * c, 1 - al]
    elif kind == "hp":
        b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]
        a = [1 + al, -2 * c, 1 - al]
    elif kind == "bp":
        b = [al, 0.0, -al]
        a = [1 + al, -2 * c, 1 - al]
    elif kind == "peak":
        g = 10 ** (gain_db / 40)
        b = [1 + al * g, -2 * c, 1 - al * g]
        a = [1 + al / g, -2 * c, 1 - al / g]
    else:
        raise ValueError(kind)
    return np.array(b), np.array(a)


def _response(b, a, m):
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(m))
    return (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)


def _apply(x, b, a, circular):
    n = len(x)
    if circular:
        return np.fft.irfft(np.fft.rfft(x) * _response(b, a, n), n)
    m = 1 << int(np.ceil(np.log2(n + 2048)))
    return np.fft.irfft(np.fft.rfft(x, m) * _response(b, a, m), m)[:n]


def filt(x, kind, fc, q=0.7071, gain_db=0.0, circular=False):
    """Biquad filter (lp / hp / bp / peak)."""
    b, a = biquad(kind, fc, q, gain_db)
    return _apply(x, b, a, circular)


def onepole(x, fc, circular=False):
    """One-pole lowpass y[n] = (1-k) x[n] + k y[n-1]."""
    k = np.exp(-2 * np.pi * fc / SR)
    return _apply(x, np.array([1 - k, 0.0, 0.0]), np.array([1.0, -k, 0.0]), circular)


def sweep_lp(x, fc_curve, q=1.1, lo=120.0, hi=14000.0, bands=10, circular=False):
    """Time-varying lowpass: crossfade between a bank of static biquads."""
    n = len(x)
    m = n if circular else 1 << int(np.ceil(np.log2(n + 2048)))
    X = np.fft.rfft(x, m)
    pos = np.clip(np.log(np.clip(fc_curve, lo, hi) / lo) / np.log(hi / lo), 0, 1) * (bands - 1)
    out = np.zeros(n)
    for k, fc in enumerate(np.geomspace(lo, hi, bands)):
        w = np.clip(1.0 - np.abs(pos - k), 0.0, 1.0)
        if not w.any():
            continue
        b, a = biquad("lp", fc, q)
        out += w * np.fft.irfft(X * _response(b, a, m), m)[:n]
    return out


def csmooth(x, secs):
    """Circular moving average (keeps automation curves click free)."""
    w = max(1, int(secs * SR))
    c = np.cumsum(np.concatenate([x[-w:], x, x[:w]]))
    return (c[2 * w:] - c[:-2 * w]) / (2 * w)


# ---------------------------------------------------------------------------
# Effects (all circular, so tails wrap around the loop)
# ---------------------------------------------------------------------------

def fold(sig, n):
    """Fold a signal longer than n back onto a length-n loop."""
    k = -(-len(sig) // n)
    return np.pad(sig, (0, k * n - len(sig))).reshape(k, n).sum(axis=0)


def reverb(x, decay=1.2, lp=5000.0, pre=0.012, seed=7):
    """Wet signal of a noise-tail reverb, convolved circularly with x."""
    n = len(x)
    m = int((pre + decay * 1.6) * SR)
    t = np.arange(m) / SR
    ir = np.random.default_rng(seed).standard_normal(m) * np.exp(-t * 6.9 / decay)
    ir[: int(pre * SR)] = 0.0
    ir = filt(filt(ir, "lp", lp), "hp", 250.0)
    ir /= np.sqrt(np.sum(ir * ir))
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(fold(ir, n)), n)


def echo(x, delay_samples, fb=0.45, taps=5, lp=3500.0):
    """Wet signal of a feedback delay (circular, darkened)."""
    out = np.zeros(len(x))
    for k in range(1, taps + 1):
        out += fb ** k * np.roll(x, int(round(k * delay_samples)))
    return filt(out, "lp", lp, circular=True)


def softclip(x, th=0.55):
    """Linear below th, tanh knee above; output is bounded by +-1."""
    a = np.abs(x)
    y = x.copy()
    m = a > th
    y[m] = np.sign(x[m]) * (th + (1 - th) * np.tanh((a[m] - th) / (1 - th)))
    return y


def amp(x, drive=6.0, tone=3600.0):
    """Guitar amp: tanh waveshaping stages + a cabinet-ish lowpass."""
    x = norm(filt(x, "hp", 110.0, circular=True))
    y = np.tanh(drive * x)
    y = np.tanh(1.8 * y + 0.15) - np.tanh(0.15)
    y = filt(y, "lp", tone, q=0.9, circular=True)
    y = filt(y, "lp", tone * 1.35, q=0.7, circular=True)
    y = filt(y, "peak", 2200.0, q=1.0, gain_db=3.0, circular=True)
    y = filt(y, "hp", 85.0, circular=True)
    return norm(y)


# ---------------------------------------------------------------------------
# Drum voices
# ---------------------------------------------------------------------------

def kick(f_lo=48.0, f_hi=170.0, pitch_tau=0.035, amp_tau=0.16, dur=0.45,
         click=0.25, drive=1.6):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f_lo + (f_hi - f_lo) * np.exp(-t / pitch_tau)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / amp_tau)
    x += click * np.sin(2 * np.pi * 2800 * t) * np.exp(-t / 0.0015)
    return fade_out(np.tanh(drive * x) / np.tanh(drive), 0.01)


def snare(rng, tone=185.0, tone_tau=0.07, noise_tau=0.11, dur=0.32, hp=1500.0,
          body=0.55):
    n = int(dur * SR)
    t = np.arange(n) / SR
    nz = filt(filt(rng.standard_normal(n), "hp", hp), "lp", 9500.0)
    nz = norm(nz) * np.exp(-t / noise_tau)
    f = tone * (1 + 0.6 * np.exp(-t / 0.015))
    tn = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / tone_tau)
    tn += 0.5 * np.sin(2 * np.pi * np.cumsum(f * 1.78) / SR) * np.exp(-t / (tone_tau * 0.6))
    return fade_out(norm(attack(body * tn + 0.8 * nz)), 0.01)


def hat(rng, tau=0.02, dur=0.09, hp=7000.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    metal = sum(np.sign(np.sin(2 * np.pi * f * t))
                for f in (2045.0, 3071.0, 4312.0, 5229.0, 6790.0, 8123.0))
    x = filt(rng.standard_normal(n) + 0.35 * metal, "hp", hp, q=1.0)
    return fade_out(norm(attack(x * np.exp(-t / tau), 0.0005)))


def clap(rng, tail=0.07, fc=1500.0):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    env = np.zeros(n)
    for t0 in (0.0, 0.011, 0.022):
        env += (t >= t0) * np.exp(-np.maximum(t - t0, 0) / 0.004)
    env += 1.2 * (t >= 0.03) * np.exp(-np.maximum(t - 0.03, 0) / tail)
    x = filt(rng.standard_normal(n), "bp", fc, q=1.1) + \
        0.4 * filt(rng.standard_normal(n), "hp", 3000.0)
    return fade_out(norm(attack(x * env, 0.0005)), 0.01)


def rim(rng):
    n = int(0.08 * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * 1750 * t) * np.exp(-t / 0.008)
    x += 0.6 * np.sin(2 * np.pi * 480 * t) * np.exp(-t / 0.012)
    x += 0.5 * filt(rng.standard_normal(n), "bp", 3200.0, q=1.5) * np.exp(-t / 0.004) * 6
    return fade_out(norm(attack(x, 0.0003)))


def crash(rng, dur=2.4, tau=0.6):
    n = int(dur * SR)
    t = np.arange(n) / SR
    metal = sum(np.sign(np.sin(2 * np.pi * f * t + i))
                for i, f in enumerate((3117.0, 4231.0, 5413.0, 6841.0, 7919.0, 9203.0, 11087.0)))
    x = filt(rng.standard_normal(n) * 1.5 + 0.3 * metal, "hp", 3200.0, q=0.8)
    env = 0.7 * np.exp(-t / tau) + 0.3 * np.exp(-t / (tau * 0.25))
    return fade_out(norm(attack(x * env, 0.002)), 0.05)


def tom(f=110.0, dur=0.35):
    return kick(f_lo=f, f_hi=f * 1.7, pitch_tau=0.05, amp_tau=0.14, dur=dur,
                click=0.15, drive=1.2)


def sub808(f, dur, tau=0.9, drive=2.2, punch=0.6, glide=None):
    """808 sub bass.  glide=(target_hz, start_s, time_s) slides the pitch."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    fr = f * (1 + punch * np.exp(-t / 0.012))
    if glide is not None:
        tgt, st, gt = glide
        u = np.clip((t - st) / gt, 0, 1)
        u = u * u * (3 - 2 * u)
        fr = fr * (tgt / f) ** u
    x = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t / tau)
    x = np.tanh(drive * x) / np.tanh(drive)
    return fade_out(attack(x, 0.002), min(0.03, dur / 3))


# ---------------------------------------------------------------------------
# Instrument voices: voice(f_hz, dur_seconds, **kw) -> samples
# ---------------------------------------------------------------------------

def epiano(f, dur, vel=0.8):
    """FM electric piano (Rhodes-like): soft body plus a short tine."""
    n = int((dur + 0.35) * SR)
    t = np.arange(n) / SR
    ph = 2 * np.pi * f * t
    idx = (0.5 + 1.7 * vel) * np.exp(-t / 0.28) + 0.22
    body = np.sin(ph + idx * np.sin(ph))
    tine = 0.18 * vel * np.exp(-t / 0.06) * np.sin(ph + 0.6 * np.sin(14 * ph) * (14 * f < 0.45 * SR))
    env = np.exp(-t / (1.6 + 150.0 / f))
    hold = int(dur * SR)
    env[hold:] *= np.exp(-(t[hold:] - t[hold]) / 0.09) if hold < n else 1
    return fade_out(attack((body + tine) * env, 0.003), 0.02) / (1 + f / 700.0)


def subbass(f, dur):
    n = int(dur * SR)
    ph = 2 * np.pi * f * np.arange(n) / SR
    x = np.tanh(1.4 * (np.sin(ph) + 0.12 * np.sin(2 * ph)))
    return x * adsr(n, 0.012, 0.1, 0.9, 0.06)


def bass_fm(f, dur, bright=2.0, decay=0.16, sustain=0.75):
    """Plucked / fingered bass: phase-mod index decays like a filter envelope."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    ph = 2 * np.pi * f * t
    x = np.sin(ph + (bright * np.exp(-t / decay) + 0.35) * np.sin(ph)) + 0.5 * np.sin(ph)
    return x * adsr(n, 0.004, 0.25, sustain, 0.03) / 1.5


def pad_saw(f, dur, det=0.006, a=0.08, r=0.3):
    n = int((dur + r) * SR)
    x = saw(f * (1 - det), n, 0.0) + saw(f, n, 0.33) + saw(f * (1 + det), n, 0.71)
    e = adsr(n, a, 0.2, 0.85, r)
    return x * e / 3.0


def pluck(f, dur, tau=0.14, sq=0.5):
    n = int((dur + 0.05) * SR)
    t = np.arange(n) / SR
    x = saw(f, n) + sq * square(f * 1.004, n)
    return fade_out(attack(x * np.exp(-t / tau), 0.002), 0.02) / (1 + sq)


def stab_sq(f, dur, pw=0.5, tau=0.25):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = square(f, n, pw) + 0.5 * square(f * 1.007, n, pw)
    return x * np.exp(-t / tau) * adsr(n, 0.002, 0.05, 0.9, 0.015) / 1.5


def bell(f, dur, ratio=3.5, idx=2.0, tau=0.5):
    n = int((dur + 0.3) * SR)
    t = np.arange(n) / SR
    ph = 2 * np.pi * f * t
    x = np.sin(ph + idx * np.exp(-t / (tau * 0.6)) * np.sin(ratio * ph)) * np.exp(-t / tau)
    return fade_out(attack(x, 0.002), 0.03)


def guitar(f, dur, mute=False, det=1.0):
    """Raw (pre-amp) guitar string: stacked saw + pulse."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = saw(f * det, n) + 0.6 * square(f * det * 1.002, n, 0.42)
    if mute:
        x = onepole(x, 1100.0) * np.exp(-t / 0.05)
        return fade_out(attack(x, 0.001), 0.005)
    return x * adsr(n, 0.002, 0.3, 0.62, 0.02)


def clean_gtr(f, dur):
    n = int((dur + 0.4) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for d, p in ((0.997, 0.0), (1.004, 1.3)):
        ph = 2 * np.pi * f * d * t + p
        x += np.sin(ph + 1.3 * np.exp(-t / 0.25) * np.sin(2 * ph))
    return fade_out(attack(x * np.exp(-t / 0.9), 0.002), 0.05) / 2


def reese(f, dur, det=0.012):
    n = int(dur * SR)
    x = saw(f * (1 - det), n, 0.1) + saw(f * (1 + det), n, 0.6) + \
        0.35 * saw(2 * f * (1 + det / 2), n, 0.3)
    return x * adsr(n, 0.01, 0.1, 0.9, 0.03) / 2.3


def wobble(f0, n, lfo, fmin=110.0, fmax=2400.0, res=1.3, drive=2.5):
    """Wobble bass: additive saw whose harmonics follow an LFO-swept
    resonant lowpass (vectorized equivalent of a time-varying filter)."""
    fc = fmin * (fmax / fmin) ** lfo
    ph = 2 * np.pi * f0 * np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, min(72, int(0.45 * SR / f0)) + 1):
        r = k * f0 / fc
        g = (1.0 / k) / np.sqrt(1 + r ** 4) * (1 + res * np.exp(-np.log2(r) ** 2 / 0.08))
        out += g * np.sin(k * ph)
    out = np.tanh(drive * out) + 0.8 * np.sin(ph)
    return out * adsr(n, 0.004, 0.05, 1.0, 0.012) / 1.8


# ---------------------------------------------------------------------------
# Song: circular buffer sequencer for one loop
# ---------------------------------------------------------------------------

VEL = {"X": 1.0, "x": 0.8, "o": 0.5, "-": 0.28}


class Song:
    def __init__(self, tid, title, style, bpm, key, bars, seed):
        self.id, self.title, self.style = tid, title, style
        self.bpm, self.bars, self.beats = bpm, bars, bars * 4
        self.n = int(round(bars * 4 * 60.0 / bpm * SR))
        self.spb = SR * 60.0 / bpm          # samples per beat (float)
        self.beat = 60.0 / bpm              # seconds per beat
        self.rng = np.random.default_rng(seed)
        parts = key.split()
        self.pc = NOTE_PC[parts[0]]
        self.minor = len(parts) < 2 or parts[1] == "minor"
        self.scale = MINOR if self.minor else MAJOR
        self.bass = 28 + (self.pc - 4) % 12  # tonic in E1..D#2
        self.mid = self.bass + 24            # tonic in E3..D#4

    # -- buffers and placement ------------------------------------------
    def bus(self):
        return np.zeros(self.n)

    def ns(self, beats):
        return int(round(beats * self.spb))

    def put(self, buf, beat, sig, gain=1.0, late=0.0, mode="add"):
        """Mix sig into buf at a beat position, wrapping around the loop."""
        n = self.n
        if len(sig) > n:
            sig = fold(sig, n)
        m = len(sig)
        start = int(round(beat * self.spb + late * SR)) % n
        end = start + m
        op = np.add if mode == "add" else np.maximum
        if end <= n:
            buf[start:end] = op(buf[start:end], gain * sig)
        else:
            k = n - start
            buf[start:] = op(buf[start:], gain * sig[:k])
            buf[: end - n] = op(buf[: end - n], gain * sig[k:])

    def hits(self, buf, smp, pat, gain=1.0, swing=0.0, late=0.0, ht=0.0, hv=0.0,
             bars=None):
        """Step-sequence a one-shot.  pat is one bar (or a list of bars cycled)
        of X x o - (velocities) and . (rest); 16 chars = 16ths, 12 = triplets.
        swing delays odd 16ths (fraction of a step); ht/hv humanize timing (s)
        and velocity.  Returns the beat positions that were triggered."""
        pats = [pat] if isinstance(pat, str) else pat
        out = []
        for b in (range(self.bars) if bars is None else bars):
            p = pats[b % len(pats)].replace(" ", "").replace("|", "")
            st = 4.0 / len(p)
            for i, c in enumerate(p):
                v = VEL.get(c)
                if v is None:
                    continue
                beat = b * 4 + i * st
                if swing and i % 2 == 1:
                    beat += swing * st
                dt = late + (self.rng.normal(0, ht) if ht else 0.0)
                g = gain * v * (1 + (self.rng.normal(0, hv) if hv else 0.0))
                self.put(buf, beat, smp, g, dt)
                out.append(beat)
        return out

    def roll(self, buf, smp, beat, length, count, g0, g1):
        for i in range(count):
            u = i / max(count - 1, 1)
            self.put(buf, beat + length * i / count, smp, g0 + (g1 - g0) * u)

    def note(self, buf, beat, dur, midi, voice, gain=1.0, late=0.0, **kw):
        self.put(buf, beat, voice(float(mtof(midi)), dur * self.beat, **kw), gain, late)

    def chord_hit(self, buf, beat, dur, midis, voice, gain=1.0, late=0.0,
                  strum=0.0, **kw):
        for i, m in enumerate(midis):
            self.note(buf, beat, dur, m, voice, gain, late + i * strum, **kw)

    # -- harmony ---------------------------------------------------------
    def deg(self, d, base):
        """MIDI note of scale degree d (0-based, may be <0 or >6) above base."""
        return base + 12 * (d // 7) + self.scale[d % 7]

    def chord(self, d, base=None, size=4):
        """Diatonic stack of thirds on degree d (size 4 = 7th, 5 = 9th).
        Roots a fifth or more above the tonic are dropped an octave, and a
        minor 9th is omitted (it clashes)."""
        base = self.mid if base is None else base
        if self.scale[d % 7] >= 7:
            base -= 12
        ch = [self.deg(d + 2 * i, base) for i in range(size)]
        if size >= 5 and (ch[4] - ch[0]) % 12 == 1:
            ch = ch[:4]
        return ch

    def broot(self, d, base=None):
        """Bass root for degree d, kept in a low register."""
        base = self.bass if base is None else base
        off = self.scale[d % 7]
        return base + off - (12 if off >= 7 and base + off - 12 >= 27 else 0)

    # -- automation ------------------------------------------------------
    def beatpos(self):
        return np.arange(self.n) / self.spb

    def lfo(self, hz):
        """Sine LFO near hz, snapped to a whole number of cycles per loop."""
        cyc = max(1, round(hz * self.n / SR))
        return np.sin(2 * np.pi * cyc * np.arange(self.n) / self.n)

    def curve(self, points, log=False, smooth=0.03):
        """Piecewise-linear automation through (beat, value) points."""
        xs = [p[0] for p in points]
        ys = [np.log(p[1]) if log else p[1] for p in points]
        y = np.interp(self.beatpos(), xs, ys)
        y = csmooth(y, smooth)
        return np.exp(y) if log else y

    def sidechain(self, kick_beats, depth=0.8, rel_beats=0.45):
        """Gain curve that ducks on every kick and recovers (the 'pump')."""
        na, nh, nr = int(0.004 * SR), int(0.015 * SR), int(rel_beats * self.spb)
        shape = np.concatenate([np.linspace(0, 1, na, endpoint=False), np.ones(nh),
                                (1 - np.linspace(0, 1, nr)) ** 2])
        env = self.bus()
        for b in kick_beats:
            self.put(env, b, shape, mode="max", late=-0.004)
        return 1.0 - depth * env

    def lead_line(self, notes, porta=0.05, vib=0.004, vib_hz=5.5, h2=0.12):
        """Monophonic sine lead with portamento.  notes = (beat, dur, midi).
        Returns (start_beat, samples)."""
        b0 = notes[0][0]
        end = max(b + d for b, d, _ in notes)
        n = self.ns(end - b0) + int(0.15 * SR)
        lf = np.full(n, np.log2(mtof(notes[0][2])))
        gate = np.zeros(n)
        for b, d, m in notes:
            i, j = self.ns(b - b0), self.ns(b + d - b0)
            lf[i:] = np.log2(mtof(m))
            gate[i:j] = 1.0
        lf = lf[0] + onepole(lf - lf[0], 1.0 / (2 * np.pi * porta))
        env = onepole(gate, 22.0)
        t = np.arange(n) / SR
        ph = 2 * np.pi * np.cumsum(2.0 ** lf * (1 + vib * np.sin(2 * np.pi * vib_hz * t))) / SR
        x = np.sin(ph) + h2 * np.sin(2 * ph) + 0.04 * np.sin(3 * ph)
        return b0, fade_out(x * env, 0.01)


# ---------------------------------------------------------------------------
# RAP
# ---------------------------------------------------------------------------

def render_boombap(s, v):
    """Swung, dusty kick/snare/hats + bass + sampled-sounding keys stabs."""
    rng = s.rng
    K = kick(f_lo=52, f_hi=140, amp_tau=0.13, dur=0.33, drive=2.4)
    S = snare(rng, tone=200, noise_tau=0.09, hp=1100, body=0.7)
    H = hat(rng, tau=0.018)
    drums, keys, bass = s.bus(), s.bus(), s.bus()
    sw = 0.3
    kp = [["X......x..X..o..", "X..o...x..X....."],
          ["X.....x...X.....", "X.o....x.xX....."]][v]
    s.hits(drums, K, kp, 1.0, swing=sw, ht=0.003, hv=0.06)
    s.hits(drums, S, ["....X..-....X...", "....X.......X..-"], 0.8, swing=sw,
           late=0.006, ht=0.004, hv=0.06)
    s.hits(drums, H, "x.o.x.o.x.o.x.oo", 0.4, swing=sw, ht=0.004, hv=0.15)
    drums = filt(np.tanh(1.3 * drums), "lp", 7500.0, circular=True)   # dusty

    prog = [[0, 0, 5, 4], [0, 3, 5, 4]][v]
    stabs = [[(0, 1.2, 0.9), (2.5, 0.9, 0.7)],
             [(0, 0.8, 0.9), (1.5, 0.5, 0.6), (2.5, 1.0, 0.75)]][v]
    for b, d in enumerate(prog):
        ch = s.chord(d, size=5)
        for bt, du, vel in stabs:
            s.chord_hit(keys, b * 4 + bt, du, ch, epiano, 0.2 * vel, late=0.008,
                        strum=0.006, vel=vel)
        r = s.broot(d, s.bass + 12 if s.bass < 34 else s.bass)
        for bt, du, off in [(0, 1.4, 0), (1.75, 0.5, 0), (2.5, 0.5, 12), (3, 0.9, 7 if b % 2 else 0)]:
            sw_b = bt + (sw * 0.25 if (bt * 4) % 2 == 1 else 0)
            s.note(bass, b * 4 + sw_b, du, r + off, bass_fm, 0.55, bright=1.6)
    # "sampled" feel: band-limit the keys, add a touch of room
    keys = filt(filt(keys, "lp", 2600.0, circular=True), "hp", 220.0, circular=True)
    keys += 0.25 * reverb(keys, 0.8, 3000.0)
    if v:   # a little answering phrase on top for the second boom bap track
        mel = s.bus()
        for bt, du, d in [(1, 0.5, 4), (1.5, 0.5, 2), (5, 0.75, 3), (9.5, 0.5, 4),
                          (10, 1, 5), (13, 0.5, 2), (13.5, 1.0, 1)]:
            s.note(mel, bt, du, s.deg(d, s.mid + 12), bell, 0.12, tau=0.3, idx=1.2, ratio=2.0)
        keys += filt(mel, "lp", 3000.0, circular=True) + 0.4 * echo(mel, s.spb * 0.75, 0.4, 3)
    # vinyl dust: hiss plus sparse crackle
    dust = filt(rng.standard_normal(s.n), "lp", 5000.0, circular=True) * 0.006
    crack = (rng.random(s.n) > 0.9993) * rng.uniform(0.2, 1.0, s.n)
    dust += filt(crack, "bp", 2500.0, q=0.8, circular=True) * 0.25
    bass = filt(bass, "lp", 1400.0, circular=True)
    return drums * 0.85 + keys * 1.7 + bass * 0.55 + dust


def render_trap(s, v):
    """Hi-hat rolls, long 808 sub, sparse dark bell melody."""
    rng = s.rng
    K = kick(f_lo=50, f_hi=190, amp_tau=0.09, dur=0.22, drive=2.0)
    C = clap(rng)
    S = snare(rng, tone=210, noise_tau=0.12, hp=1800, body=0.35)
    H = hat(rng, tau=0.014, dur=0.06)
    OH = hat(rng, tau=0.11, dur=0.3)
    drums, sub, mel, pad = s.bus(), s.bus(), s.bus(), s.bus()
    base = s.bass + 12 if s.bass < 34 else s.bass
    roots = [0, 0, 0, 0, -4, -4, -5, -5]            # i, VI, V (below)
    for b, off in enumerate(roots):
        r = base + off
        ev = [(0, 2.5, 0), (2.75, 1.25, 0)] if b % 2 == 0 else \
             [(0, 1.5, 0), (1.5, 1.4, 0), (3.0, 1.0, 3 if off == 0 else 7)]
        for bt, du, o in ev:
            s.put(sub, b * 4 + bt, sub808(float(mtof(r + o)), du * s.beat, tau=0.8), 0.9)
            s.put(drums, b * 4 + bt, K, 0.9)
        s.put(drums, b * 4 + 2, C, 0.7)
        s.put(drums, b * 4 + 2, S, 0.45)
    s.hits(drums, H, "x.x.x.x.x.x.x.x.", 0.2, hv=0.1, bars=[0, 2, 4, 6])
    s.hits(drums, H, "x.x.x.x.x.x.....", 0.2, hv=0.1, bars=[1, 5])
    s.hits(drums, H, "x.x.x.x.x...x...", 0.2, hv=0.1, bars=[3])
    s.hits(drums, H, "x.x.x.x.x.x.....", 0.2, hv=0.1, bars=[7])
    s.roll(drums, H, 4 + 3, 1, 8, 0.1, 0.26)         # 32nds
    s.roll(drums, H, 12 + 2.5, 0.5, 3, 0.22, 0.14)   # 16th triplet
    s.roll(drums, H, 12 + 3.5, 0.5, 4, 0.12, 0.24)   # 32nds
    s.roll(drums, H, 20 + 3, 1, 6, 0.24, 0.1)        # 16th triplets
    s.roll(drums, H, 28 + 3, 0.5, 4, 0.12, 0.2)      # 32nds
    s.roll(drums, H, 28 + 3.5, 0.5, 6, 0.2, 0.28)    # 32nd triplets
    s.put(drums, 24 + 3.5, OH, 0.2)
    s.put(drums, 8 + 1.5, OH, 0.16)

    top = s.mid + 12
    motif = {0: [(0, 0.75, 4), (1.5, 0.5, 2), (2.5, 0.5, 1), (4, 1.5, 0), (6.5, 0.5, -1), (7, 1, 0)],
             8: [(0, 0.75, 4), (1.5, 0.5, 2), (2.5, 0.5, 1), (4, 1.5, 0), (6.5, 0.5, 2), (7, 1, 4)],
             16: [(0, 0.75, 5), (1.5, 0.5, 4), (2.5, 0.5, 2), (4, 1.5, 0), (6.5, 0.5, 2)],
             24: [(0, 0.75, 4), (1.5, 0.5, 6), (2.5, 0.5, 4), (4, 2.0, 1)]}
    for b0, ev in motif.items():
        for bt, du, d in ev:
            s.note(mel, b0 + bt, du, s.deg(d, top), bell, 0.2, tau=0.45, idx=1.6)
    mel = mel + 0.5 * echo(mel, s.spb * 0.75, 0.45, 4) + 0.3 * reverb(mel, 1.6, 4000.0)
    for b, off in enumerate(roots):
        d = {0: 0, -4: 5, -5: 4}[off]
        for m in s.chord(d, s.mid - 12, 3) + [s.chord(d, s.mid, 3)[1]]:
            s.note(pad, b * 4, 3.9, m, pad_saw, 0.1, a=0.3, r=0.4)
    pad = filt(pad, "lp", 900.0, circular=True)
    pad += 0.4 * reverb(pad, 2.0, 2500.0)
    return drums * 0.9 + sub * 0.5 + mel * 1.8 + pad * 1.6


def render_drill(s, v):
    """Sliding 808s, syncopated triplet-ish hats, snare on beat 3 / beat 4."""
    rng = s.rng
    K = kick(f_lo=52, f_hi=200, amp_tau=0.08, dur=0.2, drive=2.2)
    S = snare(rng, tone=230, noise_tau=0.085, hp=2000, body=0.45, dur=0.25)
    C = clap(rng, tail=0.05, fc=1900.0)
    H = hat(rng, tau=0.012, dur=0.05, hp=8000.0)
    OH = hat(rng, tau=0.09, dur=0.25)
    drums, sub, mel, pad = s.bus(), s.bus(), s.bus(), s.bus()
    # 3+3+2 hats with triplet fills
    s.hits(drums, H, ["x..x..x.x..x..x.", "x..x..x.x..x...."], 0.24, hv=0.1)
    s.hits(drums, H, ["..o.....-.o.....", "..o.....-......."], 0.2, hv=0.1)
    for b in (1, 3, 5, 7):
        s.roll(drums, H, b * 4 + 3, 1, 6, 0.12, 0.26)           # 16th triplets
    for b in (2, 6):
        s.roll(drums, H, b * 4 + 1.5, 0.5, 3, 0.2, 0.12)
    s.put(drums, 3 * 4 + 2.5, OH, 0.18)
    s.put(drums, 7 * 4 + 2.5, OH, 0.18)
    # snare: beat 3 of odd bars, beat 4 of even bars (the drill displacement)
    s.hits(drums, S, ["........X.......", "............X..."], 0.8)
    s.hits(drums, C, ["........X.......", "............X..."], 0.45)
    s.hits(drums, S, ["...............-", "......-........."], 0.5)
    kp = ["X.....X...x.....", "X..X......X.....", "X.....X..x......", "X..X...X..X....."]
    s.hits(drums, K, kp, 0.95)

    base = s.bass + 12 if s.bass < 34 else s.bass
    hz = lambda m: float(mtof(m))
    # (bar, beat, dur, note offset, slide-to offset or None, slide start beats)
    line = [(0, 0, 1.5, 0, None, 0), (0, 1.5, 1.0, 0, 12, 0.5), (0, 2.5, 1.5, 0, None, 0),
            (1, 0, 0.75, 0, None, 0), (1, 0.75, 1.75, 3, 0, 1.0), (1, 2.5, 1.5, -2, 0, 0.9),
            (2, 0, 1.5, 0, None, 0), (2, 1.5, 0.75, 0, 7, 0.3), (2, 2.25, 1.75, 0, None, 0),
            (3, 0, 0.75, -4, None, 0), (3, 0.75, 1.0, -4, -2, 0.5), (3, 1.75, 2.25, -2, 12 - 2, 1.5)]
    for rep in (0, 4):
        for b, bt, du, o, to, st in line:
            gl = None if to is None else (hz(base + to), st * s.beat, 0.09)
            s.put(sub, (b + rep) * 4 + bt, sub808(hz(base + o), du * s.beat, tau=0.7,
                                                 punch=0.4, glide=gl), 0.9)
    # dark piano-ish bell motif using the b6 / 2 colour tones
    top = s.mid + 12
    mot = [(0, 1, 4), (1.5, 0.5, 5), (2.5, 1, 4), (4, 1, 2), (5.5, 0.5, 1), (6.5, 1.5, 0),
           (8, 1, 4), (9.5, 0.5, 5), (10.5, 1, 7), (12, 1, 5), (13.5, 0.5, 4), (14.5, 1.5, 2)]
    for rep in (0, 16):
        for bt, du, d in mot:
            s.note(mel, rep + bt, du, s.deg(d, top), bell, 0.2, tau=0.35, idx=1.3, ratio=2.0)
            s.note(mel, rep + bt, du, s.deg(d, top - 12), bell, 0.1, tau=0.5, idx=0.8, ratio=1.0)
    mel = mel + 0.35 * echo(mel, s.spb * 1.5, 0.35, 3) + 0.3 * reverb(mel, 1.8, 3500.0)
    for b in range(s.bars):
        d = [0, 0, 5, 4][(b // 2) % 4] if b < 8 else 0
        for m in s.chord(d, s.mid, 3):
            s.note(pad, b * 4, 3.9, m, pad_saw, 0.07, a=0.5, r=0.5)
    pad = filt(pad, "lp", 1100.0, circular=True)
    pad += 0.5 * reverb(pad, 2.2, 2500.0)
    return drums * 0.9 + sub * 0.5 + mel * 1.6 + pad * 1.6


def render_gfunk(s, v):
    """High sine 'whistle' lead with portamento, funky bass, laid-back groove."""
    rng = s.rng
    K = kick(f_lo=50, f_hi=150, amp_tau=0.13, dur=0.32, drive=1.8)
    S = snare(rng, tone=190, noise_tau=0.1, hp=1400, body=0.6)
    C = clap(rng)
    H = hat(rng, tau=0.016)
    OH = hat(rng, tau=0.1, dur=0.28)
    drums, bass, keys, lead = s.bus(), s.bus(), s.bus(), s.bus()
    sw = 0.16
    s.hits(drums, K, ["X..x..x...X..x..", "X..x......X.x..."], 0.95, swing=sw, hv=0.05)
    s.hits(drums, S, "....X.......X...", 0.7, hv=0.05)
    s.hits(drums, C, "....X.......X...", 0.4)
    s.hits(drums, H, "x-x-x-x-x-x-x-x-", 0.2, swing=sw, hv=0.12)
    s.hits(drums, OH, "..............x.", 0.16, bars=[1, 3])
    prog = [0, 0, 3, 4]                       # i9  i9  iv9  v7
    funk = [(0, 0.7, 0), (0.75, 0.2, 0), (1.5, 0.4, 12), (2, 0.45, 0), (2.5, 0.2, 10),
            (2.75, 0.4, 12), (3.5, 0.4, 7)]
    for b, d in enumerate(prog):
        r = s.broot(d, s.bass + 12)
        for bt, du, o in funk:
            sb = bt + (sw * 0.25 if (bt * 4) % 2 == 1 else 0)
            s.note(bass, b * 4 + sb, du, r + o, bass_fm, 0.55, bright=3.2, decay=0.1)
        ch = s.chord(d, size=5)
        for bt, du, vel in [(0, 1.5, 0.8), (1.75, 0.4, 0.5), (2.5, 1.2, 0.7)]:
            sb = bt + (sw * 0.25 if (bt * 4) % 2 == 1 else 0)
            s.chord_hit(keys, b * 4 + sb, du, ch, epiano, 0.16 * vel, vel=vel)
        for m in ch[:3]:
            s.note(keys, b * 4, 3.9, m + 12, pad_saw, 0.022, a=0.2)
    keys = filt(keys, "lp", 4200.0, circular=True)
    keys += 0.2 * reverb(keys, 1.0)
    hi = s.mid + 24                           # whistle register (G5 and up)
    line = [(0, 1.5, 7), (1.5, 0.5, 10), (2, 1.4, 12), (3.5, 0.5, 10),
            (4, 1, 7), (5, 0.5, 5), (5.5, 1.4, 3), (7, 0.9, 0),
            (8, 1.5, 5), (9.5, 0.5, 7), (10, 1, 8), (11, 0.9, 7),
            (12, 1, 5), (13, 1, 3), (14, 1.6, 2)]
    b0, sig = s.lead_line([(b, d, hi + o) for b, d, o in line], porta=0.07, vib=0.006)
    s.put(lead, b0, sig, 0.2)
    lead = lead + 0.3 * echo(lead, s.spb * 0.75, 0.35, 3) + 0.2 * reverb(lead, 1.2)
    bass = filt(bass, "lp", 2200.0, circular=True)
    return drums * 0.85 + bass * 0.65 + keys * 1.2 + lead * 1.2


def render_grime(s, v):
    """Square-wave stabs and bass over 2-step-ish drums."""
    rng = s.rng
    K = kick(f_lo=50, f_hi=190, amp_tau=0.11, dur=0.28, drive=2.2)
    S = snare(rng, tone=215, noise_tau=0.08, hp=1700, body=0.5, dur=0.25)
    C = clap(rng, tail=0.05)
    H = hat(rng, tau=0.012, dur=0.05)
    OH = hat(rng, tau=0.07, dur=0.2)
    drums, stab, bass, pad = s.bus(), s.bus(), s.bus(), s.bus()
    s.hits(drums, K, ["X.........X.....", "X......x..X.....", "X.........X.....", "X..x......X..x.."], 1.0)
    s.hits(drums, S, "....X.......X...", 0.75)
    s.hits(drums, C, "....X.......X...", 0.45)
    s.hits(drums, H, ["x.x..x.x.x..x.x.", "x.x..x.xx.x..xx."], 0.22, hv=0.1)
    s.hits(drums, OH, "......x.......x.", 0.14)
    s.roll(drums, S, 7 * 4 + 3, 1, 4, 0.3, 0.6)
    # 8-bar square stab riff (scale degrees), bass doubles the bar root
    riff = [[(0, 0), (0.75, 0), (1.5, 2), (2.5, 0), (3.25, 1)],
            [(0, 0), (0.75, 0), (1.5, 2), (2.5, 4), (3.25, 3)],
            [(0, 5), (0.75, 5), (1.5, 4), (2.5, 2), (3.25, 4)],
            [(0, 3), (0.75, 3), (1.5, 2), (2.5, 1), (3, 1), (3.5, -1)]]
    broots = [0, 0, 5, 3]
    for b in range(s.bars):
        for bt, d in riff[b % 4]:
            m = s.deg(d, s.mid)
            s.note(stab, b * 4 + bt, 0.5, m, stab_sq, 0.2, tau=0.16)
            s.note(stab, b * 4 + bt, 0.5, m + 7, stab_sq, 0.12, tau=0.16)
            s.note(stab, b * 4 + bt, 0.5, m + 12, stab_sq, 0.1, tau=0.12, pw=0.3)
        r = s.broot(broots[b % 4], s.bass + 12 if s.bass < 34 else s.bass)
        for bt, du in [(0, 1.4), (1.5, 0.9), (2.5, 0.7), (3.25, 0.7)]:
            s.note(bass, b * 4 + bt, du, r, stab_sq, 0.5, tau=0.6)
            s.note(bass, b * 4 + bt, du, r, subbass, 0.35)
        if b >= 4:
            for m in (s.deg(broots[b % 4], s.mid + 12), s.deg(broots[b % 4] + 4, s.mid + 12)):
                s.note(pad, b * 4, 3.9, m, pad_saw, 0.05, a=0.05)
    stab = filt(stab, "lp", 5200.0, circular=True)
    stab += 0.3 * echo(stab, s.spb * 0.75, 0.35, 3) + 0.15 * reverb(stab, 0.9)
    bass = filt(bass, "lp", 900.0, q=1.2, circular=True)
    pad = filt(pad, "lp", 3000.0, circular=True)
    return drums * 0.85 + stab * 1.4 + bass * 0.6 + pad * 1.3


# ---------------------------------------------------------------------------
# R&B
# ---------------------------------------------------------------------------

def _tremolo(s, ep, depth=0.22, hz=4.6):
    return ep * (1 + depth * s.lfo(hz))


def render_neosoul(s, v):
    """Rhodes 9th chords, behind-the-beat drums with rimshot, sub bass."""
    rng = s.rng
    K = kick(f_lo=46, f_hi=115, amp_tau=0.12, dur=0.3, click=0.1, drive=1.3)
    R = rim(rng)
    S = snare(rng, tone=175, noise_tau=0.07, hp=1300, body=0.5, dur=0.22)
    H = hat(rng, tau=0.011, dur=0.05)
    drums, ep, bass = s.bus(), s.bus(), s.bus()
    sw, late = 0.22, 0.02
    kp = [["X.....x...X.....", "X......x..X..o.."], ["X..o......X.....", "X.....x..oX....."]][v]
    s.hits(drums, K, kp, 0.9, swing=sw, late=late * 0.4, ht=0.004, hv=0.08)
    s.hits(drums, R, "....X.......X...", 0.5, late=late + 0.006, ht=0.004, hv=0.08)
    s.hits(drums, S, [".......-........", "...............-"], 0.4, swing=sw, late=late)
    s.hits(drums, H, "x.oxx.o.x.oxx.o-", 0.26, swing=sw, late=late, ht=0.005, hv=0.2)
    prog = [[0, 5, 1, 4], [3, 2, 1, 0]][v]      # Imaj9 vi9 ii9 V9 / IVmaj9 iii7 ii9 Imaj9
    for b, d in enumerate(prog):
        ch = s.chord(d, size=5)
        s.chord_hit(ep, b * 4, 2.3, ch, epiano, 0.2, late=0.012, strum=0.014, vel=0.8)
        s.chord_hit(ep, b * 4 + 2.5, 1.3, ch[1:], epiano, 0.17, late=0.012, strum=0.01, vel=0.6)
        if v:
            s.note(ep, b * 4 + 3.5, 0.5, ch[-1] + 12 - (ch[-1] > 74) * 12, epiano, 0.12, vel=0.5)
        r = s.broot(d, s.bass + 12 if s.bass < 33 else s.bass)
        nxt = s.broot(prog[(b + 1) % 4], s.bass + 12 if s.bass < 33 else s.bass)
        s.note(bass, b * 4, 1.9, r, subbass, 0.6, late=0.008)
        s.note(bass, b * 4 + 2.5, 0.9, r, subbass, 0.55, late=0.008)
        s.note(bass, b * 4 + 3.5, 0.45, nxt + (1 if nxt < r else -2), subbass, 0.45, late=0.008)
    ep = _tremolo(s, ep, 0.22, 4.6)
    ep += 0.22 * reverb(ep, 1.3, 4000.0)
    drums += 0.08 * reverb(drums, 0.5, 5000.0)
    return drums * 0.8 + ep * 1.7 + bass * 0.5


def render_slowjam(s, v):
    """Slow rolled Rhodes chords, soft snare + rim, sub bass, sine top line."""
    rng = s.rng
    K = kick(f_lo=44, f_hi=110, amp_tau=0.14, dur=0.34, click=0.08, drive=1.3)
    R = rim(rng)
    S = snare(rng, tone=165, noise_tau=0.13, hp=1100, body=0.4, dur=0.38)
    H = hat(rng, tau=0.01, dur=0.05)
    drums, snr, ep, bass, lead = s.bus(), s.bus(), s.bus(), s.bus(), s.bus()
    late = 0.022
    s.hits(drums, K, ["X.........x.X...", "X......x....X..."], 0.9, late=late * 0.3, ht=0.004, hv=0.07)
    s.hits(snr, S, "....X.......X...", 0.5, late=late, ht=0.004, hv=0.06)
    s.hits(drums, R, "....x.......x..-", 0.3, late=late + 0.004)
    s.hits(drums, H, "x.o.x.o.x.o.x.oo", 0.22, swing=0.12, late=late, ht=0.005, hv=0.2)
    prog = [0, 2, 3, 4] if not s.minor else [0, 5, 3, 4]
    for b, d in enumerate(prog):
        ch = s.chord(d, size=5)
        s.chord_hit(ep, b * 4, 3.2, ch, epiano, 0.2, late=0.01, strum=0.045, vel=0.75)
        s.chord_hit(ep, b * 4 + 3, 0.9, ch[2:], epiano, 0.15, late=0.01, strum=0.03, vel=0.55)
        r = s.broot(d, s.bass + 12 if s.bass < 33 else s.bass)
        s.note(bass, b * 4, 2.4, r, subbass, 0.6, late=0.008)
        s.note(bass, b * 4 + 2.5, 0.45, r, subbass, 0.5, late=0.008)
        s.note(bass, b * 4 + 3, 0.9, r + (7 if r + 7 < 52 else -5), subbass, 0.5, late=0.008)
    top = s.mid + 12
    line = [(0.5, 1.4, 4), (2, 0.9, 2), (3, 0.9, 1), (4.5, 1.4, 2), (6, 1.8, 4),
            (8.5, 1.4, 5), (10, 0.9, 4), (11, 0.9, 2), (12.5, 1.0, 1), (13.5, 1.9, 0)] if v == 0 else \
           [(0, 1.9, 2), (2.5, 0.5, 4), (3, 0.9, 3), (4.5, 2.4, 2), (8, 1.4, 0), (9.5, 0.5, 2),
            (10, 1.9, 3), (12.5, 0.5, 2), (13, 2.4, 1)]
    b0, sig = s.lead_line([(b, d, s.deg(g, top)) for b, d, g in line], porta=0.04, vib=0.005, h2=0.3)
    s.put(lead, b0, sig, 0.1)
    lead += 0.4 * echo(lead, s.spb * 0.75, 0.4, 3) + 0.4 * reverb(lead, 2.0, 3500.0)
    ep = _tremolo(s, ep, 0.25, 4.2)
    ep += 0.28 * reverb(ep, 1.8, 3800.0)
    snr += 0.45 * reverb(snr, 1.1, 5000.0)
    return drums * 0.8 + snr * 0.9 + ep * 1.7 + bass * 0.5 + lead * 1.5


def render_newjack(s, v):
    """90s new jack swing: hard-swung 16ths, big snare, Rhodes stabs, synth bass."""
    rng = s.rng
    K = kick(f_lo=52, f_hi=170, amp_tau=0.1, dur=0.26, drive=2.0)
    S = snare(rng, tone=205, noise_tau=0.1, hp=1300, body=0.6, dur=0.3)
    C = clap(rng)
    H = hat(rng, tau=0.013, dur=0.05)
    OH = hat(rng, tau=0.08, dur=0.22)
    R = rim(rng)
    drums, snr, ep, bass = s.bus(), s.bus(), s.bus(), s.bus()
    sw, late = 0.33, 0.01
    s.hits(drums, K, ["X..x..X...x.X...", "X..x..X..xX....x"], 0.95, swing=sw, hv=0.05)
    s.hits(snr, S, "....X.......X...", 0.75, late=late, hv=0.05)
    s.hits(snr, C, "....X.......X...", 0.35, late=late)
    s.hits(drums, H, "xoxxxoxxxoxxxoxx", 0.17, swing=sw, late=late, hv=0.15)
    s.hits(drums, OH, "..x.......x.....", 0.13, late=late)
    s.hits(drums, R, [".......x.o......", ".......x.....o.x"], 0.3, swing=sw, late=late)
    snr += 0.5 * reverb(snr, 0.45, 6000.0)          # gated-room flavour
    prog = [0, 5, 3, 4]                              # i9 VImaj9 iv9 v7
    sws = lambda bt: bt + (sw * 0.25 if (bt * 4) % 2 == 1 else 0)
    for b, d in enumerate(prog):
        ch = s.chord(d, size=5)
        for bt, du, vel in [(0, 0.6, 0.9), (0.75, 0.3, 0.6), (1.5, 0.9, 0.8), (2.75, 0.3, 0.6), (3.5, 0.5, 0.75)]:
            s.chord_hit(ep, b * 4 + sws(bt), du, ch, epiano, 0.18 * vel, late=late, vel=vel)
        r = s.broot(d, s.bass + 12)
        for bt, du, o in [(0, 0.45, 0), (0.75, 0.2, 0), (1.5, 0.4, 0), (2, 0.2, 12), (2.5, 0.4, 0),
                          (3.25, 0.2, 10), (3.5, 0.4, 7)]:
            s.note(bass, b * 4 + sws(bt), du, r + o, bass_fm, 0.5, bright=2.6, decay=0.09)
    ep = _tremolo(s, ep, 0.18, 5.0)
    ep += 0.2 * reverb(ep, 1.0, 4500.0)
    bass = filt(bass, "lp", 2000.0, circular=True)
    return drums * 0.85 + snr * 0.85 + ep * 1.6 + bass * 0.6


def render_altrnb(s, v):
    """Moody alt R&B: half-time drums, washed Rhodes 9ths, glassy bells, sub."""
    rng = s.rng
    K = kick(f_lo=44, f_hi=130, amp_tau=0.16, dur=0.36, click=0.12, drive=1.5)
    R = rim(rng)
    S = snare(rng, tone=180, noise_tau=0.12, hp=1500, body=0.35, dur=0.34)
    H = hat(rng, tau=0.01, dur=0.045, hp=8000.0)
    drums, snr, ep, bass, glass, pad = (s.bus() for _ in range(6))
    late = 0.016
    s.hits(drums, K, ["X.........x.....", "X......x..x..x.."], 0.95, ht=0.003, hv=0.05)
    s.hits(snr, S, "........X.......", 0.45, late=late)
    s.hits(snr, R, "........X.......", 0.5, late=late)
    s.hits(drums, R, ["..............o.", "...o..........o."], 0.3, late=late)
    s.hits(drums, H, "x.x.x.x.x.x.x.x.", 0.24, late=late, hv=0.2)
    s.roll(drums, H, 4 + 3.5, 0.5, 4, 0.06, 0.16)
    s.roll(drums, H, 12 + 3, 0.5, 3, 0.14, 0.08)
    prog = [0, 5, 2, 4]                              # i9 VImaj9 IIImaj9 v7
    for b, d in enumerate(prog):
        ch = s.chord(d, size=5)
        s.chord_hit(ep, b * 4, 3.0, ch, epiano, 0.19, late=0.014, strum=0.02, vel=0.7)
        s.chord_hit(ep, b * 4 + 2.5, 1.2, ch[1:4], epiano, 0.13, late=0.014, vel=0.5)
        for m in (ch[0] + 12, ch[2] + 12):
            s.note(pad, b * 4, 3.9, m, pad_saw, 0.035, a=0.9, r=0.8)
        r = s.broot(d, s.bass + 12 if s.bass < 33 else s.bass)
        s.note(bass, b * 4, 2.3, r, subbass, 0.6)
        s.note(bass, b * 4 + 2.5, 1.3, r, subbass, 0.55)
        arp = [ch[1] + 12, ch[3] + 12, ch[2] + 12, ch[-1] + 12]
        for i, bt in enumerate((0.5, 1.25, 2.0, 3.25)):
            s.note(glass, b * 4 + bt, 0.5, arp[i], bell, 0.07, tau=0.35, idx=1.5)
    ep = _tremolo(s, ep, 0.3, 3.2)
    ep += 0.4 * reverb(ep, 2.2, 3500.0)
    glass += 0.6 * echo(glass, s.spb * 0.75, 0.5, 5) + 0.5 * reverb(glass, 2.2, 5000.0)
    pad = filt(pad, "lp", 2200.0, circular=True)
    pad += 0.5 * reverb(pad, 2.0, 3000.0)
    snr += 0.5 * reverb(snr, 1.3, 4500.0)
    return drums * 0.8 + snr * 0.9 + ep * 1.7 + bass * 0.5 + glass * 1.6 + pad * 1.5


# ---------------------------------------------------------------------------
# ROCK
# ---------------------------------------------------------------------------

def _pchord(s, g, beat, dur, root, gain=1.0, mute=False, single=False):
    """Double-tracked power chord (root, fifth, octave) into the pre-amp bus."""
    notes = (root,) if single else (root, root + 7, root + 12)
    for det, late, tg in ((1.0, 0.0, 1.0), (1.004, 0.011, 0.8)):
        dt = late + s.rng.normal(0, 0.003)
        for i, m in enumerate(notes):
            s.put(g, beat, guitar(float(mtof(m)), dur * s.beat, mute=mute, det=det),
                  gain * tg * (1.0, 0.85, 0.7)[i] * (1 + s.rng.normal(0, 0.05)),
                  dt + i * 0.002)


def _rock_kit(rng, heavy=False):
    return dict(
        K=kick(f_lo=55, f_hi=165, amp_tau=0.1 if not heavy else 0.07, dur=0.26,
               click=0.5, drive=1.8),
        S=snare(rng, tone=195, noise_tau=0.12, hp=900, body=0.8, dur=0.34),
        H=hat(rng, tau=0.03, dur=0.11, hp=6000.0),
        OH=hat(rng, tau=0.1, dur=0.3, hp=5500.0),
        CR=crash(rng),
        T1=tom(150.0), T2=tom(105.0))


def _rock_mix(s, drums, gtr, bass, drive=7.0, tone=3600.0):
    g = amp(gtr, drive, tone)
    b = filt(np.tanh(1.6 * norm(bass)), "lp", 2200.0, circular=True)
    d = drums + 0.12 * reverb(drums, 0.6, 5000.0)
    return norm(d) * 0.8 + g * 0.6 + norm(b) * 0.3


def render_punk(s, v):
    """Fast eighth-note downstroke power chords, driving drums."""
    kit = _rock_kit(s.rng)
    drums, gtr, bass = s.bus(), s.bus(), s.bus()
    prog = [[0, 0, 5, 7, 0, 0, 5, 7], [0, 0, 5, 5, 7, 5, 0, 7]][v]
    groot = s.bass + 12
    for b, off in enumerate(prog):
        for e in range(8):
            acc = 1.0 if e % 2 == 0 else 0.82
            _pchord(s, gtr, b * 4 + e * 0.5, 0.46, groot + off, acc)
            s.note(bass, b * 4 + e * 0.5, 0.45, s.bass + off, bass_fm, acc, bright=2.4,
                   late=s.rng.normal(0, 0.003))
    h = dict(ht=0.004, hv=0.08)
    s.hits(drums, kit["K"], ["X.......X.x.....", "X.....x.X.x....."], 1.0, bars=range(7), **h)
    s.hits(drums, kit["S"], "....X.......X...", 0.85, bars=range(7), **h)
    s.hits(drums, kit["OH"], "x.x.x.x.x.x.x.x.", 0.2, bars=range(7), ht=0.004, hv=0.15)
    # fill in the last bar
    s.hits(drums, kit["K"], "X.......X.......", 1.0, bars=[7], **h)
    s.hits(drums, kit["S"], "....X...x.x.xxXX", 0.85, bars=[7], **h)
    s.hits(drums, kit["T1"], "..........x.....", 0.6, bars=[7], **h)
    s.hits(drums, kit["T2"], "...........x.x..", 0.6, bars=[7], **h)
    s.hits(drums, kit["OH"], "x.x.x.x.........", 0.2, bars=[7], **h)
    s.put(drums, 0, kit["CR"], 0.5)
    s.put(drums, 16, kit["CR"], 0.4)
    return _rock_mix(s, drums, gtr, bass, drive=7.0, tone=3800.0)


def render_metal(s, v):
    """Drop-D palm-muted chugs with double kick, then open half-time chords."""
    kit = _rock_kit(s.rng, heavy=True)
    drums, gtr, bass = s.bus(), s.bus(), s.bus()
    groot, broot = 38, 26                    # D2 guitars (drop-D), D1 bass
    h = dict(ht=0.003, hv=0.06)
    # bars 0-3: gallop riff.  m = muted root 16th, digit/letter = open chord
    riffs = ["0.mm0.mmmmm.3.mm", "0.mm0.mmmmm.5.3.", "0.mm0.mmmmm.3.mm", "0.mm1.mm6.6.5.3."]
    offs = {"0": 0, "1": 1, "3": 3, "5": 5, "6": 6}
    for b in range(4):
        for i, c in enumerate(riffs[b]):
            bt = b * 4 + i * 0.25
            if c == "m":
                _pchord(s, gtr, bt, 0.24, groot, 0.9, mute=True)
                s.note(bass, bt, 0.22, broot + 12, bass_fm, 0.8, bright=2.0)
            elif c in offs:
                _pchord(s, gtr, bt, 0.48, groot + offs[c], 1.0)
                s.note(bass, bt, 0.45, broot + 12 + offs[c], bass_fm, 1.0, bright=2.4)
    s.hits(drums, kit["K"], ["X.xxX.xxxxx.X.xx", "X.xxX.xxxxx.X.X.", "X.xxX.xxxxx.X.xx", "X.xxX.xxX.X.X.X."],
           0.95, bars=range(4), **h)
    s.hits(drums, kit["S"], "....X.......X...", 0.9, bars=range(4), **h)
    s.hits(drums, kit["H"], "x.x.x.x.x.x.x.x.", 0.18, bars=range(4), ht=0.003, hv=0.15)
    # bars 4-7: open chords, half-time snare, constant double kick
    for b, off in zip(range(4, 8), [0, -4, -2, 0]):
        for bt, du in [(0, 1.45), (1.5, 0.95), (2.5, 1.45)] if b < 7 else [(0, 1.45), (1.5, 0.95)]:
            _pchord(s, gtr, b * 4 + bt, du, groot + off, 1.0)
            s.note(bass, b * 4 + bt, du, broot + 12 + off, bass_fm, 1.0, bright=2.4, sustain=0.85)
    for i, c in enumerate("........m.mm3.1."):               # turnaround back to the riff
        bt = 28 + i * 0.25
        if c == "m":
            _pchord(s, gtr, bt, 0.24, groot, 0.9, mute=True)
            s.note(bass, bt, 0.22, broot + 12, bass_fm, 0.8)
        elif c in offs:
            _pchord(s, gtr, bt, 0.48, groot + offs[c], 1.0)
            s.note(bass, bt, 0.45, broot + 12 + offs[c], bass_fm, 1.0)
    s.hits(drums, kit["K"], "XxxxXxxxXxxxXxxx", 0.9, bars=range(4, 8), **h)
    s.hits(drums, kit["S"], "........X.......", 0.95, bars=range(4, 7), **h)
    s.hits(drums, kit["S"], "........X...x.XX", 0.95, bars=[7], **h)
    s.hits(drums, kit["OH"], "x...x...x...x...", 0.22, bars=range(4, 8), ht=0.003, hv=0.15)
    s.put(drums, 0, kit["CR"], 0.5)
    s.put(drums, 16, kit["CR"], 0.5)
    s.put(drums, 24, kit["CR"], 0.3)
    return _rock_mix(s, drums, gtr, bass, drive=11.0, tone=3300.0)


def render_grunge(s, v):
    """Quiet clean arpeggio verse (bars 1-2) into a loud distorted chorus (3-4)."""
    kit = _rock_kit(s.rng)
    drums, gtr, clean, bass = s.bus(), s.bus(), s.bus(), s.bus()
    prog = [[0, 3, 5, -4], [0, -2, 3, 5]][v]
    groot = s.bass + 12
    h = dict(ht=0.006, hv=0.1)
    for b in (0, 1):                                   # quiet
        r = groot + prog[b] + 12
        arp = [r, r + 7, r + 12, r + 14, r + 12, r + 7, r + 12, r + 7]
        for e, m in enumerate(arp):
            s.note(clean, b * 4 + e * 0.5, 1.2, m, clean_gtr, 0.5, late=s.rng.normal(0, 0.004))
        s.note(bass, b * 4, 1.9, s.bass + prog[b] + 12, bass_fm, 0.4, bright=1.2, sustain=0.8)
        s.note(bass, b * 4 + 2, 1.4, s.bass + prog[b] + 12, bass_fm, 0.36, bright=1.2, sustain=0.8)
        s.note(bass, b * 4 + 3.5, 0.45, s.bass + prog[b] + 12, bass_fm, 0.5, bright=1.2)
    s.hits(drums, kit["K"], ["X.........x.....", "X.......x.x....."], 0.45, bars=[0, 1], **h)
    s.hits(drums, kit["S"], "....x.......x...", 0.4, bars=[0], **h)
    s.hits(drums, kit["S"], "....x.......x.xX", 0.45, bars=[1], **h)
    s.hits(drums, kit["H"], "x.x.x.x.x.x.x.x.", 0.13, bars=[0, 1], ht=0.006, hv=0.2)
    strum = "X.x.x.xxX.x.xxx."
    for b in (2, 3):                                   # loud
        chords = [prog[b]] * 16
        if b == 3:                                     # push back to the tonic at the very end
            chords[14:] = [prog[b] + (2 if v == 0 else -2)] * 2
        i = 0
        while i < 16:
            if strum[i] == ".":
                i += 1
                continue
            j = i + 1
            while j < 16 and strum[j] == ".":
                j += 1
            _pchord(s, gtr, b * 4 + i * 0.25, (j - i) * 0.25 - 0.03, groot + chords[i],
                    VEL[strum[i]])
            s.note(bass, b * 4 + i * 0.25, (j - i) * 0.25 - 0.03, s.bass + chords[i] + 12,
                   bass_fm, 1.0, bright=2.4, sustain=0.85)
            i = j
    s.hits(drums, kit["K"], ["X.....x.X.x.....", "X.....x.X.x...x."], 1.0, bars=[2, 3], **h)
    s.hits(drums, kit["S"], "....X.......X...", 0.95, bars=[2], **h)
    s.hits(drums, kit["S"], "....X.......X.xx", 0.95, bars=[3], **h)
    s.hits(drums, kit["OH"], "x.x.x.x.x.x.x.x.", 0.24, bars=[2, 3], ht=0.006, hv=0.15)
    s.put(drums, 0, kit["CR"], 0.3)                    # bar 1 crash (soft: quiet section)
    s.put(drums, 8, kit["CR"], 0.55)                   # the loud section lands
    cl = filt(clean, "lp", 4500.0, circular=True)
    cl = cl + 0.5 * np.roll(cl, int(0.019 * SR)) * (1 + 0.3 * s.lfo(0.9))   # chorus-ish double
    cl += 0.35 * reverb(cl, 1.6, 4000.0)
    g = amp(gtr, 8.0, 3200.0)
    b = filt(np.tanh(1.6 * norm(bass)), "lp", 2000.0, circular=True)
    d = drums + 0.14 * reverb(drums, 0.7, 5000.0)
    return norm(d) * 0.8 + g * 0.62 + norm(cl) * 0.4 + norm(b) * 0.3


def render_classic(s, v):
    """Bluesy classic-rock riff: power chords answered by pentatonic licks."""
    kit = _rock_kit(s.rng)
    drums, gtr, bass = s.bus(), s.bus(), s.bus()
    groot = s.bass + 12
    sw = 0.18                                          # light shuffle on off-beat 8ths
    # (beat, dur, semitone offset, kind)  c = chord, n = single note
    riff = [(0, 0.95, 0, "c"), (1.5, 0.45, 0, "c"), (2, 0.45, 0, "c"), (2.5, 0.45, 10, "n"),
            (3, 0.45, 12, "n"), (3.5, 0.45, 15, "n"),
            (4, 0.95, 5, "c"), (5.5, 0.45, 5, "c"), (6, 0.95, 3, "c"), (7, 0.45, 12, "n"),
            (7.5, 0.45, 10, "n"),
            (8, 0.95, 0, "c"), (9.5, 0.45, 0, "c"), (10, 0.45, 0, "c"), (10.5, 0.45, 15, "n"),
            (11, 0.45, 17, "n"), (11.5, 0.45, 18, "n"),
            (12, 1.4, -2, "c"), (13.5, 0.95, 5, "c"), (14.5, 0.45, 3, "n"), (15, 0.45, 0, "n"),
            (15.5, 0.45, -2, "n")]
    for bt, du, off, kind in riff:
        sb = bt + (sw * 0.5 if (bt * 2) % 2 == 1 else 0)
        if kind == "c":
            _pchord(s, gtr, sb, du, groot + off, 1.0)
        else:
            _pchord(s, gtr, sb, du, groot + off, 1.1, single=True)
    broots = [0, 0, 0, 0, 5, 5, 3, 3, 0, 0, 0, 0, -2, -2, 5, 0]   # per beat
    for bt, off in enumerate(broots):
        for e in (0, 0.5):
            sb = bt + e + (sw * 0.5 if e else 0)
            o = off + (0 if e == 0 or bt % 2 == 0 else 7)
            s.note(bass, sb, 0.45, s.bass + 12 + o, bass_fm, 1.0 if e == 0 else 0.8, bright=2.0,
                   late=s.rng.normal(0, 0.003))
    h = dict(ht=0.005, hv=0.08)
    s.hits(drums, kit["K"], ["X.....x.X.......", "X.....x.X.x....."], 1.0, swing=0, **h)
    s.hits(drums, kit["S"], "....X.......X...", 0.85, bars=[0, 1, 2], **h)
    s.hits(drums, kit["S"], "....X.......X.xx", 0.85, bars=[3], **h)
    for b in range(16):
        s.put(drums, b, kit["H"], 0.2 * (1 + s.rng.normal(0, 0.1)), s.rng.normal(0, 0.004))
        s.put(drums, b + 0.5 + sw * 0.5, kit["H"], 0.13 * (1 + s.rng.normal(0, 0.1)),
              s.rng.normal(0, 0.004))
    s.put(drums, 0, kit["CR"], 0.45)
    return _rock_mix(s, drums, gtr, bass, drive=4.5, tone=4200.0)


# ---------------------------------------------------------------------------
# EDM (bars 1-4 build, bars 5-8 drop)
# ---------------------------------------------------------------------------

def _build_fx(s, fx, S, start=8.0, end=16.0, roll_gain=0.7, riser_gain=0.5):
    """Accelerating snare roll plus a filtered-noise / pitch riser into the drop."""
    L = end - start
    for b0, ln, step in ((start, L / 2, 0.5), (start + L / 2, L / 4, 0.25),
                         (start + 3 * L / 4, L / 4, 0.125)):
        for i in range(int(round(ln / step))):
            bt = b0 + i * step
            u = (bt - start) / L
            s.put(fx, bt, S, roll_gain * (0.25 + 0.75 * u ** 1.5))
    n = s.ns(L)
    t = np.linspace(0, 1, n)
    nz = norm(sweep_lp(s.rng.standard_normal(n), 300.0 * 40.0 ** t, q=2.0)) * t ** 2
    tone = np.sin(2 * np.pi * np.cumsum(180.0 * 8.0 ** t) / SR) * t ** 2 * 0.25
    s.put(fx, start, fade_out(nz + tone, 0.015), riser_gain)


def _impact(s, fx, beat, CR, gain=0.45):
    s.put(fx, beat, CR, gain)
    s.put(fx, beat, kick(f_lo=38, f_hi=110, pitch_tau=0.08, amp_tau=0.5, dur=1.4, click=0), 0.35)


def render_house(s, v):
    """Four-on-the-floor house: filtered build, then a pumping chord drop."""
    rng = s.rng
    K = kick(f_lo=47, f_hi=180, amp_tau=0.17, dur=0.4, drive=2.0)
    C, S, CR = clap(rng), snare(rng, tone=220, noise_tau=0.07, dur=0.2), crash(rng)
    H, OH = hat(rng, tau=0.014, dur=0.05), hat(rng, tau=0.07, dur=0.2)
    drums, pad, stab, bass, fx, arp = (s.bus() for _ in range(6))
    four = "X...X...X...X..."
    kb = s.hits(drums, K, four, 0.9, bars=[0, 1, 2]) + s.hits(drums, K, four, 1.0, bars=[4, 5, 6, 7])
    s.hits(drums, C, "....X.......X...", 0.35, bars=[0, 1])
    s.hits(drums, C, "....X.......X...", 0.6, bars=[4, 5, 6, 7])
    s.hits(drums, H, "..x...x...x...x.", 0.12, bars=[0, 1, 2])
    s.hits(drums, OH, "..x...x...x...x.", 0.24, bars=[4, 5, 6, 7])
    s.hits(drums, H, "xx.xxx.xxx.xxx.x", 0.1, bars=[4, 5, 6, 7], hv=0.2)
    _build_fx(s, fx, S)
    _impact(s, fx, 16, CR)
    prog = [[0, 5, 2, 6], [0, 3, 5, 4]][v]
    rhythm = [0, 0.75, 1.5, 2.5, 3.25]
    for b in range(8):
        d = prog[b % 4]
        ch = s.chord(d, size=4 if v == 0 else 5)
        for m in ch:
            s.note(pad, b * 4, 3.95, m, pad_saw, 0.1, a=0.05, r=0.15)
        dest, g = (pad, 0.1) if b < 4 else (stab, 0.17)
        for bt in rhythm:
            s.chord_hit(dest, b * 4 + bt, 0.4, [m + 12 for m in ch[:4]], pluck, g, tau=0.11)
        if b >= 4:
            r = s.broot(d)
            for bt in (0.5, 1.5, 2.5, 3.5, 3.75):
                s.note(bass, b * 4 + bt, 0.42 if bt != 3.5 else 0.22, r + 12, bass_fm, 0.5, bright=2.2)
                s.note(bass, b * 4 + bt, 0.42 if bt != 3.5 else 0.22, r, subbass, 0.45)
            if v:
                tones = [ch[0] + 24, ch[2] + 12, ch[1] + 24, ch[3] + 12]
                for i in range(16):
                    s.note(arp, b * 4 + i * 0.25, 0.2, tones[(i * 3) % 4], pluck, 0.06, tau=0.07, sq=1.0)
    sc = s.sidechain(kb, 0.8, 0.5)
    cut = s.curve([(0, 300), (8, 1100), (15.5, 7000), (16, 9000), (31.5, 9000), (32, 300)], log=True)
    pad = sweep_lp(pad, cut, q=1.4, circular=True)
    pad += 0.25 * reverb(pad, 1.4)
    stab = filt(stab, "lp", 5200.0, circular=True)
    stab += 0.3 * echo(stab, s.spb * 0.75, 0.4, 4) + 0.2 * reverb(stab, 1.2)
    arp = arp + 0.4 * echo(arp, s.spb * 0.75, 0.45, 4)
    bass = filt(bass, "lp", 1800.0, circular=True)
    fx += 0.3 * reverb(fx, 1.5)
    return drums * 0.8 + (pad * 1.5 + stab * 1.5 + arp * 1.5) * sc + bass * sc * 0.65 + fx


def render_techno(s, v):
    """Driving techno: hard 4/4 kick, rumble, minor stab, rising acid line."""
    rng = s.rng
    K = kick(f_lo=45, f_hi=200, pitch_tau=0.03, amp_tau=0.2, dur=0.42, click=0.35, drive=3.0)
    C, S, CR = clap(rng, tail=0.05), snare(rng, tone=230, noise_tau=0.06, dur=0.18), crash(rng)
    H, OH = hat(rng, tau=0.01, dur=0.04, hp=8500.0), hat(rng, tau=0.06, dur=0.18)
    drums, pad, stab, rumble, acid, fx = (s.bus() for _ in range(6))
    four = "X...X...X...X..."
    kb = s.hits(drums, K, four, 0.95, bars=[0, 1, 2]) + s.hits(drums, K, four, 1.0, bars=[4, 5, 6, 7])
    s.hits(drums, H, "x.x.x.x.x.x.x.x.", 0.08, bars=[0, 1, 2, 3], hv=0.2)
    s.hits(drums, H, "xxoxxxoxxxoxxxox", 0.13, bars=[4, 5, 6, 7], hv=0.2)
    s.hits(drums, OH, "..x...x...x...x.", 0.22, bars=[4, 5, 6, 7])
    s.hits(drums, C, "....X.......X...", 0.45, bars=[4, 5, 6, 7])
    s.hits(drums, tom(95.0, 0.25), ["...x......x.....", ".......x.....x.x"], 0.3, bars=[4, 5, 6, 7])
    _build_fx(s, fx, S)
    _impact(s, fx, 16, CR, 0.4)
    root = s.bass + 12 if s.bass < 33 else s.bass       # D2
    for b in range(4, 8):                               # rumble: off-beat 16ths of sub
        for i in range(16):
            if i % 4:
                s.note(rumble, b * 4 + i * 0.25, 0.22, root, subbass, 0.5)
    drone = [root + 12, root + 19, root + 24, root + 27]
    for b in range(8):
        for m in drone:
            s.note(pad, b * 4, 3.95, m, pad_saw, 0.09, a=0.05, r=0.1, det=0.009)
        if b >= 4 or b in (0, 1):
            for bt in ((1.5, 3.75) if b % 2 == 0 else (1.5, 2.75)):
                s.chord_hit(stab, b * 4 + bt, 0.3, [root + 24, root + 27, root + 31, root + 34],
                            pluck, 0.11 if b >= 4 else 0.06, tau=0.09)
    seq = [0, 0, 12, 0, 3, 0, 10, 12, 0, 0, 7, 0, 3, 12, 0, 1]
    acc = "X.xXx.Xx..xX.xXx"
    for b in range(8):
        for i in range(16):
            if acc[i] == ".":
                continue
            u = min((b * 16 + i) / 64.0, 1.0)          # brightness opens through the build
            br = 0.6 + 3.4 * u ** 2 if b < 4 else 3.5 + 0.8 * np.sin(i * 0.8)
            s.note(acid, b * 4 + i * 0.25, 0.2, root + 12 + seq[i], bass_fm,
                   (0.16 + 0.1 * u) * VEL[acc[i]], bright=br, decay=0.07)
    sc = s.sidechain(kb, 0.85, 0.42)
    cut = s.curve([(0, 400), (8, 900), (15.5, 5000), (16, 3500), (31.5, 3500), (32, 400)], log=True)
    pad = sweep_lp(pad, cut, q=1.6, circular=True)
    pad += 0.3 * reverb(pad, 1.8, 3500.0)
    stab = stab + 0.5 * echo(stab, s.spb * 0.75, 0.55, 5) + 0.3 * reverb(stab, 1.6)
    rumble = filt(rumble + 0.6 * reverb(rumble, 0.5, 400.0), "lp", 160.0, circular=True)
    acid = acid + 0.25 * echo(acid, s.spb * 0.75, 0.4, 3)
    fx += 0.3 * reverb(fx, 1.5)
    return drums * 0.8 + (pad * 1.6 + stab * 1.6) * sc + rumble * sc * 0.7 + acid * (0.5 + 0.5 * sc) * 1.4 + fx


def render_dubstep(s, v):
    """Half-time dubstep: chord build, then LFO wobble bass on the drop."""
    rng = s.rng
    K = kick(f_lo=46, f_hi=210, pitch_tau=0.03, amp_tau=0.2, dur=0.42, click=0.4, drive=2.6)
    S = norm(snare(rng, tone=190, noise_tau=0.16, hp=900, body=0.9, dur=0.42)
             + 0.5 * np.pad(clap(rng, tail=0.1), (0, int(0.42 * SR) - int(0.3 * SR))))
    RS = snare(rng, tone=230, noise_tau=0.07, dur=0.2)
    H, OH, CR = hat(rng, tau=0.014, dur=0.05), hat(rng, tau=0.08, dur=0.22), crash(rng)
    drums, snr, pad, arp, wob, sub, fx = (s.bus() for _ in range(7))
    # --- build -----------------------------------------------------------
    kb = s.hits(drums, K, "X.......X.......", 0.85, bars=[0, 1]) + \
        s.hits(drums, K, "X...............", 0.85, bars=[2])
    s.hits(drums, H, "..x...x...x...x.", 0.12, bars=[0, 1, 2])
    _build_fx(s, fx, RS)
    prog = [[0, 5, 3, 4], [0, 5, 2, 6]][v]
    for b in range(8):
        d = prog[b % 4] if b < 4 else 0
        ch = s.chord(d, size=4)
        g = 0.11 if b < 4 else 0.05
        for m in ch:
            s.note(pad, b * 4, 3.95 if b != 3 else 3.4, m, pad_saw, g, a=0.06, r=0.1)
        if b < 4:
            tones = [ch[0] + 12, ch[1] + 12, ch[2] + 12, ch[3] + 12, ch[2] + 12, ch[1] + 12]
            for i in range(16 if b < 3 else 14):
                s.note(arp, b * 4 + i * 0.25, 0.22, tones[i % 6], pluck, 0.1, tau=0.09)
            s.note(sub, b * 4, 3.9 if b != 3 else 3.3, s.broot(d, s.bass + 12), subbass, 0.3)
    # --- drop ------------------------------------------------------------
    kd = s.hits(drums, K, ["X.........x.....", "X.....x...x.....", "X.........x.....", "X.....x.....x..."],
                1.0, bars=[4, 5, 6, 7])
    sd = s.hits(snr, S, "........X.......", 0.95, bars=[4, 5, 6, 7])
    s.hits(drums, H, "x.x.x.x.x.x.x.x.", 0.13, bars=[4, 5, 6, 7], hv=0.2)
    s.hits(drums, OH, "......x.......x.", 0.15, bars=[4, 6])
    s.roll(drums, H, 5 * 4 + 3, 1, 6, 0.08, 0.18)
    s.roll(drums, H, 7 * 4 + 3, 1, 8, 0.18, 0.06)
    _impact(s, fx, 16, CR, 0.45)
    # (beat in drop, length, semitone offset, wobble cycles per beat)
    table = [[(0, 2, 0, 2), (2, 1, 0, 3), (3, 1, 3, 4),
              (4, 1.5, 0, 1), (5.5, 0.5, 0, 4), (6, 2, -2, 3),
              (8, 2, 0, 2), (10, 1, 0, 4), (11, 1, 7, 6),
              (12, 1, 5, 2), (13, 1, 3, 2), (14, 1, 0, 3), (15, 0.75, 0, 8)],
             [(0, 1, 0, 1), (1, 1, 0, 4), (2, 2, 0, 3),
              (4, 1.5, 3, 2), (5.5, 0.5, 3, 6), (6, 1, 0, 4), (7, 1, -2, 2),
              (8, 1, 0, 1), (9, 1, 0, 4), (10, 2, 5, 3),
              (12, 2, 3, 2), (14, 0.5, 0, 8), (14.5, 0.5, 0, 8), (15, 0.75, -2, 6)]][v]
    for bt, ln, off, rate in table:
        n = s.ns(ln - 0.02)
        ph = np.arange(n) / s.spb * rate
        lfo = 0.5 - 0.5 * np.cos(2 * np.pi * ph)
        f0 = float(mtof(s.bass + 12 + off))
        if v and rate >= 6:                            # "yoi" formant sweep variant
            lfo = np.abs(np.sin(np.pi * ph)) ** 0.5
        s.put(wob, 16 + bt, wobble(f0, n, lfo, fmax=2400.0 if v == 0 else 3000.0,
                                   res=1.3 if v == 0 else 1.8), 0.55)
        s.put(sub, 16 + bt, subbass(f0 / 2 if f0 > 75 else f0, ln * s.beat * 0.98), 0.35)
    sc = s.sidechain(kb + kd, 0.8, 0.5) * s.sidechain(sd, 0.6, 0.5)
    cut = s.curve([(0, 350), (8, 1200), (15, 8000), (16, 2500), (31.5, 2500), (32, 350)], log=True)
    music = sweep_lp(pad + arp, cut, q=1.3, circular=True)
    music += 0.3 * reverb(music, 1.6) + 0.2 * echo(music, s.spb * 0.75, 0.4, 3)
    wob = filt(wob, "hp", 60.0, circular=True)
    snr += 0.35 * reverb(snr, 0.9, 5000.0)
    fx += 0.3 * reverb(fx, 1.5)
    return drums * 0.8 + snr * 0.9 + music * sc * 1.5 + (wob * 1.2 + sub * 0.6) * (0.35 + 0.65 * sc) + fx


def render_dnb(s, v):
    """Liquid drum & bass: two-step breakbeat at 174 with reese + sub."""
    rng = s.rng
    K = kick(f_lo=55, f_hi=200, pitch_tau=0.025, amp_tau=0.09, dur=0.22, click=0.4, drive=2.0)
    S = snare(rng, tone=215, noise_tau=0.1, hp=1000, body=0.8, dur=0.26)
    G = snare(rng, tone=240, noise_tau=0.04, hp=1800, body=0.4, dur=0.12)
    H, OH, CR = hat(rng, tau=0.013, dur=0.05), hat(rng, tau=0.06, dur=0.18), crash(rng)
    drums, brk, pad, keys, rs, sub, fx = (s.bus() for _ in range(7))
    h = dict(ht=0.002, hv=0.07)
    # build: thin, filtered break for two bars, then roll + riser
    kb = s.hits(brk, K, "X.........X.....", 0.8, bars=[0, 1], **h)
    s.hits(brk, S, "....X.......X...", 0.6, bars=[0, 1], **h)
    s.hits(brk, H, "x.x.x.x.x.x.x.x.", 0.2, bars=[0, 1, 2, 3], **h)
    _build_fx(s, fx, G)
    _impact(s, fx, 16, CR, 0.4)
    # drop: two-step with ghost notes
    kd = s.hits(drums, K, ["X.........X.....", "X.........X..x..", "X.........X.....", "X......x..X....."],
                1.0, bars=[4, 5, 6, 7], **h)
    sd = s.hits(drums, S, "....X.......X...", 0.9, bars=[4, 5, 6, 7], **h)
    s.hits(drums, G, [".......-.-.....-", ".......-.-....-.", ".......-.-.....-", "......-..-..-.-x"], 0.9,
           bars=[4, 5, 6, 7], swing=0.1, **h)
    s.hits(drums, H, "x.x.x.x.x.x.x.x.", 0.2, bars=[4, 5, 6, 7], **h)
    s.hits(drums, H, ".o...o.o.o...o.o", 0.14, bars=[4, 5, 6, 7], swing=0.12, **h)
    s.hits(drums, OH, "..x.......x.....", 0.14, bars=[4, 5, 6, 7])
    prog = [0, 5, 3, 4]                                # i9 VImaj9 iv9 v7
    for b in range(8):
        d = prog[b % 4]
        ch = s.chord(d, size=5)
        for m in ch[:4]:
            s.note(pad, b * 4, 3.95, m, pad_saw, 0.09, a=0.1, r=0.2)
        for bt, du, vel in [(0, 1.4, 0.8), (1.5, 0.9, 0.6), (2.5, 1.4, 0.7)]:
            s.chord_hit(keys, b * 4 + bt, du, [m + 12 for m in ch[1:]] + [ch[0]], epiano,
                        (0.1 if b < 4 else 0.13) * vel, vel=vel)
        if b >= 4:
            r = s.broot(d, s.bass + 12)
            for bt, du in [(0, 1.45), (1.5, 0.95), (2.5, 1.2), (3.75, 0.24)]:
                s.note(rs, b * 4 + bt, du, r, reese, 0.5)
                s.note(sub, b * 4 + bt, du, r, subbass, 0.5)
        else:
            s.note(sub, b * 4, 3.9, s.broot(d, s.bass + 12), subbass, 0.25)
    sc = s.sidechain(kb + kd, 0.7, 0.6) * s.sidechain(sd, 0.4, 0.5)
    cut = s.curve([(0, 400), (8, 1500), (15.5, 9000), (16, 6000), (31.5, 6000), (32, 400)], log=True)
    music = sweep_lp(pad + keys, cut, q=1.2, circular=True)
    music += 0.35 * reverb(music, 1.8) + 0.2 * echo(music, s.spb * 0.75, 0.4, 3)
    brk = sweep_lp(brk, s.curve([(0, 900), (8, 4000), (16, 9000), (32, 900)], log=True),
                   circular=True)
    rcut = 500.0 * 2.2 ** (0.5 + 0.5 * s.lfo(0.36))      # slow reese filter movement
    rs = np.tanh(2.0 * sweep_lp(rs, rcut, q=1.8, circular=True))
    rs = filt(rs, "hp", 90.0, circular=True)
    drums += 0.1 * reverb(drums, 0.5, 6000.0)
    fx += 0.3 * reverb(fx, 1.5)
    return (drums + brk) * 0.85 + music * sc * 1.5 + (rs * 0.6 + sub * 0.6) * sc * 0.9 + fx


RENDERERS = {
    "boombap": render_boombap, "trap": render_trap, "drill": render_drill,
    "gfunk": render_gfunk, "grime": render_grime,
    "neosoul": render_neosoul, "slowjam": render_slowjam, "newjack": render_newjack,
    "altrnb": render_altrnb,
    "punk": render_punk, "metal": render_metal, "grunge": render_grunge,
    "classic": render_classic,
    "house": render_house, "dubstep": render_dubstep, "techno": render_techno,
    "dnb": render_dnb,
}

# ---------------------------------------------------------------------------
# Mastering and output
# ---------------------------------------------------------------------------

def master(x):
    """Rumble filter, gentle presence lift (small speakers), soft limiter
    aimed at a common RMS, peak normalize.  Everything here is memoryless or
    circular, so the loop stays seamless."""
    x = filt(x, "hp", 32.0, circular=True)
    x = norm(x + 0.4 * filt(x, "hp", 2500.0, q=0.6, circular=True))
    peak, target = 10 ** (PEAK_DB / 20), 10 ** (TARGET_RMS_DB / 20)

    def shaped(g):
        return norm(softclip(g * x), peak)

    rms = lambda y: float(np.sqrt(np.mean(y * y)))
    y = shaped(1.0)
    if rms(y) >= target:                       # already loud: lower the peak a little
        return y * max(target / rms(y), 10 ** (-1.0 / 20))
    lo, hi = 1.0, 5.0
    for _ in range(18):
        mid = np.sqrt(lo * hi)
        lo, hi = (mid, hi) if rms(shaped(mid)) < target else (lo, mid)
    return shaped(lo)


def write_wav(path, x):
    pcm = np.clip(np.round(x * 32767.0), -32767, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    return pcm


def render_track(index):
    tid, title, style, bpm, key, bars = TRACKS[index]
    variant = sum(1 for t in TRACKS[:index] if t[2] == style)   # 0 = first of its style
    song = Song(tid, title, style, bpm, key, bars, seed=1000 + index)
    return master(RENDERERS[style](song, variant))


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    out_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                           "assets", "audio")
    os.makedirs(out_dir, exist_ok=True)
    t0 = time.time()
    for i, tr in enumerate(TRACKS):
        if argv and tr[0] not in argv:
            continue
        pcm = write_wav(os.path.join(out_dir, tr[0] + ".wav"), render_track(i))
        a = pcm.astype(float) / 32768.0
        print("%-8s %-18s %-8s %3d bpm %-9s %d bars  %6.3f s  peak %5.2f dBFS  rms %6.2f dBFS"
              % (tr[0], tr[1], tr[2], tr[3], tr[4], tr[5], len(pcm) / SR,
                 20 * np.log10(np.max(np.abs(a))), 10 * np.log10(np.mean(a * a))))
    print("done in %.1f s -> %s" % (time.time() - t0, out_dir))


if __name__ == "__main__":
    main()
