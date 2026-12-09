#!/usr/bin/env python3
"""Genera los efectos de sonido y la música ORIGINALES de CRISS VS JOSE.

Todo se sintetiza aquí (osciladores + ruido), así que no hay problemas de
licencias. Uso:  python3 tools/gen_audio.py   (requiere numpy)
"""
import os
import wave

import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(42)


def t_axis(dur):
    return np.arange(int(SR * dur)) / SR


def env(n, attack=0.005, release=None, curve=4.0):
    t = np.arange(n) / SR
    dur = n / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    if release is None:
        r = np.exp(-curve * t / dur)
    else:
        r = np.clip((dur - t) / release, 0, 1)
    return a * r


def sweep(f0, f1, dur, shape="sine"):
    t = t_axis(dur)
    f = np.geomspace(f0, f1, len(t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == "square":
        return np.sign(np.sin(ph)) * 0.6
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    if shape == "tri":
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1.0) - 1) - 1
    return np.sin(ph)


def tone(freq, dur, shape="sine"):
    return sweep(freq, freq * 1.0001, dur, shape)


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


def lowpass(x, alpha):
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += alpha * (v - acc)
        y[i] = acc
    return y


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def save(name, x, folder="sfx", gain=0.9):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * gain
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    path = os.path.join(ROOT, folder, name + ".wav")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("  ", path, f"{len(x) / SR:.2f}s")


def note(n):
    """Frecuencia de una nota MIDI."""
    return 440.0 * 2 ** ((n - 69) / 12)


def sfx():
    d = 0.07
    save("ui_click", sweep(900, 1400, d) * env(int(SR * d), curve=6), gain=0.5)

    d = 0.22
    sparkle = noise(d) * (rng.uniform(0, 1, int(SR * d)) > 0.97)
    save("cast_arcane", mix(sweep(500, 1500, d) * env(int(SR * d), curve=5), sparkle * 0.5), gain=0.7)

    d = 0.4
    vib = 1 + 0.03 * np.sin(2 * np.pi * 30 * t_axis(d))
    save("cast_beam", mix(sweep(1900, 260, d, "saw") * vib * env(int(SR * d), curve=3) * 0.6,
                          sweep(950, 130, d) * env(int(SR * d), curve=3)), gain=0.7)

    d = 0.32
    whoosh = lowpass(noise(d), 0.15) * env(int(SR * d), attack=0.05, curve=4)
    save("cast_fire", mix(whoosh * 2.5, sweep(220, 90, d) * env(int(SR * d)) * 0.5), gain=0.75)

    d = 0.55
    whoosh = lowpass(noise(d), 0.08) * env(int(SR * d), attack=0.08, curve=3)
    save("cast_comet", mix(whoosh * 3, sweep(320, 70, d, "tri") * env(int(SR * d), curve=3) * 0.7), gain=0.8)

    d = 0.6
    t = t_axis(d)
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * 14 * t)
    chord = sum(np.sin(2 * np.pi * f * t) for f in (523.25, 659.25, 783.99, 1046.5))
    save("shield", chord * trem * env(len(t), attack=0.03, curve=3), gain=0.55)

    parts = []
    for i, n in enumerate((72, 76, 79, 84, 88)):
        seg = tone(note(n), 0.12, "tri") * env(int(SR * 0.12), curve=3)
        parts.append(np.concatenate([np.zeros(int(SR * 0.07 * i)), seg]))
    d = 0.7
    parts.append(noise(d) * (rng.uniform(0, 1, int(SR * d)) > 0.985) * 0.6)
    save("ult_star", mix(*parts), gain=0.7)

    d = 0.9
    rumble = lowpass(noise(d), 0.03) * env(int(SR * d), attack=0.05, curve=2.5)
    save("ult_volcano", mix(rumble * 6, sweep(90, 40, d) * env(int(SR * d), curve=2)), gain=0.9)

    d = 0.14
    save("hit", mix(lowpass(noise(0.06), 0.4) * env(int(SR * 0.06), curve=6),
                    sweep(220, 70, d) * env(int(SR * d), curve=5)), gain=0.8)
    d = 0.25
    save("hit_big", mix(lowpass(noise(0.1), 0.3) * env(int(SR * 0.1), curve=5) * 1.5,
                        sweep(180, 45, d) * env(int(SR * d), curve=4)), gain=0.9)
    d = 0.3
    t = t_axis(d)
    ping = (np.sin(2 * np.pi * 1250 * t) + 0.6 * np.sin(2 * np.pi * 1870 * t) + 0.3 * np.sin(2 * np.pi * 2730 * t))
    save("hit_shield", ping * env(len(t), curve=7), gain=0.5)

    d = 0.7
    boom = lowpass(noise(d), 0.06) * env(int(SR * d), attack=0.002, curve=4)
    save("explosion", mix(boom * 5, sweep(110, 35, d) * env(int(SR * d), curve=3)), gain=0.95)

    beep = tone(660, 0.11, "square") * env(int(SR * 0.11), release=0.02)
    save("warn", np.concatenate([beep, np.zeros(int(SR * 0.06)), beep]), gain=0.45)
    save("count", tone(523.25, 0.16, "square") * env(int(SR * 0.16), release=0.05), gain=0.45)

    d = 0.6
    t = t_axis(d)
    stab = sum(np.sign(np.sin(2 * np.pi * note(n) * t)) for n in (60, 64, 67, 72)) * 0.25
    save("fight", mix(stab * env(len(t), curve=3), sweep(300, 900, 0.25, "saw") * env(int(SR * 0.25)) * 0.4), gain=0.6)

    d = 1.0
    save("ko", mix(lowpass(noise(0.3), 0.1) * env(int(SR * 0.3), curve=4) * 3,
                   sweep(400, 60, d, "tri") * env(int(SR * d), curve=2)), gain=0.9)

    seq = [(72, 0.14), (76, 0.14), (79, 0.14), (84, 0.5)]
    out = np.concatenate([tone(note(n), dd, "square") * 0.5 * env(int(SR * dd), release=0.04) +
                          tone(note(n - 12), dd, "tri") * env(int(SR * dd), release=0.04) for n, dd in seq])
    save("victory", out, gain=0.6)
    seq = [(67, 0.22), (64, 0.22), (60, 0.22), (55, 0.7)]
    out = np.concatenate([tone(note(n), dd, "tri") * env(int(SR * dd), release=0.06) for n, dd in seq])
    save("defeat", out, gain=0.6)


