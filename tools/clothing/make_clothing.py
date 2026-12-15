"""Writes classic Roblox clothing templates (585x559 SVG) for the NPC outfits; render them to PNG with
headless Chrome, upload, and use the image ids as Shirt.ShirtTemplate / Pants.PantsTemplate.
Transparent pixels show the body colour (skin), so sleeves, shorts and necklines are cut out.

Usage: python make_clothing.py OUT_DIR
Layout (same for shirts and pants; on pants the arm areas are the legs):
  torso: up (231,8,128,64) front (231,74,128,128) right side (165,74,64,128) left side (361,74,64,128)
         back (427,74,128,128) down (231,204,128,64)
  right limb: up (217,289,64,64)  L (19,355) B (85,355) R (151,355) F (217,355) 64x128, down (217,485)
  left limb:  up (308,289,64,64)  F (308,355) L (374,355) B (440,355) R (506,355) 64x128, down (308,485)
"""
import os, sys

OUT = sys.argv[1]
OUTLINE = "#2b2030"

TORSO = {"up": (231, 8, 128, 64), "front": (231, 74, 128, 128), "rside": (165, 74, 64, 128),
         "lside": (361, 74, 64, 128), "back": (427, 74, 128, 128), "down": (231, 204, 128, 64)}
LIMB_FACES = [(19, 355), (85, 355), (151, 355), (217, 355), (308, 355), (374, 355), (440, 355), (506, 355)]
LIMB_UPS = [(217, 289), (308, 289)]
LIMB_DOWNS = [(217, 485), (308, 485)]
FRONT_FACES = [(217, 355), (308, 355)]  # the front face of each arm / leg


