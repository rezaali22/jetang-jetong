"""Generates the six "Now Loading" background SVGs for Jetang Jetong.

Each is 1920x1080, in the logo's palette with thick ink outlines. The subject
sits left of centre on a burst of rays; the top-right and the bottom stay
quieter so "Now" / "Loading" text can be laid over them in the game.
No text is baked in.

Usage (from the project root):
    python3 tools/asset-pipeline/make_loading_backgrounds.py [out_dir]
Default out_dir: assets/images/loading
"""

import math
import os
import random
import sys

W, H = 1920, 1080

INK = "#1d1640"
NAVY = "#2a1e5c"
DUSK = "#3b2c7a"
RED = "#ff5040"
YEL = "#fdc93f"
ORANGE = "#ff9a3c"
TEAL = "#30c5b5"
WHITE = "#ffffff"
SKIN = "#f4b98c"
SKIN2 = "#c98a5e"
BROWN = "#8b5a2b"
GREY = "#9aa0b4"
BLUE = "#3d7de0"
GREEN = "#5bb04b"

OUT = f'stroke="{INK}" stroke-width="10" stroke-linejoin="round" stroke-linecap="round"'
THIN = f'stroke="{INK}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"'


def svg(body: str) -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">\n'
        f"{body}\n</svg>\n"
    )


def rect_bg(color: str) -> str:
    return f'<rect width="{W}" height="{H}" fill="{color}"/>'


def rays(cx: float, cy: float, n: int, c1: str, c2: str, r: float = 3000) -> str:
    """Alternating wedges radiating from (cx, cy)."""
    out = [f'<rect width="{W}" height="{H}" fill="{c1}"/>']
    step = 2 * math.pi / n
    for i in range(0, n, 2):
        a0, a1 = i * step, (i + 1) * step
        p = [(cx, cy), (cx + r * math.cos(a0), cy + r * math.sin(a0)), (cx + r * math.cos(a1), cy + r * math.sin(a1))]
        out.append(f'<polygon points="{pts(p)}" fill="{c2}"/>')
    return "\n".join(out)


def burst(cx: float, cy: float, r_out: float, r_in: float, n: int, fill: str, rot: float = 0.0, stroke: bool = True) -> str:
    """Comic star burst, like the logo's."""
    p = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = rot + math.pi * i / n
        p.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    s = OUT if stroke else ""
    return f'<polygon points="{pts(p)}" fill="{fill}" {s}/>'


def pts(p) -> str:
    return " ".join(f"{x:.1f},{y:.1f}" for x, y in p)


def stars(seed: int, n: int, area=(0, 0, W, H), color: str = WHITE) -> str:
    rnd = random.Random(seed)
    out = []
    for _ in range(n):
        x = rnd.uniform(area[0], area[2])
        y = rnd.uniform(area[1], area[3])
        r = rnd.choice([3, 4, 5, 7])
        out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r}" fill="{color}" opacity="{rnd.uniform(0.5, 1):.2f}"/>')
    return "\n".join(out)


def kawung_defs(color: str, opacity: float) -> str:
    """Kawung batik motif as a repeating pattern: four petals around a dot."""
    return f"""<defs><pattern id="kawung" width="120" height="120" patternUnits="userSpaceOnUse">
<g fill="none" stroke="{color}" stroke-width="5" opacity="{opacity}">
<ellipse cx="60" cy="30" rx="16" ry="26"/><ellipse cx="60" cy="90" rx="16" ry="26"/>
<ellipse cx="30" cy="60" rx="26" ry="16"/><ellipse cx="90" cy="60" rx="26" ry="16"/>
</g><circle cx="60" cy="60" r="6" fill="{color}" opacity="{opacity}"/>
<circle cx="0" cy="0" r="6" fill="{color}" opacity="{opacity}"/><circle cx="120" cy="0" r="6" fill="{color}" opacity="{opacity}"/>
<circle cx="0" cy="120" r="6" fill="{color}" opacity="{opacity}"/><circle cx="120" cy="120" r="6" fill="{color}" opacity="{opacity}"/>
</pattern></defs>
<rect width="{W}" height="{H}" fill="url(#kawung)"/>"""


def bunting(y: float, n: int = 16, sag: float = 50) -> str:
    """Red-and-white Independence Day pennants on a sagging string."""
    out = [f'<path d="M -20 {y} Q {W/2} {y + sag * 2} {W + 20} {y}" fill="none" {THIN}/>']
    for i in range(n):
        t = (i + 0.5) / n
        x = -20 + t * (W + 40)
        yy = (1 - t) ** 2 * y + 2 * (1 - t) * t * (y + sag * 2) + t * t * y
        c = RED if i % 2 == 0 else WHITE
        out.append(f'<polygon points="{pts([(x - 42, yy), (x + 42, yy), (x, yy + 90)])}" fill="{c}" {THIN}/>')
    return "\n".join(out)


def eyes(cx: float, cy: float, r: float, look=(0.0, 0.0), angry: bool = False, scared: bool = False) -> str:
    """Two big cartoon eyes with pupils and bold brows."""
    out = []
    for side in (-1, 1):
        ex = cx + side * r * 0.36
        ey = cy - r * 0.12
        er = r * (0.30 if scared else 0.24)
        out.append(f'<ellipse cx="{ex:.1f}" cy="{ey:.1f}" rx="{er * 0.85:.1f}" ry="{er:.1f}" fill="{WHITE}" {THIN}/>')
        pr = er * (0.35 if scared else 0.5)
        out.append(f'<circle cx="{ex + look[0] * er * 0.4:.1f}" cy="{ey + look[1] * er * 0.4:.1f}" r="{pr:.1f}" fill="{INK}"/>')
        bx0, bx1 = ex - er * 0.9, ex + er * 0.9
        by = ey - er * 1.25
        if angry:
            inner_down = r * 0.12
            y0 = by + (inner_down if side == 1 else 0)
            y1 = by + (inner_down if side == -1 else 0)
        elif scared:
            y0 = by + (r * 0.08 if side == -1 else -r * 0.04)
            y1 = by + (r * 0.08 if side == 1 else -r * 0.04)
        else:
            y0 = y1 = by
        out.append(f'<path d="M {bx0:.1f} {y0:.1f} L {bx1:.1f} {y1:.1f}" stroke="{INK}" stroke-width="{r * 0.1:.1f}" stroke-linecap="round"/>')
    return "\n".join(out)


def lids(cx: float, cy: float, r: float, style: str) -> str:
    """Closed ("closed") or bored half-shut ("half") eyes, with flat brows."""
    out = []
    for side in (-1, 1):
        ex = cx + side * r * 0.36
        ey = cy - r * 0.12
        er = r * 0.24
        if style == "closed":
            out.append(f'<path d="M {ex - er} {ey} Q {ex} {ey + er * 0.7} {ex + er} {ey}" fill="none" stroke="{INK}" stroke-width="{r * 0.07:.1f}" stroke-linecap="round"/>')
        else:
            out.append(f'<ellipse cx="{ex:.1f}" cy="{ey:.1f}" rx="{er * 0.85:.1f}" ry="{er:.1f}" fill="{WHITE}" {THIN}/>')
            out.append(f'<circle cx="{ex:.1f}" cy="{ey + er * 0.35:.1f}" r="{er * 0.42:.1f}" fill="{INK}"/>')
            out.append(f'<path d="M {ex - er * 0.9:.1f} {ey:.1f} L {ex + er * 0.9:.1f} {ey:.1f} L {ex + er * 0.85:.1f} {ey - er:.1f} L {ex - er * 0.85:.1f} {ey - er:.1f} Z" fill="{INK}"/>')
        out.append(f'<path d="M {ex - er:.1f} {ey - er * 1.5:.1f} L {ex + er:.1f} {ey - er * 1.5:.1f}" stroke="{INK}" stroke-width="{r * 0.09:.1f}" stroke-linecap="round"/>')
    return "\n".join(out)


