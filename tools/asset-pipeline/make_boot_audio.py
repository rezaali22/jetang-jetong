"""Synthesises the boot-sequence audio for Jetang Jetong, in pure Python.

Writes three original WAVs (44.1 kHz, 16-bit, mono):
  rah_creatives_sting.wav  ~4.7 s  elegant studio sting: low swell, lush pad,
                                   rising crystal chimes, long reverb tail
  title_theme_loop.wav     16 s    funky comic arcade loop at 120 BPM: slap
                                   bass, clav stabs, chiptune lead, funk drums,
                                   slide whistle and a boing; loops seamlessly
  start_kaget.wav          0.85 s  comic "startled!" hit for the title tap

Usage (from the project root):
    python3 tools/asset-pipeline/make_boot_audio.py [out_dir]
Default out_dir: assets/audio
"""

import array
import math
import os
import random
import sys
import wave

SR = 44100
TAU = 2 * math.pi


def midi(n: float) -> float:
    return 440.0 * 2 ** ((n - 69) / 12)


def buf(seconds: float) -> list:
    return [0.0] * int(seconds * SR)


def add(dst: list, src: list, at: int, gain: float = 1.0) -> None:
    n = min(len(src), len(dst) - at)
    for i in range(max(0, -at), n):
        dst[at + i] += src[i] * gain


def lowpass(x: list, cutoff: float) -> list:
    a = 1 - math.exp(-TAU * cutoff / SR)
    y, out = 0.0, []
    for v in x:
        y += a * (v - y)
        out.append(y)
    return out


def write_wav(path: str, x: list, peak: float = 0.89) -> None:
    m = max(1e-9, max(abs(v) for v in x))
    g = peak / m
    data = array.array("h", (int(max(-1.0, min(1.0, math.tanh(v * g * 1.1) / math.tanh(1.1))) * 32767) for v in x))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ------------------------------------------------------------ instruments


def adsr(n: int, a: float, d: float, s: float, r: float, hold: int) -> list:
    """Envelope over n samples; [hold] samples before the release starts."""
    A, D, R = int(a * SR) or 1, int(d * SR) or 1, int(r * SR) or 1
    env = []
    for i in range(n):
        if i < A:
            e = i / A
        elif i < A + D:
            e = 1 - (1 - s) * (i - A) / D
        else:
            e = s
        if i >= hold:
            e *= max(0.0, 1 - (i - hold) / R)
        env.append(e)
    return env


def square(freq: float, dur: float, duty: float = 0.5, vib: float = 0.0) -> list:
    n = int((dur + 0.08) * SR)
    env = adsr(n, 0.004, 0.08, 0.6, 0.06, int(dur * SR))
    out, ph = [], 0.0
    for i in range(n):
        f = freq * (1 + vib * math.sin(TAU * 6 * i / SR) * min(1.0, i / (0.15 * SR)))
        ph = (ph + f / SR) % 1.0
        out.append((1.0 if ph < duty else -1.0) * env[i])
    return lowpass(out, 5000)


def slap_bass(freq: float, dur: float) -> list:
    n = int((dur + 0.05) * SR)
    out, ph, y = [], 0.0, 0.0
    for i in range(n):
        t = i / SR
        ph = (ph + freq / SR) % 1.0
        saw = 2 * ph - 1
        cutoff = 250 + 2600 * math.exp(-t * 18)
        a = 1 - math.exp(-TAU * cutoff / SR)
        y += a * (saw - y)
        env = math.exp(-t * 5) * (1 if t < dur else max(0.0, 1 - (t - dur) / 0.05))
        out.append(y * env)
    return out


def clav(freqs, dur: float) -> list:
    n = int((dur + 0.03) * SR)
    out = [0.0] * n
    for f in freqs:
        ph = 0.0
        for i in range(n):
            t = i / SR
            ph = (ph + f / SR) % 1.0
            v = (1.0 if ph < 0.25 else -0.4)
            out[i] += v * math.exp(-t * 22)
    hp, prev, res = 0.0, 0.0, []
    for v in out:  # thin it out: a gentle high-pass
        hp = 0.9 * (hp + v - prev)
        prev = v
        res.append(hp / len(freqs))
    return res


