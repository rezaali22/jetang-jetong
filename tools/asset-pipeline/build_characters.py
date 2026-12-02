"""Build per-character GLBs from a Tripo lineup FBX and the 2D lineup image it was generated from.

Front-facing, unoccluded triangles get the drawing projected on as a texture (faces, buttons,
patterns stay sharp). Side and back triangles get one flat colour each, snapped to a small
per-character palette and despeckled. Output is metres, feet on the floor, centred on the origin.

With --cutouts DIR it also writes one 2D sticker per character (RGBA PNG with an ink outline),
cut from the drawing along the model's silhouettes, so overlapping characters separate cleanly.

The lineup sources are the Tripo low-poly FBX and the 2D lineup it was generated from,
kept in assets/source/characters/ (a .gdignore keeps Godot from importing them).

Usage (from the project root):
    python3 tools/asset-pipeline/build_characters.py \\
        assets/source/characters/lineup.fbx assets/source/characters/lineup.png \\
        assets/models/characters --cutouts assets/images/characters
Pure Python, no dependencies.
"""
import sys, os, math, json, struct, zlib, collections
from array import array

NAMES = ["anak_peci", "pria_iket", "cewek_hoodie", "cowok_jambul",   # bodies sorted by centroid x;
         "bocah_jahil", "bapak_kekar", "anak_cewek", "kakek_silat"]  # the small boy stands in front of the big man
SCALE = 3.3                 # model units -> metres
HEAD_FRAC = [0.26, 0.2, 0.2, 0.2, 0.36, 0.2, 0.38, 0.2]
NZ_TEX = 0.35               # min facing-the-camera component for a triangle to take the projected drawing
PALETTE_K = 12
SWATCH = 16                 # px per palette swatch in the band under the crop (big enough to survive mipmaps)
OUTLINE_PX = 4              # ink outline around the 2D cutouts, in lineup-image pixels
INK_RGB = (0x1d, 0x16, 0x40)  # JJPalette.INK


# ---------------------------------------------------------------- FBX
def read_fbx_mesh(path):
    data = open(path, "rb").read()
    wide = struct.unpack_from("<I", data, 23)[0] >= 7500

    def prop(off):
        t = chr(data[off]); off += 1
        simple = {"Y": ("<h", 2), "C": ("<?", 1), "I": ("<i", 4), "F": ("<f", 4), "D": ("<d", 8), "L": ("<q", 8)}
        if t in simple:
            fmt, n = simple[t]
            return struct.unpack_from(fmt, data, off)[0], off + n
        if t in "fdlib":
            _, enc, clen = struct.unpack_from("<III", data, off); off += 12
            raw = data[off:off + clen]; off += clen
            if enc == 1:
                raw = zlib.decompress(raw)
            a = array({"f": "f", "d": "d", "l": "q", "i": "i", "b": "b"}[t]); a.frombytes(raw)
            return a, off
        ln = struct.unpack_from("<I", data, off)[0]; off += 4
        return data[off:off + ln], off + ln

    def node(off):
        if wide:
            end, n, _ = struct.unpack_from("<QQQ", data, off); off += 24
        else:
            end, n, _ = struct.unpack_from("<III", data, off); off += 12
        nl = data[off]; off += 1
        if end == 0:
            return None, off
        name = data[off:off + nl].decode(); off += nl
        props = []
        for _ in range(n):
            v, off = prop(off); props.append(v)
        kids = []
        while off < end:
            c, off = node(off)
            if c is None:
                break
            kids.append(c)
        return (name, props, kids), end

    off, top = 27, []
    while off < len(data) - 160:
        n, off = node(off)
        if n is None:
            break
        top.append(n)
    objects = next(n for n in top if n[0] == "Objects")
    geom = next(n for n in objects[2] if n[0] == "Geometry")
    get = lambda name: next(c for c in geom[2] if c[0] == name)[1][0]
    return get("Vertices"), get("PolygonVertexIndex")


