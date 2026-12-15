"""Procedural textures painted with numpy (no image files needed in the repo).

All functions return float RGBA arrays shaped (h, w, 4) with values 0-1,
ready for rbx.save_image. Colour values are sRGB (Blender treats new byte
images as sRGB). Noise is tileable so bark repeats without seams.
"""

import math

import numpy as np


def _rgb(c):
    return np.array(c, dtype=np.float32) / 255.0


def value_noise(h, w, cy, cx, rng):
    """Tileable smooth value noise on a cy x cx lattice."""
    g = rng.random((cy, cx)).astype(np.float32)
    y = np.arange(h) * (cy / h)
    x = np.arange(w) * (cx / w)
    y0 = np.floor(y).astype(int)
    x0 = np.floor(x).astype(int)
    fy = (y - y0)[:, None]
    fx = (x - x0)[None, :]
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    y0 %= cy
    x0 %= cx
    y1 = (y0 + 1) % cy
    x1 = (x0 + 1) % cx
    a = g[np.ix_(y0, x0)]
    b = g[np.ix_(y0, x1)]
    c = g[np.ix_(y1, x0)]
    d = g[np.ix_(y1, x1)]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(h, w, cy, cx, rng, octaves=4, gain=0.5):
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        out += amp * value_noise(h, w, cy, cx, rng)
        total += amp
        amp *= gain
        cy *= 2
        cx *= 2
    return out / total


def normal_from_height(hgt, strength=4.0):
    """Tangent-space normal map (RGBA, 0-1) from a tileable height field."""
    dx = np.roll(hgt, -1, axis=1) - np.roll(hgt, 1, axis=1)
    dy = np.roll(hgt, -1, axis=0) - np.roll(hgt, 1, axis=0)
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(hgt)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    rgba = np.ones(hgt.shape + (4,), np.float32)
    rgba[..., :3] = n * 0.5 + 0.5
    return rgba


def bark(size=512, seed=1, dark=(58, 50, 44), light=(138, 126, 112), lichen=(150, 155, 130), furrow_cells=18, lichen_amount=0.5):
    """Deeply furrowed grey-brown bark. Returns (colour RGBA, normal RGBA).
    The texture's V (rows) runs along the branch, U (columns) around it."""
    rng = np.random.default_rng(seed)
    # Furrows: few cells along the branch (rows), many around it (columns).
    base = fbm(size, size, 3, furrow_cells, rng, octaves=4)
    ridges = 1.0 - np.abs(base * 2.0 - 1.0)  # sharp valleys between plates
    ridges = ridges ** 1.6
    grain = fbm(size, size, 24, 48, rng, octaves=3)
    hgt = ridges * 0.8 + grain * 0.2
    t = np.clip(hgt, 0, 1)[..., None]
    col = _rgb(dark) * (1 - t) + _rgb(light) * t
    # Patches of pale lichen, like on old city trees.
    patches = fbm(size, size, 4, 4, rng, octaves=3)
    lm = np.clip((patches - 0.58) * 6, 0, 1)[..., None] * (t > 0.45)
    col = col * (1 - lm * lichen_amount) + _rgb(lichen) * lm * lichen_amount
    col *= (0.92 + 0.16 * grain)[..., None]
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba, normal_from_height(hgt, strength=6.0)


