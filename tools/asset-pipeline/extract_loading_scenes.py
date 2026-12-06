"""Splits the clickable prototype's loading scenes into 2.5D layers.

Reads the prototype HTML (the "Prototipe Jetang Jetong" artifact's index.html)
and, for each <section data-s="LoadingN" data-l="ID">, walks the scene SVG:

- every animated group (class ld-spin, ld-bob, ld-swing, ld-fly, ld-flame,
  ld-rise, ...) becomes a layer node. Its static content is cut into SVG
  slices in document order; animated groups nested inside it become child
  nodes, so the flame rides the rocket and the bulbs ride the wheel.
- ld-far / ld-mid / ld-near become plain groups: in the game the 2.5D camera
  moves every layer by its depth, which replaces the prototype's side drift.
- static content between animated groups becomes SVG slices, each cropped to
  what it draws so small objects stay small textures.
- twinkles (ld-tw) and bokeh (ld-bk) become dot data the game draws itself,
  each dot with its own delay.
- ld-cab groups are dropped (the prototype hides them with display:none), and
  so is the prototype's pixel filter: the game pixelates in a shader, so moving
  layers stay sharp-edged pixels.

Writes assets/images/loading/scenes/sceneN/*.svg and
assets/data/loading_scenes/loading_scene_N.tres (read by LoadingScreen).
Slice bounds are measured by Godot itself (svg_bounds.gd), so Godot must be
on PATH or in $GODOT.

The parallax depth of each top-level layer comes from DEPTHS below (0 = the
sky, which never moves; 1 = the nearest layer). Tune them there, or in the
.tres afterwards.

Usage (from the project root):
    python3 tools/asset-pipeline/extract_loading_scenes.py PROTOTYPE_HTML
    python3 tools/asset-pipeline/extract_loading_scenes.py PROTOTYPE_HTML --list
"""

import copy
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

SVG_NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVG_NS)

MOVING = {"ld-spin", "ld-spinr", "ld-bob", "ld-swing", "ld-fly", "ld-flame",
          "ld-rise", "ld-rock", "ld-wave"}
DEPTH_GROUPS = {"ld-far", "ld-mid", "ld-near"}
DOTS = {"ld-tw": "twinkle", "ld-bk": "bokeh"}
HIDDEN = {"ld-cab"}

IMAGE_DIR = "assets/images/loading/scenes"
DATA_DIR = "assets/data/loading_scenes"
LAYER_SCRIPT = "res://src/loading/loading_layer.gd"
SCENE_SCRIPT = "res://src/loading/loading_scene.gd"
# Slices import at half size: the game shows them through a 4x pixel filter.
SVG_IMPORT_SCALE = 0.5
BOUNDS_PAD = 6.0

# Parallax depth per top-level layer, in order (see --list). Missing scenes
# fall back to depth_guess().
#
# Things that touch must share a depth or they drift apart: the swings and
# their frame, the carousel horses and the carousel, lanterns and the string.
DEPTHS = {
    # sky, stars, far wheel, tents, stalls, stall lamps, 3 lanterns,
    # string lights, their glow, bokeh
    1: [0.0, 0.04, 0.15, 0.32, 0.6, 0.6, 0.85, 0.85, 0.85, 0.85, 0.85, 1.2],
    # nebula, far/mid/near stars, planet, moon, asteroids, rocket, bokeh
    2: [0.0, 0.05, 0.12, 0.22, 0.3, 0.18, 0.75, 0.55, 1.2],
    # sky, sun, clouds, far hill, near hill, playground, 2 swings, sandbox,
    # 3 floating dots
    3: [0.0, 0.05, 0.18, 0.25, 0.4, 0.7, 0.7, 0.7, 0.85, 0.5, 0.5, 0.5],
    # sky, moon, skyline, wheel, coaster, ground and carousel base,
    # 4 horses, carousel roof, roof bulbs, 5 balloons, bokeh
    4: [0.0, 0.04, 0.15, 0.35, 0.45, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7,
        0.9, 0.9, 0.9, 0.9, 0.9, 1.2],
}


# ------------------------------------------------------------------ helpers

def local(tag):
    return tag.split("}")[-1]


def classes(el):
    return set((el.get("class") or "").split())


def style_map(el):
    out = {}
    for part in (el.get("style") or "").split(";"):
        if ":" in part:
            k, v = part.split(":", 1)
            out[k.strip()] = v.strip()
    return out


def seconds(text):
    text = (text or "0s").strip()
    return float(text[:-1]) if text.endswith("s") else float(text or 0)