def render_track(bpm, bars, chords, bass_pattern, arp_pattern, drums, lead=None, swing=0.0):
    beat = 60.0 / bpm
    total = int(SR * beat * 4 * bars)
    out = np.zeros(total)

    def place(sig, start):
        s = int(start * SR)
        e = min(total, s + len(sig))
        if s < total:
            out[s:e] += sig[: e - s]

    for bar in range(bars):
        root, kind = chords[bar % len(chords)]
        third = 3 if kind == "m" else 4
        tones = [root, root + third, root + 7, root + 12]
        t0 = bar * 4 * beat
        for step, length in bass_pattern:
            d = length * beat
            place(tone(note(root - 24), d, "tri") * env(int(SR * d), release=0.03) * 0.55, t0 + step * beat)
        for i, step in enumerate(arp_pattern):
            d = beat * 0.5
            n = tones[i % len(tones)] + 12
            place(tone(note(n), d, "square") * env(int(SR * d), curve=5) * 0.09, t0 + step * beat)
        for step, kind_d in drums:
            if kind_d == "k":
                d = 0.18
                place(sweep(150, 45, d) * env(int(SR * d), curve=6) * 0.7, t0 + step * beat)
            elif kind_d == "s":
                d = 0.15
                place(lowpass(noise(d), 0.5) * env(int(SR * d), curve=7) * 0.3, t0 + step * beat)
            else:
                d = 0.05
                place(noise(d) * env(int(SR * d), curve=8) * 0.08, t0 + step * beat)
        if lead:
            for step, offset, length in lead[bar % len(lead)]:
                d = length * beat
                place(tone(note(root + offset + 12), d, "tri") * env(int(SR * d), attack=0.01, release=0.05) * 0.22,
                      t0 + step * beat)
    # Fundido mínimo en los extremos para que el bucle no haga "clic".
    fade = int(SR * 0.01)
    out[:fade] *= np.linspace(0, 1, fade)
    out[-fade:] *= np.linspace(1, 0, fade)
    return out


def music():
    menu = render_track(
        bpm=100, bars=8,
        chords=[(57, "m"), (53, ""), (60, ""), (55, "")],
        bass_pattern=[(0, 1.5), (1.5, 0.5), (2, 1.5), (3.5, 0.5)],
        arp_pattern=[0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5],
        drums=[(0, "k"), (1, "h"), (2, "s"), (3, "h"), (2.5, "k")],
        lead=[[(0, 7, 1.5), (2, 4, 1)], [(0, 12, 1), (1.5, 7, 2)], [(0, 4, 2)], [(0, 7, 1), (1, 11, 1), (2, 14, 2)]],
    )
    save("menu_theme", menu, folder="music", gain=0.55)
    battle = render_track(
        bpm=140, bars=8,
        chords=[(57, "m"), (57, "m"), (53, ""), (55, "")],
        bass_pattern=[(0, 0.5), (0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 0.5), (2.5, 0.5), (3, 0.5), (3.5, 0.5)],
        arp_pattern=[0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5],
        drums=[(0, "k"), (0.5, "h"), (1, "s"), (1.5, "h"), (2, "k"), (2.5, "k"), (3, "s"), (3.5, "h")],
        lead=[[(0, 12, 1), (1, 10, 0.5), (1.5, 7, 1.5)], [(0, 3, 1), (1, 5, 1), (2, 7, 2)],
              [(0, 12, 2), (2, 7, 2)], [(0, 11, 1), (1, 7, 1), (2, 2, 2)]],
    )
    save("battle_theme", battle, folder="music", gain=0.55)


if __name__ == "__main__":
    print("Efectos:")
    sfx()
    print("Música:")
    music()
