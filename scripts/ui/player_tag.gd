extends Control
## One player in the room list: a solid tile in the player's own colour with
## cut corners and a darker band underneath (the same polygon look as the
## buttons), and their name in dark letters. Every tag is the same size, so
## the list lines up in a tidy grid. Your own tag has a white ring.

const Palette = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/ui/fonts.gd")
const Shapes = preload("res://scripts/ui/shapes.gd")

const WIDTH := 172.0
const HEIGHT := 46.0
## The darker band under the tile, like the buttons' sides.
const SIDE := 6.0
const CUT := 13.0
## Width of the white ring round your own tag.
const RING := 4.0

var player_name := ""
var color := Color.WHITE
var mine := false

var _label: Label


func setup(text: String, player_color: Color, is_mine: bool) -> void:
	player_name = text
	color = player_color
	mine = is_mine


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT + SIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.text = player_name
	_label.add_theme_font_override("font", Fonts.polygon(2))
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Palette.SKY_BOTTOM)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.clip_text = true
	_label.position = Vector2(10.0, 1.0)
	_label.size = Vector2(WIDTH - 20.0, HEIGHT)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func _draw() -> void:
	var face := Shapes.cut_rect(Rect2(0.0, 0.0, WIDTH, HEIGHT), CUT)
	var body := Shapes.side(face, SIDE)
	if mine:
		# A white ring round the whole tag, face and side together.
		Shapes.fill(self, Shapes.grow(body, RING), Palette.TEXT)
	Shapes.fill(self, body, color.darkened(0.42))
	Shapes.fill(self, face, color)
	# A lighter facet across the top left, for the low-poly look.
	Shapes.fill(self, PackedVector2Array([Vector2(CUT, 0.0), Vector2(WIDTH * 0.62, 0.0), Vector2(0.0, HEIGHT - CUT), Vector2(0.0, CUT)]),
		color.lightened(0.14))