def kick() -> list:
    n = int(0.35 * SR)
    out, ph = [], 0.0
    for i in range(n):
        t = i / SR
        f = 48 + 110 * math.exp(-t * 30)
        ph += TAU * f / SR
        out.append(math.sin(ph) * math.exp(-t * 9))
    return out


def snare(rnd: random.Random, gain: float = 1.0) -> list:
    n = int(0.22 * SR)
    out, ph = [], 0.0
    for i in range(n):
        t = i / SR
        ph += TAU * 185 / SR
        out.append(gain * (0.55 * rnd.uniform(-1, 1) * math.exp(-t * 16) + 0.5 * math.sin(ph) * math.exp(-t * 28)))
    return lowpass(out, 7000)


def hat(rnd: random.Random, length: float, gain: float) -> list:
    n = int(length * SR)
    out, prev = [], 0.0
    for i in range(n):
        v = rnd.uniform(-1, 1)
        out.append((v - prev) * gain * math.exp(-i / SR * (60 if length < 0.1 else 14)))
        prev = v
    return out


def slide_whistle(f0: float, f1: float, dur: float) -> list:
    n = int(dur * SR)
    out, ph = [], 0.0
    for i in range(n):
        t = i / n
        f = f0 * (f1 / f0) ** (t ** 1.4)
        f *= 1 + 0.012 * math.sin(TAU * 7 * i / SR)
        ph += TAU * f / SR
        env = min(1.0, i / (0.04 * SR)) * (1 if t < 0.85 else (1 - t) / 0.15)
        out.append((math.sin(ph) + 0.15 * math.sin(2 * ph)) * env)
    return out


def boing(dur: float = 0.55) -> list:
    n = int(dur * SR)
    out, ph = [], 0.0
    for i in range(n):
        t = i / SR
        f = 220 * (1 + 0.45 * math.exp(-t * 6) * math.sin(TAU * 11 * t)) * (1 + t * 0.6)
        ph += TAU * f / SR
        out.append(math.sin(ph) * math.exp(-t * 4.5))
    return out


def bell(freq: float, dur: float) -> list:
    n = int(dur * SR)
    partials = ((1.0, 1.0, 2.2), (2.76, 0.45, 3.5), (5.4, 0.22, 6.0), (8.93, 0.1, 9.0))
    out = []
    for i in range(n):
        t = i / SR
        v = 0.0
        for ratio, amp, decay in partials:
            v += amp * math.sin(TAU * freq * ratio * t) * math.exp(-t * decay)
        out.append(v * min(1.0, i / (0.003 * SR)))
    return out


def pad(freqs, dur: float, attack: float, release: float) -> list:
    n = int(dur * SR)
    out = [0.0] * n
    for f in freqs:
        for detune in (-0.004, 0.0, 0.0045):
            ff = f * (1 + detune)
            for i in range(n):
                t = i / SR
                v = math.sin(TAU * ff * t) + 0.3 * math.sin(TAU * 2 * ff * t) + 0.12 * math.sin(TAU * 3 * ff * t)
                out[i] += v
    for i in range(n):
        t = i / SR
        e = min(1.0, t / attack) ** 2
        if t > dur - release:
            e *= max(0.0, (dur - t) / release)
        out[i] *= e / (len(freqs) * 3)
    return lowpass(out, 3200)


