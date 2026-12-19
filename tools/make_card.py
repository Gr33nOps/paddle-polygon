"""Draws assets/art/card.png: the picture shown when a link to the game is
shared (the web page's og:image). The game name in its own polygon font on
plain indigo, over a row of paddles in the six player colours.

Godot exports it as the web build's index.png because it is set as the boot
splash image. project.godot keeps the boot splash itself hidden, so games
start on a plain indigo screen and the loading page shows only the name and
a loading bar.

Needs Pillow:
    python tools/make_card.py
"""

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
WIDTH, HEIGHT = 1200, 630
SKY = "#1c194d"
PLAYERS = ["#ff4d6d", "#26c7fa", "#ffd140", "#9c5cff", "#2ee69e", "#ff8a1f"]
SCALE = 2  # drawn at twice the size, then shrunk, for smooth edges


def main():
    w, h = WIDTH * SCALE, HEIGHT * SCALE
    card = Image.new("RGB", (w, h), SKY)
    draw = ImageDraw.Draw(card)

    # The name, with the same letter spacing as the title screen.
    font = ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "PaddlePolygon.ttf"), 96 * SCALE)
    text = "PADDLE POLYGON"
    spacing = 8 * SCALE
    widths = [draw.textlength(ch, font=font) for ch in text]
    total = sum(widths) + spacing * (len(text) - 1)
    x, y = (w - total) / 2, h * 0.43
    for ch, advance in zip(text, widths):
        draw.text((x, y), ch, font=font, fill="white", anchor="ls")
        x += advance + spacing

    # Six paddles, one per player colour.
    block, gap, tall = 110 * SCALE, 14 * SCALE, 20 * SCALE
    half = tall / 2
    left = (w - (6 * block + 5 * gap)) / 2
    top = h * 0.58
    for i, colour in enumerate(PLAYERS):
        x0 = left + i * (block + gap)
        draw.polygon([(x0 + half, top), (x0 + block - half, top), (x0 + block, top + half),
                      (x0 + block - half, top + tall), (x0 + half, top + tall), (x0, top + half)], fill=colour)

    card = card.resize((WIDTH, HEIGHT), Image.LANCZOS)
    card.save(os.path.join(ROOT, "assets", "art", "card.png"), optimize=True)
    print("wrote assets/art/card.png")


if __name__ == "__main__":
    main()
