"""Erzeugt die Klänge der Strickhalle (nur numpy, keine fremden Aufnahmen).

Aufruf: python tools/make_sounds.py  ->  assets/sounds/*.wav
"""
import os
import wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
rng = np.random.default_rng(7)


def save(name, x, sr=SR):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data)


def lowpass(x, a):
    """Einfacher Tiefpass erster Ordnung (a klein = dumpfer)."""
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        y[i] = acc
    return y


def knit_loop():
    # 2 s Schleife: alle Perioden passen ganzzahlig hinein -> nahtlos
    n = SR * 2
    t = np.arange(n) / SR
    # Motorbrummen (50 Hz Netz, Oberwellen) + Getriebe
    hum = (0.55 * np.sin(2 * np.pi * 100 * t) + 0.25 * np.sin(2 * np.pi * 150 * t)
           + 0.18 * np.sin(2 * np.pi * 200 * t) + 0.12 * np.sin(2 * np.pi * 50 * t))
    hum *= 0.5 + 0.08 * np.sin(2 * np.pi * 2 * t)  # Zylinder dreht (2 U/s)
    # Nadelrattern: schnelle Klick-Folge 24 pro Sekunde, Lautstärke schwankt mit den Schlossteilen
    clicks = np.zeros(n)
    noise = rng.standard_normal(n)
    hp = noise - lowpass(noise, 0.25)  # helles Rauschen
    per = SR // 24
    for k in range(48):
        s = k * per
        L = int(SR * 0.012)
        env = np.exp(-np.arange(L) / (SR * 0.0025))
        amp = 0.6 + 0.4 * np.sin(2 * np.pi * (k / 48) * 4) ** 2
        clicks[s:s + L] += hp[s:s + L] * env * amp
    # Leises Zischen der Luft/Absaugung
    air = lowpass(rng.standard_normal(n), 0.08)
    air = air - lowpass(air, 0.01)
    x = 0.55 * hum + 0.9 * clicks + 0.25 * air
    # Anfang/Ende ein wenig verschmelzen, damit die Schleife sauber ist
    f = int(SR * 0.02)
    x[:f] = x[:f] * np.linspace(0, 1, f) + x[-f:] * np.linspace(1, 0, f)
    return x


def alarm():
    t = np.arange(int(SR * 0.9)) / SR
    tone = np.where((t % 0.3) < 0.15, np.sin(2 * np.pi * 880 * t), np.sin(2 * np.pi * 660 * t))
    tone += 0.3 * np.sign(np.sin(2 * np.pi * 880 * t)) * ((t % 0.3) < 0.15)
    env = np.minimum(1, t / 0.01) * np.minimum(1, (t[-1] - t) / 0.05)
    return tone * env


def clack():
    L = int(SR * 0.18)
    t = np.arange(L) / SR
    n = rng.standard_normal(L)
    body = np.sin(2 * np.pi * 180 * t) * np.exp(-t / 0.04)
    return lowpass(n, 0.4) * np.exp(-t / 0.02) + 0.8 * body


def fixed():
    t = np.arange(int(SR * 0.45)) / SR
    x = np.zeros_like(t)
    for i, f in enumerate([660, 880, 1320]):
        s = i * 0.08
        m = t >= s
        x[m] += np.sin(2 * np.pi * f * (t[m] - s)) * np.exp(-(t[m] - s) / 0.12)
    return x


def ratchet():
    """Kurzes Werkzeug-Rattern während der Reparatur (Schleife 0.5 s)."""
    n = SR // 2
    x = np.zeros(n)
    noise = rng.standard_normal(n)
    for k in range(8):
        s = k * (n // 8)
        L = int(SR * 0.02)
        x[s:s + L] += lowpass(noise[s:s + L], 0.5) * np.exp(-np.arange(L) / (SR * 0.004))
    return x


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    save("knit_loop.wav", knit_loop())
    save("alarm.wav", alarm())
    save("clack.wav", clack())
    save("fixed.wav", fixed())
    save("ratchet.wav", ratchet())
    print("ok")