def numbers(text):
    return [float(n) for n in re.findall(r"-?\d*\.?\d+(?:e-?\d+)?", text or "")]


# Affine as (a, b, c, d, e, f): x' = a x + c y + e, y' = b x + d y + f.
IDENTITY = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)


def mul(m, n):
    a, b, c, d, e, f = m
    A, B, C, D, E, F = n
    return (a * A + c * B, b * A + d * B, a * C + c * D, b * C + d * D,
            a * E + c * F + e, b * E + d * F + f)


def parse_transform(text):
    m = IDENTITY
    for name, args in re.findall(r"(\w+)\s*\(([^)]*)\)", text or ""):
        v = numbers(args)
        if name == "translate":
            t = (1, 0, 0, 1, v[0], v[1] if len(v) > 1 else 0)
        elif name == "scale":
            t = (v[0], 0, 0, v[1] if len(v) > 1 else v[0], 0, 0)
        elif name == "rotate":
            r = math.radians(v[0])
            t = (math.cos(r), math.sin(r), -math.sin(r), math.cos(r), 0, 0)
            if len(v) == 3:
                t = mul(mul((1, 0, 0, 1, v[1], v[2]), t), (1, 0, 0, 1, -v[1], -v[2]))
        elif name == "matrix":
            t = tuple(v[:6])
        else:
            raise ValueError(f"unsupported transform {name}")
        m = mul(m, t)
    return m


def apply(m, x, y):
    a, b, c, d, e, f = m
    return (a * x + c * y + e, b * x + d * y + f)


def chain_transform(chain):
    m = IDENTITY
    for w in chain:
        m = mul(m, parse_transform(w.get("transform")))
    return m


def chain_opacity(chain):
    o = 1.0
    for w in chain:
        o *= float(w.get("opacity", "1"))
    return o


def shell(el):
    """The element's start tag only: a wrapper for slices."""
    return ET.Element(el.tag, dict(el.attrib))


# --------------------------------------------------------------- the tree

class Node:
    """An animated (or depth) group and its ordered children."""

    def __init__(self, kind, el, chain):
        self.kind = kind[3:]  # "ld-spin" -> "spin"
        st = style_map(el)
        self.delay = seconds(st.get("animation-delay"))
        self.origin = numbers(st.get("transform-origin"))[:2] or None
        self.opacity = float(el.get("opacity", "1")) * chain_opacity(chain)
        self.parent_transform = chain_transform(chain)
        self.el = el
        self.children = []


class Slice:
    def __init__(self, items):
        self.items = items  # [(wrapper chain, element)]


class Dots:
    def __init__(self, kind):
        self.kind = kind
        self.dots = []  # [(chain, element)]


def has_special(el):
    return any(classes(d) & (MOVING | DEPTH_GROUPS | HIDDEN | DOTS.keys())
               for d in el.iter() if d is not el)


def collect(el, chain, out):
    """Flattens el's children into out: ('static'|'dot', chain, el) or Node."""
    for child in list(el):
        cls = classes(child)
        if cls & HIDDEN:
            continue
        kind = cls & (MOVING | DEPTH_GROUPS)
        if kind:
            node = Node(next(iter(kind)), child, chain)
            inner_wrap = shell(child)
            for k in ("class", "style", "opacity"):
                inner_wrap.attrib.pop(k, None)
            inner = []
            if local(child.tag) == "g":
                collect(child, [inner_wrap] if inner_wrap.attrib else [], inner)
            else:
                # An animated shape (the flame paths): it is its own content.
                leaf = copy.deepcopy(child)
                for k in ("class", "style", "opacity"):
                    leaf.attrib.pop(k, None)
                inner.append(("static", [], leaf))
            node.children = group(inner)
            out.append(node)
        elif cls & DOTS.keys():
            out.append(("dot", chain, child))
        elif local(child.tag) == "g" and has_special(child):
            collect(child, chain + [shell(child)], out)
        else:
            out.append(("static", chain, child))


def group(items):
    """Static runs become Slices; dots met inside a run follow that run."""
    out, run, dots = [], [], {}

    def flush():
        nonlocal run, dots
        if run:
            out.append(Slice(run))
        for kind in ("twinkle", "bokeh"):
            if kind in dots:
                out.append(dots[kind])
        run, dots = [], {}

    for it in items:
        if isinstance(it, Node):
            flush()
            out.append(it)
        elif it[0] == "dot":
            kind = DOTS[next(iter(classes(it[2]) & DOTS.keys()))]
            dots.setdefault(kind, Dots(kind)).dots.append((it[1], it[2]))
        else:
            run.append((it[1], it[2]))
    flush()
    return out


