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

    def high(self, x, freq, q=0.7):
        """Paso alto: lo que queda al quitar el bajo y la banda."""
        f = 2.0 * math.sin(math.pi * min(freq, RATE * 0.24) / RATE)
        self.low += f * self.band
        high = x - self.low - q * self.band
        self.band += f * high
        return high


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


def whoosh(seed, dur, f_start, f_end, peak_at, gain_air=1.0, q=0.32):
    """Tajo de hoja: ruido en banda estrecha que barre de grave a agudo (el filo
    cortando el aire), con el máximo en `peak_at` segundos (justo antes del golpe)
    y caída rápida después, para que no tape el impacto."""
    rng = random.Random(seed)
    air = SVF()
    edge = SVF()
    out = []
    n = int(dur * RATE)
    for i in range(n):
        t = i / RATE
        k = t / dur
        center = f_start * (f_end / f_start) ** min(1.0, t / peak_at)
        _, band = air.step(rng.uniform(-1, 1), center, q)
        _, thin = edge.step(rng.uniform(-1, 1), center * 1.9, 0.2)
        if t < peak_at:
            amp = (t / peak_at) ** 2.2
        else:
            amp = math.exp(-(t - peak_at) / (0.18 * (dur - peak_at)))
        out.append((band * gain_air + thin * 0.35) * amp)
    return out


