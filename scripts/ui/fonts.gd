extends RefCounted
## The game's typeface: Paddle Polygon, made for this game by
## tools/fonts/make_polygon_font.py. Every letter is built from straight,
## thick strokes with 45-degree cut corners, to match the polygon court.
## It has capitals, digits and common punctuation (lower case shows as
## capitals); anything else falls back to Inter.

const POLYGON = preload("res://assets/fonts/PaddlePolygon.ttf")
const INTER = preload("res://assets/fonts/Inter.woff2")

static var _fonts := {}


## The polygon font with extra space between letters (in pixels).
static func polygon(spacing: int = 1) -> FontVariation:
	var base: FontFile = POLYGON
	if base.fallbacks.is_empty():
		base.fallbacks = [INTER]
	if not _fonts.has(spacing):
		var font := FontVariation.new()
		font.base_font = base
		font.spacing_glyph = spacing
		_fonts[spacing] = font
	return _fonts[spacing]