def reverb(x: list, mix: float, tail: float) -> list:
    """Small Schroeder reverb: four combs into two all-passes."""
    out = x + [0.0] * int(tail * SR)
    wet = [0.0] * len(out)
    for d, g in ((1557, 0.84), (1617, 0.83), (1491, 0.85), (1422, 0.86)):
        cb = [0.0] * len(out)
        for i in range(len(out)):
            cb[i] = out[i] + (g * cb[i - d] if i >= d else 0.0)
        for i in range(len(out)):
            wet[i] += cb[i] * 0.25
    for d, g in ((225, 0.5), (556, 0.5)):
        ap = [0.0] * len(wet)
        for i in range(len(wet)):
            xd = wet[i - d] if i >= d else 0.0
            yd = ap[i - d] if i >= d else 0.0
            ap[i] = -g * wet[i] + xd + g * yd
        wet = ap
    return [out[i] * (1 - mix) + wet[i] * mix for i in range(len(out))]


# ------------------------------------------------------------ pieces


def studio_sting() -> list:
    length = 4.6
    x = buf(length)
    rnd = random.Random(7)
    # Low swell with a soft air whoosh.
    n = int(2.6 * SR)
    swell, ph = [], 0.0
    for i in range(n):
        t = i / SR
        ph += TAU * (55 + 4 * t) / SR
        e = math.sin(math.pi * min(1.0, t / 2.6)) ** 1.5
        swell.append((math.sin(ph) * 0.9 + rnd.uniform(-1, 1) * 0.08) * e)
    add(x, lowpass(swell, 900), 0, 0.7)
    # Lush Dmaj9 pad.
    add(x, pad([midi(n) for n in (50, 57, 64, 66, 73)], 4.4, 1.4, 1.6), int(0.2 * SR), 0.9)
    # Rising crystal chimes.
    for k, note in enumerate((81, 85, 88, 90, 93)):
        add(x, bell(midi(note), 2.4), int((1.25 + k * 0.14) * SR), 0.32)
    # High shimmer.
    for i in range(int(1.3 * SR), len(x)):
        t = i / SR
        e = min(1.0, (t - 1.3) / 0.8) * max(0.0, 1 - (t - 2.2) / 2.2) if t > 2.2 else min(1.0, (t - 1.3) / 0.8)
        x[i] += 0.04 * e * math.sin(TAU * 2637 * t) * (0.6 + 0.4 * math.sin(TAU * 5 * t))
    y = reverb(x, 0.38, 0.4)
    # Fade the tail out so it ends before the screen does.
    total = int(4.7 * SR)
    y = y[:total]
    fade = int(0.9 * SR)
    for i in range(fade):
        y[total - fade + i] *= 1 - i / fade
    return y


