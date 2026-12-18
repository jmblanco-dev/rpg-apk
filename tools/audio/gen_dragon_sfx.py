#!/usr/bin/env python3
"""Sonidos del Draco semanal (v0.82.0), sin descargas ni dependencias.

    python3 tools/audio/gen_dragon_sfx.py

Escribe en assets/audio/ambience/ (como gen_dungeon_sfx.py):
  - dragon_roar.wav: rugido grave con un gruñido que sube y baja y aire de garganta.
  - wing_flap.wav: un aletazo de hojas (golpe de aire y un susurro de hojas).
  - dragon_breath.wav: aliento de esporas (soplo largo con siseo).
Todo determinista (semillas fijas).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from gen_ambience import RATE, SVF, write  # noqa: E402


def dragon_roar(seed):
    rng = random.Random(seed)
    dur = 2.0
    n = int(dur * RATE)
    filt = SVF()
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        # Tono de garganta: sube y cae, con vibrato áspero.
        f0 = 70 + 55 * math.sin(min(1.0, t / dur) * math.pi) + 6 * math.sin(t * 37)
        phase += f0 / RATE
        saw = 2.0 * (phase % 1.0) - 1.0
        growl = saw * (0.7 + 0.3 * math.sin(t * 61))
        low, band = filt.step(growl + rng.uniform(-0.5, 0.5), 380 + 500 * math.sin(min(1.0, t / dur) * math.pi), 0.4)
        env = min(1.0, t / 0.12) * (1.0 if t < 1.3 else math.exp(-(t - 1.3) / 0.25))
        out.append((low * 0.8 + band * 0.6) * env)
    return out


def wing_flap(seed):
    rng = random.Random(seed)
    dur = 0.7
    n = int(dur * RATE)
    filt = SVF()
    out = []
    for i in range(n):
        t = i / RATE
        low, band = filt.step(rng.uniform(-1, 1), 220 + 900 * math.exp(-t / 0.08), 0.7)
        thump = math.exp(-t / 0.07) * (low * 1.2)
        rustle = band * 0.35 * math.exp(-t / 0.25) * (0.6 + 0.4 * rng.random())
        out.append(thump + rustle)
    return out


def dragon_breath(seed):
    rng = random.Random(seed)
    dur = 2.0
    n = int(dur * RATE)
    filt = SVF()
    hiss = SVF()
    out = []
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        low, _ = filt.step(noise, 500, 0.6)
        _, high = hiss.step(noise, 3400, 0.5)
        env = min(1.0, t / 0.15) * (1.0 if t < 1.6 else math.exp(-(t - 1.6) / 0.15))
        out.append((low * 0.9 + high * 0.35) * env)
    return out


def main():
    write("dragon_roar.wav", dragon_roar(1100))
    write("wing_flap.wav", wing_flap(1110))
    write("dragon_breath.wav", dragon_breath(1120))


if __name__ == "__main__":
    main()