# ---------------------------------------------------------------- PNG
def read_png(path):
    d = open(path, "rb").read()
    off, idat = 8, b""
    while off < len(d):
        ln, t = struct.unpack_from(">I4s", d, off); body = d[off + 8:off + 8 + ln]; off += 12 + ln
        if t == b"IHDR":
            w, h, bd, ct = struct.unpack_from(">IIBB", body)
            assert bd == 8 and ct in (2, 6), "need 8-bit RGB/RGBA PNG"
            bpp = 3 if ct == 2 else 4
        elif t == b"IDAT":
            idat += body
    raw = zlib.decompress(idat); stride = w * bpp
    out = bytearray(w * h * 3); prev = bytearray(stride); p = 0
    for y in range(h):
        f = raw[p]; line = bytearray(raw[p + 1:p + 1 + stride]); p += 1 + stride
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0; b = prev[i]; c = prev[i - bpp] if i >= bpp else 0
            if f == 1: line[i] = (line[i] + a) & 255
            elif f == 2: line[i] = (line[i] + b) & 255
            elif f == 3: line[i] = (line[i] + ((a + b) >> 1)) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        for x in range(w):
            out[3 * (y * w + x):3 * (y * w + x) + 3] = line[bpp * x:bpp * x + 3]
        prev = line
    return w, h, out


