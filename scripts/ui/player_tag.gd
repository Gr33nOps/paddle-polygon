extends Control
## One player in the room list: a solid tile in the player's own colour with
## pointed ends and a darker band underneath (the same shape as the paddles),
## and their name in dark letters. Every tag is the same size, so
## the list lines up in a tidy grid. Your own tag has a white ring.

const Palette = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/ui/fonts.gd")
const Shapes = preload("res://scripts/ui/shapes.gd")

const WIDTH := 172.0
const HEIGHT := 46.0
## The darker band under the tile, like the buttons' sides.
const SIDE := 6.0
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
	_label.add_theme_color_override("font_color", Palette.SKY)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.clip_text = true
	_label.position = Vector2(18.0, 1.0)
	_label.size = Vector2(WIDTH - 36.0, HEIGHT)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func _draw() -> void:
	var face := Shapes.pointed(Rect2(0.0, 0.0, WIDTH, HEIGHT))
	var body := Shapes.side(face, SIDE)
	if mine:
		# A white ring round the whole tag, face and side together.
		Shapes.fill(self, Shapes.grow(body, RING), Palette.TEXT)
	Shapes.fill(self, body, color.darkened(0.42))
	Shapes.fill(self, face, color)

