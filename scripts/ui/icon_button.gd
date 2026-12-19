extends Button
## A round polygon menu button: an octagon with a darker band along the
## bottom and a drawn polygon icon (no text). The highlighted one turns white.
## Size and turn move on damped springs, so every change settles smoothly:
## it twists in as it appears, grows when highlighted and squashes when
## pressed. The main button of a screen is bigger. Every screen's buttons are
## these, in one row.
##
## Icons: play, settings, create, back, ok, leave, invite, room (play
## again), home, sound_on, sound_off, friends, public (globe), private
## (padlock).

const Palette = preload("res://scripts/palette.gd")
const Shapes = preload("res://scripts/ui/shapes.gd")

const SIDE := 8
## Spring stiffness and damping: a soft overshoot, then still.
const STIFFNESS := 240.0
const DAMPING := 21.0

var kind := "play"
## Width and height in pixels.
var diameter := 104.0
## The main button of its screen: bigger, and it pulses.
var main := false
var selected := false:
	set(next):
		if next == selected:
			return
		selected = next
		_restyle()

var _time := 0.0
var _spin := 0.0
var _size := 1.0
var _size_speed := 0.0
var _turn := 0.0
var _turn_speed := 0.0
var _wait := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	setup(kind, diameter, main)


## Changes the icon and size (buttons are reused from screen to screen).
func setup(button_kind: String, button_diameter: float, is_main: bool) -> void:
	kind = button_kind
	diameter = button_diameter
	main = is_main
	custom_minimum_size = Vector2(diameter, diameter)
	_restyle()


## Appears after a delay: from nothing, an eighth of a turn back, it springs
## open and twists into place.
func enter(delay: float) -> void:
	_wait = delay
	_size = 0.0
	_size_speed = 0.0
	_turn = -PI * 0.25
	_turn_speed = 0.0
	scale = Vector2.ZERO
	rotation = _turn


func _process(delta: float) -> void:
	_time += delta
	if _wait > 0.0:
		_wait -= delta
		return
	var target := 1.0
	if is_hovered() and get_draw_mode() == DRAW_PRESSED:
		target = 0.9
	elif selected:
		target = 1.08
	# Small fixed steps keep the springs steady at any frame rate.
	var steps := clampi(ceili(delta / 0.008), 1, 8)
	var step := delta / steps
	for _i in steps:
		_size_speed += ((target - _size) * STIFFNESS - _size_speed * DAMPING) * step
		_size += _size_speed * step
		_turn_speed += (-_turn * STIFFNESS - _turn_speed * DAMPING) * step
		_turn += _turn_speed * step
	scale = Vector2.ONE * maxf(_size, 0.0)
	rotation = _turn
	_spin += delta * (1.2 if selected else 0.3)
	if kind == "settings":
		queue_redraw()


func _restyle() -> void:
	# The octagon and its side are drawn in _draw, so the button's own boxes
	# are empty.
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, empty)
	queue_redraw()


## The face: a regular octagon. The solid side shows below it.
func _face() -> PackedVector2Array:
	var height := diameter - SIDE
	return Shapes.cut_rect(Rect2((diameter - height) * 0.5, 0.0, height, height), height * 0.293)


