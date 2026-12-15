"""Procedural textures for built things (stalls, carts, signs): planks, painted plywood,
corrugated roofing, brushed steel and a colour-swatch atlas for small props.

Same conventions as textures.py: float RGBA (h, w, 4), 0-1, sRGB, row 0 = bottom.
Paint textures are kept light and fairly neutral so Roblox can tint them per stall
(SurfaceAppearance.Color multiplies the texture).
"""

import numpy as np

from textures import _rgb, fbm, normal_from_height, value_noise


def planks(size=512, seed=1, boards=4, dark=(70, 46, 30), light=(150, 108, 72)):
    """Weathered wooden boards running along U: grain streaks, board seams, knots, grime.
    Returns (colour, normal)."""
    rng = np.random.default_rng(seed)
    h = w = size
    # Grain: noise stretched along the board (U), so streaks run lengthwise.
    grain = fbm(h, w, 48, 3, rng, octaves=4)
    fine = value_noise(h, w, 160, 6, rng)
    t = 0.65 * grain + 0.35 * fine
    rows = np.arange(h)[:, None] * boards / h
    board = np.floor(rows).astype(int)
    shade = (rng.random(boards) * 0.25 - 0.12)[board % boards]
    seam = np.broadcast_to(np.abs(rows - np.round(rows)) < 0.025, (h, w))
    col = _rgb(dark) + (_rgb(light) - _rgb(dark)) * np.clip(t + shade, 0, 1)[..., None]
    # Knots: a few dark ellipses.
    yy, xx = np.mgrid[0:h, 0:w]
    for _ in range(boards):
        cy, cx = rng.integers(0, h), rng.integers(0, w)
        d = ((xx - cx) / 9.0) ** 2 + ((yy - cy) / 5.0) ** 2
        col *= (1 - 0.45 * np.exp(-d))[..., None]
    col[seam] *= 0.45
    grime = fbm(h, w, 6, 6, rng, octaves=3)
    col *= (0.82 + 0.18 * grime)[..., None]
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    height = t * 0.6 - seam * 1.0
    return rgba, normal_from_height(height, strength=3.0)


