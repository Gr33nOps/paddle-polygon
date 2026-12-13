extends Control
## The background: a deep indigo gradient cut into large, even triangles that
## tile the screen edge to edge (nothing overlaps). It is never still, but it
## stays quiet:
## - the whole tiling drifts slowly up and to the side,
## - a soft band of light sweeps across it now and then,
## - and when the screen changes, a ripple runs out from the middle: each
##   triangle it passes brightens and briefly shrinks, like a tile flipping.

const Palette = preload("res://scripts/palette.gd")
## How many triangles fit across the screen's longer side.
const ACROSS := 7
## How much a triangle's brightness differs from the gradient, at most.
const SHADE := 0.06
## How fast the shades breathe (radians per second).
const BREATHE := 0.35
## How fast the tiling drifts, in pixels per second.
const DRIFT := Vector2(9.0, -6.0)
## The light band: seconds between sweeps, its width and its brightness.
const SWEEP_SECONDS := 9.0
const SWEEP_WIDTH := 170.0
const SWEEP_LIGHT := 0.1
## The ripple: how fast it spreads (pixels per second) and how long it lasts.
const RIPPLE_SPEED := 1500.0
const RIPPLE_SECONDS := 0.9
const RIPPLE_WIDTH := 90.0

var _time := 0.0
var _ripple_time := 99.0
var _ripple_origin := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Sends a ripple across the triangles from a point (the middle by default).
func pulse(origin: Vector2 = Vector2(-1.0, -1.0)) -> void:
	_ripple_origin = origin if origin.x >= 0.0 else size * 0.5
	_ripple_time = 0.0


func _process(delta: float) -> void:
	_time += delta
	_ripple_time += delta
	queue_redraw()


func _draw() -> void:
	var area := size
	if area.x <= 0.0 or area.y <= 0.0:
		return
	var side := maxf(area.x, area.y) / ACROSS
	var row_height := side * sqrt(3.0) * 0.5
	# The drift moves the tiling by whole periods' worth of keys, so every
	# triangle keeps its own shade while it moves.
	var drift := DRIFT * _time
	var shift_columns := floorf(drift.x / side)
	var shift_rows := floorf(drift.y / (row_height * 2.0)) * 2.0
	var offset := Vector2(drift.x - shift_columns * side, drift.y - shift_rows * row_height)
	var rows := int(ceil(area.y / row_height)) + 3
	var columns := int(ceil(area.x / side)) + 3
	for row in range(-2, rows):
		var top := row * row_height + offset.y
		var bottom := top + row_height
		# Every other row is shifted half a triangle, so the tiling stays even.
		var shift := -side * 0.5 if posmod(row, 2) == 1 else 0.0
		var key_row := row - int(shift_rows)
		for column in range(-2, columns):
			var left := column * side + shift + offset.x
			var key_column := (column - int(shift_columns)) * 2
			# Pointing up, then the one pointing down beside it.
			_triangle(PackedVector2Array([Vector2(left, bottom), Vector2(left + side * 0.5, top), Vector2(left + side, bottom)]), key_row, key_column, area)
			_triangle(PackedVector2Array([Vector2(left + side * 0.5, top), Vector2(left + side * 1.5, top), Vector2(left + side, bottom)]), key_row, key_column + 1, area)


func _triangle(points: PackedVector2Array, row: int, column: int, area: Vector2) -> void:
	var middle := (points[0] + points[1] + points[2]) / 3.0
	if middle.x < -200.0 or middle.y < -200.0 or middle.x > area.x + 200.0 or middle.y > area.y + 200.0:
		return
	var base := Palette.SKY_TOP.lerp(Palette.SKY_BOTTOM, clampf(middle.y / area.y, 0.0, 1.0))
	var key := float(row * 31 + column * 7)
	var noise := fposmod(sin(key * 12.9898 + 78.233) * 43758.5453, 1.0) * 2.0 - 1.0
	var shade := 1.0 + SHADE * (noise * 0.7 + sin(_time * BREATHE + key) * 0.3)
	shade += _sweep(middle, area) * SWEEP_LIGHT
	var ripple := _ripple(middle)
	shade += ripple * 0.16
	if ripple > 0.001:
		var shrink := 1.0 - ripple * 0.22
		for index in 3:
			points[index] = middle + (points[index] - middle) * shrink
	draw_colored_polygon(points, Color(base.r * shade, base.g * shade, base.b * shade))


## 0..1: how lit a point is by the light band sweeping diagonally across.
func _sweep(point: Vector2, area: Vector2) -> float:
	var along := point.dot(Vector2(0.8, 0.6))
	var span := area.x * 0.8 + area.y * 0.6 + SWEEP_WIDTH * 6.0
	var progress := fposmod(_time, SWEEP_SECONDS) / SWEEP_SECONDS
	var band := progress * span * 1.6 - SWEEP_WIDTH * 3.0
	var distance := (along - band) / SWEEP_WIDTH
	return exp(-distance * distance)


## 0..1: how strongly the ripple is passing a point right now.
func _ripple(point: Vector2) -> float:
	if _ripple_time > RIPPLE_SECONDS:
		return 0.0
	var radius := _ripple_time * RIPPLE_SPEED
	var distance := (point.distance_to(_ripple_origin) - radius) / RIPPLE_WIDTH
	var fade := 1.0 - _ripple_time / RIPPLE_SECONDS
	return exp(-distance * distance) * fade
