"""Draws the game icon and the loading logo as SVG.

The icon is the game itself, kept flat and simple: the white hexagon court
on the indigo sky, one coral paddle and the white ball. Thick lines and
few shapes, so it still reads as a 16 px browser tab icon.

Writes:
  assets/art/icon.svg          the icon (window, browser tab, Windows .exe)
  tools/logo.svg               the loading logo (no background)
  tools/icon_foreground.svg    Android adaptive icon, front layer
  tools/icon_background.svg    Android adaptive icon, back layer

Then render the PNGs (Android icons and assets/art/logo.png) with:
  godot --headless --path . --script res://tools/make_android_icons.gd

    python tools/make_icon.py
"""

import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

SKY_TOP, SKY_BOTTOM = "#2a2468", "#17143d"
LINE = "#ffffff"
PADDLE = "#ff4d6d"


def points(pts):
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in pts)


def hexagon(cx, cy, radius, turn=0.0):
    return [(cx + radius * math.cos(math.radians(60 * k + turn)),
             cy + radius * math.sin(math.radians(60 * k + turn))) for k in range(6)]


def mark(cx, cy, r):
    """The court (outer radius r, centred on cx, cy), its paddle and the ball."""
    line = r * 0.17
    inner = r - line / math.sin(math.radians(60))
    # One path, outer ring then inner ring: even-odd fill leaves a clean
    # hexagon outline with sharp, mitred corners, like the court in the game.
    ring = f'M{points(hexagon(cx, cy, r))}Z M{points(hexagon(cx, cy, inner))}Z'
    parts = [f'<path d="{ring}" fill="{LINE}" fill-rule="evenodd"/>']
    # The paddle, on the bottom side.
    floor = cy + inner * math.sin(math.radians(60))
    width, height = r * 0.66, r * 0.15
    top = floor - r * 0.15 - height
    parts.append(f'<rect x="{cx - width / 2:.2f}" y="{top:.2f}" width="{width:.2f}" height="{height:.2f}" '
                 f'rx="{height * 0.25:.2f}" fill="{PADDLE}"/>')
    # The ball, just off the paddle.
    parts.append(f'<polygon points="{points(hexagon(cx + r * 0.18, cy - r * 0.08, r * 0.15, 30))}" fill="{LINE}"/>')
    return "\n\t".join(parts)


def sky(size, rounded):
    corner = f' rx="{rounded}"' if rounded else ""
    return (f'<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">'
            f'<stop offset="0" stop-color="{SKY_TOP}"/><stop offset="1" stop-color="{SKY_BOTTOM}"/>'
            f'</linearGradient></defs>\n\t<rect width="{size}" height="{size}"{corner} fill="url(#sky)"/>')


def svg(size, body, comment):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n'
            f'\t<!-- {comment} Made by tools/make_icon.py. -->\n\t{body}\n</svg>\n')


def write(path, text):
    with open(os.path.join(ROOT, path), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


write("assets/art/icon.svg", svg(128, sky(128, 28) + "\n\t" + mark(64, 64, 46), "Paddle Polygon icon."))
write("tools/logo.svg", svg(128, mark(64, 64, 60), "Paddle Polygon loading logo."))
# Android crops adaptive icons to a shape inside the middle 66 of 108, so
# the court stays inside that circle.
write("tools/icon_foreground.svg", svg(108, mark(54, 54, 29), "Android adaptive icon, front layer."))
write("tools/icon_background.svg", svg(108, sky(108, 0), "Android adaptive icon, back layer."))
print("icons written")