def _blend_ellipse(img, cx, cy, half_len, half_wid, angle, color, vein=None, shade=0.25, taper=0.0, laterals=0):
    """Paint one filled, softly shaded ellipse (a leaflet) onto img in place.
    taper > 0 makes it obovate (wider toward the +u tip, like a talisay leaf);
    laterals > 0 adds that many pairs of faint side veins."""
    h, w, _ = img.shape
    r = int(math.ceil(half_len)) + 2
    x0, x1 = max(0, int(cx) - r), min(w, int(cx) + r + 1)
    y0, y1 = max(0, int(cy) - r), min(h, int(cy) + r + 1)
    if x0 >= x1 or y0 >= y1:
        return
    ys, xs = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    dx, dy = xs - cx, ys - cy
    ca, sa = math.cos(angle), math.sin(angle)
    u = (dx * ca + dy * sa) / half_len
    v = (-dx * sa + dy * ca) / (half_wid * np.clip(1.0 + taper * u, 0.25, 2.0))
    d = u * u + v * v
    inside = d <= 1.0
    if not inside.any():
        return
    # Darker toward the edge, a lighter strip along one side, darker midrib.
    k = 1.0 - shade * d + 0.08 * np.clip(-v, 0, 1)
    c = np.array(color, np.float32)[None, None, :] * k[..., None]
    if laterals:
        # Side veins running from the midrib toward the tip.
        phase = (u * laterals + np.abs(v) * 0.9) % 1.0
        side = (np.abs(phase - 0.5) < 0.05) & inside & (np.abs(v) < 0.85)
        c[side] = c[side] * 0.86
    if vein is not None:
        rib = (np.abs(v) < 0.12) & inside
        c[rib] = c[rib] * 0.78
    a = np.clip((1.0 - d) * half_wid * 0.9, 0, 1)  # 1-2 px soft edge
    region = img[y0:y1, x0:x1]
    a3 = (a * inside)[..., None]
    region[..., :3] = region[..., :3] * (1 - a3) + c * a3
    region[..., 3:4] = np.maximum(region[..., 3:4], a3)


def _line(img, p0, p1, width, color):
    """A tapered stalk drawn as a thin ellipse between two points."""
    (x0, y0), (x1, y1) = p0, p1
    length = math.hypot(x1 - x0, y1 - y0)
    _blend_ellipse(img, (x0 + x1) / 2, (y0 + y1) / 2, length / 2 + width, width, math.atan2(y1 - y0, x1 - x0), color, shade=0.1)


def leaf_spray(size=1024, seed=1, greens=((52, 96, 38), (66, 112, 44), (80, 126, 52), (44, 84, 34)),
               leaves=4, pinna_pairs=4, leaflet_pairs=7, leaflet_len=0.024, leaflet_wid=0.011,
               spread_deg=110, stalk=(92, 82, 52), alternate=False, leaflet_taper=0.0, laterals=0,
               rachis_len=(0.62, 0.86)):
    """A spray of bipinnate leaves (acacia / rain tree style) fanning up from the
    bottom-centre of the image. Bottom-centre is where the card attaches to the twig.
    Simple-leaved species can use pinna_pairs=0 with bigger leaflets (once-pinnate);
    alternate=True staggers the leaflets (narra), leaflet_taper < 0 makes them
    ovate (widest near the base), laterals adds side veins."""
    rng = np.random.default_rng(seed)
    img = np.zeros((size, size, 4), np.float32)
    base = np.array([size * 0.5, size * 0.04])
    greens = [_rgb(g) for g in greens]
    stalk = _rgb(stalk)
    L = leaflet_len * size
    W = leaflet_wid * size
    for i in range(leaves):
        # Rows are y-up here (row 0 = bottom), so "up" is +y.
        t = (i + 0.5) / leaves
        ang = math.radians(90 - spread_deg / 2 + spread_deg * t + rng.uniform(-8, 8))
        rach_len = size * rng.uniform(*rachis_len)
        d = np.array([math.cos(ang), math.sin(ang)])
        tip = base + d * rach_len
        _line(img, base, tip, size * 0.004, stalk)
        perp = np.array([-d[1], d[0]])
        if pinna_pairs == 0:
            # Simple leaves straight along the rachis.
            for j in range(leaflet_pairs):
                for side in (-1, 1):
                    stagger = 0.5 / leaflet_pairs if (alternate and side > 0) else 0.0
                    s = 0.22 + 0.68 * (j + 0.5) / leaflet_pairs + stagger * 0.68
                    p = base + d * rach_len * s
                    la = ang + side * math.radians(rng.uniform(35, 55))
                    ld = np.array([math.cos(la), math.sin(la)])
                    c = greens[rng.integers(len(greens))] * rng.uniform(0.9, 1.08)
                    _blend_ellipse(img, *(p + ld * L), L, W, la, c, vein=True, taper=leaflet_taper, laterals=laterals)
            # Terminal leaflet at the end of the rachis.
            c = greens[rng.integers(len(greens))]
            _blend_ellipse(img, *(tip + d * L * 0.9), L, W, ang, c, vein=True, taper=leaflet_taper, laterals=laterals)
            continue
        for j in range(pinna_pairs):
            s = 0.3 + 0.7 * (j + 0.5) / pinna_pairs
            p = base + d * rach_len * s
            for side in (-1, 1):
                pa = ang + side * math.radians(rng.uniform(40, 60))
                pd = np.array([math.cos(pa), math.sin(pa)])
                plen = size * rng.uniform(0.16, 0.24) * (1.1 - 0.3 * s)
                pend = p + pd * plen
                _line(img, p, pend, size * 0.0022, stalk)
                pperp = np.array([-pd[1], pd[0]])
                for k in range(leaflet_pairs):
                    q = p + pd * plen * (k + 1) / (leaflet_pairs + 0.5)
                    grow = 0.7 + 0.5 * (k + 1) / leaflet_pairs
                    for lside in (-1, 1):
                        la = pa + lside * math.radians(rng.uniform(55, 80))
                        ld = np.array([math.cos(la), math.sin(la)])
                        c = greens[rng.integers(len(greens))] * rng.uniform(0.88, 1.1)
                        _blend_ellipse(img, *(q + ld * L * grow * 0.95), L * grow, W * grow, la, c, vein=True)
                # Terminal leaflet.
                c = greens[rng.integers(len(greens))]
                _blend_ellipse(img, *(pend + pd * L * 0.9), L, W, pa, c, vein=True)
    # Fill fully transparent pixels with the average leaf colour so filtered
    # edges don't show dark fringes in Roblox.
    mask = img[..., 3] > 0.5
    if mask.any():
        avg = img[mask][:, :3].mean(axis=0)
        empty = img[..., 3] <= 0.0
        img[empty, :3] = avg
    img[..., :3] = np.clip(img[..., :3], 0, 1)
    return img


