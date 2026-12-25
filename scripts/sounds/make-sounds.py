#!/usr/bin/env python3
"""Synthesizes Menuki's own notification sounds into Resources/Sounds/, and the holiday gift's chime.

Each sound is built from scratch, so it is original and MIT-licensed like the rest of Menuki:
a short burst of noise for the attack, and a few decaying sine "modes" for the body, the way a
struck object rings. Every notification sound is two hits, like a key going down and up, so it reads as a
notification, not a stray click.

    python3 scripts/sounds/make-sounds.py

Needs numpy. The random seed is fixed, so the files come out the same on every run.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 48_000
OUT = Path(__file__).resolve().parents[2] / "Resources" / "Sounds"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def mode(freq, decay, amp, seconds, glide=0.0):
    """A ringing partial: a sine that dies away exponentially, optionally dropping in pitch."""
    time = t(seconds)
    f = freq * (1 - glide * (1 - np.exp(-time / 0.02)))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    return amp * np.sin(phase) * np.exp(-time / decay)


def bandpass(signal, center, q):
    """A two-pole resonant filter (RBJ band-pass), enough to color a noise burst."""
    w = 2 * np.pi * center / RATE
    alpha = np.sin(w) / (2 * q)
    b0, b2 = alpha, -alpha
    a0, a1, a2 = 1 + alpha, -2 * np.cos(w), 1 - alpha
    out = np.zeros_like(signal)
    x1 = x2 = y1 = y2 = 0.0
    for i, x in enumerate(signal):
        y = (b0 * x + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, x, y1, y
        out[i] = y
    return out


def lowpass(signal, cutoff):
    """One-pole low-pass, to round off harsh highs."""
    k = np.exp(-2 * np.pi * cutoff / RATE)
    out = np.zeros_like(signal)
    y = 0.0
    for i, x in enumerate(signal):
        y = (1 - k) * x + k * y
        out[i] = y
    return out


def noise_burst(seconds, decay, center, q, amp):
    time = t(seconds)
    return amp * bandpass(rng.standard_normal(len(time)), center, q) * np.exp(-time / decay)


def fit(*parts, seconds):
    out = np.zeros(int(RATE * seconds))
    for part in parts:
        out[: len(part)] += part[: len(out)]
    return out


def thock(scale=1.0, seconds=0.16):
    """A deep, muted keyboard thock: a low woody body with a soft plastic tap on top."""
    s = scale
    return lowpass(fit(
        noise_burst(0.012, 0.0025, 2400 * s, 1.2, 1.4),
        noise_burst(0.08, 0.018, 380 * s, 3.0, 3.0),
        mode(150 * s, 0.045, 0.55, seconds, glide=0.08),
        mode(310 * s, 0.03, 0.4, seconds),
        mode(560 * s, 0.016, 0.22, seconds),
        seconds=seconds), 3200)


def crisp(scale=1.0, seconds=0.1):
    """A light, crisp click: bright and short, like a tactile switch."""
    s = scale
    return lowpass(fit(
        noise_burst(0.008, 0.0012, 5200 * s, 1.5, 1.6),
        noise_burst(0.03, 0.006, 2600 * s, 4.0, 1.4),
        mode(1900 * s, 0.012, 0.32, seconds),
        mode(3300 * s, 0.007, 0.2, seconds),
        mode(900 * s, 0.02, 0.18, seconds),
        seconds=seconds), 9000)


def woodblock(scale=1.0, seconds=0.22):
    """A hollow wood block: a clear knock whose overtones aren't harmonic, as in real wood."""
    s = scale
    return lowpass(fit(
        noise_burst(0.006, 0.0015, 3000 * s, 1.0, 0.9),
        mode(720 * s, 0.07, 0.6, seconds),
        mode(720 * 2.41 * s, 0.035, 0.25, seconds),
        mode(720 * 4.1 * s, 0.018, 0.12, seconds),
        seconds=seconds), 7000)


def two_hits(first, second, gap):
    """The second hit starts `gap` seconds after the first."""
    start = int(RATE * gap)
    out = np.zeros(max(len(first), start + len(second)))
    out[: len(first)] += first
    out[start: start + len(second)] += second
    return out


def bell(freq, seconds=0.5):
    """A small music box note: a pure tone with two quiet, quickly fading overtones."""
    return fit(
        mode(freq, 0.13, 0.5, seconds),
        mode(freq * 2.0, 0.05, 0.12, seconds),
        mode(freq * 5.4, 0.012, 0.08, seconds),
        seconds=seconds)


def gift():
    """The lid pops with a crisp tap, two notes rise with the jump, and the last lands with the bunny."""
    out = np.zeros(int(RATE * 1.35))
    for start, hit in [(0, 0.8 * crisp()), (0.16, 0.6 * bell(1046.5)), (0.34, 0.7 * bell(1318.5)), (0.84, bell(1568.0))]:
        begin = int(RATE * start)
        out[begin: begin + len(hit)] += hit[: len(out) - begin]
    return out


def fade_edges(signal):
    """A few milliseconds of fade in and out, so the file never starts or ends on a click."""
    edge = int(RATE * 0.002)
    signal[:edge] *= np.linspace(0, 1, edge)
    signal[-edge * 4:] *= np.linspace(1, 0, edge * 4)
    return signal


def write(name, signal, peak_db=-3.0, folder=OUT):
    signal = fade_edges(signal - signal.mean())
    signal = signal / np.max(np.abs(signal)) * 10 ** (peak_db / 20)
    folder.mkdir(parents=True, exist_ok=True)
    with wave.open(str(folder / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((signal * 32767).astype("<i2").tobytes())
    print(f"{name}.wav: {len(signal) / RATE:.2f} s")


write("Thock", two_hits(thock(), 0.7 * thock(1.12), 0.13))
write("Crisp", two_hits(crisp(), 0.75 * crisp(1.08), 0.09))
write("Woodblock", two_hits(woodblock(), 0.8 * woodblock(0.84), 0.15))
write("gift", gift(), peak_db=-9.0, folder=OUT.parent / "Holidays")
