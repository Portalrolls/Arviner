#!/usr/bin/env python3
"""Synthesizes the sound effects used by ARVINER (16-bit mono WAV, 44.1 kHz)."""
import numpy as np, wave, os
from scipy import signal

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(42)


def t(d):
    return np.arange(int(SR * d)) / SR


def noise(d):
    return rng.standard_normal(int(SR * d))


def env(d, attack=0.001, decay=0.1, curve=3.0):
    x = t(d)
    e = np.exp(-x / decay) ** 1.0
    a = np.clip(x / max(attack, 1e-5), 0, 1)
    return a * e


def lp(x, f, order=2):
    b, a = signal.butter(order, f / (SR / 2), "low")
    return signal.lfilter(b, a, x)


def hp(x, f, order=2):
    b, a = signal.butter(order, f / (SR / 2), "high")
    return signal.lfilter(b, a, x)


def bp(x, lo, hi, order=2):
    b, a = signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], "band")
    return signal.lfilter(b, a, x)


def save(name, x, gain=0.9):
    x = x / (np.max(np.abs(x)) + 1e-9) * gain
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("wrote", name)


def pad(x, d):
    out = np.zeros(int(SR * d)); out[:min(len(x), len(out))] = x[:len(out)]; return out


def gunshot(name, d, body_hz, crack_hi, decay, tail=0.25, thump=1.0):
    n = noise(d)
    crack = hp(n, crack_hi) * env(d, 0.0003, 0.012)
    mid = bp(n, 300, 3000) * env(d, 0.0005, decay)
    x = t(d)
    f = body_hz * (1 + 2.5 * np.exp(-x / 0.02))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(d, 0.0005, decay * 1.2) * thump
    rev = lp(noise(d), 1500) * env(d, 0.02, tail) * 0.25
    s = crack * 1.0 + mid * 0.9 + body * 1.3 + rev
    return np.tanh(s * 1.8)


def impact_noise(d, lo, hi, decay):
    return bp(noise(d), lo, hi) * env(d, 0.0005, decay)