def limb(d: str, color: str, width: float) -> str:
    """A thick outlined arm or leg along path [d]."""
    return (f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{width + 18}" stroke-linecap="round" stroke-linejoin="round"/>'
            f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>')


def zzz(x: float, y: float, s: float = 1.0) -> str:
    out = []
    for k, (dx, dy, sc) in enumerate(((0, 0, 1.0), (60, -70, 0.75), (105, -125, 0.55))):
        w = 50 * s * sc
        x0, y0 = x + dx * s, y + dy * s
        out.append(f'<path d="M {x0} {y0} L {x0 + w} {y0} L {x0} {y0 + w} L {x0 + w} {y0 + w}" fill="none" stroke="{WHITE}" stroke-width="{12 * sc * s}" stroke-linejoin="round" stroke-linecap="round"/>')
    return "\n".join(out)


def question_mark(x: float, y: float, s: float, color: str = WHITE) -> str:
    return (f'<path d="M {x - 40 * s} {y - 40 * s} Q {x - 40 * s} {y - 100 * s} {x} {y - 100 * s} Q {x + 45 * s} {y - 100 * s} {x + 45 * s} {y - 55 * s} '
            f'Q {x + 45 * s} {y - 25 * s} {x} {y - 5 * s} L {x} {y + 25 * s}" fill="none" stroke="{INK}" stroke-width="{36 * s}" stroke-linecap="round" stroke-linejoin="round"/>'
            f'<path d="M {x - 40 * s} {y - 40 * s} Q {x - 40 * s} {y - 100 * s} {x} {y - 100 * s} Q {x + 45 * s} {y - 100 * s} {x + 45 * s} {y - 55 * s} '
            f'Q {x + 45 * s} {y - 25 * s} {x} {y - 5 * s} L {x} {y + 25 * s}" fill="none" stroke="{color}" stroke-width="{20 * s}" stroke-linecap="round" stroke-linejoin="round"/>'
            f'<circle cx="{x}" cy="{y + 70 * s}" r="{17 * s}" fill="{color}" stroke="{INK}" stroke-width="{8 * s}"/>')


def head(cx: float, cy: float, r: float, skin: str = SKIN, hair: str = INK, mouth: str = "open",
         look=(0.0, 0.0), angry=False, scared=False, hair_style: str = "spiky", eye_style: str = "open") -> str:
    out = []
    if hair_style == "spiky":
        hp = []
        for i in range(9):
            a = math.pi + math.pi * i / 8
            rr = r * (1.22 if i % 2 else 1.0)
            hp.append((cx + rr * math.cos(a), cy - r * 0.1 + rr * math.sin(a)))
        out.append(f'<polygon points="{pts(hp)}" fill="{hair}" {OUT}/>')
    elif hair_style == "bun":
        out.append(f'<circle cx="{cx}" cy="{cy - r * 1.05}" r="{r * 0.35}" fill="{hair}" {OUT}/>')
        out.append(f'<ellipse cx="{cx}" cy="{cy - r * 0.35}" rx="{r * 1.02}" ry="{r * 0.75}" fill="{hair}" {OUT}/>')
    elif hair_style == "peci":
        out.append(f'<rect x="{cx - r * 0.75}" y="{cy - r * 1.3}" width="{r * 1.5}" height="{r * 0.6}" rx="{r * 0.1}" fill="{INK}" {THIN}/>')
    out.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{skin}" {OUT}/>')
    if hair_style == "peci":
        out.append(f'<rect x="{cx - r * 0.78}" y="{cy - r * 1.32}" width="{r * 1.56}" height="{r * 0.62}" rx="{r * 0.1}" fill="{INK}" {THIN}/>')
    if eye_style == "open":
        out.append(eyes(cx, cy, r, look, angry, scared))
    else:
        out.append(lids(cx, cy, r, eye_style))
    my = cy + r * 0.45
    if mouth == "flat":
        out.append(f'<path d="M {cx - r * 0.25} {my} L {cx + r * 0.25} {my}" stroke="{INK}" stroke-width="{r * 0.08:.1f}" stroke-linecap="round"/>')
    if mouth == "snore":
        out.append(f'<ellipse cx="{cx}" cy="{my}" rx="{r * 0.2}" ry="{r * 0.28}" fill="{INK}"/>')
    if mouth == "open":
        out.append(f'<ellipse cx="{cx}" cy="{my}" rx="{r * 0.32}" ry="{r * 0.26}" fill="{RED}" {THIN}/>')
        out.append(f'<path d="M {cx - r * 0.24} {my - r * 0.12} L {cx + r * 0.24} {my - r * 0.12}" stroke="{WHITE}" stroke-width="{r * 0.08}" stroke-linecap="round"/>')
    elif mouth == "grin":
        out.append(f'<path d="M {cx - r * 0.45} {my - r * 0.1} Q {cx} {my + r * 0.45} {cx + r * 0.45} {my - r * 0.1} Z" fill="{WHITE}" {THIN}/>')
    elif mouth == "wobble":
        out.append(f'<path d="M {cx - r * 0.35} {my} q {r * 0.12} -{r * 0.12} {r * 0.23} 0 t {r * 0.23} 0 t {r * 0.23} 0" fill="none" {THIN}/>')
    return "\n".join(out)


def sweat(x: float, y: float, s: float = 1.0) -> str:
    return (f'<path d="M {x} {y} q {-18 * s} {30 * s} 0 {44 * s} q {18 * s} {-14 * s} 0 {-44 * s} Z" '
            f'fill="#bfe9ff" {THIN}/>')


def speed_lines(x0: float, y0: float, x1: float, y1: float, n: int, spread: float, seed: int, color: str = WHITE) -> str:
    rnd = random.Random(seed)
    dx, dy = x1 - x0, y1 - y0
    length = math.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    out = []
    for i in range(n):
        o = (i / max(1, n - 1) - 0.5) * spread
        k = rnd.uniform(0.0, 0.35)
        sx, sy = x0 + nx * o + dx * k, y0 + ny * o + dy * k
        ex, ey = x0 + nx * o + dx * rnd.uniform(0.6, 1.0), y0 + ny * o + dy * rnd.uniform(0.6, 1.0)
        out.append(f'<path d="M {sx:.0f} {sy:.0f} L {ex:.0f} {ey:.0f}" stroke="{color}" stroke-width="{rnd.choice([6, 9, 12])}" stroke-linecap="round" opacity="0.85"/>')
    return "\n".join(out)


# ---------------------------------------------------------------- scenes


def panjat_pinang() -> str:
    b = [rays(560, 320, 28, RED, ORANGE)]
    b.append(f'<circle cx="560" cy="320" r="300" fill="{YEL}" opacity="0.55"/>')
    b.append(bunting(40))
    # Prize hoop and prizes.
    b.append(f'<ellipse cx="560" cy="250" rx="300" ry="46" fill="none" stroke="{INK}" stroke-width="18"/>')
    b.append(f'<ellipse cx="560" cy="250" rx="300" ry="46" fill="none" stroke="{YEL}" stroke-width="8"/>')
    prizes = [
        (310, f'<path d="M 280 300 L 340 300 L 330 380 L 290 380 Z" fill="{TEAL}" {OUT}/><path d="M 285 300 Q 310 260 335 300" fill="none" {THIN}/>'),  # ember
        (420, f'<rect x="385" y="300" width="70" height="70" fill="{YEL}" {OUT}/><path d="M 420 300 L 420 370 M 385 335 L 455 335" stroke="{RED}" stroke-width="10"/>'),  # hadiah
        (700, f'<path d="M 660 300 L 740 300 L 730 350 L 670 350 Z" fill="{GREY}" {OUT}/><path d="M 650 305 L 670 305 M 730 305 L 750 305" {OUT}/>'),  # panci
        (810, f'<path d="M 790 300 L 830 300 L 838 400 L 782 400 Z" fill="{RED}" {OUT}/><circle cx="810" cy="320" r="8" fill="{WHITE}"/>'),  # baju
    ]
    for x, shape in prizes:
        b.append(f'<path d="M {x} 262 L {x} 300" {THIN}/>')
        b.append(shape)
    # Greasy pole.
    b.append(f'<rect x="520" y="230" width="80" height="900" fill="{BROWN}" {OUT}/>')
    for y in range(280, 1080, 90):
        b.append(f'<path d="M 538 {y} q 8 30 0 60" stroke="{WHITE}" stroke-width="8" opacity="0.6" stroke-linecap="round" fill="none"/>')
    # Slip lines above the climber.
    b.append(speed_lines(470, 380, 470, 560, 4, 0, 1))
    for x in (450, 670):
        b.append(f'<path d="M {x} 400 L {x} 520" stroke="{WHITE}" stroke-width="10" stroke-linecap="round"/>')
    # Climber hugging the pole, sliding down.
    b.append(f'<ellipse cx="560" cy="760" rx="150" ry="130" fill="{RED}" {OUT}/>')
    b.append(f'<path d="M 470 810 Q 480 900 440 980" fill="none" stroke="{INK}" stroke-width="58" stroke-linecap="round"/>')
    b.append(f'<path d="M 470 810 Q 480 900 440 980" fill="none" stroke="{SKIN2}" stroke-width="40" stroke-linecap="round"/>')
    b.append(f'<path d="M 650 810 Q 640 900 690 980" fill="none" stroke="{INK}" stroke-width="58" stroke-linecap="round"/>')
    b.append(f'<path d="M 650 810 Q 640 900 690 980" fill="none" stroke="{SKIN2}" stroke-width="40" stroke-linecap="round"/>')
    b.append(head(560, 590, 120, skin=SKIN2, mouth="open", scared=True, look=(0, 1)))
    for sx in (-1, 1):
        b.append(f'<path d="M {560 + sx * 140} 700 Q {560 + sx * 60} 760 {560 + sx * 10} 720" fill="none" stroke="{INK}" stroke-width="56" stroke-linecap="round"/>')
        b.append(f'<path d="M {560 + sx * 140} 700 Q {560 + sx * 60} 760 {560 + sx * 10} 720" fill="none" stroke="{SKIN2}" stroke-width="38" stroke-linecap="round"/>')
    b.append(sweat(720, 520))
    b.append(sweat(400, 560, 0.8))
    # Oil splash at the bottom.
    b.append(f'<ellipse cx="560" cy="1060" rx="260" ry="50" fill="{INK}" opacity="0.6"/>')
    return svg("\n".join(b))


def bakso() -> str:
    b = [rays(620, 640, 30, TEAL, "#5ad8c9")]
    b.append(burst(620, 640, 470, 360, 16, YEL, rot=0.1))
    # Steam.
    for x in (470, 600, 730):
        b.append(f'<path d="M {x} 520 q -40 -60 0 -120 t 0 -120" fill="none" stroke="{WHITE}" stroke-width="18" stroke-linecap="round" opacity="0.8"/>')
    # Flying bakso with trails.
    flying = [(330, 300, 70, "angry"), (900, 250, 85, "grin"), (640, 150, 60, "scared")]
    for x, y, r, mood in flying:
        b.append(speed_lines(x, y + r * 2.6, x, y + r, 3, r * 1.2, x))
    for x, y, r, mood in flying:
        b.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#a77a52" {OUT}/>')
        b.append(f'<circle cx="{x - r * 0.35}" cy="{y - r * 0.35}" r="{r * 0.2}" fill="{WHITE}" opacity="0.5"/>')
        b.append(eyes(x, y, r, angry=(mood == "angry"), scared=(mood == "scared")))
        if mood == "grin":
            b.append(f'<path d="M {x - r * 0.4} {y + r * 0.3} Q {x} {y + r * 0.75} {x + r * 0.4} {y + r * 0.3} Z" fill="{WHITE}" {THIN}/>')
        elif mood == "angry":
            b.append(f'<path d="M {x - r * 0.3} {y + r * 0.55} Q {x} {y + r * 0.3} {x + r * 0.3} {y + r * 0.55}" fill="none" {THIN}/>')
        else:
            b.append(f'<ellipse cx="{x}" cy="{y + r * 0.45}" rx="{r * 0.18}" ry="{r * 0.22}" fill="{INK}"/>')
    # Mangkok ayam jago: white bowl, blue rim, red rooster.
    b.append(f'<path d="M 250 620 L 990 620 Q 960 940 620 960 Q 280 940 250 620 Z" fill="{WHITE}" {OUT}/>')
    b.append(f'<path d="M 270 660 L 970 660" stroke="{BLUE}" stroke-width="12"/>')
    b.append(f'<ellipse cx="620" cy="620" rx="370" ry="60" fill="#e8a64a" {OUT}/>')
    # Noodles over the rim.
    for x in range(330, 940, 60):
        b.append(f'<path d="M {x} 620 q 15 40 -5 80 q -15 30 5 60" fill="none" stroke="{YEL}" stroke-width="12" stroke-linecap="round"/>')
    for x, y in ((420, 610), (560, 600), (700, 615), (820, 605)):
        b.append(f'<circle cx="{x}" cy="{y}" r="44" fill="#a77a52" {THIN}/>')
    for x, y in ((480, 595), (760, 590), (640, 612)):
        b.append(f'<rect x="{x}" y="{y}" width="22" height="12" rx="4" fill="{GREEN}" {THIN}/>')
    # Rooster on the bowl.
    b.append(f'<ellipse cx="620" cy="800" rx="95" ry="65" fill="{RED}" {THIN}/>')
    b.append(f'<circle cx="700" cy="740" r="38" fill="{RED}" {THIN}/>')
    b.append(f'<path d="M 680 705 l 10 -30 l 12 24 l 12 -26 l 8 32 Z" fill="{RED}" {THIN}/>')
    b.append(f'<polygon points="735,740 765,752 735,762" fill="{YEL}" {THIN}/>')
    b.append(f'<path d="M 530 790 q -60 -80 -20 -130 q 10 60 40 80" fill="{INK}" {THIN}/>')
    b.append(f'<path d="M 520 820 q -50 -30 -40 -100" fill="none" stroke="{GREEN}" stroke-width="14" stroke-linecap="round"/>')
    b.append(f'<path d="M 600 860 L 590 900 M 640 860 L 650 900" {THIN}/>')
    b.append(f'<circle cx="708" cy="735" r="6" fill="{INK}"/>')
    # Chopsticks.
    b.append(f'<path d="M 900 420 L 1080 230" stroke="{INK}" stroke-width="26" stroke-linecap="round"/>')
    b.append(f'<path d="M 900 420 L 1080 230" stroke="#d9a066" stroke-width="14" stroke-linecap="round"/>')
    b.append(f'<path d="M 930 450 L 1120 280" stroke="{INK}" stroke-width="26" stroke-linecap="round"/>')
    b.append(f'<path d="M 930 450 L 1120 280" stroke="#d9a066" stroke-width="14" stroke-linecap="round"/>')
    return svg("\n".join(b))


def kucing_oren() -> str:
    b = [rect_bg(NAVY), kawung_defs(DUSK, 0.6), stars(3, 70)]
    # Moon, right of centre.
    b.append(f'<circle cx="1480" cy="600" r="170" fill="{YEL}" {OUT}/>')
    for x, y, r in ((1420, 560, 30), (1530, 650, 22), (1500, 520, 14), (1440, 680, 18)):
        b.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#e0ad2e"/>')
    # Tiled rooftops (genteng).
    for i, (x, y, w) in enumerate(((-60, 800, 640), (420, 880, 620), (980, 940, 700))):
        b.append(f'<polygon points="{pts([(x, H), (x, y + 60), (x + w * 0.5, y - 80), (x + w, y + 60), (x + w, H)])}" fill="#b5532e" {OUT}/>')
        for k in range(1, 6):
            yy = y - 80 + k * 34
            half = (yy - (y - 80)) / 140 * w * 0.5
            b.append(f'<path d="M {x + w * 0.5 - half:.0f} {yy:.0f} L {x + w * 0.5 + half:.0f} {yy:.0f}" stroke="{INK}" stroke-width="5" opacity="0.6"/>')
    # Leap trail.
    b.append(speed_lines(120, 900, 520, 560, 6, 220, 7))
    b.append(burst(820, 470, 420, 300, 14, ORANGE, rot=0.2))
    # Cat, leaping up-right.
    cat = []
    cat.append(f'<path d="M 520 640 Q 380 700 330 600 Q 300 540 360 520" fill="none" stroke="{INK}" stroke-width="56" stroke-linecap="round"/>')
    cat.append(f'<path d="M 520 640 Q 380 700 330 600 Q 300 540 360 520" fill="none" stroke="#f58a2e" stroke-width="38" stroke-linecap="round"/>')
    cat.append(f'<ellipse cx="700" cy="560" rx="230" ry="125" fill="#f58a2e" {OUT} transform="rotate(-24 700 560)"/>')
    for k in range(3):
        cat.append(f'<path d="M {640 + k * 60} {500 - k * 26} q 20 50 0 110" fill="none" stroke="#c95f12" stroke-width="16" stroke-linecap="round"/>')
    for x0, y0, x1, y1 in ((560, 660, 470, 790), (620, 650, 560, 800), (840, 520, 990, 470), (860, 570, 1000, 560)):
        cat.append(f'<path d="M {x0} {y0} L {x1} {y1}" stroke="{INK}" stroke-width="54" stroke-linecap="round"/>')
        cat.append(f'<path d="M {x0} {y0} L {x1} {y1}" stroke="#f58a2e" stroke-width="36" stroke-linecap="round"/>')
    # Head.
    cat.append(f'<polygon points="900,330 930,230 990,320" fill="#f58a2e" {OUT}/>')
    cat.append(f'<polygon points="1010,320 1080,250 1080,350" fill="#f58a2e" {OUT}/>')
    cat.append(f'<circle cx="990" cy="400" r="110" fill="#f58a2e" {OUT}/>')
    cat.append(f'<path d="M 960 300 q 10 30 0 60 M 1000 296 q 10 30 0 60" stroke="#c95f12" stroke-width="12" fill="none" stroke-linecap="round"/>')
    cat.append(eyes(995, 395, 110, look=(0.6, -0.2), angry=True))
    # Dried fish in mouth.
    cat.append(f'<path d="M 950 460 L 1150 500 L 1200 460 L 1200 540 L 1150 510 L 940 490 Z" fill="{GREY}" {OUT}/>')
    cat.append(f'<circle cx="975" cy="472" r="6" fill="{INK}"/>')
    for k in range(4):
        cat.append(f'<path d="M {1000 + k * 35} 480 l 10 20" stroke="{INK}" stroke-width="5"/>')
    cat.append(f'<path d="M 900 430 L 830 420 M 900 445 L 835 455 M 1080 430 L 1130 410" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>')
    b.extend(cat)
    return svg("\n".join(b))


def ondel_ondel() -> str:
    b = [rays(640, 460, 32, YEL, ORANGE)]
    # Monas silhouette behind.
    b.append(f'<g opacity="0.35"><polygon points="1050,1080 1050,900 1250,900 1250,1080" fill="{RED}"/>'
             f'<polygon points="1130,900 1140,330 1160,330 1170,900" fill="{RED}"/>'
             f'<path d="M 1150 330 q -30 -50 0 -110 q 30 60 0 110 Z" fill="{RED}"/></g>')
    # Sway arcs.
    for sx in (-1, 1):
        b.append(f'<path d="M {640 + sx * 360} 560 q {sx * 60} 120 0 240" fill="none" stroke="{WHITE}" stroke-width="14" stroke-linecap="round"/>')
        b.append(f'<path d="M {640 + sx * 420} 520 q {sx * 80} 160 0 320" fill="none" stroke="{WHITE}" stroke-width="10" stroke-linecap="round" opacity="0.7"/>')
    # Body: tall draped cloth with batik dots and a sash.
    b.append(f'<path d="M 470 560 L 810 560 L 900 1100 L 380 1100 Z" fill="{TEAL}" {OUT}/>')
    for y in range(640, 1080, 70):
        for x in range(430, 860, 70):
            xx = x + (35 if (y // 70) % 2 else 0)
            b.append(f'<circle cx="{xx}" cy="{y}" r="10" fill="{WHITE}" opacity="0.7"/>')
    b.append(f'<path d="M 470 580 L 850 1000 L 790 1040 L 440 640 Z" fill="{RED}" {OUT}/>')
    # Headdress: kembang kelapa sticks with coloured tufts.
    tufts = [RED, YEL, WHITE, TEAL, ORANGE]
    for i in range(15):
        a = math.pi + math.pi * (i + 0.5) / 15
        x1 = 640 + 330 * math.cos(a)
        y1 = 260 + 300 * math.sin(a)
        b.append(f'<path d="M 640 260 L {x1:.0f} {y1:.0f}" stroke="{INK}" stroke-width="8"/>')
        b.append(burst(x1, y1, 36, 18, 6, tufts[i % len(tufts)], rot=i * 0.4))
    # Crown band.
    b.append(f'<rect x="440" y="200" width="400" height="80" rx="20" fill="{YEL}" {OUT}/>')
    for x in range(460, 830, 40):
        b.append(f'<polygon points="{x},270 {x + 20},215 {x + 40},270" fill="{RED}" stroke="{INK}" stroke-width="4"/>')
    # Big red face.
    b.append(f'<ellipse cx="640" cy="420" rx="210" ry="190" fill="{RED}" {OUT}/>')
    b.append(eyes(640, 420, 210, angry=False))
    # Moustache and grin.
    b.append(f'<path d="M 640 480 q -60 -30 -140 10 q 40 40 140 0 q 100 40 140 0 q -80 -40 -140 -10 Z" fill="{INK}"/>')
    b.append(f'<path d="M 540 520 Q 640 610 740 520 Z" fill="{WHITE}" {THIN}/>')
    for x in range(570, 720, 30):
        b.append(f'<path d="M {x} 524 L {x} 556" stroke="{INK}" stroke-width="4"/>')
    b.append(f'<ellipse cx="640" cy="455" rx="24" ry="18" fill="#c93b2e"/>')
    return svg("\n".join(b))


def motor_muatan() -> str:
    b = [rays(650, 520, 28, RED, "#ff7560")]
    # Road.
    b.append(f'<rect x="0" y="900" width="{W}" height="180" fill="#4b4f63" {OUT}/>')
    for x in range(-40, W, 220):
        b.append(f'<rect x="{x}" y="980" width="120" height="18" fill="{WHITE}"/>')
    b.append(speed_lines(80, 700, 300, 700, 7, 360, 11))
    # Cargo tower, tilted to look like it is about to topple.
    c = ['<g transform="rotate(-7 600 880)">']
    c.append(f'<rect x="430" y="700" width="260" height="170" fill="#c98f4a" {OUT}/>')
    c.append(f'<path d="M 430 785 L 690 785 M 560 700 L 560 870" stroke="#e6c27a" stroke-width="14"/>')
    c.append(f'<rect x="450" y="560" width="210" height="140" fill="#d9a35a" {OUT}/>')
    c.append(f'<path d="M 555 560 L 555 700" stroke="#e6c27a" stroke-width="14"/>')
    c.append(f'<rect x="470" y="380" width="160" height="180" rx="30" fill="#7fc6f2" {OUT}/>')  # galon
    c.append(f'<rect x="525" y="345" width="50" height="40" fill="#7fc6f2" {OUT}/>')
    c.append(f'<path d="M 490 430 L 610 430 M 490 500 L 610 500" stroke="{WHITE}" stroke-width="10" opacity="0.7"/>')
    c.append(f'<rect x="380" y="270" width="340" height="80" rx="40" fill="{WHITE}" {OUT}/>')  # kasur gulung
    for x in range(410, 700, 40):
        c.append(f'<path d="M {x} 276 L {x} 344" stroke="{RED}" stroke-width="12"/>')
    # Chicken on top.
    c.append(f'<ellipse cx="560" cy="215" rx="75" ry="55" fill="{WHITE}" {OUT}/>')
    c.append(f'<circle cx="620" cy="160" r="38" fill="{WHITE}" {OUT}/>')
    c.append(f'<path d="M 600 125 l 8 -26 l 12 22 l 12 -24 l 6 30 Z" fill="{RED}" {THIN}/>')
    c.append(f'<polygon points="652,158 684,168 652,178" fill="{YEL}" {THIN}/>')
    c.append(eyes(622, 158, 40, scared=True))
    c.append("</g>")
    b.extend(c)
    # Scooter.
    for x in (360, 900):
        b.append(f'<circle cx="{x}" cy="880" r="95" fill="{INK}"/><circle cx="{x}" cy="880" r="45" fill="{GREY}" {THIN}/>')
    b.append(f'<path d="M 300 820 Q 300 700 460 700 L 760 700 Q 820 700 850 760 L 960 820 L 960 860 L 300 860 Z" fill="{TEAL}" {OUT}/>')
    b.append(f'<path d="M 840 760 L 900 520 L 980 520" fill="none" stroke="{INK}" stroke-width="22" stroke-linecap="round"/>')
    b.append(f'<ellipse cx="985" cy="620" rx="40" ry="34" fill="{YEL}" {OUT}/>')
    # Rider.
    b.append(f'<path d="M 720 700 L 740 520" stroke="{INK}" stroke-width="120" stroke-linecap="round"/>')
    b.append(f'<path d="M 720 700 L 740 520" stroke="{BLUE}" stroke-width="100" stroke-linecap="round"/>')
    b.append(f'<path d="M 760 560 L 900 525" stroke="{INK}" stroke-width="52" stroke-linecap="round"/>')
    b.append(f'<path d="M 760 560 L 900 525" stroke="{SKIN}" stroke-width="34" stroke-linecap="round"/>')
    b.append(head(770, 410, 100, mouth="grin", look=(0.8, 0), hair_style="none"))
    b.append(f'<path d="M 662 400 Q 680 270 790 280 Q 890 290 880 400 Z" fill="{RED}" {OUT}/>')
    b.append(sweat(880, 330, 0.8))
    return svg("\n".join(b))


def angkot() -> str:
    b = [rays(660, 560, 30, NAVY, DUSK)]
    b.append(burst(660, 560, 560, 420, 18, TEAL, rot=0.05))
    b.append(f'<rect x="0" y="930" width="{W}" height="150" fill="#4b4f63" {OUT}/>')
    # Dust cloud behind.
    for x, y, r in ((90, 860, 70), (160, 820, 90), (60, 780, 60)):
        b.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#d9d2c3" {THIN}/>')
    # Angkot body.
    b.append(f'<path d="M 200 900 L 200 470 Q 200 420 250 420 L 920 420 Q 1010 420 1040 520 L 1090 700 L 1090 900 Z" fill="#2fb7e0" {OUT}/>')
    b.append(f'<rect x="200" y="760" width="890" height="40" fill="{YEL}" stroke="{INK}" stroke-width="6"/>')
    # Roof cargo.
    b.append(f'<rect x="300" y="340" width="300" height="80" rx="20" fill="#c9b38a" {OUT}/>')
    b.append(f'<rect x="620" y="360" width="200" height="60" rx="16" fill="{RED}" {OUT}/>')
    b.append(f'<path d="M 280 380 L 840 380" stroke="{INK}" stroke-width="8"/>')
    # Windows packed with faces.
    for x0 in (240, 470, 700):
        b.append(f'<rect x="{x0}" y="470" width="200" height="200" rx="16" fill="#bfe9ff" {OUT}/>')
    faces = [(290, 560, 52, SKIN, "open", "spiky"), (390, 600, 46, SKIN2, "grin", "bun"),
             (520, 545, 50, SKIN2, "wobble", "peci"), (610, 610, 44, SKIN, "open", "spiky"),
             (750, 560, 52, SKIN, "grin", "bun"), (850, 610, 44, SKIN2, "open", "spiky")]
    for x, y, r, skin, mouth, hair in faces:
        b.append(head(x, y, r, skin=skin, mouth=mouth, hair_style=hair, scared=(mouth == "open")))
    # Front window and driver.
    b.append(f'<path d="M 930 470 L 1000 470 L 1040 640 L 930 640 Z" fill="#bfe9ff" {OUT}/>')
    # Arms sticking out of windows.
    for x0, y0, x1, y1 in ((330, 650, 300, 760), (790, 650, 830, 760)):
        b.append(f'<path d="M {x0} {y0} L {x1} {y1}" stroke="{INK}" stroke-width="42" stroke-linecap="round"/>')
        b.append(f'<path d="M {x0} {y0} L {x1} {y1}" stroke="{SKIN}" stroke-width="26" stroke-linecap="round"/>')
    # Kenek hanging off the back door, shouting.
    b.append(f'<path d="M 200 520 L 120 560" stroke="{INK}" stroke-width="40" stroke-linecap="round"/>')
    b.append(f'<path d="M 200 520 L 120 560" stroke="{SKIN2}" stroke-width="24" stroke-linecap="round"/>')
    b.append(f'<path d="M 120 620 L 140 800" stroke="{INK}" stroke-width="100" stroke-linecap="round"/>')
    b.append(f'<path d="M 120 620 L 140 800" stroke="{YEL}" stroke-width="80" stroke-linecap="round"/>')
    b.append(f'<path d="M 120 800 L 40 880 M 150 800 L 200 900" stroke="{INK}" stroke-width="34" stroke-linecap="round"/>')
    b.append(head(110, 540, 70, skin=SKIN2, mouth="open", hair_style="spiky", look=(-0.8, 0)))
    for k in range(3):
        b.append(f'<path d="M {20 - k * 6} {500 + k * 40} L {-10 - k * 6} {490 + k * 40}" stroke="{WHITE}" stroke-width="10" stroke-linecap="round"/>')
    # Wheels.
    for x in (370, 930):
        b.append(f'<circle cx="{x}" cy="910" r="90" fill="{INK}"/><circle cx="{x}" cy="910" r="42" fill="{GREY}" {THIN}/>')
    # Chicken poking out of the last window.
    b.append(f'<circle cx="440" cy="500" r="30" fill="{WHITE}" {THIN}/>')
    b.append(f'<path d="M 425 472 l 6 -20 l 10 18 l 8 -18 l 4 22 Z" fill="{RED}" {THIN}/>')
    b.append(f'<polygon points="466,498 488,506 466,514" fill="{YEL}" {THIN}/>')
    return svg("\n".join(b))


TILE = "#bfe9e4"
PINK = "#ff9fb2"
CREAM = "#f6e7c8"
WOOD = "#a0662f"


def mandi() -> str:
    """Says "otw" on the phone while still in the bathroom, shampoo on his head."""
    b = [rect_bg(TILE)]
    for x in range(0, W + 1, 120):
        b.append(f'<path d="M {x} 0 L {x} {H}" stroke="#8fd0c8" stroke-width="6"/>')
    for y in range(0, H + 1, 120):
        b.append(f'<path d="M 0 {y} L {W} {y}" stroke="#8fd0c8" stroke-width="6"/>')
    b.append(burst(620, 470, 430, 330, 14, YEL, rot=0.1))
    # Torso.
    b.append(f'<path d="M 420 1080 L 440 730 Q 460 650 620 650 Q 780 650 800 730 L 820 1080 Z" fill="{SKIN}" {OUT}/>')
    b.append(f'<path d="M 560 780 q 20 14 40 0 M 640 780 q 20 14 40 0" fill="none" {THIN}/>')
    # Arm up with the gayung, pouring over the head.
    b.append(limb("M 770 700 L 890 560 L 850 390", SKIN, 46))
    b.append(f'<path d="M 700 310 q 40 120 -20 210" fill="none" stroke="#7fc6f2" stroke-width="40" stroke-linecap="round" opacity="0.85"/>')
    b.append(f'<g transform="rotate(-35 820 350)"><rect x="740" y="300" width="150" height="110" rx="22" fill="{PINK}" {OUT}/>'
             f'<rect x="885" y="335" width="90" height="30" rx="14" fill="{PINK}" {OUT}/></g>')
    # Head with shampoo foam, singing.
    b.append(head(620, 500, 130, mouth="open", hair_style="none", eye_style="closed"))
    for x, y, r in ((520, 380, 50), (580, 345, 60), (660, 350, 55), (720, 390, 45), (620, 330, 40), (480, 420, 32)):
        b.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{WHITE}" {THIN}/>')
    for x, y in ((520, 560), (735, 470), (690, 590)):
        b.append(f'<path d="M {x} {y} q -14 24 0 34 q 14 -10 0 -34 Z" fill="#7fc6f2" {THIN}/>')
    # Other arm holding the phone close, chat bubbles on the screen.
    b.append(limb("M 470 700 L 340 650 L 380 540", SKIN, 46))
    b.append(f'<rect x="300" y="400" width="120" height="190" rx="18" fill="{INK}"/>')
    b.append(f'<rect x="312" y="418" width="96" height="150" rx="8" fill="{TEAL}"/>')
    b.append(f'<rect x="322" y="430" width="60" height="26" rx="12" fill="{WHITE}"/>')
    b.append(f'<rect x="340" y="470" width="58" height="26" rx="12" fill="{YEL}"/>')
    # Bak mandi in front, tiled, with soap and a toothbrush cup.
    b.append(f'<rect x="250" y="830" width="880" height="260" fill="#3d9be0" {OUT}/>')
    for x in range(250, 1130, 110):
        b.append(f'<path d="M {x} 830 L {x} 1080" stroke="#2a78b8" stroke-width="6"/>')
    b.append(f'<path d="M 250 955 L 1130 955" stroke="#2a78b8" stroke-width="6"/>')
    b.append(f'<rect x="240" y="805" width="900" height="40" rx="14" fill="#7fc6f2" {OUT}/>')
    b.append(f'<rect x="900" y="760" width="110" height="50" rx="20" fill="{YEL}" {THIN}/>')
    b.append(f'<rect x="1030" y="690" width="70" height="120" rx="10" fill="{RED}" {THIN}/>')
    b.append(f'<path d="M 1050 700 L 1040 610 M 1080 700 L 1095 620" stroke="{INK}" stroke-width="12" stroke-linecap="round"/>')
    for x, y, r in ((980, 600, 26), (1040, 520, 18), (930, 470, 14), (1180, 660, 22)):
        b.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="none" stroke="{WHITE}" stroke-width="7"/>')
    return svg("\n".join(b))


def angkot_ngetem() -> str:
    """Parked angkot waiting to fill up: driver asleep, kenek calling, one bored passenger."""
    b = [rays(660, 520, 30, YEL, ORANGE)]
    b.append(f'<circle cx="1650" cy="180" r="110" fill="{WHITE}" opacity="0.5"/>')
    b.append(f'<rect x="0" y="930" width="{W}" height="150" fill="#4b4f63" {OUT}/>')
    b.append(f'<rect x="0" y="905" width="{W}" height="30" fill="#bfbfbf" {THIN}/>')
    for x in (1200, 1500):
        b.append(f'<path d="M {x} 880 q 20 -40 0 -80 t 0 -80" fill="none" stroke="{WHITE}" stroke-width="10" stroke-linecap="round" opacity="0.7"/>')
    # Body.
    b.append(f'<path d="M 260 900 L 260 470 Q 260 420 310 420 L 960 420 Q 1050 420 1080 520 L 1130 700 L 1130 900 Z" fill="#2fb7e0" {OUT}/>')
    b.append(f'<rect x="260" y="760" width="870" height="40" fill="{YEL}" stroke="{INK}" stroke-width="6"/>')
    for x0 in (300, 520, 740):
        b.append(f'<rect x="{x0}" y="470" width="190" height="200" rx="16" fill="#bfe9ff" {OUT}/>')
    # One bored passenger.
    b.append(head(615, 590, 58, skin=SKIN2, mouth="flat", hair_style="bun", eye_style="half"))
    # Driver asleep at the front window.
    b.append(f'<path d="M 970 470 L 1040 470 L 1080 640 L 970 640 Z" fill="#bfe9ff" {OUT}/>')
    b.append(head(1010, 560, 56, skin=SKIN, mouth="snore", hair_style="spiky", eye_style="closed"))
    b.append(zzz(1080, 420, 1.2))
    # Kenek outside the back, arm up, calling passengers.
    b.append(limb("M 180 640 L 110 540 L 120 440", SKIN2, 32))
    b.append(f'<path d="M 170 620 L 175 820" stroke="{INK}" stroke-width="110" stroke-linecap="round"/>')
    b.append(f'<path d="M 170 620 L 175 820" stroke="{RED}" stroke-width="90" stroke-linecap="round"/>')
    b.append(limb("M 150 830 L 140 920", "#3a3f8f", 40))
    b.append(limb("M 200 830 L 215 920", "#3a3f8f", 40))
    b.append(head(175, 530, 72, skin=SKIN2, mouth="open", hair_style="spiky", look=(-0.6, 0)))
    for k in range(3):
        b.append(f'<path d="M {80 - k * 10} {470 + k * 45} L {40 - k * 10} {455 + k * 45}" stroke="{WHITE}" stroke-width="12" stroke-linecap="round"/>')
    for x in (420, 980):
        b.append(f'<circle cx="{x}" cy="910" r="90" fill="{INK}"/><circle cx="{x}" cy="910" r="42" fill="{GREY}" {THIN}/>')
    return svg("\n".join(b))


def makeup() -> str:
    """Halfway through her make-up: one eyebrow drawn, one still missing."""
    b = [rect_bg(PINK)]
    for y in range(40, H, 120):
        for x in range(40, W, 120):
            b.append(f'<circle cx="{x + (60 if (y // 120) % 2 else 0)}" cy="{y}" r="10" fill="{WHITE}" opacity="0.5"/>')
    b.append(burst(600, 470, 420, 320, 14, YEL, rot=0.15))
    # Wall clock, already late.
    b.append(f'<circle cx="190" cy="180" r="100" fill="{WHITE}" {OUT}/>')
    b.append(f'<path d="M 190 180 L 190 110 M 190 180 L 245 205" stroke="{INK}" stroke-width="12" stroke-linecap="round"/>')
    # Mirror.
    b.append(f'<ellipse cx="1080" cy="430" rx="230" ry="300" fill="{YEL}" {OUT}/>')
    b.append(f'<ellipse cx="1080" cy="430" rx="190" ry="260" fill="#cdeff7" {THIN}/>')
    b.append(f'<path d="M 990 300 L 1060 230 M 1000 370 L 1110 260" stroke="{WHITE}" stroke-width="18" stroke-linecap="round"/>')
    # Long hair behind.
    b.append(f'<path d="M 440 520 Q 420 300 600 290 Q 780 300 760 520 L 790 830 L 410 830 Z" fill="{INK}" {OUT}/>')
    # Shoulders and blouse.
    b.append(f'<path d="M 400 1080 L 420 780 Q 450 700 600 700 Q 750 700 780 780 L 800 1080 Z" fill="{TEAL}" {OUT}/>')
    # Face: one brow drawn and lashes, the other side bare.
    b.append(f'<circle cx="600" cy="500" r="140" fill="{SKIN}" {OUT}/>')
    b.append(f'<path d="M 470 430 Q 520 330 650 360 Q 600 380 560 440 Z" fill="{INK}"/>')
    for side, done in ((-1, True), (1, False)):
        ex, ey = 600 + side * 52, 490
        b.append(f'<ellipse cx="{ex}" cy="{ey}" rx="28" ry="34" fill="{WHITE}" {THIN}/>')
        b.append(f'<circle cx="{ex + 10}" cy="{ey + 4}" r="14" fill="{INK}"/>')
        if done:
            b.append(f'<path d="M {ex - 34} {ey - 52} Q {ex} {ey - 76} {ex + 34} {ey - 56}" fill="none" stroke="{INK}" stroke-width="12" stroke-linecap="round"/>')
            for k in range(3):
                b.append(f'<path d="M {ex - 24 + k * 16} {ey - 30} l -6 -18" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>')
            b.append(f'<circle cx="{ex - 10}" cy="{ey + 60}" r="22" fill="{RED}" opacity="0.45"/>')
    b.append(f'<path d="M 560 580 Q 600 610 640 580 Q 600 600 560 580 Z" fill="{RED}" {THIN}/>')
    b.append(sweat(745, 420, 0.8))
    # Hand with the brush at the bare brow.
    b.append(limb("M 760 790 L 840 650 L 720 450", SKIN, 44))
    b.append(f'<path d="M 720 450 L 640 420" stroke="{INK}" stroke-width="22" stroke-linecap="round"/>')
    b.append(f'<path d="M 720 450 L 640 420" stroke="{RED}" stroke-width="10" stroke-linecap="round"/>')
    # Table full of make-up.
    b.append(f'<rect x="120" y="840" width="1240" height="260" fill="{WHITE}" {OUT}/>')
    b.append(f'<rect x="120" y="840" width="1240" height="40" fill="{CREAM}" {OUT}/>')
    items = [
        f'<rect x="200" y="740" width="40" height="100" rx="8" fill="{RED}" {THIN}/><rect x="205" y="710" width="30" height="35" rx="6" fill="{RED}" {THIN}/>',
        f'<ellipse cx="320" cy="820" rx="60" ry="22" fill="{YEL}" {THIN}/>',
        f'<rect x="860" y="700" width="70" height="140" rx="14" fill="{TEAL}" {THIN}/><rect x="880" y="670" width="30" height="34" fill="{INK}"/>',
        f'<rect x="960" y="740" width="80" height="100" rx="10" fill="{PINK}" {THIN}/>',
        f'<rect x="1060" y="760" width="70" height="80" rx="8" fill="{WHITE}" {THIN}/><path d="M 1075 760 L 1060 650 M 1095 760 L 1100 640 M 1115 760 L 1140 660" stroke="{INK}" stroke-width="10" stroke-linecap="round"/>',
        f'<rect x="1160" y="770" width="40" height="70" rx="6" fill="{ORANGE}" {THIN}/>',
        f'<rect x="1220" y="720" width="56" height="120" rx="18" fill="{BLUE}" {THIN}/>',
    ]
    b.extend(items)
    return svg("\n".join(b))


def jongkok() -> str:
    """Squatting by the road so long a cobweb grew and a snail overtook him."""
    b = [rays(600, 520, 28, ORANGE, YEL)]
    b.append(f'<rect x="0" y="880" width="{W}" height="200" fill="#bfbfbf" {OUT}/>')
    for x in range(0, W, 160):
        b.append(f'<path d="M {x} 880 L {x} 1080" stroke="{GREY}" stroke-width="6"/>')
    # Electricity pole with the cobweb.
    b.append(f'<rect x="170" y="0" width="70" height="880" fill="{GREY}" {OUT}/>')
    b.append(f'<rect x="120" y="120" width="170" height="30" fill="{GREY}" {THIN}/>')
    for k in range(5):
        b.append(f'<path d="M 240 {300 + k * 40} L {470 + k * 8} {420 + k * 12}" stroke="{WHITE}" stroke-width="4"/>')
    for k in range(4):
        b.append(f'<path d="M 240 {310 + k * 50} Q {320 + k * 40} {360 + k * 30} {360 + k * 30} {420 + k * 10}" fill="none" stroke="{WHITE}" stroke-width="3"/>')
    # Squatting, front view: knees up, arms over the knees.
    b.append(limb("M 470 900 L 440 720 L 590 830", "#3a3f8f", 60))
    b.append(limb("M 710 900 L 740 720 L 590 830", "#3a3f8f", 60))
    for x in (460, 720):
        b.append(f'<ellipse cx="{x}" cy="915" rx="60" ry="24" fill="{INK}"/>')
    b.append(f'<ellipse cx="590" cy="700" rx="125" ry="140" fill="{RED}" {OUT}/>')
    b.append(limb("M 500 640 L 430 710 L 470 800", SKIN2, 40))
    b.append(limb("M 680 640 L 750 710 L 720 800", SKIN2, 40))
    b.append(f'<rect x="690" y="770" width="60" height="100" rx="10" fill="{INK}"/>')
    b.append(head(590, 500, 115, skin=SKIN2, mouth="flat", hair_style="spiky", eye_style="half"))
    # Flies circling his head.
    for x, y in ((470, 330), (720, 360), (650, 300)):
        b.append(f'<circle cx="{x}" cy="{y}" r="10" fill="{INK}"/><ellipse cx="{x - 8}" cy="{y - 12}" rx="10" ry="6" fill="{WHITE}" opacity="0.8"/><ellipse cx="{x + 8}" cy="{y - 12}" rx="10" ry="6" fill="{WHITE}" opacity="0.8"/>')
    b.append(f'<path d="M 470 330 q 120 -80 250 30" fill="none" stroke="{INK}" stroke-width="4" stroke-dasharray="10 12"/>')
    # Snail passing him.
    b.append(f'<path d="M 860 900 L 1000 900 Q 1010 880 990 870 L 870 870 Z" fill="#d9a066" {THIN}/>')
    b.append(f'<circle cx="930" cy="840" r="45" fill="{ORANGE}" {OUT}/>')
    b.append(f'<path d="M 930 840 m -20 0 a 20 20 0 1 1 20 20" fill="none" {THIN}/>')
    b.append(f'<path d="M 995 870 L 1010 830 M 985 870 L 990 828" stroke="{INK}" stroke-width="6"/>')
    b.append(speed_lines(820, 885, 760, 885, 3, 30, 5, INK))
    return svg("\n".join(b))


def usir_kucing() -> str:
    """Bapak in singlet and sarung chasing off a cat using his plant pot as a toilet."""
    b = [rect_bg("#9fdcf0")]
    b.append(f'<rect x="0" y="560" width="{W}" height="320" fill="{WOOD}" {OUT}/>')
    for x in range(0, W, 100):
        b.append(f'<path d="M {x} 560 L {x} 880" stroke="{INK}" stroke-width="6"/>')
        b.append(f'<polygon points="{x},560 {x + 50},520 {x + 100},560" fill="{WOOD}" {THIN}/>')
    b.append(f'<rect x="0" y="880" width="{W}" height="200" fill="{GREEN}" {OUT}/>')
    b.append(burst(820, 620, 330, 250, 12, YEL, rot=0.2))
    # Pot with plant and the cat squatting in it.
    b.append(f'<path d="M 720 1000 L 1000 1000 L 1030 800 L 690 800 Z" fill="#c8693a" {OUT}/>')
    b.append(f'<rect x="670" y="770" width="380" height="50" rx="10" fill="#c8693a" {OUT}/>')
    for d in ("M 720 780 Q 640 640 700 560", "M 1000 780 Q 1080 650 1030 560"):
        b.append(f'<path d="{d}" fill="none" stroke="{GREEN}" stroke-width="22" stroke-linecap="round"/>')
    b.append(f'<path d="M 860 640 Q 950 500 980 560" fill="none" stroke="#f58a2e" stroke-width="44" stroke-linecap="round"/>')
    b.append(f'<path d="M 860 640 Q 950 500 980 560" fill="none" stroke="{INK}" stroke-width="10" stroke-linecap="round" opacity="0.4"/>')
    b.append(f'<ellipse cx="860" cy="720" rx="120" ry="85" fill="#f58a2e" {OUT}/>')
    b.append(f'<polygon points="750,600 765,540 800,590" fill="#f58a2e" {OUT}/>')
    b.append(f'<polygon points="830,590 870,545 870,610" fill="#f58a2e" {OUT}/>')
    b.append(f'<circle cx="810" cy="640" r="70" fill="#f58a2e" {OUT}/>')
    b.append(lids(810, 645, 70, "half"))
    b.append(f'<path d="M 790 690 L 830 690" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>')
    b.append(sweat(880, 590, 0.6))
    for x in (930, 980, 1030):
        b.append(f'<path d="M {x} 760 q -20 -30 0 -60 t 0 -60" fill="none" stroke="#7ab34a" stroke-width="10" stroke-linecap="round"/>')
    # Bapak: singlet, checked sarung, broom raised.
    b.append(f'<path d="M 300 1080 L 320 820 L 520 820 L 540 1080 Z" fill="{TEAL}" {OUT}/>')
    for x in range(330, 530, 40):
        b.append(f'<path d="M {x} 830 L {x + 6} 1080" stroke="{NAVY}" stroke-width="8"/>')
    for y in range(860, 1080, 50):
        b.append(f'<path d="M 320 {y} L 535 {y}" stroke="{NAVY}" stroke-width="8"/>')
    b.append(f'<path d="M 330 830 L 340 640 Q 350 590 420 590 Q 500 590 510 640 L 515 830 Z" fill="{WHITE}" {OUT}/>')
    b.append(limb("M 490 640 L 590 560 L 620 420", SKIN2, 42))
    b.append(f'<path d="M 620 430 L 700 260" stroke="{INK}" stroke-width="22" stroke-linecap="round"/>')
    b.append(f'<path d="M 620 430 L 700 260" stroke="{BROWN}" stroke-width="12" stroke-linecap="round"/>')
    for k in range(9):
        a = -1.9 + k * 0.12
        b.append(f'<path d="M 700 260 L {700 + 200 * math.cos(a):.0f} {260 + 200 * math.sin(a):.0f}" stroke="#d9a066" stroke-width="7" stroke-linecap="round"/>')
    b.append(limb("M 360 640 L 280 720 L 300 800", SKIN2, 42))
    b.append(head(420, 500, 110, skin=SKIN2, mouth="open", hair_style="peci", angry=True, look=(0.8, 0.2)))
    # Swing arcs behind the broom.
    for k, r in enumerate((260, 310)):
        b.append(f'<path d="M {620 - r * 0.2:.0f} {430 - r:.0f} A {r} {r} 0 0 1 {620 + r * 0.95:.0f} {430 - r * 0.3:.0f}" fill="none" stroke="{WHITE}" stroke-width="{12 - k * 4}" stroke-linecap="round"/>')
    return svg("\n".join(b))


def buka_pintu() -> str:
    """Husband ready to go, opening the door: "already ready?" """
    b = [rect_bg(CREAM), kawung_defs("#e0c99a", 0.8)]
    b.append(burst(620, 480, 420, 320, 14, YEL, rot=0.05))
    # Wall clock.
    b.append(f'<circle cx="1180" cy="180" r="90" fill="{WHITE}" {OUT}/>')
    b.append(f'<path d="M 1180 180 L 1180 120 M 1180 180 L 1230 160" stroke="{INK}" stroke-width="12" stroke-linecap="round"/>')
    # Doorway (dark room beyond) and the door swung inward.
    b.append(f'<rect x="360" y="100" width="480" height="980" fill="{WOOD}" {OUT}/>')
    b.append(f'<rect x="390" y="130" width="420" height="950" fill="{NAVY}" {OUT}/>')
    b.append(f'<polygon points="390,130 520,190 520,1020 390,1080" fill="#c98f4a" {OUT}/>')
    b.append(f'<circle cx="500" cy="620" r="14" fill="{YEL}" {THIN}/>')
    # Him leaning in: batik shirt, peci, keys up, checking the watch.
    b.append(f'<path d="M 560 1080 L 580 760 Q 610 680 720 680 Q 830 680 850 760 L 880 1080 Z" fill="{YEL}" {OUT}/>')
    for y in range(730, 1080, 60):
        for x in range(600, 860, 60):
            b.append(f'<path d="M {x} {y} l 18 18 l -18 18 l -18 -18 Z" fill="{BROWN}" opacity="0.7"/>')
    b.append(limb("M 820 730 L 920 640 L 960 520", SKIN, 42))
    b.append(f'<rect x="935" y="560" width="50" height="32" rx="8" fill="{INK}"/><rect x="943" y="566" width="34" height="20" rx="4" fill="{TEAL}"/>')
    b.append(limb("M 600 730 L 520 650 L 560 520", SKIN, 42))
    b.append(f'<circle cx="560" cy="470" r="36" fill="none" stroke="{INK}" stroke-width="18"/>')
    b.append(f'<circle cx="560" cy="470" r="36" fill="none" stroke="{YEL}" stroke-width="8"/>')
    b.append(f'<g transform="rotate(-20 560 430)"><rect x="545" y="350" width="26" height="80" rx="6" fill="{GREY}" {THIN}/>'
             f'<rect x="580" y="370" width="22" height="64" rx="6" fill="{GREY}" {THIN}/></g>')
    for k in range(3):
        b.append(f'<path d="M {480 - k * 14} {440 + k * 26} l -30 -8" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>')
    b.append(head(720, 520, 120, mouth="open", hair_style="peci", look=(-0.8, 0)))
    b.append(sweat(860, 440))
    b.append(question_mark(920, 260, 1.1))
    return svg("\n".join(b))


SCENES = [
    ("loading_01_mandi.svg", mandi),
    ("loading_02_angkot_ngetem.svg", angkot_ngetem),
    ("loading_03_makeup.svg", makeup),
    ("loading_04_jongkok.svg", jongkok),
    ("loading_05_usir_kucing.svg", usir_kucing),
    ("loading_06_buka_pintu.svg", buka_pintu),
]

# Earlier set, no longer used in the game; written only with --extra.
EXTRA_SCENES = [
    ("extra_panjat_pinang.svg", panjat_pinang),
    ("extra_bakso.svg", bakso),
    ("extra_kucing_oren.svg", kucing_oren),
    ("extra_ondel_ondel.svg", ondel_ondel),
    ("extra_motor_muatan.svg", motor_muatan),
    ("extra_angkot.svg", angkot),
]


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out_dir = args[0] if args else "assets/images/loading"
    os.makedirs(out_dir, exist_ok=True)
    scenes = SCENES + (EXTRA_SCENES if "--extra" in sys.argv else [])
    for name, fn in scenes:
        path = os.path.join(out_dir, name)
        with open(path, "w", encoding="utf-8") as f:
            f.write(fn())
        print("wrote", path)


if __name__ == "__main__":
    main()