def parse_scene(svg_text):
    svg_text = re.sub(r"<svg ", f'<svg xmlns="{SVG_NS}" ', svg_text, count=1)
    root = ET.fromstring(svg_text)
    defs = root.find(f"{{{SVG_NS}}}defs")
    for f in [f for f in defs if local(f.tag) == "filter"]:
        defs.remove(f)
    items = []
    for c in root:
        if local(c.tag) == "defs":
            continue
        if c.get("filter"):
            wrap = shell(c)
            wrap.attrib.pop("filter")
            collect(c, [wrap] if wrap.attrib else [], items)
        else:
            items.append(("static", [], c))
    return ET.tostring(defs, encoding="unicode"), group(items)


def walk(nodes, level=0):
    for n in nodes:
        yield level, n
        if isinstance(n, Node):
            yield from walk(n.children, level + 1)


# ----------------------------------------------------------- serializing

def slice_body(sl):
    out, stack = [], []
    for chain, el in sl.items:
        common = 0
        while common < min(len(stack), len(chain)) and stack[common] is chain[common]:
            common += 1
        for w in reversed(stack[common:]):
            out.append(f"</{local(w.tag)}>")
        for w in chain[common:]:
            attrs = "".join(f' {k}="{v}"' for k, v in w.attrib.items())
            out.append(f"<{local(w.tag)}{attrs}>")
        stack = list(chain)
        out.append(ET.tostring(el, encoding="unicode"))
    for w in reversed(stack):
        out.append(f"</{local(w.tag)}>")
    return clean("".join(out))


def clean(text):
    return re.sub(r'\s+xmlns(:\w+)?="[^"]*"', "", text).replace("ns0:", "")


def svg_doc(defs, body, rect):
    x, y, w, h = rect
    return (f'<svg xmlns="{SVG_NS}" width="{w:g}" height="{h:g}" '
            f'viewBox="{x:g} {y:g} {w:g} {h:g}">{clean(defs)}{body}</svg>\n')


MEASURE_RECT = (-1280.0, -720.0, 3840.0, 2160.0)
MEASURE_SCALE = 0.5


def measure(svgs, godot):
    """Bounds of each SVG body in its own coordinates, measured by Godot."""
    tmp = tempfile.mkdtemp(prefix="jj_bounds_")
    try:
        paths = []
        for i, doc in enumerate(svgs):
            p = os.path.join(tmp, f"{i:03d}.svg")
            open(p, "w", encoding="utf-8").write(doc)
            paths.append(p)
        script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "svg_bounds.gd")
        res = subprocess.run(
            [godot, "--headless", "--path", os.getcwd(), "--script", script, "--",
             str(MEASURE_SCALE)] + paths,
            capture_output=True, text=True, check=True)
        line = [l for l in res.stdout.splitlines() if l.startswith("BOUNDS ")]
        if not line:
            sys.exit("svg_bounds.gd printed no bounds:\n" + res.stdout + res.stderr)
        rects = json.loads(line[-1][7:])
    finally:
        shutil.rmtree(tmp)
    mx, my = MEASURE_RECT[0], MEASURE_RECT[1]
    out = []
    for r in rects:
        if r[2] <= 0 or r[3] <= 0:
            out.append(None)
            continue
        out.append((math.floor(mx + r[0] / MEASURE_SCALE - BOUNDS_PAD),
                    math.floor(my + r[1] / MEASURE_SCALE - BOUNDS_PAD),
                    math.ceil(r[2] / MEASURE_SCALE + 2 * BOUNDS_PAD),
                    math.ceil(r[3] / MEASURE_SCALE + 2 * BOUNDS_PAD)))
    return out


def pivot_of(node, bounds_by_slice):
    """The node's transform-origin in its own coordinates."""
    if node.origin:
        return tuple(node.origin)
    # transform-box: fill-box -> a point of the drawn box.
    rects = [bounds_by_slice[id(c)] for _, c in walk(node.children)
             if isinstance(c, Slice) and bounds_by_slice.get(id(c))]
    if not rects:
        return (0.0, 0.0)
    x0 = min(r[0] for r in rects) + BOUNDS_PAD
    y0 = min(r[1] for r in rects) + BOUNDS_PAD
    x1 = max(r[0] + r[2] for r in rects) - BOUNDS_PAD
    y1 = max(r[1] + r[3] for r in rects) - BOUNDS_PAD
    fx, fy = {"flame": (0.5, 0.0), "rock": (0.5, 1.0)}.get(node.kind, (0.5, 0.5))
    return (x0 + (x1 - x0) * fx, y0 + (y1 - y0) * fy)


