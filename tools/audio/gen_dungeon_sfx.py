#!/usr/bin/env python3
"""Sonidos del templo y de sus llaves (v0.75.0), sin descargas ni dependencias.

    python3 tools/audio/gen_dungeon_sfx.py

Escribe en assets/audio/ambience/ (como gen_ambience.py, de quien usa las piezas):
  - flame_light.wav: una llama de los guardianes prende (soplo que sube, chisporroteo y
    un acorde cálido).
  - seal_open.wav: el sello de raíces se abre (retumbo grave, raíces que crujen y un
    acorde que sube al final).
  - lock_open.wav: un candado del templo (clic metálico, golpe y un poco de eco).
  - item_get.wav: coger llave, mapa o brújula (motivo corto y brillante, propio).
  - grotto_drip_*.wav: gotas graves con mucho eco, para la gruta y el templo.
Todo determinista (semillas fijas).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from gen_ambience import RATE, SVF, bloom, write  # noqa: E402


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for track in tracks:
        for i, s in enumerate(track):
            out[i] += s
    return out


def flame_light(seed):
    rng = random.Random(seed)
    dur = 2.2
    n = int(dur * RATE)
    filt = SVF()
    whoosh = []
    for i in range(n):
        t = i / RATE
        freq = 300 + 2600 * min(1.0, t / 0.35)
        _, band = filt.step(rng.uniform(-1, 1), freq, 0.6)
        env = min(1.0, t / 0.05) * math.exp(-max(0.0, t - 0.2) / 0.35)
        whoosh.append(band * env * 0.9)
    crackle = [0.0] * n
    for _ in range(26):
        at = int(rng.uniform(0.15, 1.6) * RATE)
        amp = rng.uniform(0.2, 0.55) * math.exp(-at / RATE / 0.9)
        for k in range(int(0.006 * RATE)):
            if at + k < n:
                crackle[at + k] += amp * rng.uniform(-1, 1) * (1 - k / (0.006 * RATE))
    # Acorde de re con novena: cálido, ni triunfal ni triste.
    chord = bloom(seed + 1, [293.7, 440.0, 587.3, 659.3], dur, 0.03)
    chord = [0.0] * int(0.18 * RATE) + [s * 0.55 for s in chord]
    return mix(whoosh, crackle, chord[:n])


def seal_open(seed):
    rng = random.Random(seed)
    dur = 3.6
    n = int(dur * RATE)
    low = SVF()
    rumble = []
    for i in range(n):
        t = i / RATE
        l, _ = low.step(rng.uniform(-1, 1), 90 + 40 * math.sin(t * 3.0), 0.9)
        swell = math.sin(math.pi * min(1.0, t / 2.6)) ** 1.5 if t < 2.6 else math.exp(-(t - 2.6) / 0.4)
        rumble.append(l * swell * 2.2)
    creaks = [0.0] * n
    for c in range(4):
        start = rng.uniform(0.2, 1.9)
        length = rng.uniform(0.25, 0.5)
        f0 = rng.uniform(160, 260)
        phase = 0.0
        for k in range(int(length * RATE)):
            u = k / RATE
            f = f0 * (1 + 0.25 * math.sin(u * 22) + 0.4 * u)
            phase += math.tau * f / RATE
            pulse = 1.0 if math.sin(phase * 0.12) > 0.6 else 0.25
            idx = int(start * RATE) + k
            if idx < n:
                creaks[idx] += math.sin(phase) * pulse * math.sin(math.pi * u / length) * 0.35
    chord = bloom(seed + 2, [196.0, 293.7, 392.0, 587.3, 784.0], 1.8, 0.06)
    chord = [0.0] * int(1.75 * RATE) + [s * 0.6 for s in chord]
    return mix(rumble, creaks, chord[:n])


def lock_open(seed):
    rng = random.Random(seed)
    dur = 0.9
    n = int(dur * RATE)
    out = [0.0] * n
    # Dos clics metálicos (parciales inarmónicos cortos) y el golpe del pestillo.
    for at, base, gain in ((0.0, 1900.0, 0.7), (0.09, 1450.0, 0.9)):
        start = int(at * RATE)
        for k in range(int(0.25 * RATE)):
            u = k / RATE
            s = sum(a * math.sin(math.tau * base * r * u) for r, a in ((1.0, 1.0), (2.41, 0.5), (3.93, 0.3)))
            if start + k < n:
                out[start + k] += s * math.exp(-u / 0.03) * gain
    filt = SVF()
    start = int(0.16 * RATE)
    for k in range(int(0.5 * RATE)):
        u = k / RATE
        l, _ = filt.step(rng.uniform(-1, 1), 220, 0.8)
        thump = math.sin(math.tau * 95 * u) * math.exp(-u / 0.06)
        if start + k < n:
            out[start + k] += (l * 1.6 + thump) * math.exp(-u / 0.09)
    # Eco de sala.
    for delay, gain in ((0.13, 0.3), (0.27, 0.14)):
        d = int(delay * RATE)
        for i in range(n - 1, d - 1, -1):
            out[i] += out[i - d] * gain
    return out


def item_get():
    # Motivo propio: sube a la quinta, baja a la tercera y remata en la octava.
    return bloom(905, [587.3, 880.0, 740.0, 1174.7], 1.5, 0.09)


def grotto_drip(seed):
    rng = random.Random(seed)
    f0 = rng.uniform(420, 600)
    dur = 1.6
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        s = 0.0
        for delay, gain in ((0.0, 1.0), (0.21, 0.45), (0.44, 0.28), (0.7, 0.15)):
            u = t - delay
            if u >= 0:
                f = f0 + 500 * (1 - math.exp(-u / 0.025))
                s += gain * math.sin(math.tau * f * u) * math.exp(-u / 0.06)
        out.append(s)
    return out


def main():
    write("flame_light.wav", flame_light(950))
    write("seal_open.wav", seal_open(960))
    write("lock_open.wav", lock_open(970))
    write("item_get.wav", item_get())
    for k in range(3):
        write("grotto_drip_%d.wav" % (k + 1), grotto_drip(980 + k))


if __name__ == "__main__":
    main()
