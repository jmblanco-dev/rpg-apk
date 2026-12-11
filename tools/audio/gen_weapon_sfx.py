#!/usr/bin/env python3
"""Genera los sonidos sintetizados de las armas (sin descargas ni dependencias).

    python3 tools/audio/gen_weapon_sfx.py

Escribe WAV mono de 16 bits en assets/audio/sfx/gen_*.wav. Godot los importa
solo. Cada sonido tiene variantes (semilla distinta) para que no suene igual.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "sfx")


def write(name, samples):
    peak = max(1e-6, max(abs(s) for s in samples))
    gain = 0.89 / peak
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print("escrito", os.path.normpath(path))


def env(t, attack, decay):
    """Subida lineal y caída exponencial."""
    if t < attack:
        return t / attack
    return math.exp(-(t - attack) / decay)


class SVF:
    """Filtro de estado variable (paso banda / bajo) de un polo por muestra."""

    def __init__(self):
        self.low = 0.0
        self.band = 0.0

    def step(self, x, freq, q=0.7):
        f = 2.0 * math.sin(math.pi * min(freq, RATE * 0.24) / RATE)
        self.low += f * self.band
        high = x - self.low - q * self.band
        self.band += f * high
        return self.low, self.band


def staff_cast(seed):
    """Lanzamiento del bastón: barrido de tono ascendente con brillo de ruido y chispas."""
    rng = random.Random(seed)
    dur = 0.32
    base = 420 + rng.uniform(-40, 60)
    top = 1250 + rng.uniform(-100, 150)
    filt = SVF()
    phase = 0.0
    out = []
    sparkles = [(rng.uniform(0.12, 0.26), rng.uniform(2600, 4200)) for _ in range(3)]
    for i in range(int(dur * RATE)):
        t = i / RATE
        k = t / dur
        freq = base + (top - base) * (1 - (1 - k) ** 2)
        freq *= 1.0 + 0.03 * math.sin(2 * math.pi * 28 * t)
        phase += 2 * math.pi * freq / RATE
        tone = math.sin(phase) + 0.35 * math.sin(2 * phase) + 0.15 * math.sin(3 * phase)
        _, band = filt.step(rng.uniform(-1, 1), freq * 2.2, 0.35)
        s = (0.55 * tone + 0.6 * band) * env(t, 0.03, 0.12)
        for start, f in sparkles:
            if t >= start:
                u = t - start
                s += 0.22 * math.sin(2 * math.pi * f * u) * math.exp(-u / 0.035)
        out.append(s)
    return out


def staff_hit(seed):
    """Impacto mágico: golpe sordo grave + estallido corto + campanillas que se apagan."""
    rng = random.Random(seed)
    dur = 0.45
    filt = SVF()
    phase = 0.0
    partials = [rng.uniform(1300, 1700), rng.uniform(2100, 2500), rng.uniform(2900, 3500)]
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        freq = 90 + 160 * math.exp(-t / 0.04)
        phase += 2 * math.pi * freq / RATE
        thump = math.sin(phase) * env(t, 0.003, 0.09)
        low, _ = filt.step(rng.uniform(-1, 1), 1800 * math.exp(-t / 0.05) + 200)
        pop = low * env(t, 0.002, 0.03) * 1.6
        bells = sum(math.sin(2 * math.pi * f * t) * math.exp(-t / (0.12 + 0.05 * j)) for j, f in enumerate(partials))
        out.append(0.9 * thump + 0.7 * pop + 0.18 * bells * env(t, 0.004, 1.0))
    return out


def greatsword_swing(seed):
    """Tajo del mandoble: soplido grave y grueso (ruido en banda baja que sube y baja),
    un retumbo sub por debajo y un final limpio (no deja cola que tape el impacto).
    Lento como el arma: arranca suave y llega a su máximo hacia los 0,3 s, justo antes
    del impacto (el mandoble golpea a ~0,36 s de empezar el ataque)."""
    rng = random.Random(seed)
    dur = 0.55
    air = SVF()
    body = SVF()
    sub_phase = 0.0
    out = []
    peak = 0.56 + rng.uniform(-0.03, 0.03)
    for i in range(int(dur * RATE)):
        t = i / RATE
        k = t / dur
        # Centro del soplido más bajo que antes (160–520 Hz): "más grueso".
        center = 160 + 360 * math.sin(math.pi * min(1.0, k / 0.9)) ** 2
        _, band = air.step(rng.uniform(-1, 1), center, 0.3)
        low, _ = body.step(rng.uniform(-1, 1), 70)
        sub_freq = 48 + 22 * math.sin(math.pi * k)
        sub_phase += 2 * math.pi * sub_freq / RATE
        # Subida lenta (carga del golpe) y caída más rápida tras el máximo.
        width = 0.06 if k < peak else 0.025
        swell = math.exp(-((k - peak) ** 2) / width)
        # Corte limpio al final: nada de cola.
        tail = 1.0 if k < 0.85 else max(0.0, (1.0 - k) / 0.15)
        out.append((band * 0.9 + low * 3.0 + math.sin(sub_phase) * 0.35) * swell * tail)
    return out


def greatsword_hit(seed):
    """Golpe del mandoble en capas alineadas: clic seco (transitorio), cuerpo medio
    crujiente y peso grave (sub que cae de 80 a 40 Hz)."""
    rng = random.Random(seed)
    dur = 0.38
    crunch = SVF()
    click = SVF()
    phase = 0.0
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        freq = 40 + 45 * math.exp(-t / 0.05)
        phase += 2 * math.pi * freq / RATE
        sub = math.sin(phase) * env(t, 0.002, 0.12)
        _, mid = crunch.step(rng.uniform(-1, 1), 520 + rng.uniform(-60, 60), 0.5)
        body = mid * env(t, 0.001, 0.045) * 2.2
        high = rng.uniform(-1, 1) - click.step(rng.uniform(-1, 1), 3000)[0]
        transient = high * env(t, 0.0005, 0.006) * 0.9
        out.append(sub * 1.0 + body + transient)
    return out


def main():
    for n in range(3):
        write("gen_staff_cast_%d.wav" % (n + 1), staff_cast(10 + n))
        write("gen_staff_hit_%d.wav" % (n + 1), staff_hit(20 + n))
    for n in range(3):
        write("gen_greatsword_swing_%d.wav" % (n + 1), greatsword_swing(30 + n))
        write("gen_greatsword_hit_%d.wav" % (n + 1), greatsword_hit(40 + n))


if __name__ == "__main__":
    main()