def depth_guess(top):
    out, d = [], 0.0
    for i, n in enumerate(top):
        kind = getattr(n, "kind", "")
        if kind == "far":
            d = 0.2
        elif kind == "mid":
            d = 0.4
        elif kind == "near":
            d = 0.9
        elif kind == "bokeh":
            out.append(1.15)
            continue
        elif isinstance(n, Slice) and i > 0:
            d = min(0.9, max(d, 0.4) + 0.2)
        out.append(d)
    return out


# ------------------------------------------------------------------ .tres

class Tres:
    def __init__(self):
        self.ext, self.subs = [], []

    def ext_id(self, kind, path):
        for i, (k, p) in enumerate(self.ext):
            if p == path:
                return f'ExtResource("{i + 1}")'
        self.ext.append((kind, path))
        return f'ExtResource("{len(self.ext)}")'

    def sub(self, props):
        self.subs.append(props)
        return f'SubResource("L{len(self.subs)}")'

    def text(self, root_props):
        out = [f'[gd_resource type="Resource" script_class="LoadingScene" '
               f'load_steps={len(self.ext) + len(self.subs) + 1} format=3]', ""]
        for i, (kind, path) in enumerate(self.ext):
            out.append(f'[ext_resource type="{kind}" path="{path}" id="{i + 1}"]')
        out.append("")
        for i, props in enumerate(self.subs):
            out.append(f'[sub_resource type="Resource" id="L{i + 1}"]')
            out += [f"{k} = {v}" for k, v in props]
            out.append("")
        out.append("[resource]")
        out += [f"{k} = {v}" for k, v in root_props]
        return "\n".join(out) + "\n"


def f(v):
    return f"{v:.6g}" if isinstance(v, float) else str(v)


def color_of(text):
    text = text.strip()
    if text.startswith("#"):
        h = text[1:]
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    raise ValueError(f"unsupported dot colour {text}")


def emit(tres, nodes, svg_paths, bounds, depths=None):
    """Writes nodes as sub-resources (children first); returns references."""
    refs = []
    script = tres.ext_id("Script", LAYER_SCRIPT)
    for i, n in enumerate(nodes):
        props = [("script", script)]
        if isinstance(n, Slice):
            r = bounds[id(n)]
            props += [("kind", '"slice"'),
                      ("texture", tres.ext_id("Texture2D", svg_paths[id(n)])),
                      ("rect", f"Rect2({r[0]}, {r[1]}, {r[2]}, {r[3]})")]
        elif isinstance(n, Dots):
            pos, rad, col, dl, glow = [], [], [], [], []
            for chain, el in n.dots:
                m = chain_transform(chain)
                x, y = apply(m, float(el.get("cx", 0)), float(el.get("cy", 0)))
                s = math.sqrt(abs(m[0] * m[3] - m[1] * m[2]))
                fill = el.get("fill", "#FFF")
                is_glow = fill.startswith("url(")
                c = (1.0, 0.9137, 0.6588) if is_glow else color_of(fill)
                pos += [x, y]
                rad.append(float(el.get("r", 1)) * s)
                col += [c[0], c[1], c[2], 1.0]
                dl.append(seconds(style_map(el).get("animation-delay")))
                glow.append(1 if is_glow else 0)
            props += [("kind", f'"{n.kind}"'),
                      ("dot_positions", "PackedVector2Array(" + ", ".join(f(v) for v in pos) + ")"),
                      ("dot_radii", "PackedFloat32Array(" + ", ".join(f(v) for v in rad) + ")"),
                      ("dot_colors", "PackedColorArray(" + ", ".join(f(v) for v in col) + ")"),
                      ("dot_delays", "PackedFloat32Array(" + ", ".join(f(v) for v in dl) + ")"),
                      ("dot_glow", "PackedByteArray(" + ", ".join(str(v) for v in glow) + ")")]
        else:
            kids = emit(tres, n.children, svg_paths, bounds)
            px, py = pivot_of(n, bounds)
            a, b, c, d, e, g = n.parent_transform
            props += [("kind", f'"{n.kind}"'),
                      ("delay", f(n.delay)),
                      ("pivot", f"Vector2({f(px)}, {f(py)})"),
                      ("parent_transform", f"Transform2D({f(a)}, {f(b)}, {f(c)}, {f(d)}, {f(e)}, {f(g)})"),
                      ("opacity", f(n.opacity)),
                      ("children", "Array[Resource]([" + ", ".join(kids) + "])")]
        if depths is not None:
            props.append(("depth", f(depths[i])))
        refs.append(tres.sub(props))
    return refs


