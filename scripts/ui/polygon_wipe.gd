extends Control
## The big screen change (a match starting, the game ending, going home):
## the screen is covered by the background's triangles, which then shatter
## away from the middle out. Each one shrinks and twists to nothing,
## revealing the new screen. It is only a picture over the top: the new
## screen is already there underneath, and it never blocks input.

const Palette = preload("res://scripts/palette.gd")
const ACROSS := 9
## Seconds for one triangle to vanish, and the most it waits for its turn.
const VANISH := 0.32
const SPREAD := 0.36

var _time := 99.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func play() -> void:
	_time = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _time > VANISH + SPREAD:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _time > VANISH + SPREAD:
		return
	var area := size
	var side := maxf(area.x, area.y) / ACROSS
	var row_height := side * sqrt(3.0) * 0.5
	var middle_of_screen := area * 0.5
	var farthest := middle_of_screen.length()
	for row in range(-1, int(ceil(area.y / row_height)) + 1):
		var top := row * row_height
		var bottom := top + row_height
		var shift := -side * 0.5 if posmod(row, 2) == 1 else 0.0
		for column in range(-1, int(ceil(area.x / side)) + 2):
			var left := column * side + shift
			_piece(PackedVector2Array([Vector2(left, bottom), Vector2(left + side * 0.5, top), Vector2(left + side, bottom)]), area, middle_of_screen, farthest, 1.0)
			_piece(PackedVector2Array([Vector2(left + side * 0.5, top), Vector2(left + side * 1.5, top), Vector2(left + side, bottom)]), area, middle_of_screen, farthest, -1.0)


func _piece(points: PackedVector2Array, area: Vector2, centre: Vector2, farthest: float, twist: float) -> void:
	var middle := (points[0] + points[1] + points[2]) / 3.0
	var delay := middle.distance_to(centre) / farthest * SPREAD
	var t := clampf((_time - delay) / VANISH, 0.0, 1.0)
	if t >= 1.0:
		return
	# Ease in: slow to start, quick to go.
	var amount := t * t * (3.0 - 2.0 * t)
	var keep := 1.0 - amount
	if keep < 0.03:
		return
	var angle := amount * twist * PI / 3.0
	for index in 3:
		points[index] = middle + ((points[index] - middle) * keep).rotated(angle)
	var color := Palette.SKY_TOP.lerp(Palette.SKY_BOTTOM, clampf(middle.y / area.y, 0.0, 1.0))
	draw_colored_polygon(points, color.lightened(amount * 0.25))