def main():
    save("shot_carbine", gunshot("c", 0.9, 90, 2500, 0.05, 0.3))
    save("shot_pistol", gunshot("p", 0.7, 130, 3000, 0.035, 0.2, 0.7))
    s = gunshot("s", 1.2, 60, 1800, 0.09, 0.4, 1.4)
    save("shot_shotgun", s)
    # shotgun pump
    pump = pad(impact_noise(0.06, 500, 4000, 0.02), 0.5)
    pump[int(SR * 0.22):int(SR * 0.28)] += impact_noise(0.06, 400, 3500, 0.02)[:int(SR * 0.06)] * 0.9
    save("shotgun_pump", pump)
    # reload sounds
    save("mag_out", pad(impact_noise(0.08, 800, 6000, 0.02) + 0.5 * np.sin(2 * np.pi * 220 * t(0.08)) * env(0.08, 0.0005, 0.02), 0.2))
    save("mag_in", pad(impact_noise(0.12, 300, 5000, 0.03) * 1.0 + 0.7 * np.sin(2 * np.pi * 160 * t(0.12)) * env(0.12, 0.0005, 0.04), 0.25))
    save("bolt_rack", pad(impact_noise(0.05, 1500, 8000, 0.012), 0.35) + pad(np.roll(impact_noise(0.05, 700, 5000, 0.015), 0), 0.35) * 0.6 * np.roll(np.ones(int(SR * 0.35)), 0))
    save("empty_click", pad(impact_noise(0.03, 1500, 9000, 0.006), 0.1))
    save("shell_drop", pad(sum(np.sin(2 * np.pi * f * t(0.25)) * env(0.25, 0.0002, 0.02 + 0.01 * i) * 0.5 for i, f in enumerate([3100, 4700, 6200])) + hp(noise(0.25), 3000) * env(0.25, 0.0002, 0.01) * 0.3, 0.3))
    # knife
    sw = bp(noise(0.35), 900, 5000) * np.sin(np.pi * np.clip(t(0.35) / 0.35, 0, 1)) ** 2
    save("swish", sw)
    save("stab", pad(impact_noise(0.2, 120, 2500, 0.04) + 0.6 * np.sin(2 * np.pi * 90 * t(0.2)) * env(0.2, 0.001, 0.05), 0.3))
    save("punch", pad(lp(noise(0.25), 800) * env(0.25, 0.001, 0.05) + 0.9 * np.sin(2 * np.pi * 70 * t(0.25)) * env(0.25, 0.001, 0.07), 0.3))
    save("flesh_hit", pad(lp(noise(0.3), 600) * env(0.3, 0.001, 0.06) + 0.7 * np.sin(2 * np.pi * 55 * t(0.3)) * env(0.3, 0.001, 0.08), 0.35))
    save("hit_tick", pad(np.sin(2 * np.pi * 1800 * t(0.08)) * env(0.08, 0.0005, 0.018), 0.1))
    save("headshot_tick", pad((np.sin(2 * np.pi * 2600 * t(0.14)) + 0.5 * np.sin(2 * np.pi * 3900 * t(0.14))) * env(0.14, 0.0005, 0.035), 0.16))
    # impacts
    save("impact_concrete", pad(impact_noise(0.3, 200, 5000, 0.05) + hp(noise(0.3), 5000) * env(0.3, 0.0003, 0.01) * 0.4, 0.35))
    save("impact_metal", pad(sum(np.sin(2 * np.pi * f * t(0.5)) * env(0.5, 0.0003, 0.09) * a for f, a in [(1180, 1), (2310, 0.6), (3720, 0.4)]) + hp(noise(0.5), 4000) * env(0.5, 0.0002, 0.015), 0.55))
    save("impact_wood", pad(bp(noise(0.25), 150, 1800) * env(0.25, 0.0005, 0.04) + 0.5 * np.sin(2 * np.pi * 180 * t(0.25)) * env(0.25, 0.0005, 0.05), 0.3))
    save("whiz", bp(noise(0.25), 1500, 7000) * np.sin(np.pi * np.clip(t(0.25) / 0.25, 0, 1)) ** 1.5 * 0.8)
    # steps
    for i in range(4):
        c = 120 + i * 20
        save(f"step_{i}", pad(lp(noise(0.2), 900 + i * 150) * env(0.2, 0.002, 0.03) + 0.6 * np.sin(2 * np.pi * c * t(0.2)) * env(0.2, 0.001, 0.03), 0.25), 0.6)
    # explosion
    d = 3.5
    x = t(d)
    f = 55 * (1 + 3 * np.exp(-x / 0.12))
    boom = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(d, 0.002, 0.5) * 1.4
    rumble = lp(noise(d), 400, 3) * env(d, 0.005, 0.9)
    crack = hp(noise(d), 1200) * env(d, 0.0005, 0.08)
    debris = bp(noise(d), 800, 4000) * env(d, 0.15, 0.6) * 0.3
    save("explosion", np.tanh((boom + rumble * 1.5 + crack * 0.8 + debris) * 1.4))
    save("grenade_pin", pad(impact_noise(0.06, 2000, 9000, 0.012) + 0.4 * np.sin(2 * np.pi * 3000 * t(0.06)) * env(0.06, 0.0003, 0.01), 0.3))
    save("grenade_bounce", pad(impact_noise(0.15, 300, 4000, 0.03) + 0.5 * np.sin(2 * np.pi * 800 * t(0.15)) * env(0.15, 0.0003, 0.02), 0.2))
    # medical
    rip = noise(0.7) * (0.5 + 0.5 * np.sin(2 * np.pi * 38 * t(0.7)) ** 2) * np.clip(1 - np.abs(t(0.7) - 0.35) / 0.35, 0, 1)
    save("bandage_rip", hp(rip, 1500))
    save("bandage_wrap", bp(noise(0.9), 600, 3500) * (0.4 + 0.6 * np.sin(2 * np.pi * 5 * t(0.9)) ** 2) * np.clip(np.minimum(t(0.9) / 0.1, (0.9 - t(0.9)) / 0.2), 0, 1) * 0.5)
    # tinnitus
    d = 4.0
    ring = np.sin(2 * np.pi * 6200 * t(d)) * 0.5 + np.sin(2 * np.pi * 4100 * t(d)) * 0.3
    save("tinnitus", ring * np.exp(-t(d) / 1.6), 0.35)
    # ambience
    d = 8.0
    n = lp(noise(d), 300) * 0.6 + 0.2 * np.sin(2 * np.pi * 50 * t(d)) + 0.1 * np.sin(2 * np.pi * 100 * t(d))
    fade = int(SR * 0.5)
    n[:fade] *= np.linspace(0, 1, fade); n[-fade:] *= np.linspace(1, 0, fade)
    save("ambience_hum", n, 0.5)
    d = 8.0
    wind = bp(noise(d), 200, 900) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.25 * t(d)))
    wind[:fade] *= np.linspace(0, 1, fade); wind[-fade:] *= np.linspace(1, 0, fade)
    save("ambience_wind", wind, 0.5)
    d = 6.0
    rain = hp(noise(d), 2500) * 0.5 + bp(noise(d), 800, 2500) * 0.3
    rain[:fade] *= np.linspace(0, 1, fade); rain[-fade:] *= np.linspace(1, 0, fade)
    save("ambience_rain", rain, 0.5)
    # heartbeat low health
    hb = np.zeros(int(SR * 1.0))
    for st in (0.0, 0.28):
        k = int(SR * st)
        seg = np.sin(2 * np.pi * 55 * t(0.2)) * env(0.2, 0.004, 0.05)
        hb[k:k + len(seg)] += seg
    save("heartbeat", hb, 0.8)
    # ui
    save("ui_click", pad(np.sin(2 * np.pi * 1200 * t(0.05)) * env(0.05, 0.0005, 0.01), 0.06), 0.6)
    save("ui_hover", pad(np.sin(2 * np.pi * 800 * t(0.04)) * env(0.04, 0.0005, 0.008), 0.05), 0.35)
    save("draw", pad(impact_noise(0.12, 500, 5000, 0.04), 0.2), 0.6)


main()
