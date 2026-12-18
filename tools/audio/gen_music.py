#!/usr/bin/env python3
"""Genera la música por lugar de la región 1 (v0.76.0), sin descargas ni dependencias.

    python3 tools/audio/gen_music.py

Escribe WAV mono de 16 bits a 22 050 Hz en assets/audio/music/ (Godot los comprime al
importar, QOA, y los repite en bucle):
  - music_village.wav: la aldea. Sol mayor, 90 BPM, 12 compases. Punteado (Karplus-Strong)
    sobre acordes suaves (Sol, Re, Mi m, Do), bajo y un sonajero muy flojo.
  - music_temple.wav: el templo. La menor, 66 BPM, 9 compases. Colchón grave, arpa lenta y
    campanas sueltas con eco.
  - music_boss.wav: combates de jefe. Mi menor, 140 BPM, 16 compases. Bombo, timbales,
    bajo insistente y acordes cortos.
Melodías propias, generadas con semillas fijas: volver a generarlo da los mismos archivos.
El bucle no tiene corte: cada pieza se toca dos veces seguidas y se guarda la segunda (las
colas de eco de la vuelta anterior ya están dentro).
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "music")


def write(name, samples, level=0.82):
    peak = max(1e-6, max(abs(s) for s in samples))
    gain = level / peak
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print("escrito", os.path.normpath(path), "%.1f s" % (len(samples) / RATE))


def midi(note):
    return 440.0 * 2 ** ((note - 69) / 12.0)


class Track:
    """Un buffer circular: lo que se sale por el final vuelve al principio (bucle limpio)."""

    def __init__(self, seconds):
        self.n = int(seconds * RATE)
        self.buf = [0.0] * self.n

    def add(self, start, samples, gain=1.0):
        i0 = int(start * RATE)
        n = self.n
        buf = self.buf
        for k, s in enumerate(samples):
            buf[(i0 + k) % n] += s * gain

    def echo(self, delay, feedback, mix, rounds=6):
        d = int(delay * RATE)
        dry = list(self.buf)
        wet = [0.0] * self.n
        g = mix
        for r in range(1, rounds + 1):
            shift = d * r
            for i in range(self.n):
                wet[(i + shift) % self.n] += dry[i] * g
            g *= feedback
        self.buf = [a + b for a, b in zip(dry, wet)]


# --- Instrumentos ------------------------------------------------------------------

def pluck(freq, seconds, bright=0.5, seed=1):
    """Karplus-Strong: cuerda punteada."""
    rng = random.Random(seed)
    period = max(2, int(RATE / freq))
    line = [rng.uniform(-1, 1) for _ in range(period)]
    out = []
    damp = 0.5 + bright * 0.49
    prev = 0.0
    for i in range(int(seconds * RATE)):
        s = line[i % period]
        nxt = line[(i + 1) % period]
        v = damp * 0.5 * (s + nxt) + (1 - damp) * prev * 0.0
        line[i % period] = v * 0.996
        prev = v
        out.append(s)
    fade = int(0.02 * RATE)
    for i in range(min(fade, len(out))):
        out[-1 - i] *= i / fade
    return out


def pad(freqs, seconds, attack=0.6, release=0.8, bright=0.3):
    out = []
    n = int(seconds * RATE)
    a = int(attack * RATE)
    r = int(release * RATE)
    for i in range(n):
        t = i / RATE
        env = min(1.0, i / max(1, a)) * min(1.0, (n - i) / max(1, r))
        s = 0.0
        for k, f in enumerate(freqs):
            vib = 1.0 + 0.003 * math.sin(2 * math.pi * (4.5 + k * 0.3) * t)
            ph = 2 * math.pi * f * vib * t
            s += math.sin(ph) + bright * 0.5 * math.sin(2 * ph) + bright * 0.25 * math.sin(3 * ph)
        out.append(s * env / len(freqs))
    return out


def bell(freq, seconds):
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        env = math.exp(-t * 2.2)
        s = math.sin(2 * math.pi * freq * t) + 0.45 * math.sin(2 * math.pi * freq * 2.76 * t) * math.exp(-t * 4) + 0.25 * math.sin(2 * math.pi * freq * 5.4 * t) * math.exp(-t * 7)
        out.append(s * env * min(1.0, i / 40.0))
    return out


def bass(freq, seconds, drive=0.0):
    out = []
    n = int(seconds * RATE)
    for i in range(n):
        t = i / RATE
        env = min(1.0, i / 60.0) * math.exp(-t * (1.5 + drive * 3)) * min(1.0, (n - i) / 200.0)
        ph = 2 * math.pi * freq * t
        s = math.sin(ph) + 0.35 * math.sin(2 * ph) + drive * 0.3 * math.sin(3 * ph)
        out.append(math.tanh(s * (1 + drive * 2)) * env)
    return out


def kick(seconds=0.35):
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        f = 50 + 90 * math.exp(-t * 30)
        out.append(math.sin(2 * math.pi * f * t) * math.exp(-t * 9))
    return out


def tom(freq, seconds=0.4, seed=3):
    rng = random.Random(seed)
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        f = freq * (1 + 0.5 * math.exp(-t * 25))
        out.append((math.sin(2 * math.pi * f * t) * 0.85 + rng.uniform(-1, 1) * 0.15 * math.exp(-t * 40)) * math.exp(-t * 8))
    return out


def noise_hit(seconds, decay, seed, tone=0.0):
    rng = random.Random(seed)
    out = []
    lp = 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        n = rng.uniform(-1, 1)
        lp += (n - lp) * 0.6
        s = n - lp  # paso alto: sonajero/platillo
        out.append(s * math.exp(-t * decay))
    return out


def stab(freqs, seconds):
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        env = min(1.0, i / 80.0) * math.exp(-t * 6)
        s = 0.0
        for f in freqs:
            ph = (f * t) % 1.0
            s += (2 * ph - 1) * 0.6 + math.sin(2 * math.pi * f * t) * 0.4
        out.append(s * env / len(freqs))
    return out


def lowpass(samples, amount):
    out = []
    v = 0.0
    for s in samples:
        v += (s - v) * amount
        out.append(v)
    return out


# --- Piezas --------------------------------------------------------------------------

def village():
    bpm = 90.0
    beat = 60.0 / bpm
    bars = 12
    track = Track(bars * 4 * beat)
    # Sol, Re, Mi m, Do (notas MIDI de cada acorde, desde el bajo).
    chords = [[43, 55, 59, 62], [38, 54, 57, 62], [40, 55, 59, 64], [36, 55, 60, 64]]
    scale = [67, 69, 71, 74, 76, 79, 81]  # Sol pentatónica (con la sexta)
    rng = random.Random(2026)
    # Motivo propio de dos compases que se varía en cada vuelta.
    motif = [(0, 2), (1, 1), (2, 1), (4, 1), (3, 0.5), (2, 0.5), (1, 2), (0, 1), (2, 1), (3, 2), (2, 1), (1, 1)]
    for bar in range(bars):
        chord = chords[bar % 4]
        start = bar * 4 * beat
        track.add(start, pad([midi(n) for n in chord[1:]], 4 * beat + 0.4, 0.5, 0.9, 0.25), 0.22)
        for b in (0, 2):
            track.add(start + b * beat, bass(midi(chord[0]), 1.6 * beat), 0.38)
        # Arpegio punteado suave en corcheas.
        for k in range(8):
            note = chord[1 + (k % 3)] + (12 if k in (3, 7) else 0)
            track.add(start + k * beat * 0.5, pluck(midi(note), 1.2, 0.3, seed=bar * 8 + k), 0.12)
        for k in range(8):
            track.add(start + k * beat * 0.5 + 0.02, noise_hit(0.08, 60, seed=bar * 16 + k), 0.025 if k % 2 else 0.04)
    # Melodía: el motivo cada dos compases, con notas que cambian un poco.
    t = 0.0
    phrase = 0
    while t < bars * 4 * beat - 0.1:
        for step, length in motif:
            if t >= bars * 4 * beat - 0.1:
                break
            index = (step + (phrase % 3) - 1) % len(scale)
            if rng.random() < 0.2:
                index = (index + rng.choice([-1, 1])) % len(scale)
            track.add(t, pluck(midi(scale[index]), length * beat + 0.6, 0.65, seed=int(t * 100)), 0.3)
            t += length * beat * 0.5
        phrase += 1
    track.echo(beat * 0.75, 0.35, 0.25, rounds=3)
    return track.buf


def temple():
    bpm = 66.0
    beat = 60.0 / bpm
    bars = 9
    track = Track(bars * 4 * beat)
    # La m, Fa, Re m, Mi (con séptima): misterio sin miedo.
    chords = [[45, 57, 60, 64], [41, 57, 60, 65], [38, 57, 62, 65], [40, 56, 59, 62]]
    rng = random.Random(7)
    for bar in range(bars):
        chord = chords[bar % 4]
        start = bar * 4 * beat
        track.add(start, lowpass(pad([midi(chord[0]), midi(chord[0] + 12)], 4 * beat + 1.0, 1.5, 1.5, 0.15), 0.25), 0.4)
        track.add(start, pad([midi(n) for n in chord[1:]], 4 * beat + 0.8, 1.2, 1.2, 0.1), 0.14)
        # Arpa lenta: subida y bajada por las notas del acorde.
        notes = chord[1:] + [chord[1] + 12, chord[2] + 12] + chord[1:][::-1]
        for k, note in enumerate(notes[:8]):
            track.add(start + k * beat * 0.5, pluck(midi(note), 2.0, 0.55, seed=bar * 10 + k), 0.16)
        # Campanas sueltas (una o dos por compás), notas de la escala de La menor.
        for _ in range(1 + (bar % 2)):
            note = rng.choice([69, 72, 76, 79, 81, 84])
            track.add(start + rng.choice([1, 1.5, 2.5, 3]) * beat, bell(midi(note), 3.0), 0.12)
    track.echo(beat * 0.75, 0.5, 0.4, rounds=6)
    return track.buf


def boss():
    bpm = 140.0
    beat = 60.0 / bpm
    bars = 16
    track = Track(bars * 4 * beat)
    # Mi m, Do, Re, Si (con la tercera mayor al final de cada vuelta: empuja a repetir).
    roots = [40, 36, 38, 35]
    chord_tones = [[64, 67, 71], [64, 67, 72], [62, 66, 69], [63, 66, 71]]
    ostinato = [0, 0, 12, 0, 7, 0, 10, 7]
    for bar in range(bars):
        root = roots[(bar // 2) % 4]
        tones = chord_tones[(bar // 2) % 4]
        start = bar * 4 * beat
        for k in range(4):
            track.add(start + k * beat, kick(), 0.5)
        for k in range(8):
            track.add(start + k * beat * 0.5, bass(midi(root + ostinato[k]), beat * 0.48, drive=0.6), 0.32)
            track.add(start + k * beat * 0.5, noise_hit(0.05, 90, seed=bar * 8 + k), 0.05 if k % 2 else 0.03)
        # Timbales al final de cada dos compases.
        if bar % 2 == 1:
            for k, f in enumerate([180, 150, 120, 95]):
                track.add(start + (2 + k * 0.5) * beat, tom(f, seed=bar + k), 0.35)
        # Acordes cortos en el 1 y el «y» del 2.
        for b in (0, 1.5, 3):
            track.add(start + b * beat, stab([midi(n) for n in tones], beat * 0.6), 0.2)
        # Una línea alta tensa cada cuatro compases (la segunda vuelta, una octava arriba).
        if bar % 4 == 2:
            line = [76, 75, 76, 79, 78, 76, 74, 71]
            for k, n in enumerate(line):
                track.add(start + k * beat * 0.5, pad([midi(n + (12 if bar >= 8 else 0))], beat * 0.55, 0.01, 0.05, 0.6), 0.14)
    track.echo(beat * 0.5, 0.25, 0.15, rounds=2)
    return track.buf


if __name__ == "__main__":
    write("music_village.wav", village())
    write("music_temple.wav", temple())
    write("music_boss.wav", boss())