def painted_plywood(w=1024, h=1024, seed=1, sheets=3, paint=(236, 232, 222), wood=(150, 112, 74)):
    """Painted plywood wall, `sheets` vertical sheets across U and one wall height in V.
    Light paint (tinted in Roblox), chipped patches showing wood, sheet seams with
    nail rows, rain streaks from the top and splash dirt along the bottom."""
    rng = np.random.default_rng(seed)
    col = np.ones((h, w, 3), np.float32) * _rgb(paint)
    mottle = fbm(h, w, 8, 8, rng, octaves=4)
    col *= (0.9 + 0.1 * mottle)[..., None]
    # Chipped paint where a high-frequency noise passes a threshold.
    # Chips are small and gather where paint really wears: low on the wall and along sheet seams.
    chip = fbm(h, w, 40, 40, rng, octaves=3)
    wood_grain = fbm(h, w, 40, 4, rng, octaves=3)
    wood_col = _rgb(wood) * (0.75 + 0.35 * wood_grain)[..., None]
    v_low = np.clip(1 - (np.arange(h)[:, None] / h) / 0.3, 0, 1)
    xs0 = np.arange(w)[None, :] * sheets / w
    near_seam = np.exp(-((xs0 - np.round(xs0)) / 0.04) ** 2)
    wear = 0.35 * v_low + 0.3 * near_seam
    mask = np.clip((chip + wear - 0.78) * 14, 0, 1)
    col = col * (1 - mask[..., None]) + wood_col * mask[..., None]
    xs = np.arange(w)[None, :] * sheets / w
    seam = np.abs(xs - np.round(xs)) < 0.006
    col[np.broadcast_to(seam, (h, w))] *= 0.55
    # Nail rows beside each seam.
    for s in range(sheets + 1):
        for x0 in (s * w // sheets + 10, s * w // sheets - 10):
            if 0 <= x0 < w:
                for y0 in range(30, h, 70):
                    col[max(0, y0 - 2):y0 + 2, max(0, x0 - 2):x0 + 2] *= 0.4
    # Rain streaks from the top (high V = top) and dirt rising from the bottom.
    streak = value_noise(h, w, 3, 90, rng)
    v = np.arange(h)[:, None] / h
    col *= (1 - 0.22 * np.clip(streak - 0.45, 0, 1) * 2 * v)[..., None]
    dirt = np.clip(1 - v / 0.16, 0, 1) * (0.6 + 0.4 * fbm(h, w, 4, 30, rng, octaves=2))
    col = col * (1 - 0.55 * dirt[..., None]) + _rgb((70, 58, 44)) * 0.55 * dirt[..., None]
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


def corrugated(w=512, h=1024, seed=1, paint=(232, 230, 226), rust=(132, 70, 36)):
    """Painted corrugated roofing, V running down the slope (V = 0 is the low edge).
    Rust streaks run down the slope and gather at the low edge and along nail lines."""
    rng = np.random.default_rng(seed)
    col = np.ones((h, w, 3), np.float32) * _rgb(paint)
    col *= (0.88 + 0.12 * fbm(h, w, 6, 6, rng, octaves=3))[..., None]
    streak = fbm(h, w, 6, 70, rng, octaves=3)  # long along V, thin across U
    v = np.arange(h)[:, None] / h
    amount = np.clip((streak - 0.5) * 3, 0, 1) * (0.35 + 0.65 * (1 - v))
    amount += np.clip(1 - v / 0.07, 0, 1) * 0.9  # rusty low edge
    for y_line in (0.18, 0.52, 0.86):  # purlin nail lines
        band = np.exp(-((v - y_line) / 0.012) ** 2)
        amount += band * 0.6 * (0.5 + 0.5 * value_noise(h, w, 4, 60, rng))
    amount = np.clip(amount, 0, 1)
    rust_col = _rgb(rust) * (0.7 + 0.5 * fbm(h, w, 30, 30, rng, octaves=2))[..., None]
    col = col * (1 - amount[..., None]) + rust_col * amount[..., None]
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


def brushed_steel(size=256, seed=1, base=(196, 198, 200)):
    """Brushed stainless counter top with faint scratches and water marks."""
    rng = np.random.default_rng(seed)
    brush = value_noise(size, size, 200, 4, rng)
    col = np.ones((size, size, 3), np.float32) * _rgb(base)
    col *= (0.86 + 0.14 * brush)[..., None]
    col *= (0.92 + 0.08 * fbm(size, size, 5, 5, rng, octaves=3))[..., None]
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


# Prop palette: 8 x 8 swatches. Props map each piece's UVs inside one swatch.
SWATCHES = [
    (196, 198, 202), (120, 124, 130), (40, 40, 42), (24, 22, 22),  # steel, dark steel, black, charcoal
    (150, 104, 64), (210, 170, 120), (200, 40, 36), (40, 96, 190),  # wood, light wood, red plastic, blue plastic
    (240, 196, 40), (246, 244, 238), (60, 140, 70), (120, 66, 34),  # yellow, white, green, grilled meat
    (176, 40, 30), (70, 40, 24), (250, 248, 240), (236, 150, 40),  # sauce red, soy, rice, kwek-kwek orange
    (232, 208, 70), (200, 230, 236), (226, 120, 40), (190, 36, 30),  # banana, glass, orange, LPG red
    (172, 176, 180), (214, 168, 70), (110, 70, 40), (230, 200, 150),  # aluminium, fried golden, dark wood, dough
    (90, 150, 210), (240, 120, 150), (150, 200, 90), (150, 90, 170),  # light blue, pink, lime, purple
    (255, 220, 120), (180, 140, 100), (84, 84, 88), (220, 60, 60),  # pale gold, cardboard, rubber, tomato
    (35, 60, 130), (240, 232, 214), (214, 218, 224), (176, 128, 80),  # navy, cream, chrome, cork
    (46, 48, 54), (40, 70, 140), (250, 250, 252), (62, 120, 50),  # black fabric, blue fabric, porcelain, leaf
    (38, 82, 36), (176, 92, 56), (60, 110, 130), (212, 170, 60),  # dark leaf, terracotta, vinyl, gold
    (238, 236, 228), (20, 24, 30), (186, 182, 174), (150, 146, 140),  # paper, screen, concrete, granite
]


def palette(cell=32, seed=1):
    """The swatch atlas (8 x 8 cells), with a little per-pixel noise so props don't look flat."""
    rng = np.random.default_rng(seed)
    n = 8
    size = n * cell
    rgba = np.ones((size, size, 4), np.float32)
    noise = 0.9 + 0.1 * fbm(size, size, 16, 16, rng, octaves=2)
    for i, c in enumerate(SWATCHES):
        r, k = divmod(i, n)
        rgba[r * cell:(r + 1) * cell, k * cell:(k + 1) * cell, :3] = _rgb(c)
    rgba[..., :3] *= noise[..., None]
    return np.clip(rgba, 0, 1)


def swatch_uv(index, cell_frac=1 / 8):
    """UV centre of swatch `index` and the half-size of its safe interior."""
    r, k = divmod(index, 8)
    return ((k + 0.5) * cell_frac, (r + 0.5) * cell_frac), cell_frac * 0.3


def canvas_stripes(w=512, h=512, seed=1, stripes=8, a=(250, 250, 248), b=(214, 212, 206)):
    """Tent canvas: wide stripes along V (two light shades, tinted per tent in Roblox),
    a woven texture, and darker water marks toward the edges (V = 0 and V = 1)."""
    rng = np.random.default_rng(seed)
    u = np.arange(w)[None, :] / w
    band = (np.floor(u * stripes) % 2).astype(np.float32)
    band = np.broadcast_to(band, (h, w))
    col = _rgb(a) * (1 - band[..., None]) + _rgb(b) * band[..., None]
    weave = 0.93 + 0.07 * (np.sin(np.arange(w)[None, :] * 1.7) * np.sin(np.arange(h)[:, None] * 1.7))
    col = col * weave[..., None] * (0.92 + 0.08 * fbm(h, w, 6, 6, rng, octaves=3))[..., None]
    v = np.arange(h)[:, None] / h
    edge = np.clip(1 - np.minimum(v, 1 - v) / 0.12, 0, 1) * (0.5 + 0.5 * fbm(h, w, 3, 20, rng, octaves=2))
    col *= (1 - 0.25 * edge)[..., None]
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


def gingham(size=512, seed=1, checks=10, light=(252, 252, 250), dark=(196, 194, 190)):
    """Plastic gingham tablecloth: light / mid / dark checks (tinted per tent), slight sheen noise."""
    rng = np.random.default_rng(seed)
    x = np.arange(size)[None, :] * checks / size
    y = np.arange(size)[:, None] * checks / size
    cx = (np.floor(x) % 2).astype(np.float32)
    cy = (np.floor(y) % 2).astype(np.float32)
    k = (cx + cy) / 2  # 0, 0.5, 1
    col = _rgb(light) * (1 - k[..., None]) + _rgb(dark) * k[..., None]
    col *= (0.94 + 0.06 * fbm(size, size, 8, 8, rng, octaves=3))[..., None]
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


def plaster(size=512, seed=1, base=(244, 242, 236)):
    """Smooth painted render for walls and mouldings: soft mottling, fine grain and faint rain
    stains (light and neutral, tinted per building in Roblox). Tiles roughly every 10 studs."""
    rng = np.random.default_rng(seed)
    col = np.ones((size, size, 3), np.float32) * _rgb(base)
    col *= (0.94 + 0.06 * fbm(size, size, 6, 6, rng, octaves=4))[..., None]
    col *= (0.975 + 0.025 * value_noise(size, size, 160, 160, rng))[..., None]
    stain = fbm(size, size, 10, 2, rng, octaves=3)
    col *= (1 - 0.07 * np.clip((stain - 0.5) * 2.5, 0, 1))[..., None]
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


def longspan(w=512, h=1024, seed=1, paint=(236, 234, 230)):
    """Pre-painted long-span roofing: mostly clean paint with light streaks and a little rust at
    the low edge (V = 0). Tinted per roof in Roblox."""
    rgba = corrugated(w, h, seed, paint=paint)
    rng = np.random.default_rng(seed + 7)
    clean = np.ones((h, w, 3), np.float32) * _rgb(paint)
    clean *= (0.92 + 0.08 * fbm(h, w, 5, 20, rng, octaves=3))[..., None]
    rgba[..., :3] = np.clip(0.3 * rgba[..., :3] + 0.7 * clean, 0, 1)
    return rgba
