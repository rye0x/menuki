#!/usr/bin/env python3
"""Makes Resources/Sounds/Menuki.wav: a lively little voice calling "minuuukii!", Menuki's default alert.

The voice comes from Kokoro, an open text-to-speech model (Apache-2.0, https://huggingface.co/hexgrad/Kokoro-82M),
run through kokoro-onnx with its full-quality model. It is a blend of two of Kokoro's Japanese voices,
mostly "jf_gongitsune" with some of the younger "jf_tebukuro", so it isn't a stock preset. It is given the
word's sounds directly, with a long "nuu" and a rising mark, so it calls "mi-nuuu-KI" the way you'd call
a pet, ending upward. The take is then played back a little faster and higher toward the end, with a tiny
waver in pitch, its fizzy top end softened and a small room around it, so it sounds less synthetic.

Setup, in a throwaway folder (about 350 MB):

    python3 -m venv venv && ./venv/bin/pip install kokoro-onnx soundfile
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin

Then, from the repository:

    <folder>/venv/bin/python scripts/sounds/make-voice.py <folder>
"""
import sys
import wave
from pathlib import Path

import numpy as np
from kokoro_onnx import Kokoro

# How much of each voice goes into the blend.
VOICES = {"jf_gongitsune": 0.7, "jf_tebukuro": 0.3}
# ɯ is the Japanese "u", ː makes a vowel long, ↗ asks for a rising ending.
PHONEMES = "minɯːki↗!"
SPEED = 1.15
# Playback runs this many times faster and higher at the start of the word, and at the end.
LIFT_START, LIFT_END = 1.0, 1.12
# How far the pitch wavers, as a fraction: a real voice is never perfectly steady.
WAVER = 0.006
# How loud the room is next to the voice.
ROOM = 0.13
RATE = 48_000
OUT = Path(__file__).resolve().parents[2] / "Resources" / "Sounds" / "Menuki.wav"


def resample(signal, source_rate):
    times = np.arange(int(len(signal) * RATE / source_rate)) / RATE
    return np.interp(times, np.arange(len(signal)) / source_rate, signal)


def lift(signal, start, end, waver):
    """Plays the signal back faster and higher as it goes, from `start` to `end` times its speed,
    with a slight, irregular waver."""
    count = int(len(signal) / ((start + end) / 2))
    time = np.arange(count) / RATE
    steps = np.linspace(start, end, count) * (1 + waver * np.sin(2 * np.pi * 5.3 * time + 0.7)
                                              + 0.6 * waver * np.sin(2 * np.pi * 1.7 * time))
    positions = np.concatenate([[0], np.cumsum(steps)[:-1]])
    positions = positions[positions < len(signal) - 1]
    return np.interp(positions, np.arange(len(signal)), signal)


def trim(signal, threshold=0.01):
    loud = np.flatnonzero(np.abs(signal) > threshold)
    return signal[max(loud[0] - 600, 0): loud[-1] + 2400]


def one_pole(signal, cutoff):
    k = np.exp(-2 * np.pi * cutoff / RATE)
    out, level = np.zeros_like(signal), 0.0
    for i, value in enumerate(signal):
        level = (1 - k) * value + k * level
        out[i] = level
    return out


def soften(signal):
    """Tames the thin, fizzy top end that gives synthetic voices away, keeping the consonants."""
    return 0.55 * one_pole(one_pole(signal, 7000), 7000) + 0.45 * one_pole(signal, 11000)


def room(signal, wet):
    """A small, soft room: a short decaying tail, so the voice sounds like it's in a space."""
    length = int(RATE * 0.3)
    time = np.arange(length) / RATE
    impulse = one_pole(np.random.default_rng(7).standard_normal(length) * np.exp(-time / 0.07), 4500)
    impulse[: int(RATE * 0.008)] = 0
    tail = np.convolve(signal, impulse)
    tail /= np.max(np.abs(tail))
    out = wet * tail
    out[: len(signal)] += signal / np.max(np.abs(signal))
    return out


def main(models):
    kokoro = Kokoro(f"{models}/kokoro-v1.0.onnx", f"{models}/voices-v1.0.bin")
    voice = sum(share * kokoro.get_voice_style(name) for name, share in VOICES.items())
    samples, rate = kokoro.create(PHONEMES, voice=voice, speed=SPEED, is_phonemes=True)
    mix = room(soften(trim(lift(resample(samples, rate), LIFT_START, LIFT_END, WAVER))), ROOM)
    mix -= mix.mean()
    edge = int(RATE * 0.004)
    mix[:edge] *= np.linspace(0, 1, edge)
    mix[-edge * 20:] *= np.linspace(1, 0, edge * 20)
    mix = mix / np.max(np.abs(mix)) * 10 ** (-3 / 20)
    with wave.open(str(OUT), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((mix * 32767).astype("<i2").tobytes())
    print(f"{OUT.name}: {len(mix) / RATE:.2f} s")


if __name__ == "__main__":
    main(sys.argv[1])
