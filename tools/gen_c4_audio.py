#!/usr/bin/env python3
"""Bomb-mode sounds: c4_beep, c4_plant, c4_defuse, round_start."""
import numpy as np, wave, os
SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")

def t(d): return np.arange(int(SR * d)) / SR

def save(name, x, gain=0.8):
    x = x / max(1e-6, np.max(np.abs(x))) * gain
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def tone(f, d, dec=0.05):
    x = t(d)
    return np.sin(2 * np.pi * f * x) * np.exp(-x / dec) * np.clip(x / 0.002, 0, 1)

save("c4_beep", tone(2100, 0.12, 0.04) + 0.3 * tone(4200, 0.12, 0.02), 0.8)
seq = np.concatenate([np.concatenate([tone(1200 + 150 * i, 0.09, 0.05), np.zeros(int(SR * 0.07))]) for i in range(8)])
save("c4_plant", seq, 0.7)
clk = np.concatenate([tone(900, 0.04, 0.01), np.zeros(int(SR * 0.25)), tone(700, 0.05, 0.012), np.zeros(int(SR * 0.3)), tone(1500, 0.25, 0.1), tone(2000, 0.3, 0.12)])
save("c4_defuse", clk, 0.7)
rs = np.concatenate([tone(880, 0.15, 0.08), np.zeros(int(SR * 0.1)), tone(880, 0.15, 0.08), np.zeros(int(SR * 0.1)), tone(1320, 0.4, 0.2)])
save("round_start", rs, 0.6)
