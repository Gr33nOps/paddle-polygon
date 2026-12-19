"""Draws the game icon as SVG.

The icon is the game itself, kept flat and simple: the white hexagon court
on plain indigo, one coral paddle and the white ball. Thick lines and
few shapes, so it still reads as a 16 px browser tab icon.

Writes:
  assets/art/icon.svg          the icon (window, browser tab, Windows .exe)
  tools/icon_foreground.svg    Android adaptive icon, front layer
  tools/icon_background.svg    Android adaptive icon, back layer

Then render the Android PNGs with:
  godot --headless --path . --script res://tools/make_android_icons.gd

    python tools/make_icon.py
"""

import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

SKY = "#1c194d"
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
    left, right, half = cx - width / 2, cx + width / 2, height / 2
    bar = [(left + half, top), (right - half, top), (right, top + half),
           (right - half, top + height), (left + half, top + height), (left, top + half)]
    parts.append(f'<polygon points="{points(bar)}" fill="{PADDLE}"/>')
    # The ball, just off the paddle.
    parts.append(f'<polygon points="{points(hexagon(cx + r * 0.18, cy - r * 0.08, r * 0.15, 30))}" fill="{LINE}"/>')
    return "\n\t".join(parts)


def sky(size):
    return f'<rect width="{size}" height="{size}" fill="{SKY}"/>'


def plate(cx, cy, r):
    """The plain indigo hexagon the icon sits on: no square behind it."""
    return f'<polygon points="{points(hexagon(cx, cy, r))}" fill="{SKY}"/>'


def svg(size, body, comment):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n'
            f'\t<!-- {comment} Made by tools/make_icon.py. -->\n\t{body}\n</svg>\n')


def write(path, text):
    with open(os.path.join(ROOT, path), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


write("assets/art/icon.svg", svg(128, plate(64, 64, 64) + "\n\t" + mark(64, 64, 54), "Paddle Polygon icon."))
# Android crops adaptive icons to a shape inside the middle 66 of 108, so
# the court stays inside that circle.
write("tools/icon_foreground.svg", svg(108, mark(54, 54, 29), "Android adaptive icon, front layer."))
write("tools/icon_background.svg", svg(108, sky(108), "Android adaptive icon, back layer."))
print("icons written")