def doc(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="585" height="559" viewBox="0 0 585 559">{body}</svg>'


def rect(x, y, w, h, fill, extra=""):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" {extra}/>'


def torso(fill, shade=None):
    """Fills every torso face; `shade` darkens the bottom few pixels like a hem."""
    s = "".join(rect(*r, fill) for r in TORSO.values())
    if shade:
        for k in ("front", "back", "rside", "lside"):
            x, y, w, h = TORSO[k]
            s += rect(x, y + h - 8, w, 8, shade)
    return s


def limbs(fill, length=128, cuff=None, end=None, end_len=0):
    """Colours the top `length` px of each arm/leg face (128 = full), plus the shoulder/hip caps.
    `cuff` draws a band at the end of the sleeve; `end` colours the last `end_len` px (shoes)."""
    s = "".join(rect(x, y, 64, 64, fill) for x, y in LIMB_UPS)
    for x, y in LIMB_FACES:
        s += rect(x, y, 64, length, fill)
        if cuff:
            s += rect(x, y + length - 6, 64, 6, cuff)
        if end:
            s += rect(x, y + 128 - end_len, 64, end_len, end)
    if end:
        s += "".join(rect(x, y, 64, 64, end) for x, y in LIMB_DOWNS)
    elif length >= 128:
        s += "".join(rect(x, y, 64, 64, fill) for x, y in LIMB_DOWNS)
    return s


def neckline(kind="round", skin_hole=True):
    """Cuts a neckline into the front/back torso top (transparent = skin shows)."""
    x, y, w, h = TORSO["front"]
    cx = x + w / 2
    if kind == "v":
        return f'<path d="M{cx-22} {y} L{cx} {y+30} L{cx+22} {y} Z" fill="#000" class="cut"/>'
    return f'<path d="M{cx-24} {y} Q{cx} {y+26} {cx+24} {y} Z" fill="#000" class="cut"/>'


def masked(body, cuts):
    """Draws body, then erases `cuts` (paths) to transparent with a mask."""
    return (f'<defs><mask id="m"><rect width="585" height="559" fill="#fff"/>{cuts.replace("#000", "#000")}</mask></defs>'
            f'<g mask="url(#m)">{body}</g>')


def front(dx, dy, svg_inner):
    """Helper: translate a detail into the torso front face."""
    x, y, _, _ = TORSO["front"]
    return f'<g transform="translate({x + dx},{y + dy})">{svg_inner}</g>'


def back(dx, dy, svg_inner):
    x, y, _, _ = TORSO["back"]
    return f'<g transform="translate({x + dx},{y + dy})">{svg_inner}</g>'


def floral(x, y, w, h, base, petals, seed):
    import random
    r = random.Random(seed)
    s = rect(x, y, w, h, base)
    for _ in range(int(w * h / 260)):
        px, py = x + r.uniform(4, w - 4), y + r.uniform(4, h - 4)
        col = r.choice(petals)
        for a in range(5):
            import math
            ang = a * 72 * math.pi / 180
            s += f'<circle cx="{px + math.cos(ang)*3.2:.1f}" cy="{py + math.sin(ang)*3.2:.1f}" r="2.6" fill="{col}"/>'
        s += f'<circle cx="{px:.1f}" cy="{py:.1f}" r="1.8" fill="#ffe27a"/>'
    return s


def all_faces_pattern(fn):
    """Applies a pattern fn(x, y, w, h) to every torso and limb rectangle."""
    s = "".join(fn(*r) for r in TORSO.values())
    s += "".join(fn(x, y, 64, 128) for x, y in LIMB_FACES)
    s += "".join(fn(x, y, 64, 64) for x, y in LIMB_UPS + LIMB_DOWNS)
    return s


SHIRTS, PANTS = {}, {}

# --- Jeepney driver: white sando with a towel over the shoulder
SHIRTS["sando_white"] = doc(masked(
    torso("#f4f2ec", "#d9d6cc") + front(4, 0, rect(0, 0, 22, 70, "#ffd23f") + rect(0, 0, 22, 6, "#e6b822")),
    neckline("round") + rect(165, 74, 64, 40, "#000") + rect(361, 74, 64, 40, "#000")))  # deep arm holes
PANTS["cargo_shorts"] = doc(
    torso("#6b6a3e") + front(0, 0, rect(0, 0, 128, 10, "#3b3420")) + back(0, 0, rect(0, 0, 128, 10, "#3b3420"))
    + limbs("#6b6a3e", 60, cuff="#555430", end="#3a7bd5", end_len=8)
    + "".join(rect(x + 8, y + 24, 22, 20, "#5a5934") for x, y in FRONT_FACES))  # side pockets

# --- Student: white polo uniform with a school patch; navy slacks, black shoes
SHIRTS["polo_uniform"] = doc(masked(
    torso("#fbfbf8", "#e2e2dc") + limbs("#fbfbf8", 46, cuff="#dcdcd6")
    + front(48, 0, f'<path d="M0 0 L16 22 L32 0 Z" fill="#e8e8e2"/>')  # collar
    + front(84, 30, rect(0, 0, 26, 30, "#2a4fa8", 'rx="4"') + '<path d="M6 10 h14 M6 18 h14" stroke="#ffd23f" stroke-width="3"/>'),
    neckline("v")))
PANTS["navy_slacks"] = doc(
    torso("#1f2a4a") + front(0, 0, rect(0, 0, 128, 10, "#111")) + back(0, 0, rect(0, 0, 128, 10, "#111"))
    + limbs("#1f2a4a", 128, end="#151515", end_len=14))

# --- Office worker: light-blue long sleeves, tie, ID lanyard; grey slacks
SHIRTS["office"] = doc(masked(
    torso("#a9cbef", "#8fb3dc") + limbs("#a9cbef", 116, cuff="#f4f4f4")
    + front(56, 0, f'<path d="M0 0 h16 l-3 12 l7 70 l-12 14 l-12 -14 l7 -70 z" fill="#b8323b"/>')  # tie
    + front(20, 0, '<path d="M0 0 L22 50 M108 0 L86 50" stroke="#1f6fd6" stroke-width="4"/>')
    + front(78, 48, rect(0, 0, 22, 28, "#ffffff", 'rx="3"') + rect(3, 4, 16, 10, "#7fb0e0")),
    neckline("v")))
PANTS["grey_slacks"] = doc(
    torso("#4a4d55") + front(0, 0, rect(0, 0, 128, 10, "#222")) + back(0, 0, rect(0, 0, 128, 10, "#222"))
    + limbs("#4a4d55", 128, end="#1a1a1a", end_len=14))

# --- Tindera: floral blouse + white apron; denim capris, tsinelas
blouse = all_faces_pattern(lambda x, y, w, h: floral(x, y, w, h, "#f28fb0", ["#ffffff", "#ffd1e0", "#c0306b"], x * 7 + y))
SHIRTS["tindera"] = doc(masked(
    blouse + front(14, 40, rect(0, 0, 100, 90, "#fafafa", 'rx="6"') + rect(30, 46, 40, 24, "#e9e9e9", 'rx="4"'))
    + front(14, 40, '<path d="M0 6 h100" stroke="#e05a7a" stroke-width="5"/>'),
    neckline("round") + "".join(rect(x, y + 50, 64, 78, "#000") for x, y in LIMB_FACES)
    + "".join(rect(x, y, 64, 64, "#000") for x, y in LIMB_DOWNS)))
PANTS["capri_denim"] = doc(
    torso("#3f6fb0") + limbs("#3f6fb0", 84, cuff="#335b92", end="#e74a5f", end_len=8))

# --- Lola: floral duster (house dress) to the knees, tsinelas
duster = lambda seed: (lambda x, y, w, h: floral(x, y, w, h, "#7fc3d6", ["#ffffff", "#f6e27a", "#3a7fa0"], seed + x + y))
SHIRTS["duster"] = doc(masked(
    all_faces_pattern(duster(11)),
    neckline("round") + "".join(rect(x, y + 40, 64, 88, "#000") for x, y in LIMB_FACES)
    + "".join(rect(x, y, 64, 64, "#000") for x, y in LIMB_DOWNS)))
PANTS["duster_skirt"] = doc(masked(
    all_faces_pattern(duster(23)) + "".join(rect(x, y + 120, 64, 8, "#8a5a3a") for x, y in LIMB_FACES)
    + "".join(rect(x, y, 64, 64, "#8a5a3a") for x, y in LIMB_DOWNS),
    "".join(rect(x, y + 66, 64, 54, "#000") for x, y in LIMB_FACES)))

# --- Construction worker: grey tee + orange hi-vis vest; jeans + work boots
vest = (front(0, 0, rect(0, 0, 40, 128, "#ff8a1f") + rect(88, 0, 40, 128, "#ff8a1f") + rect(0, 60, 128, 68, "#ff8a1f"))
        + front(0, 78, rect(0, 0, 128, 10, "#e8eef0")) + front(0, 104, rect(0, 0, 128, 10, "#e8eef0"))
        + back(0, 0, rect(0, 0, 128, 128, "#ff8a1f") + rect(0, 78, 128, 10, "#e8eef0") + rect(0, 104, 128, 10, "#e8eef0"))
        + rect(165, 74, 64, 128, "#ff8a1f") + rect(361, 74, 64, 128, "#ff8a1f"))
SHIRTS["hivis"] = doc(masked(torso("#8d9096") + vest + limbs("#8d9096", 44, cuff="#7a7d83"), neckline("round")))
PANTS["jeans_boots"] = doc(
    torso("#33507e") + front(0, 0, rect(0, 0, 128, 10, "#5b3a22")) + back(0, 0, rect(0, 0, 128, 10, "#5b3a22"))
    + limbs("#33507e", 128, end="#6b4423", end_len=20))

# --- Tambay: sleeveless basketball jersey (#23, barangay league); black shorts, tsinelas
SHIRTS["jersey"] = doc(masked(
    torso("#d83b3b", "#b52f2f") + front(0, 0, rect(0, 0, 128, 6, "#ffffff"))
    + front(0, 0, '<text x="64" y="96" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="62" fill="#ffffff" stroke="#8a1d1d" stroke-width="3">23</text>')
    + front(0, 8, '<text x="64" y="20" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="15" fill="#ffffff">MALIGAYA</text>')
    + back(0, 0, '<text x="64" y="100" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="70" fill="#ffffff">23</text>'),
    neckline("v") + rect(165, 74, 64, 44, "#000") + rect(361, 74, 64, 44, "#000")))
PANTS["black_shorts"] = doc(
    torso("#202024") + limbs("#202024", 62, cuff="#d83b3b", end="#2f9e5a", end_len=8)
    + "".join(rect(x + 26, y, 6, 56, "#d83b3b") for x, y in FRONT_FACES))

# --- Nurse: white scrubs with teal trim and a red cross badge
SHIRTS["scrubs"] = doc(masked(
    torso("#f6f8f8", "#dfe5e5") + limbs("#f6f8f8", 48, cuff="#2bb3a6")
    + front(0, 0, '<path d="M40 0 L64 32 L88 0" fill="none" stroke="#2bb3a6" stroke-width="6"/>')
    + front(84, 40, rect(0, 0, 24, 24, "#ffffff", 'rx="4" stroke="#ccd" stroke-width="2"') + rect(9, 4, 6, 16, "#e03b3b") + rect(4, 9, 16, 6, "#e03b3b")),
    neckline("v")))
PANTS["scrub_pants"] = doc(torso("#f6f8f8") + limbs("#f6f8f8", 128, end="#ffffff", end_len=12)
                           + "".join(rect(x, y + 110, 64, 6, "#2bb3a6") for x, y in LIMB_FACES))

# --- Casual tees in a few colours with a small print; plain jeans and shorts
for name, col, ink, word in [("tee_yellow", "#f7c948", "#7a4b00", "PINOY"), ("tee_green", "#3fae6a", "#ffffff", "KANTO"),
                             ("tee_purple", "#8a63c9", "#ffffff", "MABUHAY"), ("tee_orange", "#f08a3c", "#ffffff", "SALAMAT")]:
    SHIRTS[name] = doc(masked(
        torso(col) + limbs(col, 44, cuff=ink)
        + front(0, 0, f'<text x="64" y="74" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="{18 if len(word) > 5 else 24}" fill="{ink}">{word}</text>'),
        neckline("round")))
PANTS["jeans"] = doc(torso("#3a5f96") + front(0, 0, rect(0, 0, 128, 8, "#2a2a2a")) + limbs("#3a5f96", 128, end="#efefef", end_len=14))
PANTS["khaki_shorts"] = doc(torso("#c9a86b") + limbs("#c9a86b", 60, cuff="#a98a52", end="#3a3a3a", end_len=8))

# --- Priest: ankle-length cassock (sutana) with a roman collar, a row of buttons and a wooden cross on a
# cord; white (the usual Philippine sutana) and black. The pants carry the cassock skirt down to the shoes.
for name, col, shade, collar, tab, button, cross in [
        ("cassock_white", "#f7f5ef", "#e4e0d4", "#f7f5ef", "#ffffff", "#c9c3b2", "#8a5a32"),
        ("cassock_black", "#22222a", "#17171d", "#22222a", "#ffffff", "#3a3a44", "#c9a24a")]:
    buttons = "".join(f'<circle cx="64" cy="{18 + i * 14}" r="2.6" fill="{button}"/>' for i in range(8))
    SHIRTS[name] = doc(
        torso(col, shade) + limbs(col, 128, cuff=shade)
        + front(0, 0, rect(0, 0, 128, 10, collar) + rect(0, 9, 128, 2, shade) + rect(56, 1, 16, 8, tab, 'rx="1"'))
        + back(0, 0, rect(0, 0, 128, 10, collar) + rect(0, 9, 128, 2, shade))
        + front(0, 0, buttons)
        + front(0, 0, f'<path d="M40 11 L58 58 M88 11 L70 58" stroke="{cross}" stroke-width="2.5" fill="none"/>'
                       + rect(59, 54, 10, 30, cross, 'rx="1.5"') + rect(52, 62, 24, 8, cross, 'rx="1.5"')))
    PANTS[name] = doc(
        torso(col) + front(0, 0, rect(0, 0, 128, 12, shade)) + back(0, 0, rect(0, 0, 128, 12, shade))
        + front(0, 0, "".join(f'<circle cx="64" cy="{24 + i * 16}" r="2.6" fill="{button}"/>' for i in range(6)))
        + limbs(col, 128, end="#141414", end_len=10))

# --- Security guard ("sekyu"): light-blue short-sleeve uniform polo with navy epaulettes, a gold badge
# over the left pocket, a black name plate, SECURITY patches on both sleeves and across the back;
# navy trousers with a black belt and silver buckle, black shoes.
GUARD_BLUE, GUARD_SHADE, NAVY, GOLD = "#bcd7f0", "#9fbfdf", "#1d2742", "#d9a521"
guard_front = (
    front(0, 0, '<path d="M40 0 L58 22 L64 8 L70 22 L88 0 Z" fill="#a7c4e3" stroke="#7f9fc4" stroke-width="1.5"/>')  # collar
    + front(0, 0, rect(62, 18, 4, 110, GUARD_SHADE) + "".join(f'<circle cx="64" cy="{30 + i * 18}" r="2.4" fill="#f4f4f4"/>' for i in range(6)))
    + front(0, 0, rect(12, 44, 34, 30, GUARD_SHADE, 'rx="2"') + rect(12, 44, 34, 9, "#8fb0d3")  # pockets with flaps
               + rect(82, 44, 34, 30, GUARD_SHADE, 'rx="2"') + rect(82, 44, 34, 9, "#8fb0d3"))
    + front(0, 0, rect(14, 32, 30, 8, "#111111", 'rx="1"') + rect(17, 35, 24, 2, "#f0f0f0"))  # name plate
    + front(0, 0, f'<path d="M99 20 L111 24 L110 34 Q105 41 99 43 Q93 41 88 34 L87 24 Z" fill="{GOLD}" stroke="#8a6512" stroke-width="1.5"/>'
                  + '<circle cx="99" cy="31" r="3.5" fill="#f6e08a"/>'))  # badge
guard_back = back(0, 0, rect(0, 0, 128, 8, "#a7c4e3")
                  + f'<text x="64" y="52" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="19" fill="{NAVY}">SECURITY</text>')
sleeve_patches = "".join(
    rect(x + 8, y + 8, 48, 26, NAVY, 'rx="3"')
    + f'<text x="{x + 32}" y="{y + 25}" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="8.5" fill="{GOLD}">SECURITY</text>'
    for x, y in [(151, 355), (374, 355)])  # outer face of each sleeve
epaulettes = "".join(rect(x, y + 22, 64, 18, NAVY) for x, y in LIMB_UPS) + rect(231, 8, 14, 64, NAVY) + rect(345, 8, 14, 64, NAVY)
SHIRTS["guard"] = doc(masked(
    torso(GUARD_BLUE, GUARD_SHADE) + limbs(GUARD_BLUE, 46, cuff=GUARD_SHADE)
    + guard_front + guard_back + sleeve_patches + epaulettes,
    neckline("v")))
PANTS["guard"] = doc(
    torso(NAVY) + front(0, 0, rect(0, 0, 128, 10, "#0c0c0c") + rect(56, 1, 16, 8, "#c9ccd2", 'rx="1"'))
    + back(0, 0, rect(0, 0, 128, 10, "#0c0c0c"))
    + limbs(NAVY, 128, end="#0e0e0e", end_len=14)
    + "".join(rect(x + 30, y, 4, 114, "#2b3758") for x, y in FRONT_FACES))  # trouser creases

# --- Police: dark navy short-sleeve uniform shirt with a silver badge, name plate, pocket flaps, POLICE
# patches on both sleeves and across the back; navy trousers with a light-blue side stripe, black shoes.
POL_NAVY, POL_SHADE, SILVER = "#22305c", "#1a2549", "#d8dde6"
police_front = (
    front(0, 0, f'<path d="M40 0 L58 22 L64 8 L70 22 L88 0 Z" fill="{POL_SHADE}" stroke="#121a36" stroke-width="1.5"/>')  # collar
    + front(0, 0, rect(62, 18, 4, 110, POL_SHADE) + "".join(f'<circle cx="64" cy="{30 + i * 18}" r="2.4" fill="{SILVER}"/>' for i in range(6)))
    + front(0, 0, rect(12, 44, 34, 30, POL_SHADE, 'rx="2"') + rect(12, 44, 34, 9, "#2c3c70")
               + rect(82, 44, 34, 30, POL_SHADE, 'rx="2"') + rect(82, 44, 34, 9, "#2c3c70"))
    + front(0, 0, rect(14, 32, 30, 8, "#0b0b0b", 'rx="1"') + rect(17, 35, 24, 2, "#f0f0f0"))  # name plate
    + front(0, 0, f'<path d="M99 18 L104 26 L113 27 L106 33 L108 42 L99 37 L90 42 L92 33 L85 27 L94 26 Z" fill="{SILVER}" stroke="#7c8494" stroke-width="1.2"/>'
                  + '<circle cx="99" cy="31" r="3" fill="#4a6fb5"/>'))  # star badge
police_back = back(0, 0, rect(0, 0, 128, 8, POL_SHADE)
                   + '<text x="64" y="54" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="24" fill="#f2f2f2">POLICE</text>')
police_patches = "".join(
    rect(x + 8, y + 8, 48, 26, "#f2f2f2", 'rx="3"') + rect(x + 10, y + 10, 44, 22, "#2f5fb3", 'rx="2"')
    + f'<text x="{x + 32}" y="{y + 25}" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="10" fill="#ffffff">POLICE</text>'
    for x, y in [(151, 355), (374, 355)])
police_epaulettes = "".join(rect(x, y + 22, 64, 18, "#121a36") for x, y in LIMB_UPS) + rect(231, 8, 14, 64, "#121a36") + rect(345, 8, 14, 64, "#121a36")
SHIRTS["police"] = doc(masked(
    torso(POL_NAVY, POL_SHADE) + limbs(POL_NAVY, 46, cuff=POL_SHADE)
    + police_front + police_back + police_patches + police_epaulettes,
    neckline("v")))
PANTS["police"] = doc(
    torso(POL_NAVY) + front(0, 0, rect(0, 0, 128, 10, "#0c0c0c") + rect(56, 1, 16, 8, SILVER, 'rx="1"'))
    + back(0, 0, rect(0, 0, 128, 10, "#0c0c0c"))
    + limbs(POL_NAVY, 128, end="#0e0e0e", end_len=14)
    + "".join(rect(x + 26, y, 12, 114, "#5b86d1") for x, y in [(19, 355), (506, 355)])  # outer side stripes
    + "".join(rect(x + 30, y, 4, 114, "#2c3a6a") for x, y in FRONT_FACES))

# --- Barangay Tanod: black short-sleeve polo with a yellow TANOD chest patch, yellow sleeve bands, and
# BARANGAY / TANOD in big yellow letters across the back (worn with the existing jeans).
TAN_BLACK, TAN_SHADE, TAN_YELLOW = "#1e1e22", "#141417", "#f2c230"
tanod_front = (
    front(0, 0, f'<path d="M40 0 L58 22 L64 8 L70 22 L88 0 Z" fill="{TAN_SHADE}" stroke="#0a0a0c" stroke-width="1.5"/>')  # collar
    + front(0, 0, rect(62, 18, 4, 60, TAN_SHADE) + "".join(f'<circle cx="64" cy="{28 + i * 16}" r="2.4" fill="#e8e8e8"/>' for i in range(3)))
    + front(0, 0, rect(80, 30, 38, 16, TAN_YELLOW, 'rx="2"')
                  + '<text x="99" y="42" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="10.5" fill="#1e1e22">TANOD</text>')
    + front(0, 0, '<circle cx="28" cy="38" r="9" fill="#2a5bb5" stroke="#f2c230" stroke-width="2"/>'  # barangay seal
                  + '<circle cx="28" cy="38" r="3.5" fill="#f2c230"/>'))
tanod_back = back(0, 0, rect(0, 0, 128, 8, TAN_SHADE)
                  + f'<text x="64" y="44" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="15" fill="{TAN_YELLOW}">BARANGAY</text>'
                  + f'<text x="64" y="76" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="27" fill="{TAN_YELLOW}">TANOD</text>')
tanod_bands = "".join(rect(x, y + 26, 64, 8, TAN_YELLOW) for x, y in [(19, 355), (85, 355), (151, 355), (217, 355), (308, 355), (374, 355), (440, 355), (506, 355)])
SHIRTS["tanod"] = doc(masked(
    torso(TAN_BLACK, TAN_SHADE) + limbs(TAN_BLACK, 46, cuff=TAN_SHADE)
    + tanod_front + tanod_back + tanod_bands,
    neckline("v")))

os.makedirs(OUT, exist_ok=True)
for prefix, group in (("shirt_", SHIRTS), ("pants_", PANTS)):
    for name, data in group.items():
        with open(os.path.join(OUT, prefix + name + ".svg"), "w", encoding="utf-8") as f:
            f.write(data)
print(" ".join(["shirt_" + n for n in SHIRTS] + ["pants_" + n for n in PANTS]))
