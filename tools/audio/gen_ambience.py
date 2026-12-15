#!/usr/bin/env python3
"""Genera el sonido ambiente de la región 1 (sin descargas ni dependencias).

    python3 tools/audio/gen_ambience.py

Escribe WAV mono de 16 bits a 22 050 Hz en assets/audio/ambience/:
  - Fondos en bucle (amb_*.wav, 8 s, el final funde con el principio para que no
    se note el corte): bosque gris, bosque vivo, agua, cueva y templo.
  - Sonidos sueltos que Ambience lanza al azar: pájaros, graznidos y crujidos del
    bosque gris, gotas de la cueva, ecos del templo y hojas (trepar raíces).
Todo determinista (semillas fijas): volver a generarlo da los mismos archivos.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "ambience")
BED_SECONDS = 8.0
LOOP_FADE = 1.0


def write(name, samples, level=0.89):
    peak = max(1e-6, max(abs(s) for s in samples))
    gain = level / peak
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print("escrito", os.path.normpath(path))


class SVF:
    """Filtro de estado variable: devuelve (bajo, banda)."""

    def __init__(self):
        self.low = 0.0
        self.band = 0.0

    def step(self, x, freq, q=0.7):
        f = 2.0 * math.sin(math.pi * min(freq, RATE * 0.24) / RATE)
        self.low += f * self.band
        high = x - self.low - q * self.band
        self.band += f * high
        return self.low, self.band


def loop(make):
    """Genera BED_SECONDS + LOOP_FADE y funde la cola sobre el principio: bucle sin corte."""
    total = int((BED_SECONDS + LOOP_FADE) * RATE)
    fade = int(LOOP_FADE * RATE)
    raw = make(total)
    body = raw[: total - fade]
    tail = raw[total - fade:]
    for i in range(fade):
        w = i / fade
        body[i] = body[i] * w + tail[i] * (1.0 - w)
    return body


def gusts(rng, n, count, slow=0.08):
    """Curva lenta de 0..1 (rachas): suma de senos con fase al azar, periódica en el bucle."""
    parts = [(rng.uniform(0.5, 1.0), rng.uniform(0, math.tau), k) for k in range(1, count + 1)]
    out = []
    for i in range(n):
        t = i / RATE
        v = sum(a * math.sin(math.tau * k * slow * t + p) for a, p, k in parts)
        out.append(v)
    lo, hi = min(out), max(out)
    return [(v - lo) / (hi - lo + 1e-9) for v in out]


# --- Fondos ------------------------------------------------------------------------------

def bed_forest_grey(n):
    """Viento seco y apagado: ruido grave con rachas lentas, casi sin agudos."""
    rng = random.Random(11)
    wind, hiss = SVF(), SVF()
    g = gusts(rng, n, 3, 0.11)
    out = []
    for i in range(n):
        x = rng.uniform(-1, 1)
        low, _ = wind.step(x, 180 + 260 * g[i], 0.9)
        _, band = hiss.step(x, 1400, 0.6)
        out.append(low * (0.35 + 0.65 * g[i]) * 2.2 + band * 0.04 * g[i])
    return out


def bed_forest_alive(n):
    """Brisa suave y hojas: viento más ligero y un susurro de hojas en banda media-alta."""
    rng = random.Random(12)
    wind, leaves = SVF(), SVF()
    g = gusts(rng, n, 4, 0.13)
    flutter = gusts(random.Random(13), n, 6, 0.9)
    out = []
    for i in range(n):
        x = rng.uniform(-1, 1)
        low, _ = wind.step(x, 260 + 200 * g[i], 0.9)
        _, band = leaves.step(x, 2600 + 900 * flutter[i], 0.5)
        out.append(low * (0.3 + 0.5 * g[i]) * 1.6 + band * (0.08 + 0.12 * g[i] * flutter[i]))
    return out


def bed_water(n):
    """Cascada y corriente: ruido ancho con burbujeo rápido (modulación al azar)."""
    rng = random.Random(21)
    body, foam = SVF(), SVF()
    bubble = 0.5
    out = []
    for i in range(n):
        x = rng.uniform(-1, 1)
        if i % 220 == 0:
            bubble = rng.uniform(0.55, 1.0)
        low, _ = body.step(x, 700, 0.7)
        _, band = foam.step(x, 2200 * bubble, 0.4)
        out.append(low * 0.8 + band * 0.5 * bubble)
    return out


def bed_cave(n):
    """Cueva: zumbido grave que late (dos tonos cercanos) y un rumor de aire lejano."""
    rng = random.Random(31)
    air = SVF()
    g = gusts(rng, n, 2, 0.12)
    out = []
    for i in range(n):
        t = i / RATE
        drone = math.sin(math.tau * 55 * t) + 0.7 * math.sin(math.tau * 55.25 * t * 1.5) * 0.6
        low, _ = air.step(rng.uniform(-1, 1), 220, 0.8)
        out.append(drone * 0.12 + low * (0.6 + 0.6 * g[i]) * 1.5)
    return out


def bed_temple(n):
    """Templo: aire hueco con un acorde que respira (quintas graves que laten despacio)."""
    rng = random.Random(41)
    air = SVF()
    g = gusts(rng, n, 2, 0.125)
    tones = [(110.0, 0.5), (165.0, 0.35), (220.5, 0.22), (330.0, 0.1)]
    out = []
    for i in range(n):
        t = i / RATE
        swell = 0.6 + 0.4 * math.sin(math.tau * 0.125 * t)
        hum = sum(a * math.sin(math.tau * f * t) for f, a in tones) * swell
        _, band = air.step(rng.uniform(-1, 1), 500 + 300 * g[i], 0.5)
        out.append(hum * 0.16 + band * 0.35 * (0.5 + g[i]))
    return out


# --- Sonidos sueltos ---------------------------------------------------------------------

def bird(seed):
    """Trino: 2-5 notas cortas con barrido de tono, como un pájaro pequeño."""
    rng = random.Random(seed)
    notes = rng.randint(2, 5)
    base = rng.uniform(2600, 3800)
    out = []
    phase = 0.0
    for k in range(notes):
        dur = rng.uniform(0.05, 0.11)
        f0 = base * rng.uniform(0.85, 1.15)
        f1 = f0 * rng.uniform(0.7, 1.35)
        for i in range(int(dur * RATE)):
            u = i / (dur * RATE)
            f = f0 + (f1 - f0) * u
            phase += math.tau * f / RATE
            env = math.sin(math.pi * u) ** 2
            out.append((math.sin(phase) + 0.2 * math.sin(2 * phase)) * env)
        out.extend([0.0] * int(rng.uniform(0.03, 0.08) * RATE))
    return out


def caw(seed):
    """Graznido seco y lejano (bosque gris): diente de sierra grave con ruido, dos veces."""
    rng = random.Random(seed)
    out = []
    filt = SVF()
    for rep in range(rng.randint(1, 2)):
        dur = rng.uniform(0.22, 0.32)
        f0 = rng.uniform(380, 460)
        phase = 0.0
        for i in range(int(dur * RATE)):
            u = i / (dur * RATE)
            f = f0 * (1.0 - 0.25 * u)
            phase = (phase + f / RATE) % 1.0
            saw = 2.0 * phase - 1.0
            _, band = filt.step(saw * 0.7 + rng.uniform(-0.5, 0.5), 900, 0.4)
            out.append(band * math.sin(math.pi * min(1.0, u * 1.2)) ** 0.5)
        out.extend([0.0] * int(0.12 * RATE))
    return out


def creak(seed):
    """Crujido de madera seca: tren de chasquidos que cambia de ritmo, filtrado."""
    rng = random.Random(seed)
    dur = rng.uniform(0.6, 1.0)
    filt = SVF()
    out = []
    next_click = 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        u = t / dur
        x = 0.0
        if t >= next_click:
            x = 1.0
            next_click = t + 1.0 / (60 + 90 * math.sin(math.pi * u) + rng.uniform(-10, 10))
        _, band = filt.step(x, 700 + 300 * u, 0.15)
        out.append(band * math.sin(math.pi * u))
    return out


def drip(seed):
    """Gota en la cueva: «plic» que sube de tono y dos ecos que se apagan."""
    rng = random.Random(seed)
    f0 = rng.uniform(700, 1000)
    dur = 0.9
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        s = 0.0
        for delay, gain in ((0.0, 1.0), (0.18, 0.35), (0.37, 0.15)):
            u = t - delay
            if u >= 0:
                f = f0 + 900 * (1 - math.exp(-u / 0.02))
                s += gain * math.sin(math.tau * f * u) * math.exp(-u / 0.045)
        out.append(s)
    return out


def chime(seed):
    """Eco del templo: campana lejana (parciales inarmónicos) con cola larga."""
    rng = random.Random(seed)
    base = rng.choice([392.0, 440.0, 523.0])
    partials = [(1.0, 1.0), (2.76, 0.4), (5.4, 0.18), (8.9, 0.08)]
    dur = 2.4
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        s = sum(a * math.sin(math.tau * base * r * t) * math.exp(-t / (0.9 / r ** 0.5)) for r, a in partials)
        out.append(s * min(1.0, t / 0.01))
    return out


def stone(seed):
    """Piedra que se asienta a lo lejos: ruido grave que raspa y se apaga."""
    rng = random.Random(seed)
    dur = rng.uniform(0.7, 1.1)
    filt = SVF()
    out = []
    for i in range(int(dur * RATE)):
        u = i / (dur * RATE)
        low, _ = filt.step(rng.uniform(-1, 1), 160 + 120 * rng.random(), 0.8)
        grit = 0.6 + 0.4 * (rng.random() > 0.93)
        out.append(low * grit * math.sin(math.pi * u ** 0.6))
    return out


def leaves(seed):
    """Hojas y ramitas al agarrarse: ráfagas cortas de ruido en banda alta."""
    rng = random.Random(seed)
    dur = 0.45
    filt = SVF()
    bursts = [(rng.uniform(0.0, 0.3), rng.uniform(0.04, 0.12)) for _ in range(4)]
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        env = sum(math.exp(-((t - s - w / 2) ** 2) / (w * w * 0.2)) for s, w in bursts)
        _, band = filt.step(rng.uniform(-1, 1), 3200, 0.5)
        out.append(band * env)
    return out


def bloom(seed, notes, dur, shimmer):
    """La vuelta del color: arpegio que sube (campanitas cálidas), un acorde que se
    queda sonando y un brillo de ruido agudo que se abre al final."""
    rng = random.Random(seed)
    total = int(dur * RATE)
    out = [0.0] * total
    step = 0.11
    for k, f in enumerate(notes):
        start = int(k * step * RATE)
        tail = dur - k * step
        for i in range(int(tail * RATE)):
            t = i / RATE
            s = math.sin(math.tau * f * t) + 0.3 * math.sin(math.tau * 2 * f * t) + 0.12 * math.sin(math.tau * 3.01 * f * t)
            out[start + i] += s * min(1.0, t / 0.006) * math.exp(-t / (0.5 + 0.25 * k)) * 0.5
    filt = SVF()
    for i in range(total):
        t = i / RATE
        _, band = filt.step(rng.uniform(-1, 1), 5200, 0.4)
        swell = math.sin(math.pi * min(1.0, t / dur)) ** 2
        out[i] += band * shimmer * swell
    fade = int(0.3 * RATE)
    for i in range(fade):
        out[total - fade + i] *= 1.0 - i / fade
    return out


def main():
    write("amb_forest_grey.wav", loop(bed_forest_grey), 0.7)
    write("amb_forest_alive.wav", loop(bed_forest_alive), 0.7)
    write("amb_water.wav", loop(bed_water), 0.7)
    write("amb_cave.wav", loop(bed_cave), 0.7)
    write("amb_temple.wav", loop(bed_temple), 0.7)
    # Do mayor: do-mi-sol-do-mi (higuera) y un arpegio más largo para el bosque entero.
    write("bloom_fig.wav", bloom(800, [523.3, 659.3, 784.0, 1046.5, 1318.5], 2.6, 0.08))
    write("bloom_forest.wav", bloom(801, [261.6, 392.0, 523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0], 4.5, 0.12))
    # Cofres épico y legendario: fanfarria corta y brillante (sol mayor / re mayor).
    write("fanfare_epic.wav", bloom(810, [587.3, 784.0, 987.8, 1174.7], 1.6, 0.1))
    write("fanfare_legendary.wav", bloom(811, [392.0, 587.3, 784.0, 987.8, 1174.7, 1568.0], 2.6, 0.16))
    for k in range(4):
        write("bird_%d.wav" % (k + 1), bird(100 + k))
        write("drip_%d.wav" % (k + 1), drip(200 + k))
    for k in range(3):
        write("leaves_%d.wav" % (k + 1), leaves(300 + k))
    for k in range(2):
        write("caw_%d.wav" % (k + 1), caw(400 + k))
        write("creak_%d.wav" % (k + 1), creak(500 + k))
        write("chime_%d.wav" % (k + 1), chime(600 + k))
        write("stone_%d.wav" % (k + 1), stone(700 + k))


if __name__ == "__main__":
    main()