def leaf_rosette(tile=512, seed=1, cols=2,
                 greens=((40, 92, 34), (52, 106, 40), (34, 80, 30), (60, 116, 44)),
                 autumn=((196, 58, 36), (214, 104, 40), (226, 160, 52), (160, 44, 34)),
                 leaves=(7, 9), leaf_len=0.24, leaf_wid=0.085, taper=0.55, autumn_share=(0.03, 0.55)):
    """Rosettes of big simple leaves radiating from the tile centre (talisay style).
    Returns an atlas of `cols` square tiles side by side: tile 0 is mostly green,
    later tiles mix in red/orange/yellow leaves (autumn_share per tile)."""
    rng = np.random.default_rng(seed)
    img = np.zeros((tile, tile * cols, 4), np.float32)
    greens = [_rgb(g) for g in greens]
    autumn = [_rgb(a) for a in autumn]
    stalk = _rgb((120, 104, 62))
    for col in range(cols):
        share = autumn_share[min(col, len(autumn_share) - 1)]
        cx, cy = tile * (col + 0.5), tile * 0.5
        n = int(rng.integers(leaves[0], leaves[1] + 1))
        start = rng.uniform(0, 2 * math.pi)
        # Draw the shorter, lower leaves first so the long ones overlap them.
        order = sorted(range(n), key=lambda i: rng.random())
        for i in order:
            ang = start + 2 * math.pi * i / n + rng.uniform(-0.18, 0.18)
            L = tile * leaf_len * rng.uniform(0.75, 1.05)
            W = tile * leaf_wid * rng.uniform(0.85, 1.1)
            d = np.array([math.cos(ang), math.sin(ang)])
            petiole = tile * 0.035
            _line(img, (cx, cy), (cx + d[0] * petiole, cy + d[1] * petiole), tile * 0.006, stalk)
            mid = np.array([cx, cy]) + d * (petiole + L)
            if rng.random() < share:
                c = autumn[rng.integers(len(autumn))] * rng.uniform(0.9, 1.05)
            else:
                c = greens[rng.integers(len(greens))] * rng.uniform(0.9, 1.08)
            _blend_ellipse(img, mid[0], mid[1], L, W, ang, c, vein=True, shade=0.3, taper=taper, laterals=6)
    mask = img[..., 3] > 0.5
    if mask.any():
        avg = img[mask][:, :3].mean(axis=0)
        img[img[..., 3] <= 0.0, :3] = avg
    img[..., :3] = np.clip(img[..., :3], 0, 1)
    return img


