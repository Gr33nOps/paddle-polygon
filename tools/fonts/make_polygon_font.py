"""Builds assets/fonts/PaddlePolygon.ttf, the game's own polygon-style font.

Every letter is drawn as thick, straight strokes along a few points, with an
octagon at each point, so corners come out cut at 45 degrees and curves
(O, C, S, the digits) become polygons. Strokes simply overlap; TrueType fills
overlapping outlines as one shape.

Capital letters, digits and a little punctuation; lower-case letters show the
capitals (the game writes in capitals). Anything else falls back to Inter in
Godot (see scripts/ui/fonts.gd).

It also puts the font into web/web_shell.html, for the loading screen.

Only needs Python 3 (no packages):
    python tools/fonts/make_polygon_font.py
    python tools/fonts/make_polygon_font.py --web-only   # just the web page
"""

import base64
import math
import os
import struct
import sys
import time

UNITS = 1000
STROKE = 150          # stroke thickness
HALF = STROKE / 2
HEIGHT = 700 - STROKE  # cap height of the stroke centre lines
SIDE = 55             # space on each side of a glyph
CUT = 115             # length of the 45-degree corner cuts
ASCENT = 900
DESCENT = 250

# --- glyphs -------------------------------------------------------------------
# Each glyph: (width of its centre lines, [strokes]). A stroke is a list of
# points (x, y) with y = 0 at the bottom centre line and HEIGHT at the top.
# A stroke whose first and last points match is closed.

B, T = 0, HEIGHT
M = HEIGHT / 2
d = CUT


def ring(L, R, b=B, t=T, c=d):
    """A closed octagon-cornered box: O, 0 and friends."""
    return [(L + c, b), (R - c, b), (R, b + c), (R, t - c), (R - c, t), (L + c, t), (L, t - c), (L, b + c), (L + c, b)]


