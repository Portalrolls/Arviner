#!/usr/bin/env python3
"""Generates tileable PBR texture sets (albedo / normal / roughness) for ARVINER.
Run: python3 tools/gen_textures.py   (needs numpy + pillow)"""
import numpy as np
from PIL import Image
import os

N = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1337)


def fbm(octaves=6, base=4, persistence=0.55, seed=None):
    """Tileable fractal noise via FFT-shaped white noise (always periodic)."""
    r = np.random.default_rng(seed) if seed is not None else rng
    total = np.zeros((N, N))
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        freq = min(base * (2 ** o), N // 2)
        grid = r.random((freq, freq))
        # periodic cubic-ish upsample via fft zero padding
        f = np.fft.fftshift(np.fft.fft2(grid))
        pad = np.zeros((N, N), dtype=complex)
        s = (N - freq) // 2
        pad[s:s + freq, s:s + freq] = f
        up = np.real(np.fft.ifft2(np.fft.ifftshift(pad))) * (N * N) / (freq * freq)
        up = (up - up.min()) / (up.max() - up.min() + 1e-9)
        total += up * amp
        norm += amp
        amp *= persistence
    return total / norm


def white(scale=1.0):
    return rng.random((N, N)) * scale


def normal_from_height(h, strength=2.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength * 8
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength * 8
    nz = np.ones_like(h)
    l = np.sqrt(dx * dx + dy * dy + nz * nz)
    n = np.stack([-dx / l, dy / l, nz / l], -1)  # OpenGL (Y+) convention used by Godot
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, albedo, height, rough, nstr=2.0):
    a = np.clip(albedo, 0, 1)
    rough = np.broadcast_to(rough, (N, N))
    Image.fromarray((a * 255).astype(np.uint8)).save(f"{OUT}/{name}_albedo.png", optimize=True)
    Image.fromarray(normal_from_height(height, nstr)).save(f"{OUT}/{name}_normal.png", optimize=True)
    Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/{name}_rough.png", optimize=True)
    print("wrote", name)


def col(h, c0, c1):
    c0 = np.array(c0)
    c1 = np.array(c1)
    return c0[None, None, :] * (1 - h[..., None]) + c1[None, None, :] * h[..., None]


def tint(img, t):
    return img * np.array(t)[None, None, :]


def stains(seed):
    return fbm(5, 2, 0.6, seed)


def concrete():
    h = fbm(7, 4, 0.58, 1) * 0.6 + white(0.4) * 0.15 + fbm(4, 16, 0.5, 2) * 0.25
    pores = (fbm(5, 32, 0.6, 3) > 0.74).astype(float) * 0.5
    h = h - pores * 0.35
    a = col(fbm(6, 3, 0.5, 4), (0.36, 0.36, 0.35), (0.55, 0.55, 0.53))
    a *= (0.88 + 0.12 * h[..., None])
    a *= (1.0 - 0.28 * (stains(5)[..., None] > 0.62) * stains(6)[..., None])
    a -= pores[..., None] * 0.12
    r = 0.78 + 0.2 * fbm(5, 6, 0.5, 7)
    save("concrete", a, h, r, 1.6)


def asphalt():
    h = white(1.0) * 0.5 + fbm(6, 8, 0.6, 11) * 0.5
    stones = (white() > 0.93).astype(float)
    a = col(h, (0.07, 0.07, 0.075), (0.2, 0.2, 0.205))
    a += stones[..., None] * 0.22 * white(1)[..., None]
    a = a * (0.85 + 0.3 * fbm(5, 3, 0.5, 12)[..., None])
    save("asphalt", a, h * 0.8 + stones * 0.2, 0.86 + 0.1 * white(1), 2.2)


def brick():
    bw, bh, mortar = 128, 64, 6
    h = np.zeros((N, N))
    a = np.zeros((N, N, 3))
    ys, xs = np.mgrid[0:N, 0:N]
    row = ys // bh
    xo = xs + (row % 2) * (bw // 2)
    bx = xo // bw
    inx, iny = xo % bw, ys % bh
    is_mortar = (inx < mortar) | (iny < mortar)
    seedc = (bx * 31 + row * 17) % 255
    rr = np.random.default_rng(5)
    palette = rr.random(256)
    var = palette[seedc]
    base = np.stack([0.42 + 0.18 * var, 0.17 + 0.07 * var, 0.12 + 0.05 * var], -1)
    noise = fbm(7, 8, 0.6, 21)
    base = base * (0.75 + 0.5 * noise[..., None])
    mort = np.stack([0.48, 0.47, 0.44], -1)[None, None, :] * (0.8 + 0.4 * noise[..., None])
    a = np.where(is_mortar[..., None], mort, base)
    edge = np.minimum.reduce([inx - mortar, iny - mortar, bw - inx, bh - iny]).astype(float)
    h = np.where(is_mortar, 0.0, np.clip(edge / 6.0, 0, 1) * 0.55 + 0.4) + noise * 0.18
    r = np.where(is_mortar, 0.95, 0.72 + 0.2 * noise)
    save("brick", a, h, r, 2.6)


def metal_plate():
    """Painted steel with scratches, worn edges."""
    n = fbm(7, 4, 0.55, 31)
    sc = np.zeros((N, N))
    rr = np.random.default_rng(32)
    for _ in range(220):
        x, y = rr.integers(0, N, 2)
        L = rr.integers(40, 260)
        ang = rr.uniform(-0.15, 0.15)
        for t in range(L):
            xx, yy = int(x + t) % N, int(y + t * ang) % N
            sc[yy, xx] = max(sc[yy, xx], rr.uniform(0.4, 1))
    h = n * 0.3 - sc * 0.15
    a = col(n, (0.19, 0.22, 0.2), (0.27, 0.3, 0.27))
    a = a + sc[..., None] * 0.18
    rust = (fbm(6, 3, 0.65, 33) > 0.66).astype(float)[..., None] * fbm(5, 8, 0.6, 34)[..., None]
    a = a * (1 - rust * 0.6) + rust * np.array([0.35, 0.16, 0.07]) * 0.6
    r = 0.42 + 0.3 * n + sc * 0.2 + rust[..., 0] * 0.4
    save("metal_plate", a, h, r, 1.4)


def diamond_plate():
    ys, xs = np.mgrid[0:N, 0:N]
    cell = 64
    u, v = (xs % cell) / cell, (ys % cell) / cell
    alt = ((xs // cell + ys // cell) % 2)
    ux, uy = (u - 0.5), (v - 0.5)
    ang = np.where(alt == 0, 0.7854, -0.7854)
    rx = ux * np.cos(ang) - uy * np.sin(ang)
    ry = ux * np.sin(ang) + uy * np.cos(ang)
    d = np.maximum(np.abs(rx) / 0.42, np.abs(ry) / 0.09)
    bump = np.clip(1 - d, 0, 1) ** 0.5
    n = fbm(6, 4, 0.55, 41)
    h = bump * 0.8 + n * 0.1
    a = col(n, (0.3, 0.31, 0.32), (0.5, 0.52, 0.52)) * (0.85 + 0.25 * bump[..., None])
    save("diamond_plate", a, h, 0.35 + 0.35 * fbm(5, 6, 0.5, 42), 2.4)


def corrugated():
    ys, xs = np.mgrid[0:N, 0:N]
    wave = np.sin(xs / N * np.pi * 2 * 16) * 0.5 + 0.5
    n = fbm(7, 4, 0.55, 51)
    rust = np.clip((fbm(6, 3, 0.65, 52) - 0.5) * 3, 0, 1)
    a = col(n, (0.28, 0.33, 0.36), (0.45, 0.5, 0.52)) * (0.75 + 0.35 * wave[..., None])
    a = a * (1 - rust[..., None] * 0.7) + rust[..., None] * np.array([0.4, 0.2, 0.09]) * 0.7
    save("corrugated", a, wave * 0.8 + n * 0.1, 0.45 + 0.4 * rust + 0.1 * n, 3.0)


def wood():
    ys, xs = np.mgrid[0:N, 0:N]
    plank = 128
    pid = ys // plank
    rr = np.random.default_rng(61)
    tone = rr.random(64)[pid % 64]
    grain = np.sin((xs / N * 6 + fbm(5, 3, 0.6, 62) * 3.5) * np.pi * 2 * 3) * 0.5 + 0.5
    fine = fbm(6, 64, 0.6, 63)
    g = grain * 0.5 + fine * 0.5
    gap = ((ys % plank) < 4)
    base = np.stack([0.30 + 0.18 * tone, 0.19 + 0.1 * tone, 0.10 + 0.05 * tone], -1)
    a = base * (0.6 + 0.7 * g[..., None])
    a = np.where(gap[..., None], 0.03, a)
    h = np.where(gap, 0, 0.5 + 0.3 * g)
    save("wood", a, h, 0.65 + 0.25 * fine, 1.8)


def tile():
    ys, xs = np.mgrid[0:N, 0:N]
    c = 128
    gx, gy = xs % c, ys % c
    grout = (gx < 4) | (gy < 4)
    n = fbm(6, 6, 0.55, 71)
    dirt = fbm(5, 4, 0.6, 72)
    a = col(n, (0.55, 0.56, 0.54), (0.72, 0.73, 0.7))
    a *= (1 - 0.35 * np.clip((dirt - 0.5) * 3, 0, 1)[..., None])
    a = np.where(grout[..., None], np.array([0.22, 0.22, 0.2]), a)
    h = np.where(grout, 0, 0.7 + n * 0.1)
    save("tile", a, h, np.where(grout, 0.95, 0.12 + 0.2 * dirt), 2.0)


def gunmetal():
    """Fine brushed dark steel."""
    ys, xs = np.mgrid[0:N, 0:N]
    streak = rng.random((N, 1)) * np.ones((1, N))
    streak = (streak + np.roll(streak, 1, 0) + np.roll(streak, 2, 0)) / 3
    wear = fbm(6, 8, 0.6, 81)
    a = col(wear, (0.16, 0.165, 0.17), (0.34, 0.345, 0.35))
    a = a * (0.92 + 0.16 * streak[..., None])
    edge_wear = (fbm(6, 16, 0.65, 82) > 0.82).astype(float)
    a += edge_wear[..., None] * 0.12
    save("gunmetal", a, streak * 0.1 + wear * 0.05, 0.28 + 0.2 * streak + edge_wear * 0.25, 1.0)


def polymer():
    stip = (white() > 0.5).astype(float)
    stip = (stip + np.roll(stip, 1, 0) + np.roll(stip, 1, 1)) / 3
    n = fbm(6, 8, 0.5, 91)
    a = col(n, (0.05, 0.055, 0.055), (0.085, 0.09, 0.09))
    save("polymer", a, stip * 0.5 + n * 0.1, 0.62 + 0.25 * stip, 3.0)


def grip_texture():
    ys, xs = np.mgrid[0:N, 0:N]
    cell = 16
    u, v = (xs % cell) / cell, (ys % cell) / cell
    diamond = 1 - np.maximum(np.abs(u - 0.5), np.abs(v - 0.5)) * 2
    h = np.clip(diamond * 2, 0, 1)
    a = col(fbm(5, 8, 0.5, 95), (0.04, 0.04, 0.045), (0.07, 0.07, 0.075))
    a = a * (0.7 + 0.5 * h[..., None])
    save("grip", a, h, 0.7 + 0.25 * (1 - h), 3.0)


def fabric_camo():
    n1 = fbm(5, 3, 0.5, 101)
    n2 = fbm(5, 4, 0.5, 102)
    n3 = fbm(5, 5, 0.5, 103)
    base = np.zeros((N, N, 3)) + np.array([0.19, 0.2, 0.15])
    base = np.where((n1 > 0.52)[..., None], np.array([0.12, 0.14, 0.1]), base)
    base = np.where((n2 > 0.57)[..., None], np.array([0.26, 0.24, 0.17]), base)
    base = np.where((n3 > 0.62)[..., None], np.array([0.07, 0.08, 0.07]), base)
    ys, xs = np.mgrid[0:N, 0:N]
    weave = (np.sin(xs * 1.4) * np.sin(ys * 1.4)) * 0.5 + 0.5
    a = base * (0.82 + 0.3 * weave[..., None])
    save("fabric_camo", a, weave * 0.6, 0.93 + 0.05 * weave, 2.0)


def fabric_dark():
    ys, xs = np.mgrid[0:N, 0:N]
    weave = (np.sin(xs * 1.6) * np.sin(ys * 1.6)) * 0.5 + 0.5
    weave2 = np.sin(xs * 0.4) * 0.5 + 0.5
    n = fbm(5, 4, 0.5, 111)
    a = col(n, (0.035, 0.04, 0.045), (0.07, 0.075, 0.08)) * (0.75 + 0.35 * weave[..., None])
    save("fabric_dark", a, weave * 0.5 + weave2 * 0.1, 0.92, 2.2)


def leather():
    n = fbm(7, 16, 0.6, 121)
    cr = np.abs(fbm(6, 10, 0.55, 122) - 0.5)
    crease = (cr < 0.025).astype(float)
    a = col(n, (0.045, 0.04, 0.038), (0.1, 0.085, 0.075)) * (1 - crease[..., None] * 0.5)
    save("leather", a, n * 0.4 - crease * 0.4, 0.55 + 0.3 * n, 2.5)


def skin():
    n = fbm(7, 24, 0.6, 131)
    pores = fbm(6, 96, 0.5, 132)
    blotch = fbm(5, 3, 0.5, 133)
    a = col(blotch, (0.52, 0.34, 0.27), (0.66, 0.46, 0.37)) * (0.95 + 0.1 * pores[..., None])
    save("skin", a, n * 0.3 + pores * 0.5, 0.52 + 0.2 * pores, 1.2)


def bone():
    n = fbm(7, 8, 0.6, 141)
    s = fbm(6, 40, 0.5, 142)
    a = col(n, (0.7, 0.66, 0.55), (0.88, 0.84, 0.72)) * (0.9 + 0.15 * s[..., None])
    save("bone", a, n * 0.3 + s * 0.2, 0.5 + 0.3 * s, 1.5)


def rubber():
    s = white()
    n = fbm(6, 10, 0.5, 151)
    a = col(n, (0.02, 0.02, 0.022), (0.045, 0.045, 0.05))
    save("rubber", a, s * 0.2 + n * 0.3, 0.88 + 0.1 * s, 1.5)


def rust_barrel():
    ys, xs = np.mgrid[0:N, 0:N]
    ribs = (np.sin(ys / N * np.pi * 2 * 6) * 0.5 + 0.5)
    ribs = np.where(ribs > 0.85, 1, 0.0)
    n = fbm(7, 4, 0.55, 161)
    rust = np.clip((fbm(6, 5, 0.6, 162) - 0.42) * 3.5, 0, 1)
    paint = col(n, (0.08, 0.2, 0.3), (0.12, 0.28, 0.4))
    a = paint * (1 - rust[..., None]) + rust[..., None] * col(fbm(5, 12, 0.6, 163), (0.3, 0.12, 0.05), (0.5, 0.25, 0.1))
    a *= (0.8 + 0.3 * (1 - ribs)[..., None])
    save("barrel", a, ribs * 0.6 + n * 0.2, 0.4 + 0.5 * rust, 2.4)


def cardboard():
    ys, xs = np.mgrid[0:N, 0:N]
    flute = np.sin(ys / N * np.pi * 2 * 90) * 0.5 + 0.5
    n = fbm(7, 8, 0.6, 171)
    a = col(n, (0.38, 0.27, 0.16), (0.52, 0.38, 0.23)) * (0.9 + 0.12 * flute[..., None])
    save("cardboard", a, flute * 0.2 + n * 0.3, 0.9, 1.4)


def plaster():
    n = fbm(7, 4, 0.6, 181)
    fine = white(1)
    crack = (np.abs(fbm(6, 5, 0.6, 182) - 0.5) < 0.012).astype(float)
    a = col(n, (0.62, 0.6, 0.55), (0.78, 0.76, 0.7))
    a *= (1 - 0.25 * np.clip((fbm(5, 3, 0.6, 183) - 0.55) * 4, 0, 1)[..., None])
    a *= (1 - crack[..., None] * 0.45)
    save("plaster", a, n * 0.3 + fine * 0.08 - crack * 0.3, 0.88, 1.6)


def grass():
    n = fbm(8, 6, 0.6, 191)
    f = fbm(6, 64, 0.55, 192)
    a = col(n, (0.08, 0.14, 0.05), (0.2, 0.3, 0.1)) * (0.8 + 0.4 * f[..., None])
    dirt = np.clip((fbm(5, 3, 0.6, 193) - 0.6) * 4, 0, 1)
    a = a * (1 - dirt[..., None]) + dirt[..., None] * np.array([0.25, 0.19, 0.12])
    save("grass", a, f * 0.6 + n * 0.2, 0.9, 2.0)


def sand_gravel():
    n = fbm(7, 16, 0.55, 201)
    s = white()
    a = col(n, (0.35, 0.3, 0.22), (0.58, 0.52, 0.4)) * (0.85 + 0.3 * s[..., None])
    save("gravel", a, s * 0.5 + n * 0.3, 0.92, 2.8)


def blood():
    # blood decal mask (rgba)
    ys, xs = np.mgrid[0:512, 0:512]
    r = np.sqrt((xs - 256.0) ** 2 + (ys - 256.0) ** 2) / 256.0
    g = np.random.default_rng(7)
    mask = np.zeros((512, 512))
    for _ in range(40):
        cx, cy = g.normal(256, 60, 2)
        rad = g.uniform(6, 34) * (1 - min(abs(cx - 256), 200) / 300)
        d = np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2)
        mask = np.maximum(mask, np.clip(1 - d / max(rad, 2), 0, 1))
    for _ in range(14):  # streak drips
        cx, cy = g.normal(256, 40, 2)
        L = g.integers(30, 120)
        for t in range(L):
            yy = int(cy + t)
            if 0 <= yy < 512:
                xx = int(cx)
                mask[yy, xx - 1:xx + 2] = np.maximum(mask[yy, xx - 1:xx + 2], 1 - t / L)
    mask *= np.clip(1.4 - r, 0, 1)
    mask = np.clip(mask * 1.6, 0, 1)
    rgba = np.zeros((512, 512, 4))
    rgba[..., 0] = 0.32 * (0.7 + 0.3 * mask)
    rgba[..., 1] = 0.01
    rgba[..., 2] = 0.01
    rgba[..., 3] = mask
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(f"{OUT}/blood_decal.png", optimize=True)
    print("wrote blood_decal")


def bullet_hole():
    S = 256
    ys, xs = np.mgrid[0:S, 0:S]
    r = np.sqrt((xs - S / 2) ** 2 + (ys - S / 2) ** 2) / (S / 2)
    g = np.random.default_rng(9)
    ang = np.arctan2(ys - S / 2, xs - S / 2)
    cracks = np.zeros((S, S))
    for _ in range(9):
        a0 = g.uniform(-np.pi, np.pi)
        w = g.uniform(0.04, 0.09)
        L = g.uniform(0.35, 0.8)
        da = np.abs(((ang - a0 + np.pi) % (2 * np.pi)) - np.pi)
        cracks = np.maximum(cracks, (da < w * (1 - r)) * (r < L) * (1 - r / L))
    core = np.clip(1 - r / 0.1, 0, 1)
    scorch = np.clip(1 - r / 0.4, 0, 1) ** 1.5 * 0.7
    alpha = np.clip(core + scorch * 0.6 + cracks * 0.5, 0, 1)
    rgba = np.zeros((S, S, 4))
    rgba[..., :3] = 0.02 + (1 - core[..., None]) * 0.05
    rgba[..., 3] = alpha
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(f"{OUT}/bullet_hole.png", optimize=True)
    print("wrote bullet_hole")


def soft_particle():
    S = 128
    ys, xs = np.mgrid[0:S, 0:S]
    r = np.sqrt((xs - S / 2) ** 2 + (ys - S / 2) ** 2) / (S / 2)
    a = np.clip(1 - r, 0, 1) ** 2
    rgba = np.ones((S, S, 4))
    rgba[..., 3] = a
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(f"{OUT}/soft_particle.png")
    # smoke puff (noisy)
    n = fbm(5, 4, 0.6, 301)[:S * 1, :S * 1] if False else None
    print("wrote soft_particle")


def flash_star():
    S = 256
    ys, xs = np.mgrid[0:S, 0:S]
    x, y = (xs - S / 2) / (S / 2), (ys - S / 2) / (S / 2)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    spikes = (np.abs(np.cos(ang * 4.5)) ** 8) * 0.9 + 0.1
    a = np.clip(1 - r / (0.35 + 0.65 * spikes), 0, 1) ** 1.6
    core = np.clip(1 - r / 0.25, 0, 1) ** 2
    a = np.clip(a + core, 0, 1)
    rgba = np.ones((S, S, 4))
    rgba[..., 0] = 1.0
    rgba[..., 1] = 0.75 + 0.25 * core
    rgba[..., 2] = 0.35 + 0.55 * core
    rgba[..., 3] = a
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(f"{OUT}/muzzle_flash.png")
    print("wrote muzzle_flash")


# ---------------------------------------------------------------- v2 materials (higher quality)
def _voronoi(cells, seed):
    """Tileable voronoi: returns (distance to nearest, distance to 2nd, cell id value)."""
    r = np.random.default_rng(seed)
    pts = r.random((cells, cells, 2))
    ys, xs = np.mgrid[0:N, 0:N] / N * cells
    cy = np.floor(ys).astype(int)
    cx = np.floor(xs).astype(int)
    d1 = np.full((N, N), 9.0)
    d2 = np.full((N, N), 9.0)
    idv = np.zeros((N, N))
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            gy = (cy + oy) % cells
            gx = (cx + ox) % cells
            px = cx + ox + pts[gy, gx, 0]
            py = cy + oy + pts[gy, gx, 1]
            d = np.sqrt((xs - px) ** 2 + (ys - py) ** 2)
            closer = d < d1
            d2 = np.where(closer, d1, np.minimum(d2, d))
            idv = np.where(closer, r.random((cells, cells))[gy, gx], idv)
            d1 = np.where(closer, d, d1)
    return d1, d2, idv


def wood():
    ys, xs = np.mgrid[0:N, 0:N]
    plank = 128
    pid = ys // plank
    rr = np.random.default_rng(61)
    tone = rr.random(64)[pid % 64]
    shift = rr.random(64)[pid % 64]
    # long straight grain: noise stretched along x, per-plank offset
    warp = fbm(5, 3, 0.6, 62)
    y_f = (ys / N * 24 + warp * 2.2 + shift * 9.0)
    grain = np.sin(y_f * np.pi * 2) * 0.5 + 0.5
    streak = np.repeat(rr.random((N, 1)), N, axis=1)
    streak = (streak + np.roll(streak, 1, 0) + np.roll(streak, -1, 0)) / 3
    fine = fbm(6, 96, 0.55, 63) * 0.5 + streak * 0.5
    g = grain * 0.35 + fine * 0.65
    knot_d, _, _ = _voronoi(5, 64)
    knot = np.clip(1 - knot_d * 6, 0, 1) ** 2 * (rr.random() > -1)
    gap = ((ys % plank) < 3) | ((ys % plank) > plank - 2)
    base = np.stack([0.50 + 0.14 * tone, 0.34 + 0.1 * tone, 0.20 + 0.06 * tone], -1)
    a = base * (0.7 + 0.5 * g[..., None]) * (1 - 0.35 * knot[..., None])
    a = np.where(gap[..., None], 0.05, a)
    h = np.where(gap, 0, 0.55 + 0.3 * g - 0.2 * knot)
    save("wood", a, h, 0.62 + 0.25 * fine, 1.2)


def concrete():
    # fine cement grain, soft tonal drift, pores, form-work lines and stains
    ys, xs = np.mgrid[0:N, 0:N]
    drift = fbm(4, 2, 0.5, 1)
    grain = white(1) * 0.5 + fbm(6, 128, 0.6, 2) * 0.5
    pores = (fbm(5, 48, 0.7, 3) > 0.8).astype(float)
    panel = (((xs % 512) < 3) | ((ys % 512) < 3)).astype(float)
    tie = ((((xs - 128) % 256) ** 2 + ((ys - 128) % 256) ** 2) < 25).astype(float)
    h = 0.55 + 0.25 * grain + 0.2 * drift - pores * 0.4 - panel * 0.3 - tie * 0.3
    a = col(drift, (0.42, 0.42, 0.41), (0.58, 0.575, 0.56)) * (0.9 + 0.2 * grain[..., None])
    a *= (1.0 - 0.22 * np.clip((stains(5) - 0.55) * 3, 0, 1)[..., None] * stains(6)[..., None])
    a *= (1 - 0.3 * (pores + panel + tie)[..., None].clip(0, 1))
    save("concrete", a, h, 0.8 + 0.15 * fbm(5, 6, 0.5, 7), 1.0)


def plaster():
    n = fbm(5, 3, 0.5, 181)
    fine = fbm(6, 128, 0.6, 184) * 0.6 + white(1) * 0.4
    crack = (np.abs(fbm(6, 5, 0.6, 182) - 0.5) < 0.006).astype(float) * (fbm(4, 2, 0.5, 185) > 0.55)
    a = col(n, (0.74, 0.72, 0.67), (0.84, 0.82, 0.77)) * (0.94 + 0.08 * fine[..., None])
    a *= (1 - 0.18 * np.clip((fbm(5, 3, 0.6, 183) - 0.6) * 4, 0, 1)[..., None])
    a *= (1 - crack[..., None] * 0.4)
    save("plaster", a, n * 0.2 + fine * 0.2 - crack * 0.3, 0.88, 0.9)


def grass():
    # layered blades: high-frequency streaks over patchy colour variation
    ys, xs = np.mgrid[0:N, 0:N]
    patch = fbm(6, 4, 0.6, 191)
    blade = fbm(5, 220, 0.8, 192)
    blade2 = fbm(4, 120, 0.7, 194)
    tuft_d, _, tid = _voronoi(70, 195)
    tuft = np.clip(1 - tuft_d * 1.4, 0, 1)
    dry = np.clip((fbm(5, 3, 0.6, 193) - 0.58) * 4, 0, 1)
    green = col(patch, (0.10, 0.20, 0.05), (0.30, 0.45, 0.12))
    light = 0.65 + 0.5 * blade[..., None] * 0.6 + 0.45 * tuft[..., None] * (0.5 + 0.5 * tid[..., None])
    a = green * light * (0.9 + 0.2 * blade2[..., None])
    a = a * (1 - dry[..., None] * 0.6) + dry[..., None] * np.array([0.42, 0.34, 0.16]) * (0.7 + 0.4 * blade[..., None])
    save("grass", a, blade * 0.5 + tuft * 0.5, 0.88, 2.0)


def sand_gravel():
    # pebbles: voronoi cells with rounded height, varied stone colours over fine sand
    d1, d2, idv = _voronoi(46, 201)
    edge = np.clip((d2 - d1) * 5, 0, 1)
    dome = np.clip(1 - d1 * 1.5, 0, 1) ** 0.6
    sand = fbm(6, 64, 0.6, 202) * 0.5 + white(1) * 0.5
    stone = np.stack([0.38 + 0.25 * idv, 0.35 + 0.2 * idv ** 1.3, 0.30 + 0.16 * idv], -1)
    sandc = col(sand, (0.45, 0.39, 0.29), (0.6, 0.54, 0.42))
    m = np.clip(edge * 1.2 + 0.0, 0, 1)[..., None]
    a = (stone * (0.7 + 0.5 * dome[..., None])) * m + sandc * (1 - m)
    a *= 0.9 + 0.2 * fbm(5, 8, 0.5, 203)[..., None]
    save("gravel", a, dome * edge * 0.8 + sand * 0.1, 0.9, 2.4)


if __name__ == "__main__":
    import sys
    only = sys.argv[1:]
    fns = [concrete, asphalt, brick, metal_plate, diamond_plate, corrugated, wood, tile, gunmetal, polymer,
               grip_texture, fabric_camo, fabric_dark, leather, skin, bone, rubber, rust_barrel, cardboard, plaster,
               grass, sand_gravel, blood, bullet_hole, soft_particle, flash_star]
    for fn in fns:
        if not only or fn.__name__ in only:
            fn()
