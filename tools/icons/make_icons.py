"""Writes the game's UI icons as 256x256 SVGs (rendered to PNG by Chrome afterwards).
Style: chunky dark outline, bright flat fill, soft top highlight, darker bottom shade."""
import os, sys

OUT = sys.argv[1]
O = "#2b2030"  # outline
W = 11         # outline width

def svg(body):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
<g stroke="{O}" stroke-width="{W}" stroke-linejoin="round" stroke-linecap="round">{body}</g></svg>'''

def hl(d, op=0.45):  # highlight path, no outline
    return f'<path d="{d}" fill="#fff" opacity="{op}" stroke="none"/>'

ICONS = {}

ICONS["coin"] = svg(f'''
<ellipse cx="128" cy="140" rx="92" ry="92" fill="#d98a12"/>
<circle cx="128" cy="124" r="92" fill="#ffc531"/>
<circle cx="128" cy="124" r="66" fill="#ffd95c" stroke-width="7"/>
<text x="128" y="160" text-anchor="middle" font-family="Arial Black, Arial" font-weight="900" font-size="104" fill="#c77700" stroke-width="6">₱</text>
{hl("M70 84 a70 70 0 0 1 60 -36 a6 6 0 0 1 0 14 a56 56 0 0 0 -48 30 a6 6 0 0 1 -12 -8z")}''')

ICONS["alkansya"] = svg(f'''
<ellipse cx="124" cy="148" rx="92" ry="72" fill="#d9663f"/>
<path d="M60 196 l-6 34 h28 l6 -26z M164 200 l4 30 h28 l-4 -34z" fill="#b94d2d"/>
<path d="M200 128 q34 -6 34 22 q0 22 -30 20z" fill="#d9663f"/>
<circle cx="80" cy="128" r="8" fill="{O}" stroke="none"/>
<path d="M60 92 l-14 -34 l40 20z" fill="#c85834"/>
<rect x="104" y="72" width="54" height="14" rx="7" fill="{O}" stroke="none"/>
<circle cx="132" cy="44" r="22" fill="#ffc531" stroke-width="8"/>
{hl("M70 110 q30 -32 90 -28 q-50 8 -78 40z", 0.35)}''')

ICONS["bag"] = svg(f'''
<path d="M82 92 q0 -56 46 -56 q46 0 46 56" fill="none" stroke-width="16"/>
<path d="M82 92 q0 -56 46 -56 q46 0 46 56" fill="none" stroke="#c98a3a" stroke-width="6"/>
<path d="M44 96 h168 l-14 126 q-2 14 -16 14 h-108 q-14 0 -16 -14z" fill="#e0a95a"/>
<path d="M58 140 h140 M54 180 h148" stroke="#b07a32" stroke-width="8" fill="none"/>
<path d="M92 100 v130 M128 100 v134 M164 100 v130" stroke="#b07a32" stroke-width="6" fill="none"/>
<rect x="104" y="150" width="48" height="36" rx="8" fill="#d63a4a" stroke-width="8"/>
{hl("M60 108 h60 l-4 14 h-58z", 0.4)}''')

ICONS["food"] = svg(f'''
<path d="M84 70 q-10 -20 6 -36 M124 66 q-10 -20 6 -36 M164 70 q-10 -20 6 -36" fill="none" stroke="#ffffff" stroke-width="9" opacity="0.9"/>
<ellipse cx="128" cy="120" rx="96" ry="34" fill="#fffaf0"/>
<path d="M40 120 h176 q-8 96 -88 104 q-80 -8 -88 -104z" fill="#4aa3df"/>
<path d="M60 150 q68 22 136 0" fill="none" stroke="#2f7fb8" stroke-width="8"/>
<rect x="96" y="216" width="64" height="18" rx="8" fill="#2f7fb8"/>
{hl("M58 130 q20 50 60 70 q-50 -10 -66 -66z", 0.35)}''')

ICONS["home"] = svg(f'''
<path d="M40 128 l88 -84 l88 84" fill="#e2493b" stroke-width="12"/>
<path d="M28 132 l100 -96 l100 96 l-22 0 l-78 -72 l-78 72z" fill="#e2493b"/>
<path d="M60 128 v96 h136 v-96 l-68 -62z" fill="#f6d28b"/>
<rect x="108" y="160" width="40" height="64" rx="4" fill="#8a5a3a"/>
<rect x="70" y="146" width="28" height="28" rx="4" fill="#7fd0ff" stroke-width="8"/>
<rect x="158" y="146" width="28" height="28" rx="4" fill="#7fd0ff" stroke-width="8"/>
{hl("M70 128 l58 -52 l10 9 l-58 52z", 0.4)}''')

ICONS["box"] = svg(f'''
<path d="M40 96 l88 -40 l88 40 v100 l-88 40 l-88 -40z" fill="#c98a4b"/>
<path d="M40 96 l88 40 l88 -40" fill="none"/>
<path d="M128 136 v100" fill="none"/>
<path d="M40 96 l88 40 v100 l-88 -40z" fill="#d99c5c"/>
<path d="M84 76 l88 40 v34 l-20 -8 v-24 l-88 -40z" fill="#f2d16b" stroke-width="8"/>
<path d="M150 170 l40 -18" stroke="#8a5a2a" stroke-width="8"/>
{hl("M48 104 l70 32 v14 l-70 -32z", 0.35)}''')

ICONS["sprint"] = svg(f'''
<path d="M18 120 h50 M10 156 h44 M26 192 h30" stroke="#ffffff" stroke-width="12" opacity="0.95"/>
<path d="M84 92 q10 -30 40 -26 l24 4 q8 30 30 44 l40 22 q20 12 16 36 l-4 14 h-150 q-12 0 -10 -14z" fill="#ff5a5f"/>
<path d="M76 180 h158 v18 q0 12 -12 12 h-140 q-10 0 -10 -10z" fill="#ffffff"/>
<path d="M120 96 l18 12 M132 82 l18 12" stroke-width="8"/>
{hl("M98 100 q10 -20 30 -20 l10 2 q-24 6 -32 26z", 0.5)}''')

ICONS["beg"] = svg(f'''
<path d="M66 92 h124 l-12 132 q-2 12 -14 12 h-72 q-12 0 -14 -12z" fill="#b9c4cf"/>
<ellipse cx="128" cy="92" rx="62" ry="18" fill="#dfe6ee"/>
<path d="M76 140 h104 M80 186 h96" stroke="#8f9aa6" stroke-width="8" fill="none"/>
<circle cx="104" cy="66" r="24" fill="#ffc531" stroke-width="8"/>
<circle cx="150" cy="52" r="24" fill="#ffd95c" stroke-width="8"/>
{hl("M80 104 h22 l-8 110 h-8z", 0.45)}''')

ICONS["hunger"] = svg(f'''
<path d="M150 150 l46 46" stroke-width="30"/>
<path d="M150 150 l46 46" stroke="#fff6e6" stroke-width="14"/>
<circle cx="204" cy="196" r="18" fill="#fff6e6" stroke-width="9"/>
<circle cx="188" cy="214" r="18" fill="#fff6e6" stroke-width="9"/>
<path d="M150 150 q-10 54 -70 50 q-56 -4 -52 -62 q4 -64 72 -88 q70 -22 76 30 q4 34 -26 70z" fill="#d9822b"/>
{hl("M60 110 q14 -40 56 -54 q-30 26 -40 64z", 0.4)}''')

ICONS["hygiene"] = svg(f'''
<path d="M128 26 q72 86 72 132 a72 72 0 0 1 -144 0 q0 -46 72 -132z" fill="#3fb4ff"/>
<path d="M96 150 a40 40 0 0 0 32 46" fill="none" stroke="#ffffff" stroke-width="12" opacity="0.85"/>
<circle cx="196" cy="64" r="16" fill="#bfe9ff" stroke-width="7"/>
<circle cx="214" cy="104" r="10" fill="#bfe9ff" stroke-width="6"/>''')

ICONS["star"] = svg(f'''
<path d="M128 22 l30 66 l72 8 l-54 48 l16 72 l-64 -38 l-64 38 l16 -72 l-54 -48 l72 -8z" fill="#ffcf3f"/>
{hl("M128 50 l20 46 l-20 -6 l-20 6z", 0.5)}''')

ICONS["drum"] = svg(f'''
<path d="M56 96 v108 q0 26 72 26 q72 0 72 -26 v-108" fill="#3d7bd9"/>
<ellipse cx="128" cy="96" rx="72" ry="24" fill="#e8eef5"/>
<path d="M56 140 q72 26 144 0" fill="none" stroke-width="8"/>
<path d="M150 70 l68 -48 M106 70 l-68 -48" stroke-width="16"/>
<path d="M150 70 l68 -48 M106 70 l-68 -48" stroke="#e8b36b" stroke-width="6"/>
{hl("M66 110 q8 50 4 86 q-10 -4 -10 -12 v-80z", 0.4)}''')

ICONS["wiper"] = svg(f'''
<path d="M120 120 l70 -90" stroke-width="26"/>
<path d="M120 120 l70 -90" stroke="#ffcf3f" stroke-width="12"/>
<path d="M40 150 l120 -46 l14 30 l-120 46z" fill="#4a4f5a"/>
<path d="M30 176 l140 -54 l8 20 l-140 54z" fill="#2fbf71"/>
<path d="M60 210 q10 18 0 30 M100 196 q10 18 0 30" stroke="#3fb4ff" stroke-width="9" fill="none"/>''')

ICONS["sign"] = svg(f'''
<path d="M128 150 v84" stroke-width="22"/>
<path d="M128 150 v84" stroke="#a8743c" stroke-width="10"/>
<path d="M30 54 l196 -10 l-6 112 l-188 10z" fill="#d9a766"/>
<path d="M60 92 h120 M64 124 h80" stroke="#5a3a20" stroke-width="12"/>
{hl("M44 64 l170 -8 l-2 12 l-168 8z", 0.4)}''')

ICONS["shard"] = svg(f'''
<path d="M128 20 l70 70 l-70 146 l-70 -146z" fill="#a866ff"/>
<path d="M58 90 h140 M128 20 l-26 70 l26 146 l26 -146z" fill="none" stroke-width="7"/>
{hl("M128 34 l-20 52 h-38z", 0.5)}''')

ICONS["ticket"] = svg(f'''
<path d="M24 76 h208 v36 a20 20 0 0 0 0 40 v36 h-208 v-36 a20 20 0 0 0 0 -40z" fill="#ff7a59" transform="rotate(-10 128 128)"/>
<path d="M92 70 v120" stroke-dasharray="12 12" stroke-width="7" transform="rotate(-10 128 128)"/>
<text x="150" y="146" text-anchor="middle" font-family="Arial Black, Arial" font-size="46" font-weight="900" fill="#fff3d6" stroke-width="5" transform="rotate(-10 128 128)">GO</text>''')

ICONS["doorin"] = svg(f'''
<rect x="104" y="30" width="116" height="200" rx="8" fill="#8a5a3a"/>
<rect x="122" y="50" width="80" height="70" rx="6" fill="#7fd0ff" stroke-width="8"/>
<circle cx="200" cy="140" r="9" fill="#ffcf3f" stroke-width="6"/>
<path d="M20 140 h76 M66 108 l32 32 l-32 32" fill="none" stroke-width="30"/>
<path d="M20 140 h76 M66 108 l32 32 l-32 32" fill="none" stroke="#2fbf71" stroke-width="14"/>''')

ICONS["doorout"] = svg(f'''
<rect x="36" y="30" width="116" height="200" rx="8" fill="#8a5a3a"/>
<rect x="54" y="50" width="80" height="70" rx="6" fill="#7fd0ff" stroke-width="8"/>
<circle cx="56" cy="140" r="9" fill="#ffcf3f" stroke-width="6"/>
<path d="M150 140 h86 M206 108 l32 32 l-32 32" fill="none" stroke-width="30"/>
<path d="M150 140 h86 M206 108 l32 32 l-32 32" fill="none" stroke="#ffb31a" stroke-width="14"/>''')

ICONS["crown"] = svg(f'''
<path d="M32 196 l-8 -112 l56 44 l48 -84 l48 84 l56 -44 l-8 112z" fill="#ffcf3f"/>
<rect x="32" y="192" width="192" height="34" rx="8" fill="#f0a91c"/>
<circle cx="128" cy="150" r="16" fill="#ff4d6d" stroke-width="7"/>
{hl("M50 104 l30 26 l-2 50 h-20z", 0.4)}''')

ICONS["close"] = svg(f'''
<rect x="28" y="28" width="200" height="200" rx="40" fill="#ff5a5f"/>
<path d="M88 88 l80 80 M168 88 l-80 80" stroke="#fff" stroke-width="26"/>''')

ICONS["odds"] = svg(f'''
<rect x="40" y="40" width="176" height="176" rx="34" fill="#ffffff"/>
<circle cx="88" cy="88" r="16" fill="{O}" stroke="none"/><circle cx="168" cy="88" r="16" fill="{O}" stroke="none"/>
<circle cx="128" cy="128" r="16" fill="{O}" stroke="none"/>
<circle cx="88" cy="168" r="16" fill="{O}" stroke="none"/><circle cx="168" cy="168" r="16" fill="{O}" stroke="none"/>''')

os.makedirs(OUT, exist_ok=True)
ICONS["trade"] = svg(f'''
<path d="M40 96 h118 v-34 l62 52 l-62 52 v-34 h-118z" fill="#4cc274"/>
<path d="M216 172 h-118 v-34 l-62 52 l62 52 v-34 h118z" fill="#ffb02e"/>
{hl("M50 102 h112 v-24 l12 10 v8 h-124z", 0.4)}
{hl("M206 178 h-112 v-24 l-12 10 v8 h124z", 0.35)}''')

for name, data in ICONS.items():
    with open(os.path.join(OUT, name + ".svg"), "w", encoding="utf-8") as f:
        f.write(data)
print(" ".join(ICONS))