def flower_clusters(img, seed=1, clusters=7, flowers=(5, 8), petal=0.035,
                    reds=((214, 46, 26), (230, 74, 28), (196, 34, 28), (238, 98, 36)),
                    standard=(240, 220, 176), area=(0.12, 0.88, 0.45, 0.95)):
    """Paint fire-tree flower clusters onto an existing RGBA tile, in place.
    Each flower has four red-orange petals and one pale, red-streaked standard
    petal, like Delonix regia. area = (x0, x1, y0, y1) as fractions of the tile
    (rows are y-up, so high y = the top of the card, above the leaves)."""
    rng = np.random.default_rng(seed)
    h, w, _ = img.shape
    reds = [_rgb(r) for r in reds]
    std = _rgb(standard)
    R = petal * w
    for _ in range(clusters):
        cx = rng.uniform(area[0], area[1]) * w
        cy = rng.uniform(area[2], area[3]) * h
        for _ in range(int(rng.integers(flowers[0], flowers[1] + 1))):
            fx = cx + rng.normal(0, R * 1.6)
            fy = cy + rng.normal(0, R * 1.3)
            rot = rng.uniform(0, 2 * math.pi)
            base_col = reds[rng.integers(len(reds))] * rng.uniform(0.92, 1.06)
            for k in range(5):
                a = rot + 2 * math.pi * k / 5
                d = np.array([math.cos(a), math.sin(a)])
                is_std = k == 0
                col = std if is_std else base_col
                _blend_ellipse(img, fx + d[0] * R * 0.8, fy + d[1] * R * 0.8, R * 0.85, R * 0.62, a, col,
                               vein=True if is_std else None, shade=0.35)
            _blend_ellipse(img, fx, fy, R * 0.22, R * 0.22, 0, _rgb((150, 40, 24)), shade=0.1)
    img[..., :3] = np.clip(img[..., :3], 0, 1)
    return img


def panicles(img, seed=1, count=3, height=(0.32, 0.42), width=0.16, flower=0.022,
             purples=((150, 90, 190), (170, 110, 205), (128, 74, 170), (186, 132, 214)),
             area=(0.2, 0.8, 0.5, 0.62)):
    """Paint upright cone-shaped flower clusters (banaba / crape myrtle) onto an
    existing RGBA tile, in place. Each cone is a stalk with crinkled six-petal
    flowers, widest at the bottom. area = (x0, x1, y0, y1) for the cone bases
    (rows are y-up, so the cones rise toward the top of the card)."""
    rng = np.random.default_rng(seed)
    h, w, _ = img.shape
    purples = [_rgb(c) for c in purples]
    stalk = _rgb((96, 104, 56))
    R = flower * w
    for _ in range(count):
        bx = rng.uniform(area[0], area[1]) * w
        by = rng.uniform(area[2], area[3]) * h
        ch = rng.uniform(*height) * h
        _line(img, (bx, by - R * 2), (bx, by + ch), w * 0.004, stalk)
        n = int(ch / (R * 0.9))
        for _ in range(n * 3):
            t = rng.random() ** 0.8  # more flowers toward the base
            fy = by + t * ch
            half = width * w * 0.5 * (1.0 - t * 0.85)
            fx = bx + rng.uniform(-half, half)
            col = purples[rng.integers(len(purples))] * rng.uniform(0.9, 1.08)
            rot = rng.uniform(0, 2 * math.pi)
            for k in range(6):
                a = rot + 2 * math.pi * k / 6
                _blend_ellipse(img, fx + math.cos(a) * R * 0.55, fy + math.sin(a) * R * 0.55,
                               R * 0.62, R * 0.45, a, col * rng.uniform(0.9, 1.1), shade=0.4)
            _blend_ellipse(img, fx, fy, R * 0.18, R * 0.18, 0, _rgb((230, 200, 90)), shade=0.1)
    img[..., :3] = np.clip(img[..., :3], 0, 1)
    return img