func _draw() -> void:
	var ink := Palette.SKY if selected else Palette.TEXT
	var fill := Palette.TEXT if selected else Palette.BUTTON
	var c := Vector2(size.x * 0.5, (size.y - SIDE) * 0.5)
	var u := diameter * 0.01
	var line := 7.0 * u
	var face := _face()
	Shapes.fill(self, Shapes.side(face, SIDE), Palette.BUTTON_LIT_SIDE if selected else Palette.BUTTON_SIDE)
	Shapes.fill(self, face, fill)
	match kind:
		"play":
			_shape([c + Vector2(-15, -22) * u, c + Vector2(23, 0) * u, c + Vector2(-15, 22) * u], ink)
		"settings":
			var gear := PackedVector2Array()
			for tooth in 8:
				var angle := _spin + tooth * TAU / 8.0
				for step in [[-0.25, 20.0], [-0.14, 27.0], [0.14, 27.0], [0.25, 20.0]]:
					gear.append(c + Vector2.from_angle(angle + step[0]) * step[1] * u)
			Shapes.fill(self, gear, ink)
			Shapes.fill(self, _octagon(c, 9.0 * u, _spin), fill)
		"create":
			# A plus with pointed ends.
			Shapes.fill(self, Shapes.pointed(Rect2(c - Vector2(24, 5.5) * u, Vector2(48, 11) * u)), ink)
			_shape([c + Vector2(0, -24) * u, c + Vector2(5.5, -18.5) * u, c + Vector2(5.5, 18.5) * u, c + Vector2(0, 24) * u,
				c + Vector2(-5.5, 18.5) * u, c + Vector2(-5.5, -18.5) * u], ink)
		"back":
			# A bold chevron pointing left.
			_shape([c + Vector2(-16, 0) * u, c + Vector2(4, -21) * u, c + Vector2(17, -21) * u,
				c + Vector2(-3, 0) * u, c + Vector2(17, 21) * u, c + Vector2(4, 21) * u], ink)
		"ok":
			Shapes.stroke(self, PackedVector2Array([c + Vector2(-20, 0) * u, c + Vector2(-6, 14) * u, c + Vector2(21, -14) * u]), line * 1.4, ink, false)
		"leave":
			draw_line(c + Vector2(-16, -16) * u, c + Vector2(16, 16) * u, ink, line * 1.4)
			draw_line(c + Vector2(16, -16) * u, c + Vector2(-16, 16) * u, ink, line * 1.4)
		"invite":
			var dots := [c + Vector2(-16, 0) * u, c + Vector2(15, -15) * u, c + Vector2(15, 15) * u]
			draw_line(dots[0], dots[1], ink, line * 0.8)
			draw_line(dots[0], dots[2], ink, line * 0.8)
			for dot in dots:
				Shapes.fill(self, _octagon(dot, 8.5 * u, PI / 8.0), ink)
		"room":
			# Play again: a clockwise arrow round an octagon, from the lower
			# right three quarters of the way round, with a wide arrowhead on
			# its last edge pointing on round.
			var radius := 18.0 * u
			var band := 7.0 * u
			var corner := func(angle: float) -> Vector2: return c + Vector2.from_angle(deg_to_rad(angle)) * radius
			var path := PackedVector2Array([corner.call(22.5).lerp(corner.call(67.5), 0.4)])
			for angle in [67.5, 112.5, 157.5, 202.5, 247.5]:
				path.append(corner.call(angle))
			var end: Vector2 = corner.call(247.5).lerp(corner.call(292.5), 0.62)
			path.append(end)
			Shapes.stroke(self, path, band, ink, false)
			var ahead: Vector2 = (corner.call(292.5) - corner.call(247.5)).normalized()
			var outward := Vector2(ahead.y, -ahead.x)
			_shape([end + outward * band * 1.3, end + ahead * band * 1.6, end - outward * band * 1.3], ink)
		"home":
			_shape([c + Vector2(0, -21) * u, c + Vector2(21, -2) * u, c + Vector2(15, -2) * u, c + Vector2(15, 19) * u,
				c + Vector2(4, 19) * u, c + Vector2(4, 7) * u, c + Vector2(-4, 7) * u, c + Vector2(-4, 19) * u,
				c + Vector2(-15, 19) * u, c + Vector2(-15, -2) * u, c + Vector2(-21, -2) * u], ink)
		"friends":
			# Two people: a friend behind, you in front, with a gap between.
			Shapes.fill(self, _octagon(c + Vector2(10, -13) * u, 8.5 * u, 0.0), ink)
			_shape([c + Vector2(-2, 14) * u, c + Vector2(-2, 3) * u, c + Vector2(5, -3) * u, c + Vector2(16, -3) * u,
				c + Vector2(23, 3) * u, c + Vector2(23, 14) * u], ink)
			Shapes.fill(self, _octagon(c + Vector2(-6, -7) * u, 12.5 * u, 0.0), fill)
			_shape([c + Vector2(-28, 25) * u, c + Vector2(-28, 10) * u, c + Vector2(-19, 1) * u, c + Vector2(7, 1) * u,
				c + Vector2(16, 10) * u, c + Vector2(16, 25) * u], fill)
			Shapes.fill(self, _octagon(c + Vector2(-6, -7) * u, 9.5 * u, 0.0), ink)
			_shape([c + Vector2(-24, 22) * u, c + Vector2(-24, 12) * u, c + Vector2(-17, 5) * u, c + Vector2(5, 5) * u,
				c + Vector2(12, 12) * u, c + Vector2(12, 22) * u], ink)
		"public":
			# A globe: an octagon with a band round the middle and a lens.
			Shapes.stroke(self, _octagon(c, 20.0 * u, 0.0), line * 0.75, ink, true)
			draw_rect(Rect2(c + Vector2(-19, -2.1) * u, Vector2(38, 4.2) * u), ink)
			# Its tips stay inside the ring (a 45 degree point, so the mitre
			# doesn't poke out).
			var lens := PackedVector2Array([c + Vector2(0, -16) * u, c + Vector2(9, -7) * u, c + Vector2(9, 7) * u, c + Vector2(0, 16) * u,
				c + Vector2(-9, 7) * u, c + Vector2(-9, -7) * u])
			Shapes.stroke(self, lens, line * 0.6, ink, true)
		"private":
			# A padlock.
			Shapes.stroke(self, PackedVector2Array([c + Vector2(-10, 0) * u, c + Vector2(-10, -13) * u, c + Vector2(-5, -18) * u,
				c + Vector2(5, -18) * u, c + Vector2(10, -13) * u, c + Vector2(10, 0) * u]), line * 0.85, ink, false)
			_shape([c + Vector2(-19, -3) * u, c + Vector2(19, -3) * u, c + Vector2(19, 16) * u, c + Vector2(14, 21) * u,
				c + Vector2(-14, 21) * u, c + Vector2(-19, 16) * u], ink)
			# The keyhole is a diamond.
			_shape([c + Vector2(0, 2) * u, c + Vector2(5, 8.5) * u, c + Vector2(0, 15) * u, c + Vector2(-5, 8.5) * u], fill)
		"sound_on", "sound_off":
			_shape([c + Vector2(-22, -8) * u, c + Vector2(-12, -8) * u, c + Vector2(2, -21) * u, c + Vector2(2, 21) * u, c + Vector2(-12, 8) * u, c + Vector2(-22, 8) * u], ink)
			if kind == "sound_on":
				# Two sound waves with pointed ends.
				for wave in [[11.5, 9.0], [20.5, 16.0]]:
					var x: float = wave[0]
					var tall: float = wave[1]
					_shape([c + Vector2(x, -tall) * u, c + Vector2(x + 2.5, 2.5 - tall) * u, c + Vector2(x + 2.5, tall - 2.5) * u,
						c + Vector2(x, tall) * u, c + Vector2(x - 2.5, tall - 2.5) * u, c + Vector2(x - 2.5, 2.5 - tall) * u], ink)
			else:
				draw_line(c + Vector2(9, -9) * u, c + Vector2(23, 9) * u, ink, line * 0.8)
				draw_line(c + Vector2(23, -9) * u, c + Vector2(9, 9) * u, ink, line * 0.8)


func _shape(points: Array, color: Color) -> void:
	Shapes.fill(self, PackedVector2Array(points), color)


func _octagon(center: Vector2, radius: float, turn: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner in 8:
		points.append(center + Vector2.from_angle(turn + PI / 8.0 + corner * TAU / 8.0) * radius)
	return points
