extends Control
## Phone controls during a match. Two ways to steer, and both just work:
## - Slide: put a thumb down anywhere and slide it sideways. It works like a
##   floating joystick: the further from where it landed, the faster the
##   paddle moves (up to full speed a short way out), and the starting point
##   follows the thumb so changing direction is instant.
## - Hold: keep a thumb still on the left or right half to move that way at
##   full speed.
## Every touch also swings in the 1v1 final. What you do is shown with solid,
## soft polygons: a flash where the thumb lands, a pad and a knob while
## sliding, an arrow at the screen's edge while holding. At the start of a
## match the two arrows show briefly, so new players see how to move.

signal touched

const Palette = preload("res://scripts/palette.gd")
## How far (pixels) a thumb slides for full speed, and how far it has to move
## before a hold becomes a slide.
const RANGE := 64.0
const SLIDE_START := 12.0
const PAD_RADIUS := 58.0
const KNOB_RADIUS := 28.0
const HINT_SECONDS := 2.6

## Only steers and draws while this is on (during a match).
var active := false:
	set(next):
		active = next
		if not active:
			_touches.clear()
		queue_redraw()

## touch index -> {start, finger, anchor, slid, knob, age}
var _touches := {}
var _flashes: Array = []
var _hint := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Briefly shows the two steering arrows (a match is starting).
func show_hint() -> void:
	_hint = HINT_SECONDS


## Takes a screen touch or drag. Returns true if it was used.
func handle(event: InputEvent) -> bool:
	if not active:
		return false
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = {"start": event.position, "finger": event.position, "anchor": event.position.x, "slid": false, "knob": event.position.x, "age": 0.0}
			_flashes.append({"at": event.position, "age": 0.0})
			touched.emit()
		else:
			_touches.erase(event.index)
		return true
	if event is InputEventScreenDrag and _touches.has(event.index):
		var touch: Dictionary = _touches[event.index]
		touch["finger"] = event.position
		if not touch["slid"] and absf(event.position.x - touch["start"].x) > SLIDE_START:
			touch["slid"] = true
		# The pad follows the thumb, so it is never more than RANGE away.
		touch["anchor"] = clampf(touch["anchor"], event.position.x - RANGE, event.position.x + RANGE)
		return true
	return false


## -1..1, positive to the left (the way the paddle's position grows).
func axis() -> float:
	var total := 0.0
	var middle := size.x * 0.5
	for touch in _touches.values():
		if touch["slid"]:
			total -= clampf((touch["finger"].x - touch["anchor"]) / RANGE, -1.0, 1.0)
		else:
			total += 1.0 if touch["finger"].x < middle else -1.0
	return clampf(total, -1.0, 1.0)


func _process(delta: float) -> void:
	_hint = maxf(_hint - delta, 0.0)
	for touch in _touches.values():
		touch["age"] += delta
		touch["knob"] = lerpf(touch["knob"], clampf(touch["finger"].x, touch["anchor"] - RANGE, touch["anchor"] + RANGE), 1.0 - exp(-delta * 30.0))
	for flash in _flashes:
		flash["age"] += delta
	_flashes = _flashes.filter(func(flash: Dictionary) -> bool: return flash["age"] < 0.35)
	if active or not _flashes.is_empty():
		queue_redraw()


func _draw() -> void:
	for flash in _flashes:
		var t: float = flash["age"] / 0.35
		draw_colored_polygon(_octagon(flash["at"], 18.0 + t * 46.0, t * 0.6), Color(1.0, 1.0, 1.0, 0.22 * (1.0 - t)))
	if not active:
		return
	var holding := [false, false]
	for touch in _touches.values():
		var fade := clampf(touch["age"] / 0.12, 0.0, 1.0)
		if touch["slid"]:
			var base := Vector2(touch["anchor"], touch["start"].y)
			var knob := Vector2(touch["knob"], touch["start"].y)
			draw_colored_polygon(_octagon(base, PAD_RADIUS, 0.0), Color(1.0, 1.0, 1.0, 0.08 * fade))
			# A wedge from the middle of the pad out to the thumb.
			if absf(knob.x - base.x) > 4.0:
				draw_colored_polygon(PackedVector2Array([base, knob - Vector2(0.0, 14.0), knob + Vector2(0.0, 14.0)]), Color(1.0, 1.0, 1.0, 0.14 * fade))
			draw_colored_polygon(_octagon(knob, KNOB_RADIUS, 0.0), Color(1.0, 1.0, 1.0, 0.4 * fade))
		else:
			holding[0 if touch["finger"].x < size.x * 0.5 else 1] = true
	var hint := clampf(_hint / 0.5, 0.0, 1.0) * (0.75 + 0.25 * sin(_hint * 7.0))
	for side in 2:
		var shown := 0.38 if holding[side] else 0.22 * hint
		if shown > 0.005:
			_arrow(side, shown)


## A solid chevron at the bottom of the screen, pointing out to its side.
func _arrow(side: int, alpha: float) -> void:
	var direction := -1.0 if side == 0 else 1.0
	var tip := Vector2(size.x * 0.5 + direction * (size.x * 0.5 - 34.0), size.y - 70.0)
	var back := tip - Vector2(direction * 30.0, 0.0)
	var points := PackedVector2Array([
		tip,
		back + Vector2(0.0, -32.0),
		back + Vector2(-direction * 14.0, -32.0),
		tip - Vector2(direction * 14.0, 0.0),
		back + Vector2(-direction * 14.0, 32.0),
		back + Vector2(0.0, 32.0),
	])
	draw_colored_polygon(points, Color(Palette.TEXT, alpha))


func _octagon(center: Vector2, radius: float, turn: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner in 8:
		points.append(center + Vector2.from_angle(turn + PI / 8.0 + corner * TAU / 8.0) * radius)
	return points
