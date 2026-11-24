"""Builds MateMind's sound effects from scratch (no recordings, no licences).

Run:  python3 tool/make_sounds.py   (needs numpy)
Writes 16-bit mono WAV files to assets/sounds/.
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def wood(length=0.16, pitch=1.0, bright=1.0):
    """A wooden piece set down on a board: a few quickly dying modes + a click."""
    x = t(length)
    modes = [  # (frequency, decay seconds, level)
        (190, 0.030, 1.0),
        (540, 0.018, 0.55 * bright),
        (1180, 0.010, 0.35 * bright),
        (2350, 0.006, 0.20 * bright),
    ]
    s = sum(a * np.exp(-x / d) * np.sin(2 * np.pi * f * pitch * x) for f, d, a in modes)
    click = rng.standard_normal(len(x)) * np.exp(-x / 0.0015) * 0.35 * bright
    s = s + click
    # Soft 1 ms fade-in so there is no pop.
    s[: int(RATE * 0.001)] *= np.linspace(0, 1, int(RATE * 0.001))
    return s


def bell(freq, length=0.6, decay=0.22, level=1.0):
    """A soft glassy bell: a few partials, quick attack, long fade."""
    x = t(length)
    partials = [(1.0, 1.0), (2.0, 0.35), (3.01, 0.12), (4.2, 0.05)]
    s = sum(a * np.sin(2 * np.pi * freq * m * x) * np.exp(-x / (decay / m ** 0.5))
            for m, a in partials)
    attack = int(RATE * 0.004)
    s[:attack] *= np.linspace(0, 1, attack)
    return s * level


def mix(*parts):
    """parts: (start_seconds, samples)."""
    end = max(int(RATE * start) + len(p) for start, p in parts)
    out = np.zeros(end)
    for start, p in parts:
        i = int(RATE * start)
        out[i:i + len(p)] += p
    return out


def save(name, s, peak_db=-3.0):
    s = s / np.max(np.abs(s)) * 10 ** (peak_db / 20)
    fade = int(RATE * 0.01)
    s[-fade:] *= np.linspace(1, 0, fade)
    data = (s * 32767).astype('<i2').tobytes()
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


C5, E5, G5, A5, C6, E6, G6 = 523.25, 659.25, 783.99, 880.0, 1046.5, 1318.5, 1568.0

os.makedirs(OUT, exist_ok=True)
save('move', wood(), -4)
save('capture', mix((0, wood(pitch=1.25, bright=1.6)), (0.022, wood(pitch=0.9, bright=1.2) * 0.7)), -2)
save('castle', mix((0, wood()), (0.085, wood(pitch=1.1) * 0.85)), -4)
save('check', mix((0, wood(bright=1.3)), (0.01, bell(E6, 0.45, 0.16, 0.45))), -3)
save('promote', mix((0, wood()), (0.03, bell(G5, 0.5, 0.18, 0.6)), (0.12, bell(C6, 0.6, 0.22, 0.6))), -3)
save('start', mix((0, bell(G5, 0.7, 0.25)), (0.13, bell(C6, 0.9, 0.3))), -8)
save('win', mix((0, bell(C5, 0.9, 0.3)), (0.11, bell(E5, 0.9, 0.3)),
                (0.22, bell(G5, 0.9, 0.3)), (0.33, bell(C6, 1.3, 0.45))), -5)
save('end', mix((0, bell(E5, 0.8, 0.28)), (0.16, bell(C5, 1.1, 0.4))), -6)
save('low_time', mix((0, bell(A5, 0.18, 0.05, 0.8)), (0.12, bell(A5, 0.18, 0.05, 0.8))), -10)
print('sounds written to', os.path.abspath(OUT))