def glyphs():
    g = {}
    w = 380
    R = w
    g["A"] = (w, [[(0, B), (0, T - d), (d, T), (R - d, T), (R, T - d), (R, B)], [(0, M * 0.9), (R, M * 0.9)]])
    g["B"] = (w, [[(0, B), (0, T), (R - d, T), (R, T - d), (R, M + d * 0.55), (R - d * 0.55, M), (0, M)],
                  [(R - d * 0.55, M), (R, M - d * 0.55), (R, B + d), (R - d, B), (0, B)]])
    g["C"] = (w, [[(R, T), (d, T), (0, T - d), (0, B + d), (d, B), (R, B)]])
    g["D"] = (w, [[(0, B), (0, T), (R - d, T), (R, T - d), (R, B + d), (R - d, B), (0, B)]])
    g["E"] = (w, [[(R, T), (0, T), (0, B), (R, B)], [(0, M), (R * 0.8, M)]])
    g["F"] = (w, [[(R, T), (0, T), (0, B)], [(0, M), (R * 0.8, M)]])
    g["G"] = (w, [[(R, T), (d, T), (0, T - d), (0, B + d), (d, B), (R, B), (R, M), (R * 0.5, M)]])
    g["H"] = (w, [[(0, B), (0, T)], [(R, B), (R, T)], [(0, M), (R, M)]])
    g["I"] = (0, [[(0, B), (0, T)]])
    g["J"] = (w, [[(R, T), (R, B + d), (R - d, B), (0, B)]])
    g["K"] = (w, [[(0, B), (0, T)], [(R, T), (R * 0.3, M), (0, M)], [(R * 0.3, M), (R, B)]])
    g["L"] = (w * 0.9, [[(0, T), (0, B), (w * 0.9, B)]])
    wm = 480
    g["M"] = (wm, [[(0, B), (0, T), (wm / 2, M * 0.8), (wm, T), (wm, B)]])
    g["N"] = (w, [[(0, B), (0, T), (R, B), (R, T)]])
    g["O"] = (w, [ring(0, R)])
    g["P"] = (w, [[(0, B), (0, T), (R - d, T), (R, T - d), (R, M + d * 0.6), (R - d * 0.6, M), (0, M)]])
    g["Q"] = (w, [ring(0, R), [(R * 0.55, B + d * 0.9), (R + HALF * 0.6, B - HALF * 0.6)]])
    g["R"] = (w, [[(0, B), (0, T), (R - d, T), (R, T - d), (R, M + d * 0.6), (R - d * 0.6, M), (0, M)], [(R * 0.45, M), (R, B)]])
    g["S"] = (w, [[(R, T), (d, T), (0, T - d), (0, M + d * 0.5), (d * 0.5, M), (R - d * 0.5, M), (R, M - d * 0.5), (R, B + d), (R - d, B), (0, B)]])
    g["T"] = (w, [[(0, T), (R, T)], [(R / 2, T), (R / 2, B)]])
    g["U"] = (w, [[(0, T), (0, B + d), (d, B), (R - d, B), (R, B + d), (R, T)]])
    g["V"] = (w, [[(0, T), (0, M), (R / 2, B), (R, M), (R, T)]])
    ww = 520
    g["W"] = (ww, [[(0, T), (0, B), (ww / 2, M * 0.7), (ww, B), (ww, T)]])
    g["X"] = (w, [[(0, T), (R, B)], [(0, B), (R, T)]])
    g["Y"] = (w, [[(0, T), (0, M + d * 0.5), (d * 0.5, M), (R - d * 0.5, M), (R, M + d * 0.5), (R, T)], [(R / 2, M), (R / 2, B)]])
    g["Z"] = (w, [[(0, T), (R, T), (0, B), (R, B)]])

    g["0"] = (w, [ring(0, R, c=d * 1.2), [(R * 0.3, B + d * 1.1), (R * 0.7, T - d * 1.1)]])
    g["1"] = (d * 1.1, [[(0, T - d), (d * 1.1 - d, T), (d * 1.1, T), (d * 1.1, B)]])
    g["2"] = (w, [[(0, T), (R - d, T), (R, T - d), (R, M + d * 0.5), (R - d * 0.5, M), (d * 0.5, M), (0, M - d * 0.5), (0, B), (R, B)]])
    g["3"] = (w, [[(0, T), (R - d, T), (R, T - d), (R, B + d), (R - d, B), (0, B)], [(R * 0.3, M), (R, M)]])
    g["4"] = (w, [[(0, T), (0, M * 0.8), (R, M * 0.8)], [(R * 0.75, T), (R * 0.75, B)]])
    g["5"] = (w, [[(R, T), (0, T), (0, M), (R - d * 0.5, M), (R, M - d * 0.5), (R, B + d), (R - d, B), (0, B)]])
    g["6"] = (w, [[(R, T), (d, T), (0, T - d), (0, B + d), (d, B), (R - d, B), (R, B + d), (R, M - d * 0.5), (R - d * 0.5, M), (0, M)]])
    g["7"] = (w, [[(0, T), (R, T), (R, T - d * 0.6), (R * 0.4, B)]])
    g["8"] = (w, [ring(0, R), [(0, M), (R, M)]])
    g["9"] = (w, [[(0, B), (R - d, B), (R, B + d), (R, T - d), (R - d, T), (d, T), (0, T - d), (0, M + d * 0.5), (d * 0.5, M), (R, M)]])

    g["."] = (0, [[(0, B)]])
    g[","] = (0, [[(0, B), (-HALF * 0.6, B - HALF * 1.2)]])
    g[":"] = (0, [[(0, B)], [(0, M * 1.1)]])
    g["!"] = (0, [[(0, T), (0, M * 0.75)], [(0, B)]])
    g["?"] = (w, [[(0, T), (R - d, T), (R, T - d), (R, M + d * 0.5), (R - d * 0.5, M), (R / 2, M), (R / 2, M * 0.7)], [(R / 2, B)]])
    g["'"] = (0, [[(0, T), (0, T - d * 1.2)]])
    g["\""] = (d * 1.2, [[(0, T), (0, T - d * 1.2)], [(d * 1.2, T), (d * 1.2, T - d * 1.2)]])
    g["-"] = (w * 0.6, [[(0, M), (w * 0.6, M)]])
    g["+"] = (w * 0.8, [[(0, M), (w * 0.8, M)], [(w * 0.4, M - w * 0.4), (w * 0.4, M + w * 0.4)]])
    g["/"] = (w * 0.7, [[(0, B - d * 0.3), (w * 0.7, T + d * 0.3)]])
    g["("] = (d, [[(d, T + d * 0.3), (0, T - d), (0, B + d), (d, B - d * 0.3)]])
    g[")"] = (d, [[(0, T + d * 0.3), (d, T - d), (d, B + d), (0, B - d * 0.3)]])
    g["#"] = (w, [[(R * 0.3, B), (R * 0.3, T)], [(R * 0.7, B), (R * 0.7, T)], [(0, M * 1.35), (R, M * 1.35)], [(0, M * 0.65), (R, M * 0.65)]])
    g["%"] = (w, [[(0, B), (R, T)], [(0, T)], [(R, B)]])
    g["_"] = (w, [[(0, B - HALF * 1.8), (R, B - HALF * 1.8)]])
    g["="] = (w * 0.8, [[(0, M * 1.3), (w * 0.8, M * 1.3)], [(0, M * 0.7), (w * 0.8, M * 0.7)]])
    return g


# --- strokes to outlines ------------------------------------------------------