def palm_trunk(size=512, seed=1, dark=(70, 54, 40), light=(140, 116, 90), rings=10, ring_strength=1.0):
    """Palm trunk: horizontal ring scars (rows) over fine vertical fibres.
    Returns (colour RGBA, normal RGBA). V (rows) runs up the trunk, and `rings`
    ring scars fit in one texture repeat."""
    rng = np.random.default_rng(seed)
    y = np.arange(size, dtype=np.float32)[:, None] / size
    wobble = fbm(size, size, 4, 6, rng, octaves=2) * 0.25  # rings aren't perfectly straight or even
    phase = (y * rings + wobble) % 1.0
    depth = 0.45 + 0.55 * fbm(size, size, 8, 3, rng, octaves=2)  # some rings faint, some deep
    ring = np.exp(-((phase - 0.5) / 0.09) ** 2) * depth * ring_strength
    fibres = fbm(size, size, 6, 64, rng, octaves=3)
    hgt = 1.0 - ring * 0.8 + (fibres - 0.5) * 0.25
    t = np.clip(0.25 + 0.75 * (1 - ring) * (0.75 + 0.5 * fibres), 0, 1)[..., None]
    col = _rgb(dark) * (1 - t) + _rgb(light) * t
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba, normal_from_height(hgt, strength=5.0)


def frond_atlas(w=256, h=1024, seed=1,
                greens=((96, 140, 44), (112, 152, 52), (84, 128, 40), (126, 160, 60)),
                browns=((132, 100, 58), (150, 118, 70), (118, 88, 52), (164, 134, 84)),
                leaflets=46, leaflet_len=0.46, leaflet_wid=0.012, sweep_deg=58, start=0.12):
    """Pinnate palm frond atlas, two w x h tiles side by side: green | dead brown.
    The midrib runs up the centre of each tile (V = base -> tip); leaflets fan out
    to both edges, angled toward the tip, shortening near the tip."""
    rng = np.random.default_rng(seed)
    img = np.zeros((h, w * 2, 4), np.float32)
    for col, palette in enumerate((greens, browns)):
        pal = [_rgb(c) for c in palette]
        cx = w * (col + 0.5)
        rib_col = pal[0] * 0.85
        _line(img, (cx, h * start * 0.5), (cx, h * 0.995), w * 0.012, rib_col)
        for i in range(leaflets):
            t = start + (1 - start) * (i + 0.5) / leaflets
            yb = t * h
            grow = math.sin(math.pi * min(1.0, (t - start) / (1 - start) * 0.9 + 0.08)) ** 0.6
            L = w * leaflet_len * grow * rng.uniform(0.85, 1.05)
            Wd = h * leaflet_wid * rng.uniform(0.8, 1.15)
            for side in (-1, 1):
                # Angle from +x: the right side points up-right, the left side up-left (toward the tip).
                ang =math.radians(sweep_deg + rng.uniform(-5, 5)) if side > 0 else math.radians(180 - sweep_deg + rng.uniform(-5, 5))
                d = np.array([math.cos(ang), math.sin(ang)])
                mid = np.array([cx, yb]) + d * (L * 0.5 + w * 0.01)
                c = pal[rng.integers(len(pal))] * rng.uniform(0.9, 1.08)
                if col == 1 and rng.random() < 0.25:
                    continue  # dead fronds lose leaflets
                _blend_ellipse(img, mid[0], mid[1], L * 0.5, Wd, ang, c, vein=True, shade=0.2)
    mask = img[..., 3] > 0.5
    if mask.any():
        avg = img[mask][:, :3].mean(axis=0)
        img[img[..., 3] <= 0.0, :3] = avg
    img[..., :3] = np.clip(img[..., :3], 0, 1)
    return img