def blade_hit(seed, dur, thud_from, thud_to, chop_freq, ring, wet=1.0, ring_gain=0.12, heavy=False):
    """Golpe de hoja contra una criatura, en capas alineadas en el mismo instante:
    - clic: transitorio agudo de 3-5 ms (el filo entra);
    - corte: ruido en banda media muy corto (la carne/el gel cediendo);
    - golpe sordo: seno que cae de tono (peso del golpe);
    - húmedo: ruido grave con dos rebotes (criaturas blandas: limos, setas);
    - brillo: parciales inarmónicos muy bajos que se apagan (acero), sin pitido largo.
    `heavy` (crítico): golpe sordo más largo y grave y brillo más presente."""
    rng = random.Random(seed)
    click = SVF()
    chop = SVF()
    wetf = SVF()
    phase = 0.0
    out = []
    thud_decay = 0.09 if heavy else 0.055
    ring_decay = 0.16 if heavy else 0.08
    bounces = [(0.0, 1.0), (rng.uniform(0.028, 0.04), 0.45)]
    for i in range(int(dur * RATE)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        tr = click.high(noise, 3800) * env(t, 0.0004, 0.004) * 0.8
        _, mid = chop.step(rng.uniform(-1, 1), chop_freq * (1.0 + 0.6 * math.exp(-t / 0.01)), 0.45)
        cut = mid * env(t, 0.0008, 0.028) * 1.8
        freq = thud_to + (thud_from - thud_to) * math.exp(-t / 0.035)
        phase += 2 * math.pi * freq / RATE
        thud = math.sin(phase) * env(t, 0.0015, thud_decay) * (1.25 if heavy else 1.0)
        low, _ = wetf.step(rng.uniform(-1, 1), 420)
        squish = 0.0
        for start, level in bounces:
            if t >= start:
                squish += level * env(t - start, 0.004, 0.03)
        squish *= low * 2.2 * wet
        shine = sum(math.sin(2 * math.pi * f * t + j) for j, f in enumerate(ring)) / len(ring)
        shine *= env(t, 0.001, ring_decay) * ring_gain * (1.8 if heavy else 1.0)
        # Cola corta: el siguiente golpe del combo no se mezcla con éste.
        fade = 1.0 if t < dur - 0.04 else max(0.0, (dur - t) / 0.04)
        out.append((tr + cut + thud + squish + shine) * fade)
    return out


def sword_swing(seed):
    """Espada: cada ataque dura ~0,62 s y golpea a los 0,2 s."""
    return whoosh(seed, 0.26, 650, 2300, 0.16 + random.Random(seed).uniform(-0.01, 0.01))


def sword_hit(seed, heavy=False):
    rng = random.Random(seed)
    ring = [rng.uniform(2700, 3000), rng.uniform(3900, 4300), rng.uniform(5200, 5600)]
    return blade_hit(seed, 0.3 if not heavy else 0.42, 170, 70, 1100, ring, heavy=heavy)


def dagger_swing(seed):
    """Dagas: ataques de ~0,31 s que golpean a los 0,1 s: un silbido corto y agudo."""
    return whoosh(seed, 0.13, 1300, 3600, 0.085, gain_air=0.8, q=0.4)


def dagger_hit(seed, heavy=False):
    rng = random.Random(seed)
    ring = [rng.uniform(3800, 4200), rng.uniform(5600, 6100)]
    return blade_hit(seed, 0.2 if not heavy else 0.32, 260, 120, 1900, ring, wet=0.7, ring_gain=0.1, heavy=heavy)


def greatsword_crit(seed):
    """Crítico del mandoble: su golpe con más peso y un retumbo metálico grave."""
    rng = random.Random(seed)
    base = greatsword_hit(seed)
    dur = 0.6
    rumble = SVF()
    out = []
    partials = [rng.uniform(620, 680), rng.uniform(1010, 1090), rng.uniform(1580, 1680)]
    for i in range(int(dur * RATE)):
        t = i / RATE
        # Retumbo de ruido grave (no un seno: sumado al del golpe batiría).
        low, _ = rumble.step(rng.uniform(-1, 1), 110)
        boom = low * env(t, 0.004, 0.14) * 3.2
        clang = sum(math.sin(2 * math.pi * f * t + j) for j, f in enumerate(partials)) / 3.0
        clang *= env(t, 0.001, 0.12) * 0.22
        b = base[i] if i < len(base) else 0.0
        fade = 1.0 if t < dur - 0.08 else max(0.0, (dur - t) / 0.08)
        out.append((b + boom + clang) * fade)
    return out


def bow_shot(seed):
    """Disparo de arco: cuerda que vibra (pulsada, tono que cae un poco) + silbido corto de la flecha."""
    rng = random.Random(seed)
    dur = 0.34
    f0 = 165 + rng.uniform(-15, 20)
    filt = SVF()
    air = SVF()
    out = []
    phase = 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        freq = f0 * (1.0 + 0.18 * math.exp(-t / 0.02))
        phase += 2 * math.pi * freq / RATE
        # Cuerda: armónicos que se apagan rápido (los agudos antes).
        string = sum(math.sin(h * phase) * math.exp(-t / (0.09 / h)) / h for h in (1, 2, 3, 5))
        string *= env(t, 0.002, 0.11)
        # Chasquido de la suelta.
        low, _ = filt.step(rng.uniform(-1, 1), 3200 * math.exp(-t / 0.01) + 400)
        snap = low * env(t, 0.0008, 0.008) * 1.8
        # Silbido de la flecha al salir.
        _, band = air.step(rng.uniform(-1, 1), 2600 + 1800 * t / dur, 0.4)
        whistle = band * env(t, 0.03, 0.09) * 0.55
        fade = 1.0 if t < dur - 0.05 else max(0.0, (dur - t) / 0.05)
        out.append((0.9 * string + snap + whistle) * fade)
    return out


def bow_hit(seed, heavy=False):
    """Impacto de flecha: golpe seco de madera (clac) y un pequeño temblor del astil."""
    rng = random.Random(seed)
    dur = 0.3 if heavy else 0.22
    filt = SVF()
    out = []
    phase = 0.0
    wobble = rng.uniform(90, 120)
    for i in range(int(dur * RATE)):
        t = i / RATE
        freq = 140 + 260 * math.exp(-t / 0.015)
        phase += 2 * math.pi * freq / RATE
        thud = math.sin(phase) * env(t, 0.001, 0.05 if heavy else 0.035)
        low, band = filt.step(rng.uniform(-1, 1), 1900 * math.exp(-t / 0.02) + 300, 0.5)
        clack = band * env(t, 0.0005, 0.012) * 2.2
        shaft = math.sin(2 * math.pi * 620 * t) * math.sin(2 * math.pi * wobble * t) * math.exp(-t / 0.06) * 0.25
        out.append(0.9 * thud + clack + shaft + (0.4 * low * env(t, 0.001, 0.04) if heavy else 0.0))
    return out


def skill_cast(seed, base, bright, metal=0.0):
    """Habilidad: soplido ascendente con brillo (carga de energía) y un golpe corto al
    final. `base`/`bright` cambian el color por arma; `metal` añade un timbre de hoja."""
    rng = random.Random(seed)
    dur = 0.42
    air = SVF()
    out = []
    phase = 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        k = t / dur
        freq = base * (1.0 + 1.6 * k * k)
        phase += 2 * math.pi * freq / RATE
        tone = math.sin(phase) + 0.3 * math.sin(2.01 * phase) + metal * math.sin(3.7 * phase)
        _, band = air.step(rng.uniform(-1, 1), bright * (0.6 + 0.8 * k), 0.35)
        rise = (k ** 1.6) * (1.0 if k < 0.82 else max(0.0, (1.0 - k) / 0.18))
        s = (0.45 * tone + 0.7 * band) * rise
        if t > dur * 0.78:
            u = t - dur * 0.78
            s += 0.8 * math.sin(2 * math.pi * base * 0.5 * u) * math.exp(-u / 0.05)
        out.append(s)
    return out


def ulti_cast(seed, base, bright):
    """Ulti: subida larga de energía, estallido grave y cola brillante que se apaga."""
    rng = random.Random(seed)
    dur = 1.1
    air = SVF()
    boom_f = SVF()
    out = []
    phase = 0.0
    hit = 0.42
    for i in range(int(dur * RATE)):
        t = i / RATE
        s = 0.0
        if t < hit:
            k = t / hit
            freq = base * (1.0 + 2.2 * k * k)
            phase += 2 * math.pi * freq / RATE
            _, band = air.step(rng.uniform(-1, 1), bright * (0.4 + k), 0.3)
            s += (0.4 * math.sin(phase) + 0.25 * math.sin(1.5 * phase) + 0.6 * band) * (k ** 2)
        else:
            u = t - hit
            low, _ = boom_f.step(rng.uniform(-1, 1), 900 * math.exp(-u / 0.08) + 120)
            boom = math.sin(2 * math.pi * (55 + 90 * math.exp(-u / 0.06)) * u) * math.exp(-u / 0.25)
            shimmer = sum(math.sin(2 * math.pi * bright * m * u) for m in (0.5, 0.75, 1.0)) * math.exp(-u / 0.3) * 0.12
            s += 1.1 * boom + 0.9 * low * math.exp(-u / 0.12) + shimmer
        out.append(s)
    return out


def chest_open(seed):
    """Cofre: crujido de madera, golpe del cierre y un arpegio de campanillas (premio)."""
    rng = random.Random(seed)
    dur = 1.0
    creak = SVF()
    out = []
    notes = [784.0, 988.0, 1175.0, 1568.0]
    for i in range(int(dur * RATE)):
        t = i / RATE
        s = 0.0
        if t < 0.3:
            # Crujido: pulsos irregulares filtrados (bisagra).
            pulse = 1.0 if rng.random() < 0.02 + 0.06 * math.sin(math.pi * t / 0.3) else 0.0
            _, band = creak.step(pulse * rng.uniform(0.5, 1.0), 700 + 500 * t, 0.15)
            s += 1.4 * band
        if 0.28 <= t:
            u = t - 0.28
            s += math.sin(2 * math.pi * (110 + 80 * math.exp(-u / 0.02)) * u) * math.exp(-u / 0.06) * 0.9
        for j, f in enumerate(notes):
            start = 0.34 + j * 0.08
            if t >= start:
                u = t - start
                s += 0.28 * (math.sin(2 * math.pi * f * u) + 0.3 * math.sin(2 * math.pi * f * 2.0 * u)) * math.exp(-u / 0.28)
        out.append(s)
    return out


## Color de habilidad/ulti por familia de arma: (tono base, brillo, timbre metálico).
FAMILY_CAST = {
    "sword": (260.0, 2600.0, 0.25),
    "greatsword": (150.0, 1700.0, 0.35),
    "dagger": (420.0, 3800.0, 0.15),
    "staff": (330.0, 3200.0, 0.0),
    "bow": (220.0, 2900.0, 0.05),
}


def main():
    for n in range(3):
        write("gen_staff_cast_%d.wav" % (n + 1), staff_cast(10 + n))
        write("gen_staff_hit_%d.wav" % (n + 1), staff_hit(20 + n))
    for n in range(3):
        write("gen_greatsword_swing_%d.wav" % (n + 1), greatsword_swing(30 + n))
        write("gen_greatsword_hit_%d.wav" % (n + 1), greatsword_hit(40 + n))
        write("gen_greatsword_crit_%d.wav" % (n + 1), greatsword_crit(50 + n))
    for n in range(3):
        write("gen_sword_swing_%d.wav" % (n + 1), sword_swing(60 + n))
        write("gen_sword_hit_%d.wav" % (n + 1), sword_hit(70 + n))
        write("gen_sword_crit_%d.wav" % (n + 1), sword_hit(80 + n, heavy=True))
        write("gen_dagger_swing_%d.wav" % (n + 1), dagger_swing(90 + n))
        write("gen_dagger_hit_%d.wav" % (n + 1), dagger_hit(100 + n))
        write("gen_dagger_crit_%d.wav" % (n + 1), dagger_hit(110 + n, heavy=True))
    for f, (base, bright, metal) in FAMILY_CAST.items():
        for n in range(2):
            write("gen_skill_%s_%d.wav" % (f, n + 1), skill_cast(150 + n, base, bright, metal))
        write("gen_ulti_%s_1.wav" % f, ulti_cast(170, base, bright))
    for n in range(2):
        write("gen_chest_open_%d.wav" % (n + 1), chest_open(180 + n))
    for n in range(3):
        write("gen_bow_shot_%d.wav" % (n + 1), bow_shot(120 + n))
        write("gen_bow_hit_%d.wav" % (n + 1), bow_hit(130 + n))
        write("gen_bow_crit_%d.wav" % (n + 1), bow_hit(140 + n, heavy=True))


if __name__ == "__main__":
    main()