def octagon(x, y):
    radius = (HALF + 1) / math.cos(math.pi / 8)
    return [(x + radius * math.cos(math.pi / 8 + i * math.pi / 4), y + radius * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]


def bar(a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    if length < 1e-6:
        return None
    nx, ny = -dy / length * HALF, dx / length * HALF
    return [(a[0] + nx, a[1] + ny), (b[0] + nx, b[1] + ny), (b[0] - nx, b[1] - ny), (a[0] - nx, a[1] - ny)]


def clockwise(points):
    area = sum(points[i][0] * points[(i + 1) % len(points)][1] - points[(i + 1) % len(points)][0] * points[i][1] for i in range(len(points)))
    return points if area < 0 else list(reversed(points))


def extend(a, b, amount):
    """Moves b further from a by amount (for square stroke ends)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    return (b[0] + dx / length * amount, b[1] + dy / length * amount)


def outlines(strokes, shift):
    contours = []
    for stroke in strokes:
        points = [(x + shift, y + HALF) for x, y in stroke]
        if len(points) == 1:
            x, y = points[0]
            contours.append([(x - HALF, y - HALF), (x + HALF, y - HALF), (x + HALF, y + HALF), (x - HALF, y + HALF)])
            continue
        closed = points[0] == points[-1]
        # Corners get an octagon (a 45-degree cut); open ends are square.
        for point in (points[:-1] if closed else points[1:-1]):
            contours.append(octagon(*point))
        if not closed:
            points[0] = extend(points[1], points[0], HALF)
            points[-1] = extend(points[-2], points[-1], HALF)
        for a, b in zip(points, points[1:]):
            quad = bar(a, b)
            if quad:
                contours.append(quad)
    return [clockwise([(round(x), round(y)) for x, y in contour]) for contour in contours]


# --- TrueType writer ----------------------------------------------------------

def glyph_data(contours):
    if not contours:
        return b"", (0, 0, 0, 0), 0
    xs = [p[0] for c in contours for p in c]
    ys = [p[1] for c in contours for p in c]
    box = (min(xs), min(ys), max(xs), max(ys))
    data = struct.pack(">hhhhh", len(contours), *box)
    end = -1
    for contour in contours:
        end += len(contour)
        data += struct.pack(">H", end)
    data += struct.pack(">H", 0)  # no instructions
    points = [p for c in contours for p in c]
    data += bytes([0x01] * len(points))  # every point is on the outline
    x = y = 0
    xs_data = b""
    ys_data = b""
    for px, py in points:
        xs_data += struct.pack(">h", px - x)
        ys_data += struct.pack(">h", py - y)
        x, y = px, py
    data += xs_data + ys_data
    if len(data) % 2:
        data += b"\0"
    return data, box, len(points)


def cmap_table(mapping):
    codes = sorted(mapping)
    ends = codes + [0xFFFF]
    starts = codes + [0xFFFF]
    deltas = [(mapping[c] - c) % 0x10000 for c in codes] + [1]
    segments = len(ends)
    search = 2 ** int(math.log2(segments)) * 2
    sub = struct.pack(">HHHHHHH", 4, 0, 0, segments * 2, search, int(math.log2(search / 2)), segments * 2 - search)
    sub += b"".join(struct.pack(">H", e) for e in ends) + struct.pack(">H", 0)
    sub += b"".join(struct.pack(">H", s) for s in starts)
    sub += b"".join(struct.pack(">H", dlt) for dlt in deltas)
    sub += b"".join(struct.pack(">H", 0) for _ in range(segments))
    sub = sub[:2] + struct.pack(">H", len(sub)) + sub[4:]
    return struct.pack(">HHHHI", 0, 1, 3, 1, 12) + sub


def name_table(family, style):
    names = {1: family, 2: style, 3: f"{family} {style}", 4: f"{family} {style}", 5: "Version 1.0", 6: f"{family.replace(' ', '')}-{style}"}
    records = b""
    strings = b""
    for name_id, text in names.items():
        encoded = text.encode("utf-16-be")
        records += struct.pack(">HHHHHH", 3, 1, 0x409, name_id, len(encoded), len(strings))
        strings += encoded
    return struct.pack(">HHH", 0, len(names), 6 + len(records)) + records + strings


def checksum(data):
    data += b"\0" * (-len(data) % 4)
    return sum(struct.unpack(f">{len(data) // 4}I", data)) & 0xFFFFFFFF


def build(path):
    table = glyphs()
    order = [".notdef", " "] + list(table)
    glyf = b""
    loca = [0]
    metrics = []
    boxes = []
    max_points = max_contours = 0
    for name in order:
        if name == ".notdef":
            contours, advance = [], 500
        elif name == " ":
            contours, advance = [], 300
        else:
            width, strokes = table[name]
            contours = outlines(strokes, SIDE + HALF)
            advance = round(width + STROKE + SIDE * 2)
        data, box, points = glyph_data(contours)
        glyf += data
        loca.append(len(glyf))
        metrics.append((advance, box[0]))
        if contours:
            boxes.append(box)
        max_points = max(max_points, points)
        max_contours = max(max_contours, len(contours))

    mapping = {}
    for index, name in enumerate(order):
        if len(name) == 1:
            mapping[ord(name)] = index
            if name.isalpha():
                mapping[ord(name.lower())] = index
    x_min = min(b[0] for b in boxes)
    y_min = min(b[1] for b in boxes)
    x_max = max(b[2] for b in boxes)
    y_max = max(b[3] for b in boxes)
    now = int(time.time()) + 2082844800

    tables = {}
    tables["head"] = struct.pack(">IIIIHHqqhhhhHHhhh", 0x00010000, 0x00010000, 0, 0x5F0F3CF5, 0x000B, UNITS, now, now,
                                 x_min, y_min, x_max, y_max, 1, 8, 2, 1, 0)
    tables["hhea"] = struct.pack(">IhhhHhhhhhhhhhhhH", 0x00010000, ASCENT, -DESCENT, 0, max(m[0] for m in metrics),
                                 min(m[1] for m in metrics), 0, x_max, 1, 0, 0, 0, 0, 0, 0, 0, len(order))
    tables["maxp"] = struct.pack(">IHHHHHHHHHHHHHH", 0x00010000, len(order), max_points, max_contours, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0)
    tables["OS/2"] = struct.pack(">H h H H H hhhhhhhhhhh 10s IIII 4s H H H h h h H H I I h h H H H",
                                 4, round(sum(m[0] for m in metrics) / len(metrics)), 800, 5, 0,
                                 650, 600, 0, 75, 650, 600, 0, 350, 50, 250, 0,
                                 b"\x02\x0b\x08\x03\x03\x04\x02\x02\x02\x04", 1, 0, 0, 0, b"NONE", 0x20,
                                 min(mapping), max(c for c in mapping if c < 0xFFFF),
                                 ASCENT, -DESCENT, 0, ASCENT, DESCENT, 1, 0, 500, 700, 0, 32, 2)
    tables["hmtx"] = b"".join(struct.pack(">Hh", advance, lsb) for advance, lsb in metrics)
    tables["cmap"] = cmap_table(mapping)
    tables["loca"] = b"".join(struct.pack(">I", offset) for offset in loca)
    tables["glyf"] = glyf
    tables["name"] = name_table("Paddle Polygon", "Bold")
    tables["post"] = struct.pack(">IIhhIIIII", 0x00030000, 0, -120, 60, 0, 0, 0, 0, 0)

    tags = sorted(tables)
    count = len(tags)
    search = 2 ** int(math.log2(count)) * 16
    header = struct.pack(">IHHHH", 0x00010000, count, search, int(math.log2(search / 16)), count * 16 - search)
    offset = 12 + 16 * count
    directory = b""
    body = b""
    for tag in tags:
        data = tables[tag]
        directory += struct.pack(">4sIII", tag.encode("ascii"), checksum(data), offset + len(body), len(data))
        body += data + b"\0" * (-len(data) % 4)
    font = bytearray(header + directory + body)
    adjust = (0xB1B0AFBA - checksum(bytes(font))) & 0xFFFFFFFF
    head_offset = offset + sum(len(tables[t]) + (-len(tables[t]) % 4) for t in tags[:tags.index("head")])
    font[head_offset + 8:head_offset + 12] = struct.pack(">I", adjust)
    with open(path, "wb") as out:
        out.write(font)
    print(f"wrote {path}: {len(order)} glyphs, {len(font)} bytes")


def embed_in_web_shell(font_path, shell_path):
    """Puts the font into the web page (web/web_shell.html), so its loading
    screen writes the game's name in this font before the game has loaded."""
    with open(font_path, "rb") as source:
        data = base64.b64encode(source.read()).decode("ascii")
    with open(shell_path, encoding="utf-8") as source:
        page = source.read()
    start, end = "/* polygon-font:start */", "/* polygon-font:end */"
    head, rest = page.split(start)
    _, tail = rest.split(end)
    rule = ('\n@font-face {\n\tfont-family: "Paddle Polygon";\n'
            f'\tsrc: url("data:font/ttf;base64,{data}") format("truetype");\n'
            '\tfont-display: block;\n}\n')
    with open(shell_path, "w", encoding="utf-8", newline="\n") as target:
        target.write(head + start + rule + end + tail)
    print(f"embedded the font in {shell_path}")


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    font_file = os.path.join(root, "assets", "fonts", "PaddlePolygon.ttf")
    if "--web-only" not in sys.argv:
        build(font_file)
    embed_in_web_shell(font_file, os.path.join(root, "web", "web_shell.html"))