def png_bytes(w, h, rgb):
    raw = b"".join(b"\x00" + bytes(rgb[y * w * 3:(y + 1) * w * 3]) for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


# ---------------------------------------------------------------- helpers
def raster(S, t, W, H):
    """Pixels covered by triangle t of screen-space points S (pixel k spans [k, k+1))."""
    (x0, y0), (x1, y1), (x2, y2) = S[t[0]], S[t[1]], S[t[2]]
    den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
    if abs(den) < 1e-9:
        return
    for py in range(max(0, int(min(y0, y1, y2))), min(H - 1, int(max(y0, y1, y2)) + 1) + 1):
        for qx in range(max(0, int(min(x0, x1, x2))), min(W - 1, int(max(x0, x1, x2)) + 1) + 1):
            cx, cy = qx + 0.5, py + 0.5
            w0 = ((y1 - y2) * (cx - x2) + (x2 - x1) * (cy - y2)) / den
            w1 = ((y2 - y0) * (cx - x2) + (x0 - x2) * (cy - y2)) / den
            if w0 >= 0 and w1 >= 0 and 1 - w0 - w1 >= 0:
                yield qx, py, w0, w1, 1 - w0 - w1


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def dist2(a, b):
    return (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2


def kmeans(samples, k, iters=15):
    s = sorted(samples, key=lum)
    cent = [s[int((i + 0.5) * len(s) / k)] for i in range(k)]
    for _ in range(iters):
        acc = [[0, 0, 0, 0] for _ in range(k)]
        for c in samples:
            j = min(range(k), key=lambda i: dist2(c, cent[i]))
            a = acc[j]; a[0] += c[0]; a[1] += c[1]; a[2] += c[2]; a[3] += 1
        cent = [(a[0] // a[3], a[1] // a[3], a[2] // a[3]) if a[3] else cent[i] for i, a in enumerate(acc)]
    return cent


# ---------------------------------------------------------------- main
def png_bytes_rgba(w, h, rgba):
    raw = b"".join(b"\x00" + bytes(rgba[y * w * 4:(y + 1) * w * 4]) for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def write_cutouts(out_dir, W, H, img, bg, label):
    """One RGBA sticker per character, cut from the lineup drawing with an ink outline.

    label: per-pixel character index from the model's front z-buffer (-1 = none). Drawing
    pixels the model silhouette missed take the label of the nearest labelled pixel.
    Writes <name>.png per character.
    """
    os.makedirs(out_dir, exist_ok=True)
    # background enclosed by the drawing (between arm and body) is not reached by the border
    # flood fill: near-white pixels the model does not cover count as background too
    bg = bytearray(bg)
    for k in range(W * H):
        if not bg[k] and label[k] < 0:
            r, g, b = img[3 * k], img[3 * k + 1], img[3 * k + 2]
            if min(r, g, b) > 215 and max(r, g, b) - min(r, g, b) < 25:
                bg[k] = 1
    label = [l if not bg[k] else -1 for k, l in enumerate(label)]
    frontier = [k for k in range(W * H) if label[k] >= 0]
    while frontier:
        nxt = []
        for k in frontier:
            x, y = k % W, k // W
            for x2, y2 in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= x2 < W and 0 <= y2 < H:
                    k2 = y2 * W + x2
                    if not bg[k2] and label[k2] < 0:
                        label[k2] = label[k]; nxt.append(k2)
        frontier = nxt
    disk = [(dx, dy) for dy in range(-OUTLINE_PX, OUTLINE_PX + 1) for dx in range(-OUTLINE_PX, OUTLINE_PX + 1)
            if dx * dx + dy * dy <= OUTLINE_PX * OUTLINE_PX + 1]
    for ci, name in enumerate(NAMES):
        mask = {k for k in range(W * H) if label[k] == ci}
        # drop stray islands (bits of a neighbour the silhouette mis-assigned)
        seen, keep = set(), set()
        for k0 in mask:
            if k0 in seen:
                continue
            comp, stack = [], [k0]; seen.add(k0)
            while stack:
                k = stack.pop(); comp.append(k)
                x, y = k % W, k // W
                for k2 in (k - 1 if x > 0 else -1, k + 1 if x < W - 1 else -1, k - W, k + W):
                    if k2 in mask and k2 not in seen:
                        seen.add(k2); stack.append(k2)
            if len(comp) >= 150:
                keep.update(comp)
        edge = [k for k in keep if any(k2 not in keep for k2 in (k - 1, k + 1, k - W, k + W))]
        ring = {(k % W + dx) + (k // W + dy) * W for k in edge for dx, dy in disk
                if 0 <= k % W + dx < W and 0 <= k // W + dy < H} - keep
        allk = keep | ring
        x0 = min(k % W for k in allk); x1 = max(k % W for k in allk) + 1
        y0 = min(k // W for k in allk); y1 = max(k // W for k in allk) + 1
        cw, ch = x1 - x0, y1 - y0
        out = bytearray(cw * ch * 4)
        for k in allk:
            o = 4 * ((k // W - y0) * cw + k % W - x0)
            out[o:o + 4] = (bytes(img[3 * k:3 * k + 3]) + b"\xff") if k in keep else bytes(INK_RGB) + b"\xff"
        with open(os.path.join(out_dir, name + ".png"), "wb") as f:
            f.write(png_bytes_rgba(cw, ch, out))
        print(f"cutout {name:<13} {cw}x{ch} at ({x0},{y0})  pixels {len(keep)}")


def main(fbx_path, png_path, out_dir, cutout_dir=None):
    os.makedirs(out_dir, exist_ok=True)
    V, idx = read_fbx_mesh(fbx_path)
    nv = len(V) // 3
    P = [(V[3 * i], V[3 * i + 1], V[3 * i + 2]) for i in range(nv)]
    tris, poly = [], []
    for i in idx:
        if i < 0:
            poly.append(~i)
            tris += [(poly[0], poly[k], poly[k + 1]) for k in range(1, len(poly) - 1)]
            poly = []
        else:
            poly.append(i)
    nt = len(tris)

    # components -> characters
    par = list(range(nv))
    def find(x):
        while par[x] != x:
            par[x] = par[par[x]]; x = par[x]
        return x
    for a, b, c in tris:
        par[find(b)] = find(a); par[find(c)] = find(a)
    comps = collections.defaultdict(list)
    for v in range(nv):
        comps[find(v)].append(v)
    bodies = sorted(comps, key=lambda r: -len(comps[r]))[:len(NAMES)]
    bodies.sort(key=lambda r: sum(P[v][0] for v in comps[r]) / len(comps[r]))
    comp_char = {r: i for i, r in enumerate(bodies)}
    for r, vs in comps.items():
        if r not in comp_char:
            c = [sum(P[v][i] for v in vs) / len(vs) for i in range(3)]
            comp_char[r] = min(range(len(bodies)), key=lambda ci: min(dist2(P[v], c) for v in comps[bodies[ci]]))
    tri_char = [comp_char[find(t[0])] for t in tris]
    vert_char = [comp_char[find(v)] for v in range(nv)]
    NC = len(NAMES)

    # image, background mask
    W, H, img = read_png(png_path)
    pix = lambda x, y: tuple(img[3 * (y * W + x):3 * (y * W + x) + 3])
    bg = bytearray(W * H)
    stack = [(x, y) for x in range(W) for y in (0, H - 1)] + [(x, y) for y in range(H) for x in (0, W - 1)]
    while stack:
        x, y = stack.pop(); k = y * W + x
        if bg[k]:
            continue
        r, g, b = pix(x, y)
        if not (min(r, g, b) > 215 and max(r, g, b) - min(r, g, b) < 25):
            continue
        bg[k] = 1
        stack += [(x2, y2) for x2, y2 in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if 0 <= x2 < W and 0 <= y2 < H]
    fg = [(x, y) for y in range(H) for x in range(W) if not bg[y * W + x]]
    fx0, fx1 = min(p[0] for p in fg), max(p[0] for p in fg)
    fy0, fy1 = min(p[1] for p in fg), max(p[1] for p in fg) + 1
    xs = [p[0] for p in P]; ys = [p[1] for p in P]
    mx0, mx1, my0, my1 = min(xs), max(xs), min(ys), max(ys)
    ax = (fx1 + 1 - fx0) / (mx1 - mx0); ay = (fy1 - fy0) / (my1 - my0)
    S = [(fx0 + (p[0] - mx0) * ax, fy1 - (p[1] - my0) * ay) for p in P]

    # per-character translation onto the drawing
    shift = []
    for ci in range(NC):
        m = {(qx, py) for ti, t in enumerate(tris) if tri_char[ti] == ci for qx, py, *_ in raster(S, t, W, H)}
        def score(dx, dy):
            return sum((-1 if bg[(y + dy) * W + x + dx] else 1) for x, y in m if 0 <= x + dx < W and 0 <= y + dy < H)
        _, bx, by = max((score(dx, dy), dx, dy) for dy in range(-30, 31, 3) for dx in range(-30, 31, 3))
        _, bx, by = max((score(dx, dy), dx, dy) for dy in range(by - 2, by + 3) for dx in range(bx - 2, bx + 3))
        shift.append((bx, by))
        print(f"{NAMES[ci]:<13} shift {bx:+d},{by:+d}")
    S = [(S[v][0] + shift[vert_char[v]][0], S[v][1] + shift[vert_char[v]][1]) for v in range(nv)]

    # front z-buffer
    zbuf = array("f", [-1e9]) * (W * H)
    owner = array("i", [-1]) * (W * H)
    for ti, t in enumerate(tris):
        za, zb, zc = P[t[0]][2], P[t[1]][2], P[t[2]][2]
        for qx, py, w0, w1, w2 in raster(S, t, W, H):
            k = py * W + qx; z = w0 * za + w1 * zb + w2 * zc
            if z > zbuf[k]:
                zbuf[k] = z; owner[k] = ti
    ochar = lambda k: tri_char[owner[k]] if owner[k] >= 0 else -1
    if cutout_dir:
        write_cutouts(cutout_dir, W, H, img, bg, [ochar(k) for k in range(W * H)])
    def solid(qx, py, ci, r):
        return all(0 <= qx + dx < W and 0 <= py + dy < H and ochar((py + dy) * W + qx + dx) == ci
                   for dx, dy in ((r, 0), (-r, 0), (0, r), (0, -r)))

    def normal(t):
        a, b, c = P[t[0]], P[t[1]], P[t[2]]
        u = (b[0] - a[0], b[1] - a[1], b[2] - a[2]); w = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
        n = (u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0])
        ln = math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) or 1.0
        return (n[0] / ln, n[1] / ln, n[2] / ln)
    nz = [normal(t)[2] for t in tris]
    cy = [(P[t[0]][1] + P[t[1]][1] + P[t[2]][1]) / 3 for t in tris]
    ytop = [max(cy[ti] for ti in range(nt) if tri_char[ti] == ci) for ci in range(NC)]
    ybot = [min(P[v][1] for v in range(nv) if vert_char[v] == ci) for ci in range(NC)]

    # per-triangle: median colour and whether it takes the projected drawing
    med = [None] * nt
    mirror = [None] * nt   # back faces: the drawing's colour at the same spot on the front
    textured = [False] * nt
    for ti, t in enumerate(tris):
        ci = tri_char[ti]
        if nz[ti] < -0.15:
            src = [pix(qx, py) for qx, py, *_ in raster(S, t, W, H)
                   if not bg[py * W + qx] and ochar(py * W + qx) == ci and solid(qx, py, ci, 2)]
            if len(src) >= 2:
                src.sort(key=lum); mirror[ti] = src[len(src) // 2]
            continue
        own, mine, total, owned, nonbg = [], [], 0, 0, 0
        for qx, py, *_ in raster(S, t, W, H):
            total += 1; k = py * W + qx
            if bg[k]:
                continue
            nonbg += 1
            if owner[k] == ti:
                owned += 1
                if solid(qx, py, ci, 2):
                    own.append(pix(qx, py))
            elif owner[k] >= 0 and tri_char[owner[k]] == ci and solid(qx, py, ci, 3):
                mine.append(pix(qx, py))
        src = own if len(own) >= 3 else own + mine
        if len(src) >= 2:
            src.sort(key=lum); med[ti] = src[len(src) // 2]
        if nz[ti] > NZ_TEX:
            if total == 0:
                a, b, c = (S[v] for v in t)
                x, y = int((a[0] + b[0] + c[0]) / 3), int((a[1] + b[1] + c[1]) / 3)
                k = y * W + x
                textured[ti] = 0 <= x < W and 0 <= y < H and not bg[k] and ochar(k) == ci
            else:
                textured[ti] = owned >= 0.6 * total and nonbg >= 0.7 * total

    # palette per character from its own visible pixels
    palette = []
    for ci in range(NC):
        samples = [pix(x, y) for i, (x, y) in enumerate(fg) if i % 5 == 0 and ochar(y * W + x) == ci]
        palette.append(kmeans(samples, PALETTE_K))
    snap = lambda c, ci: min(palette[ci], key=lambda p: dist2(c, p))
    color = [snap(med[ti], tri_char[ti]) if med[ti] else None for ti in range(nt)]

    # back of the head takes the hair / headwear colour; the back of the body mirrors the front,
    # except where the front shows skin (an open shirt): that is left for the neighbour fill
    for ci in range(NC):
        h = ytop[ci] - ybot[ci]
        top = [color[ti] for ti in range(nt) if tri_char[ti] == ci and color[ti] and cy[ti] > ytop[ci] - 0.08 * h]
        hair = collections.Counter(top).most_common(1)[0][0]
        skin = min(palette[ci], key=lambda p: dist2(p, (220, 150, 105)))
        for ti in range(nt):
            if tri_char[ti] != ci or nz[ti] >= -0.15:
                continue
            if cy[ti] > ytop[ci] - HEAD_FRAC[ci] * h:
                color[ti] = hair
            elif mirror[ti] and snap(mirror[ti], ci) != skin:
                color[ti] = snap(mirror[ti], ci)

    # fill the rest ring by ring from same-character neighbours
    vt = collections.defaultdict(list)
    for ti, t in enumerate(tris):
        for v in t:
            vt[v].append(ti)
    nbrs = [list({o for v in t for o in vt[v] if o != ti and tri_char[o] == tri_char[ti]}) for ti, t in enumerate(tris)]
    while True:
        new = {}
        for ti in range(nt):
            if color[ti] is None:
                nb = [color[o] for o in nbrs[ti] if color[o]]
                if nb:
                    new[ti] = collections.Counter(nb).most_common(1)[0][0]
        if not new:
            break
        for k, c in new.items():
            color[k] = c
    color = [c or palette[tri_char[ti]][0] for ti, c in enumerate(color)]

    # despeckle flat triangles: a lone colour among agreeing neighbours takes the neighbours' colour
    for _ in range(3):
        changed = 0
        for ti in range(nt):
            if textured[ti]:
                continue
            nb = [color[o] for o in nbrs[ti]]
            if nb and color[ti] not in nb:
                c, n = collections.Counter(nb).most_common(1)[0]
                if n >= 2:
                    color[ti] = c; changed += 1
        if not changed:
            break

    # write one GLB per character
    for ci, name in enumerate(NAMES):
        tl = [ti for ti in range(nt) if tri_char[ti] == ci]
        vs = {v for ti in tl for v in tris[ti]}
        cx0 = max(0, int(min(S[v][0] for v in vs)) - 6); cx1 = min(W, int(max(S[v][0] for v in vs)) + 7)
        cy0 = max(0, int(min(S[v][1] for v in vs)) - 6); cy1 = min(H, int(max(S[v][1] for v in vs)) + 7)
        tw, ch = cx1 - cx0, cy1 - cy0
        per_row = max(1, tw // SWATCH)
        rows = -(-PALETTE_K // per_row)
        th = ch + rows * SWATCH
        tex = bytearray([255] * (tw * th * 3))
        filled = bytearray(tw * ch)
        frontier = []
        for y in range(ch):
            for x in range(tw):
                if not bg[(y + cy0) * W + x + cx0]:
                    tex[3 * (y * tw + x):3 * (y * tw + x) + 3] = img[3 * ((y + cy0) * W + x + cx0):3 * ((y + cy0) * W + x + cx0) + 3]
                    filled[y * tw + x] = 1; frontier.append((x, y))
        for _ in range(8):  # bleed the drawing into the background so edges never sample white
            nxt = []
            for x, y in frontier:
                for x2, y2 in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= x2 < tw and 0 <= y2 < ch and not filled[y2 * tw + x2]:
                        filled[y2 * tw + x2] = 1
                        tex[3 * (y2 * tw + x2):3 * (y2 * tw + x2) + 3] = tex[3 * (y * tw + x):3 * (y * tw + x) + 3]
                        nxt.append((x2, y2))
            frontier = nxt
        # palette swatches: flat triangles point all three UVs at the centre of their colour's swatch
        swatch_uv = {}
        for i, c in enumerate(palette[ci]):
            sx, sy = (i % per_row) * SWATCH, ch + (i // per_row) * SWATCH
            for y in range(sy, sy + SWATCH):
                for x in range(sx, min(sx + SWATCH, tw)):
                    tex[3 * (y * tw + x):3 * (y * tw + x) + 3] = bytes(c)
            swatch_uv[c] = ((sx + SWATCH / 2) / tw, (sy + SWATCH / 2) / th)

        bx = [P[v][0] for v in vs]; bz = [P[v][2] for v in vs]
        ox, oz, oy = (min(bx) + max(bx)) / 2, (min(bz) + max(bz)) / 2, min(P[v][1] for v in vs)
        pos, nrm, uv = array("f"), array("f"), array("f")
        for ti in tl:
            n = normal(tris[ti])
            for v in tris[ti]:
                p = P[v]
                pos.extend(((p[0] - ox) * SCALE, (p[1] - oy) * SCALE, (p[2] - oz) * SCALE))
                nrm.extend(n)
                uv.extend(((S[v][0] - cx0) / tw, (S[v][1] - cy0) / th) if textured[ti] else swatch_uv[color[ti]])
        cnt = len(pos) // 3
        pngb = png_bytes(tw, th, tex)
        chunks = [pos.tobytes(), nrm.tobytes(), uv.tobytes(), pngb]
        views, blob = [], b""
        for i, c in enumerate(chunks):
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(c), **({"target": 34962} if i < 3 else {})})
            blob += c + b"\x00" * (-len(c) % 4)
        gltf = {
            "asset": {"version": "2.0", "generator": "jetang-jetong build_characters.py"},
            "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": name, "mesh": 0}],
            "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "material": 0}]}],
            "materials": [{"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 1.0}}],
            "textures": [{"source": 0, "sampler": 0}],
            "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
            "images": [{"bufferView": 3, "mimeType": "image/png", "name": name + "_albedo"}],
            "buffers": [{"byteLength": len(blob)}], "bufferViews": views,
            "accessors": [
                {"bufferView": 0, "componentType": 5126, "count": cnt, "type": "VEC3",
                 "min": [min(pos[i::3]) for i in range(3)], "max": [max(pos[i::3]) for i in range(3)]},
                {"bufferView": 1, "componentType": 5126, "count": cnt, "type": "VEC3"},
                {"bufferView": 2, "componentType": 5126, "count": cnt, "type": "VEC2"}],
        }
        js = json.dumps(gltf, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
        with open(os.path.join(out_dir, name + ".glb"), "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)))
            f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\x00") + blob)
        ntex = sum(1 for ti in tl if textured[ti])
        print(f"{name:<13} tris {len(tl):>5}  textured {ntex:>5}  flat {len(tl) - ntex:>5}  "
              f"texture {tw}x{th}  height {(max(P[v][1] for v in vs) - oy) * SCALE:.2f}m  file {os.path.getsize(os.path.join(out_dir, name + '.glb')) // 1024} KB")


if __name__ == "__main__":
    args = sys.argv[1:]
    cut = None
    if "--cutouts" in args:
        i = args.index("--cutouts"); cut = args[i + 1]; del args[i:i + 2]
    main(args[0], args[1], args[2], cut)