def title_theme() -> list:
    bpm = 120
    step = 60 / bpm / 4  # a sixteenth
    bars = 8
    length = bars * 16 * step
    x = buf(length + 1.0)  # tail, folded back for a seamless loop
    rnd = random.Random(3)

    def at(bar: int, s: float) -> int:
        swing = 0.018 if int(s) % 2 == 1 else 0.0
        return int(((bar * 16 + s) * step + swing) * SR)

    E2 = 40
    roots = [0, 0, 5, 7, 0, 0, 5, 7]  # E E A B, twice
    bass_pat = [(0, 0, 1), (2, 0, 1), (3, 12, 1), (6, 3, 1), (7, 5, 1), (8, 0, 1), (10, 10, 1), (11, 12, 1), (14, 7, 1), (15, 10, 1)]
    for bar in range(bars):
        for s, off, ln in bass_pat:
            add(x, slap_bass(midi(E2 + roots[bar] + off), ln * step * 0.9), at(bar, s), 0.55)

    # Clav stabs on E9 / A9 / B9.
    for bar in range(bars):
        r = 52 + roots[bar]
        chord = [midi(r), midi(r + 4), midi(r + 10), midi(r + 14)]
        for s in (2, 7, 10, 14):
            add(x, clav(chord, step * 0.7), at(bar, s), 0.22)

    # Drums.
    k, sn = kick(), snare(rnd)
    ghost = snare(rnd, 0.3)
    for bar in range(bars):
        for s in (0, 3, 8, 11):
            add(x, k, at(bar, s), 0.85)
        for s in (4, 12):
            add(x, sn, at(bar, s), 0.6)
        for s in (6, 14):
            add(x, ghost, at(bar, s), 0.5)
        for s in range(0, 16, 2):
            add(x, hat(rnd, 0.05, 0.22), at(bar, s), 1.0)
            add(x, hat(rnd, 0.03, 0.10), at(bar, s + 1), 1.0)
        add(x, hat(rnd, 0.22, 0.12), at(bar, 14), 1.0)
    for s in (12, 13, 14, 15):  # fill into the loop point
        add(x, sn, at(7, s), 0.45 + 0.05 * (s - 12))

    # Chiptune lead, E4 = 64.
    E4 = 64
    bar_a = [(0, 7, 1), (2, 10, 1), (3, 12, 2), (6, 10, 1), (7, 7, 1), (8, 5, 2), (11, 3, 1), (12, 5, 3)]
    bar_b = [(0, 7, 1), (2, 7, 1), (3, 10, 1), (4, 12, 2), (8, 15, 1), (9, 14, 1), (10, 12, 1), (11, 10, 1), (12, 7, 3)]
    bar_c = [(0, 12, 1), (2, 12, 1), (3, 15, 2), (6, 12, 1), (7, 10, 1), (8, 12, 2), (11, 17, 1), (12, 15, 3)]
    bar_d = [(0, 14, 1), (1, 15, 1), (2, 14, 1), (3, 11, 1), (4, 7, 2), (6, 11, 2)]
    bar_d2 = [(0, 19, 1), (1, 17, 1), (2, 15, 1), (3, 14, 1), (4, 12, 2), (7, 7, 1)]
    melody = [bar_a, bar_b, bar_c, bar_d, bar_a, bar_b, bar_c, bar_d2]
    for bar, notes in enumerate(melody):
        for s, off, ln in notes:
            add(x, square(midi(E4 + off), ln * step * 0.85, 0.25, 0.006 if ln > 1 else 0.0), at(bar, s), 0.2)

    # Comic accents: slide whistle at the end of bar 4, a boing at the end of bar 8.
    add(x, slide_whistle(520, 1650, 6 * step), at(3, 10), 0.28)
    add(x, boing(), at(7, 9), 0.4)

    # Fold the tail onto the start so the loop has no click or gap.
    n = int(length * SR)
    for i in range(n, len(x)):
        x[i - n] += x[i]
    return x[:n]


def start_kaget() -> list:
    """Comic "startled!" hit for the title tap: chord stab + crash, a quick
    rising whistle, then a spring boing."""
    x = buf(0.85)
    rnd = random.Random(11)
    # Stab: bright C major chord, fast decay.
    n = int(0.3 * SR)
    stab = [0.0] * n
    for note in (72, 76, 79, 84):
        f, ph = midi(note), 0.0
        for i in range(n):
            ph = (ph + f / SR) % 1.0
            stab[i] += (2 * ph - 1) * math.exp(-i / SR * 14)
    add(x, lowpass(stab, 6000), 0, 0.22)
    # Crash: bright noise burst.
    crash, prev = [], 0.0
    for i in range(int(0.5 * SR)):
        v = rnd.uniform(-1, 1)
        crash.append((v - prev) * math.exp(-i / SR * 9))
        prev = v
    add(x, crash, 0, 0.35)
    # Fwip: fast rising whistle.
    add(x, slide_whistle(500, 1900, 0.17), int(0.02 * SR), 0.35)
    # Boing.
    add(x, boing(0.6), int(0.2 * SR), 0.55)
    fade = int(0.08 * SR)
    for i in range(fade):
        x[len(x) - fade + i] *= 1 - i / fade
    return x


def main() -> None:
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    os.makedirs(out_dir, exist_ok=True)
    for name, fn in (("rah_creatives_sting.wav", studio_sting), ("title_theme_loop.wav", title_theme),
                     ("start_kaget.wav", start_kaget)):
        path = os.path.join(out_dir, name)
        write_wav(path, fn())
        print("wrote", path)


if __name__ == "__main__":
    main()
