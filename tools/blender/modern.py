"""The modern muted palette shared by the post-2026-12-15 kits (street_kit's colours plus the shop
kit's). Neutrals dominate (graphite, warm concrete, teak, warm white); accents are sparse muted
earth tones. Packaging colours on shop goods are livelier but still a curated set, not neon.

use(): rebinds meshkit.S (in place) to this atlas, so Builder swatch keys mean these colours,
and returns the image material.
"""

import math

import numpy as np

import meshkit
import rbx
import textures

SWATCHES = [
    # 0-24: the street kit's order (kept identical)
    ("graphite", (50, 53, 57)), ("graphite_dk", (33, 35, 38)), ("steel", (150, 152, 154)), ("teak", (146, 102, 66)),
    ("teak_dk", (110, 76, 50)), ("concrete", (196, 190, 179)), ("concrete_dk", (152, 147, 139)), ("white", (238, 236, 230)),
    ("frost", (242, 238, 228)), ("sage", (120, 140, 114)), ("sand", (198, 174, 130)), ("terracotta", (176, 100, 74)),
    ("slate", (86, 106, 124)), ("leaf", (74, 100, 58)), ("soil", (70, 58, 46)), ("black", (24, 25, 27)),
    ("rubber", (38, 38, 40)), ("castiron", (54, 70, 62)), ("mustard", (198, 158, 78)), ("teal", (66, 114, 114)),
    ("cream", (230, 222, 202)), ("dustyblue", (106, 128, 150)), ("bulb", (255, 238, 208)), ("label", (222, 218, 208)),
    ("dustyrose", (184, 134, 134)),
    # 25-: shop kit
    ("alu", (176, 178, 180)), ("chrome", (210, 212, 214)), ("quartz", (232, 230, 224)), ("walnut", (96, 66, 46)),
    ("oak", (176, 138, 96)), ("laminate", (214, 206, 192)), ("glass", (160, 196, 210)), ("screen", (20, 24, 30)),
    ("mirror", (200, 214, 222)), ("brandred", (170, 50, 44)), ("brandgold", (222, 170, 64)), ("cheek", (226, 140, 140)),
    ("bread", (196, 140, 80)), ("bread_dk", (150, 98, 52)), ("paper", (238, 234, 222)), ("ink", (40, 42, 46)),
    ("pk_red", (184, 72, 62)), ("pk_orange", (214, 128, 64)), ("pk_yellow", (226, 190, 92)), ("pk_green", (104, 148, 96)),
    ("pk_blue", (78, 116, 168)), ("pk_navy", (46, 62, 96)), ("pk_purple", (128, 98, 150)), ("pk_pink", (214, 150, 160)),
    ("pk_teal", (70, 140, 140)), ("pk_kraft", (182, 150, 110)), ("pk_white", (240, 238, 232)), ("fabric_dk", (64, 66, 72)),
    ("leather", (44, 40, 38)), ("vinyl_red", (150, 56, 50)), ("washer", (228, 230, 230)), ("door_dk", (60, 64, 70)),
    ("led", (255, 246, 226)),
]
assert len(SWATCHES) <= 64, len(SWATCHES)

PACKAGING = ["pk_red", "pk_orange", "pk_yellow", "pk_green", "pk_blue", "pk_navy", "pk_purple", "pk_pink", "pk_teal",
             "pk_kraft", "pk_white", "pk_white", "pk_kraft"]


def atlas(cell=32, seed=61):
    n = 8
    size = n * cell
    rng = np.random.default_rng(seed)
    rgba = np.ones((size, size, 4), np.float32)
    noise = 0.93 + 0.07 * textures.fbm(size, size, 16, 16, rng, octaves=2)
    for i, (_, c) in enumerate(SWATCHES):
        r, k = divmod(i, n)
        rgba[r * cell:(r + 1) * cell, k * cell:(k + 1) * cell, :3] = np.array(c, np.float32) / 255
    rgba[..., :3] *= noise[..., None]
    return np.clip(rgba, 0, 1)


def use(name="Modern"):
    meshkit.S.clear()
    meshkit.S.update({n: i for i, (n, _) in enumerate(SWATCHES)})
    return rbx.image_material(name + "Props", rbx.save_image(name.lower() + "_props", atlas()), roughness=0.6)


def plaster_material(name="ModernPlaster"):
    """Near-white fine render for tinted walls, trims and fabric (SurfaceAppearance.Color tints it)."""
    import surfaces
    return rbx.image_material(name, rbx.save_image(name.lower(), surfaces.plaster(512, seed=88, base=(246, 244, 240))), roughness=0.9)