# ------------------------------------------------------------------- main

def load_scenes(html_path):
    html = open(html_path, encoding="utf-8").read()
    scenes = {}
    for m in re.finditer(r'<section class="scr" data-s="Loading(\d+)" data-l="ID"[^>]*>(.*?)</section>',
                         html, re.S):
        sec = m.group(2)
        bg = re.search(r"background:\s*(#[0-9A-Fa-f]{3,6})", sec)
        scenes[int(m.group(1))] = (re.search(r"<svg.*?</svg>", sec, re.S).group(0),
                                   bg.group(1) if bg else "#3C1361")
    if not scenes:
        sys.exit(f"{html_path}: no LoadingN sections found")
    return scenes


def describe(n):
    if isinstance(n, Slice):
        return f"slice ({len(n.items)} elements)"
    if isinstance(n, Dots):
        return f"{n.kind} dots ({len(n.dots)})"
    return f"{n.kind} (delay {n.delay:g})"


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        sys.exit(__doc__)
    scenes = load_scenes(args[0])
    if "--list" in sys.argv:
        for i, (svg, _) in sorted(scenes.items()):
            _, tree = parse_scene(svg)
            print(f"scene {i}  (DEPTHS[{i}] has {len(DEPTHS.get(i, []))}, needs {len(tree)})")
            for level, n in walk(tree):
                print("  " * (level + 1) + describe(n))
        return
    godot = os.environ.get("GODOT") or shutil.which("godot") or os.path.expanduser("~/.local/bin/godot")
    for i, (svg, bg) in sorted(scenes.items()):
        defs, tree = parse_scene(svg)
        slices = [n for _, n in walk(tree) if isinstance(n, Slice)]
        bodies = [slice_body(s) for s in slices]
        rects = measure([svg_doc(defs, b, MEASURE_RECT) for b in bodies], godot)
        out_dir = os.path.join(IMAGE_DIR, f"scene{i}")
        if os.path.isdir(out_dir):
            for old in os.listdir(out_dir):
                if old.endswith(".svg") or old.endswith(".svg.import"):
                    os.remove(os.path.join(out_dir, old))
        os.makedirs(out_dir, exist_ok=True)
        bounds, paths = {}, {}
        kept = 0
        for s, body, rect in zip(slices, bodies, rects):
            if rect is None:
                continue
            kept += 1
            name = f"scene{i}_{kept:02d}.svg"
            path = os.path.join(out_dir, name)
            open(path, "w", encoding="utf-8").write(
                f"<!-- Loading {i}: layer slice from the clickable prototype, "
                f"by extract_loading_scenes.py. -->\n" + svg_doc(defs, body, rect))
            write_import(path)
            bounds[id(s)] = rect
            paths[id(s)] = "res://" + path
        tree = prune(tree, bounds)
        depths = DEPTHS.get(i)
        if depths is None or len(depths) != len(tree):
            if depths is not None:
                print(f"  ! DEPTHS[{i}] has {len(depths)} values for {len(tree)} layers; guessing")
            depths = depth_guess(tree)
        tres = Tres()
        tres.ext_id("Script", SCENE_SCRIPT)
        refs = emit(tres, tree, paths, bounds, depths)
        layer_id = tres.ext_id("Script", LAYER_SCRIPT)[13:-2]
        os.makedirs(DATA_DIR, exist_ok=True)
        out = os.path.join(DATA_DIR, f"loading_scene_{i}.tres")
        open(out, "w", encoding="utf-8").write(tres.text([
            ("script", 'ExtResource("1")'),
            ("background", "Color(%s, %s, %s, 1)" % tuple(f(c) for c in color_of(bg))),
            ("layers", f'Array[ExtResource("{layer_id}")]([' + ", ".join(refs) + "])"),
        ]))
        print(f"scene {i}: {kept} slices, {len(tree)} top-level layers -> {out}")


def prune(nodes, bounds):
    """Drops slices that draw nothing and groups left empty."""
    out = []
    for n in nodes:
        if isinstance(n, Slice) and id(n) not in bounds:
            continue
        if isinstance(n, Node):
            n.children = prune(n.children, bounds)
            if not n.children:
                continue
        out.append(n)
    return out


IMPORT_TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=false
process/fix_alpha_border=true
svg/scale={scale}
"""


def write_import(svg_path):
    open(svg_path + ".import", "w", encoding="utf-8").write(
        IMPORT_TEMPLATE.format(scale=SVG_IMPORT_SCALE))


if __name__ == "__main__":
    main()
