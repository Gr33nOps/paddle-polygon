"""Draws the game icon as SVG.

A bold hexagon court on the indigo sky, every side in a different player
colour (the game's signature), with a paddle on the bottom side and a white
low-poly ball flying with a short trail. Simple, flat shapes with thick sides
so it still reads at launcher size.

Writes:
  assets/art/icon.svg          the icon (window, web page, Windows .exe)
  tools/icon_foreground.svg    Android adaptive icon, front layer
  tools/icon_background.svg    Android adaptive icon, back layer

Then render the Android PNGs with:
  godot --headless --path . --script res://tools/make_android_icons.gd

    python tools/make_icon.py
"""

import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

SIDES = ["#ff4d6d", "#ffd140", "#2ee69e", "#26c7fa", "#9c5cff", "#ff8a1f"]  # bottom first, then round
SKY_TOP, SKY_BOTTOM = "#2c2670", "#16133b"
FLOOR, FACET = "#110e2e", "#191543"


def point(x, y):
    return f"{x:.2f},{y:.2f}"


def court(cx, cy, r):
    """The court, centred at (cx, cy) with outer radius r."""
    inner = r * 0.78
    corner = lambda radius, k: (cx + radius * math.cos(math.radians(60 * k + 60)),
                                cy + radius * math.sin(math.radians(60 * k + 60)))
    parts = []
    # Floor, with two faint facets for the low-poly look.
    floor = [corner(inner, k) for k in range(6)]
    parts.append(f'<polygon points="{" ".join(point(*p) for p in floor)}" fill="{FLOOR}"/>')
    parts.append(f'<polygon points="{point(*floor[3])} {point(*floor[4])} {point(cx, cy)}" fill="{FACET}"/>')
    parts.append(f'<polygon points="{point(*floor[0])} {point(*floor[1])} {point(cx, cy)}" fill="{FACET}"/>')
    # Six sides, each a solid band in its own colour, mitred at the corners.
    # Side k runs from corner k to k+1; corner 0 is at the lower right, so
    # side 0 is the bottom.
    for k in range(6):
        band = [corner(r, k), corner(r, k + 1), corner(inner, k + 1), corner(inner, k)]
        parts.append(f'<polygon points="{" ".join(point(*p) for p in band)}" fill="{SIDES[k]}"/>')
    # The paddle on the bottom side: a bar with cut ends.
    bottom_y = cy + inner * math.sin(math.radians(60))
    py, half, thick = bottom_y - r * 0.12, r * 0.27, r * 0.1
    paddle = [(cx - half, py), (cx - half + thick * 0.5, py - thick * 0.5), (cx + half - thick * 0.5, py - thick * 0.5),
              (cx + half, py), (cx + half - thick * 0.5, py + thick * 0.5), (cx - half + thick * 0.5, py + thick * 0.5)]
    parts.append(f'<polygon points="{" ".join(point(*p) for p in paddle)}" fill="{SIDES[0]}"/>')
    # The ball, coming off the paddle up and to the right, with a trail.
    bx, by, br = cx + r * 0.2, cy - r * 0.16, r * 0.15
    trail = [(bx - br * 0.55, by - br * 0.75), (bx + br * 0.6, by + br * 0.7), (cx - r * 0.12, py - r * 0.14)]
    parts.append(f'<polygon points="{" ".join(point(*p) for p in trail)}" fill="#ffffff" fill-opacity="0.28"/>')
    ball = [(bx + br * math.cos(math.radians(60 * k + 30)), by + br * math.sin(math.radians(60 * k + 30))) for k in range(6)]
    parts.append(f'<polygon points="{" ".join(point(*p) for p in ball)}" fill="#ffffff"/>')
    shade = [ball[0], ball[1], ball[2], (bx, by)]
    parts.append(f'<polygon points="{" ".join(point(*p) for p in shade)}" fill="#d9dbf5"/>')
    return "\n\t".join(parts)


def sky(width, height, rounded):
    corner = f' rx="{rounded}"' if rounded else ""
    return (f'<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">'
            f'<stop offset="0" stop-color="{SKY_TOP}"/><stop offset="1" stop-color="{SKY_BOTTOM}"/>'
            f'</linearGradient></defs>\n\t<rect width="{width}" height="{height}"{corner} fill="url(#sky)"/>')


def svg(size, body, comment):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n'
            f'\t<!-- {comment} Made by tools/make_icon.py. -->\n\t{body}\n</svg>\n')


def write(path, text):
    with open(os.path.join(ROOT, path), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


write("assets/art/icon.svg", svg(128, sky(128, 128, 28) + "\n\t" + court(64, 66, 47), "Paddle Polygon icon."))
# Android crops adaptive icons to a shape inside the middle 66 of 108, so
# the court stays inside that circle.
write("tools/icon_foreground.svg", svg(108, court(54, 55, 31), "Android adaptive icon, front layer."))
write("tools/icon_background.svg", svg(108, sky(108, 108, 0), "Android adaptive icon, back layer."))
print("icons written")
