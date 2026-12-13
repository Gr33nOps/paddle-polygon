extends RefCounted
## The game's colours. Every player has their own colour: their paddle and
## name use it, so you can tell sides apart at a glance.
## tools/blender/make_assets.py uses the first six for the logo's paddles.

const PLAYERS: Array[Color] = [
	Color(1.00, 0.30, 0.43),  # rose
	Color(0.15, 0.78, 0.98),  # cyan
	Color(1.00, 0.82, 0.25),  # yellow
	Color(0.61, 0.36, 1.00),  # violet
	Color(0.18, 0.90, 0.62),  # green
	Color(1.00, 0.54, 0.12),  # orange
	Color(1.00, 0.37, 0.78),  # pink
	Color(0.31, 0.49, 1.00),  # blue
	Color(0.64, 0.90, 0.21),  # lime
	Color(0.08, 0.85, 0.77),  # teal
]

## Background: a deep indigo, lighter at the top.
const SKY_TOP := Color(0.15, 0.13, 0.37)
const SKY_BOTTOM := Color(0.09, 0.08, 0.24)
## The court's floor, a little darker than the background.
const FLOOR := Color(0.07, 0.06, 0.19)
## The line finale's track.
const TRACK := Color(0.26, 0.23, 0.56)
## Text and the ball.
const TEXT := Color(1.0, 1.0, 1.0)
const MUTED := Color(1.0, 1.0, 1.0, 0.6)
## Menu cards, buttons and fields: solid polygons with a darker band along
## the bottom edge, like the sides of the 3D paddles.
const CARD := Color(0.14, 0.12, 0.36)
const CARD_SIDE := Color(0.07, 0.06, 0.2)
const BUTTON := Color(0.27, 0.24, 0.64)
const BUTTON_SIDE := Color(0.15, 0.13, 0.42)
const BUTTON_LIT_SIDE := Color(0.66, 0.65, 0.86)
const FIELD := Color(0.08, 0.07, 0.22)


## A colour ready to store in a mesh built in code. The Forward renderers
## expect linear colours there; the Compatibility renderer (web) shows the
## value as it is.
static func mesh_color(color: Color) -> Color:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return color
	return color.srgb_to_linear()


static func player(seat: int) -> Color:
	return PLAYERS[posmod(seat, PLAYERS.size())] if seat >= 0 else TEXT
