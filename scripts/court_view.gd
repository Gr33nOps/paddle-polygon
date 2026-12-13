extends Node3D
## Shows the match: a flat, 2D-looking court seen almost straight from above,
## with a white outline, a paddle in each player's colour, the ball and its
## trail, player names and a one-word status line. It never changes the game;
## it only shows a simulation.
##
## The layout is worked out on a flat "court plane" first, in the same units
## as the simulation (one unit is one centimetre), with CENTER as the middle.
## Your own wall is always turned to the bottom of that plane, nearest the
## camera. When a player is knocked out, the old shape folds into the new one,
## and the last triangle shrinks away while the line finale's track grows out.
##
## Everything is unlit: each face's colour is baked into the model (tops
## bright, sides darker), so it looks the same on every device and renderer.

const ArenaSimulation = preload("res://scripts/arena_simulation.gd")
const Palette = preload("res://scripts/palette.gd")
const CourtFloor = preload("res://scripts/court_floor.gd")
const CourtWalls = preload("res://scripts/court_walls.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
const Shards = preload("res://scripts/shards.gd")
const Fonts = preload("res://scripts/ui/fonts.gd")

const MODEL_PATH := "res://assets/models/%s.glb"
## Middle of the court plane. Kept from the 2D version so the maths is unchanged.
const CENTER := Vector2(576.0, 318.0)
## Metres per court unit.
const METRES := 0.01
const FOLD_SECONDS := 0.8
const LINE_PADDLE_LENGTH := 70.0
const BALL_HEIGHT := 0.105
const TRAIL_LENGTH := 14
## How fast the empty court behind the menus turns (radians per second).
const PREVIEW_SPIN := 0.1

## The camera looks down at this angle: almost flat, with just enough tilt to
## show the sides of the walls and paddles.
const CAMERA_PITCH := 74.0
## Room (in metres) the camera keeps on screen: the court with its names and a
## margin for the heading and hint; the line finale is wider.
const VIEW_HEIGHT := 7.3
const VIEW_WIDTH := 6.8
## How much view the line finale needs along its length: it runs top to
## bottom on phones and left to right on computers.
const LINE_VIEW_HEIGHT := 10.6
const LINE_VIEW_WIDTH := 10.4
## A court that just appeared spins this far into place.
const ARRIVE_SPIN := PI * 0.5
## When the court appears it zooms in from this far out.
const ARRIVE_ZOOM := 1.8
## How quickly the camera eases to a new framing, and names fade in.
const EASE_SPEED := 5.0

var paddles: Array[MeshInstance3D] = []
var ball: MeshInstance3D
var name_labels: Array[Label] = []
var hint_label: Label
var camera: Camera3D

## Positions on the court plane, for tests and effects: one per wall, the
## ball, and the polygon's corners as drawn this frame.
var paddle_points: Array[Vector2] = []
var ball_point := Vector2.ZERO
var corners := PackedVector2Array()

## How far the court is turned so your wall sits at the bottom.
var view_rotation := 0.0
## The line finale runs top to bottom (phones: you at the bottom) or left to
## right (computers: you on the left).
var line_vertical := false
## How much more than the court the camera shows (phones show a bit more).
var view_scale := 1.0
## In the line finale: 1 if the simulation's left end is yours, -1 to flip it
## to your side.
var line_flip := 1.0
## 0..1 progress of the fold animation (1 = finished).
var fold_progress := 1.0
## 0..1 progress of the line finale appearing.
var line_reveal := 0.0
## Brief highlight on your hit zone after you swing.
var swing_flash := 0.0

var _floor: CourtFloor
var _walls: CourtWalls
var _track: MeshInstance3D
var _pads: Array[MeshInstance3D] = []
var _trail: MeshInstance3D
var _trail_points: Array[Vector3] = []
var _shards: Shards
var _backdrop: Backdrop

var _meshes := {}
var _flat: StandardMaterial3D
var _paddle_materials: Array[StandardMaterial3D] = []
var _pad_materials: Array[StandardMaterial3D] = []

var _fold_from := PackedVector2Array()
var _fold_order: Array = []
var _fold_removed_wall := -1
## The empty court shown behind the menus, or null during a match.
var _preview = null
var _line_shown := false
## Per seat: how much each paddle is still bouncing from a hit (0..1).
var _paddle_bump: Array[float] = []
var _ball_pop := 0.0
var _shake := 0.0
var _time := 0.0
var _frame_delta := 1.0 / 60.0
## The camera's current zoom (1 = the court fills the view) and view size.
var _zoom := 1.0
var _spin := 0.0
var _view_size := VIEW_HEIGHT
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_flat = StandardMaterial3D.new()
	_flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flat.vertex_color_use_as_albedo = true
	_flat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_build_world()
	_build_court()
	_build_hud()
	hide_match()


# --- building the scene -------------------------------------------------------

func _build_world() -> void:
	# The background is drawn in 2D on a layer behind the 3D.
	var back_layer := CanvasLayer.new()
	back_layer.layer = -1
	add_child(back_layer)
	_backdrop = Backdrop.new()
	back_layer.add_child(_backdrop)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CANVAS
	environment.background_canvas_max_layer = -1
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_HEIGHT
	camera.near = 1.0
	camera.far = 60.0
	add_child(camera)
	camera.current = true
	_aim_camera(Vector3.ZERO, 1.0)


func _build_court() -> void:
	_floor = CourtFloor.new()
	_floor.material_override = _flat
	add_child(_floor)
	_walls = CourtWalls.new()
	_walls.material_override = _flat
	add_child(_walls)

	_track = MeshInstance3D.new()
	var track_mesh := BoxMesh.new()
	track_mesh.size = Vector3(1.0, 0.01, 0.08)
	_track.mesh = track_mesh
	var track_material: StandardMaterial3D = _flat.duplicate()
	track_material.vertex_color_use_as_albedo = false
	track_material.albedo_color = Palette.TRACK
	_track.material_override = track_material
	add_child(_track)
	for end in 2:
		var material: StandardMaterial3D = _flat.duplicate()
		_pad_materials.append(material)
		_pads.append(_spawn("pad", material))

	for seat in ArenaSimulation.MAX_PLAYERS:
		var material: StandardMaterial3D = _flat.duplicate()
		material.albedo_color = Palette.player(seat)
		_paddle_materials.append(material)
		_paddle_bump.append(0.0)
		paddles.append(_spawn("paddle", material))
		paddle_points.append(CENTER)

	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	var trail_material: StandardMaterial3D = _flat.duplicate()
	trail_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail.material_override = trail_material
	add_child(_trail)
	ball = _spawn("ball", _flat)

	_shards = Shards.new()
	_shards.setup(_mesh("shard"), _flat)
	add_child(_shards)


func _build_hud() -> void:
	# Names and the hint sit on a layer under the menus.
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	for seat in ArenaSimulation.MAX_PLAYERS:
		var tag := _make_label(root, Fonts.polygon(2), 22, Palette.player(seat))
		name_labels.append(tag)

	hint_label = _make_label(root, Fonts.polygon(3), 24, Palette.TEXT)
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_label.offset_bottom = -24.0


func _make_label(parent: Control, font: Font, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _mesh(model: String) -> Mesh:
	if not _meshes.has(model):
		var scene: PackedScene = load(MODEL_PATH % model)
		var node := scene.instantiate()
		var found := node.find_children("*", "MeshInstance3D", true, false)
		_meshes[model] = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
		node.free()
	return _meshes[model]


func _spawn(model: String, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = _mesh(model)
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


## Points the camera at the court and zooms so it fits any screen shape,
## landscape or portrait. The framing eases smoothly when it changes (the
## line finale is wider; a court that just appeared zooms in).
func _aim_camera(offset: Vector3, delta: float) -> void:
	var screen := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16.0, 9.0)
	var aspect := screen.x / maxf(screen.y, 1.0)
	var tall := LINE_VIEW_HEIGHT if _line_shown and line_vertical else VIEW_HEIGHT
	var wide := LINE_VIEW_WIDTH if _line_shown and not line_vertical else VIEW_WIDTH
	var ease_amount := 1.0 - exp(-delta * EASE_SPEED)
	_zoom = lerpf(_zoom, 1.0, ease_amount)
	_view_size = lerpf(_view_size, maxf(tall, wide / aspect) * view_scale, ease_amount)
	camera.size = _view_size * _zoom
	var pitch := deg_to_rad(CAMERA_PITCH)
	var target := offset
	var back := Vector3(0.0, sin(pitch), cos(pitch)) * 20.0
	camera.look_at_from_position(target + back, target, Vector3.UP)


# --- menus --------------------------------------------------------------------

## Shows an empty court of the given size behind the menus. It turns slowly.
func show_preview(players: int) -> void:
	if not _floor.visible and not _track.visible:
		_zoom = ARRIVE_ZOOM
	_preview = ArenaSimulation.new()
	_preview.reset_match(players)
	line_flip = 1.0
	line_reveal = 1.0
	fold_progress = 1.0
	hide_match()
	_draw_preview(0.0)


func hide_match() -> void:
	for paddle in paddles:
		paddle.visible = false
	ball.visible = false
	_track.visible = false
	for pad in _pads:
		pad.visible = false
	_update_trail(Vector3.ZERO, false)
	for label in name_labels:
		label.visible = false
	hint_label.visible = false


## Shows nothing at all: the title screen has only the background.
func clear() -> void:
	_preview = null
	hide_match()
	_floor.visible = false
	_walls.visible = false


func _draw_preview(delta: float) -> void:
	if not _preview.is_line():
		view_rotation = wrapf(view_rotation + delta * PREVIEW_SPIN, 0.0, TAU)
	_update_court(_preview, -1)
	var walls: int = _preview.wall_count()
	if _preview.is_line():
		_place_line_paddles(_preview)
	else:
		_place_polygon_paddles(_preview, func(_seat: int) -> float: return ArenaSimulation.side_length(walls) * 0.5)
	ball_point = CENTER
	ball.position = _to_world(CENTER, BALL_HEIGHT)
	ball.rotation.y = _time * 0.8
	ball.visible = true


# --- during a match -----------------------------------------------------------

func start_match(sim: ArenaSimulation) -> void:
	_preview = null
	fold_progress = 1.0
	line_reveal = 1.0 if sim.is_line() else 0.0


## Remembers the shape that was on screen so it can fold one wall away, and
## shatters the knocked-out player's wall.
func start_fold(sim: ArenaSimulation, order_before: Array, corners_before: PackedVector2Array) -> void:
	_fold_from = corners_before
	_fold_order = order_before.duplicate()
	_fold_removed_wall = -1
	for wall in order_before.size():
		if not sim.order.has(order_before[wall]):
			_fold_removed_wall = wall
	fold_progress = 0.0
	if sim.is_line():
		line_reveal = 0.0
	if _fold_removed_wall >= 0 and corners_before.size() > _fold_removed_wall:
		var a := corners_before[_fold_removed_wall]
		var b := corners_before[(_fold_removed_wall + 1) % corners_before.size()]
		var color := Palette.player(order_before[_fold_removed_wall])
		for step in 6:
			_shards.burst(_to_world(a.lerp(b, (step + 0.5) / 6.0), 0.05), color, 5, 2.6, 0.9, 1.3)
		_shake = 1.0


func is_folding() -> bool:
	return fold_progress < 1.0


## Draws one frame. paddle_position(seat) says where each paddle is along its
## wall (the online view's predictions).
func draw_match(sim: ArenaSimulation, my_seat: int, player_names: Array[String], ball_position: Vector2, paddle_position: Callable, hint: String, delta: float) -> void:
	# A court that wasn't on screen arrives: it zooms in and spins into place.
	if _preview == null and not _floor.visible and not _track.visible:
		_zoom = ARRIVE_ZOOM
		_spin = ARRIVE_SPIN
	_preview = null
	# Only the winner is left: there's no court to draw behind the winner screen.
	if sim.wall_count() < 2:
		hide_match()
		return
	_spin = lerpf(_spin, 0.0, 1.0 - exp(-delta * EASE_SPEED))
	_turn_view_to(sim, my_seat)
	swing_flash = maxf(swing_flash - delta * 4.0, 0.0)
	fold_progress = minf(fold_progress + delta / FOLD_SECONDS, 1.0)
	if sim.is_line():
		line_reveal = minf(line_reveal + delta / FOLD_SECONDS, 1.0)
	_update_court(sim, my_seat)
	if sim.is_line():
		_place_line_paddles(sim)
	else:
		_place_polygon_paddles(sim, paddle_position)
	ball_point = to_screen(sim, ball_position)
	var pop := 1.0 + _ball_pop * 0.35
	ball.position = _to_world(ball_point, BALL_HEIGHT * pop)
	ball.scale = Vector3.ONE * pop
	ball.visible = not is_folding()
	_update_trail(ball.position, ball.visible and sim.state == ArenaSimulation.STATE_PLAY)
	_place_labels(sim, player_names, my_seat)
	hint_label.text = hint
	_fade_label(hint_label, not hint.is_empty(), delta)


## The offset of a point this far along the line finale from its middle:
## positive is to the right on computers and up on phones.
func _along_line(distance: float) -> Vector2:
	return Vector2(0.0, -distance) if line_vertical else Vector2(distance, 0.0)


## Starts a polygon ripple across the background (screens changing).
func pulse_backdrop(origin: Vector2 = Vector2(-1.0, -1.0)) -> void:
	_backdrop.pulse(origin)


## Turns a point in court coordinates into a point on the court plane.
func to_screen(sim: ArenaSimulation, point: Vector2) -> Vector2:
	if sim.is_line():
		return CENTER + _along_line(point.x * line_flip)
	return CENTER + point.rotated(view_rotation)


func corners_on_screen(walls: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in walls:
		points.append(CENTER + ArenaSimulation.vertex(index, walls).rotated(view_rotation))
	return points


func flash_swing() -> void:
	swing_flash = 1.0


## A paddle returned the ball: shards in that player's colour, and the paddle
## and ball bounce.
func paddle_hit(sim: ArenaSimulation, point: Vector2, seat: int) -> void:
	_shards.burst(_to_world(to_screen(sim, point), BALL_HEIGHT), Palette.player(seat), 7, 2.0, 0.5)
	if seat >= 0 and seat < _paddle_bump.size():
		_paddle_bump[seat] = 1.0
	_ball_pop = 1.0


## The ball bounced off a corner of the court.
func wall_hit(sim: ArenaSimulation, point: Vector2) -> void:
	_shards.burst(_to_world(to_screen(sim, point), BALL_HEIGHT), Palette.TEXT, 5, 1.6, 0.4, 0.8)
	_ball_pop = 0.6


func _turn_view_to(sim: ArenaSimulation, my_seat: int) -> void:
	var my_wall := sim.wall_of(my_seat)
	if sim.is_line():
		line_flip = -1.0 if my_wall == 1 else 1.0
	else:
		view_rotation = (-TAU * my_wall / sim.wall_count() if my_wall >= 0 else 0.0) + _spin


func _update_court(sim: ArenaSimulation, my_seat: int) -> void:
	if sim.is_line():
		_update_line_finale(sim, my_seat)
		return
	_show_line(false, sim, my_seat)
	var target := corners_on_screen(sim.wall_count())
	var can_fold := is_folding() and _fold_removed_wall >= 0 and _fold_from.size() == target.size() + 1
	if can_fold:
		_show_polygon(_folded_corners(target), _wall_colors(_fold_order))
	else:
		_show_polygon(target, _wall_colors(sim.order))


func _update_line_finale(sim: ArenaSimulation, my_seat: int) -> void:
	_show_line(true, sim, my_seat)
	# The last triangle shrinks into the middle while the track grows out.
	if line_reveal < 0.99 and _fold_from.size() >= 3:
		var middle := Vector2.ZERO
		for point in _fold_from:
			middle += point
		middle /= _fold_from.size()
		var shrinking := PackedVector2Array()
		for point in _fold_from:
			shrinking.append(point.lerp(middle, line_reveal))
		_show_polygon(shrinking, _wall_colors(_fold_order))
	else:
		_show_polygon(PackedVector2Array(), _wall_colors([]))


func _wall_colors(order: Array) -> Array[Color]:
	var colors: Array[Color] = []
	for seat in order:
		colors.append(Palette.player(int(seat)))
	return colors


## The walls are white; colors only tints each player's slice of the floor.
func _show_polygon(points: PackedVector2Array, colors: Array[Color]) -> void:
	corners = points
	var shown := points.size() >= 3
	_floor.visible = shown
	_walls.visible = shown
	if not shown:
		return
	var local := PackedVector2Array()
	for point in points:
		local.append((point - CENTER) * METRES)
	_floor.build(local, colors)
	var white: Array[Color] = []
	white.resize(colors.size())
	white.fill(Palette.TEXT)
	_walls.build(local, white)


## The track and the two hit-zone pads of the line finale.
func _show_line(shown: bool, sim: ArenaSimulation, my_seat: int) -> void:
	_line_shown = shown
	_track.visible = shown and line_reveal > 0.01
	for pad in _pads:
		pad.visible = _track.visible
	if not _track.visible:
		return
	_track.position = _to_world(CENTER, 0.0)
	_track.rotation.y = PI * 0.5 if line_vertical else 0.0
	_track.scale = Vector3(maxf(ArenaSimulation.LINE_LENGTH * METRES * line_reveal, 0.001), 1.0, 1.0)
	var half := ArenaSimulation.LINE_LENGTH * 0.5 * line_reveal
	var zone := ArenaSimulation.ZONE_LENGTH * line_reveal
	var left_seat: int = sim.order[0] if line_flip > 0.0 else sim.order[1]
	var right_seat: int = sim.order[1] if line_flip > 0.0 else sim.order[0]
	for end in 2:
		var seat := left_seat if end == 0 else right_seat
		var side := -1.0 if end == 0 else 1.0
		var pad := _pads[end]
		pad.position = _to_world(CENTER + _along_line(side * (half - zone * 0.5)), 0.006)
		pad.rotation.y = PI * 0.5 if line_vertical else 0.0
		pad.scale = Vector3(maxf(zone * METRES, 0.01), 1.0, 1.0)
		var flash := swing_flash if seat == my_seat else 0.0
		_pad_materials[end].albedo_color = Palette.player(seat).darkened(0.35).lerp(Color.WHITE, flash * 0.6)


## Blends the old polygon into the new one: the two corners of the removed
## wall slide together until that wall disappears.
func _folded_corners(target: PackedVector2Array) -> PackedVector2Array:
	var eased := ease(fold_progress, -2.0)
	var points := PackedVector2Array()
	for index in _fold_from.size():
		var target_index := index - 1 if index > _fold_removed_wall else index
		points.append(_fold_from[index].lerp(target[posmod(target_index, target.size())], eased))
	return points


func _place_polygon_paddles(sim: ArenaSimulation, paddle_position: Callable) -> void:
	var walls := sim.wall_count()
	for wall in paddles.size():
		var paddle := paddles[wall]
		if wall >= walls or is_folding():
			paddle.visible = false
			continue
		var frame := ArenaSimulation.wall_frame(wall, walls)
		var seat: int = sim.order[wall]
		var along: float = paddle_position.call(seat)
		var point: Vector2 = frame[0] + frame[1] * along + frame[2] * ArenaSimulation.PADDLE_INSET
		var tangent: Vector2 = frame[1].rotated(view_rotation)
		var inward: Vector2 = frame[2].rotated(view_rotation)
		_place_paddle(wall, CENTER + point.rotated(view_rotation), tangent, inward, ArenaSimulation.paddle_length(walls), seat)


func _place_line_paddles(sim: ArenaSimulation) -> void:
	for index in paddles.size():
		var paddle := paddles[index]
		if index >= 2:
			paddle.visible = false
			continue
		var seat: int = sim.order[index]
		var end := sim.line_end(seat) * line_flip * line_reveal
		var tangent := Vector2.RIGHT if line_vertical else Vector2.DOWN
		_place_paddle(index, CENTER + _along_line(end), tangent, -_along_line(signf(end)), LINE_PADDLE_LENGTH, seat)
		paddle.visible = line_reveal > 0.5


func _place_paddle(index: int, point: Vector2, tangent: Vector2, inward: Vector2, length: float, seat: int) -> void:
	var paddle := paddles[index]
	var bump := _paddle_bump[seat] if seat >= 0 and seat < _paddle_bump.size() else 0.0
	paddle_points[index] = point
	paddle.position = _to_world(point + inward * bump * 5.0, 0.0)
	paddle.rotation = Vector3(0.0, -tangent.angle(), 0.0)
	paddle.scale = Vector3(length * METRES, 1.0 + bump * 0.4, 1.0)
	var material := _paddle_materials[posmod(seat, _paddle_materials.size())]
	material.albedo_color = Palette.player(seat).lerp(Color.WHITE, bump * 0.45)
	paddle.material_override = material
	paddle.visible = true


## Puts each player's name just outside their wall, in their colour.
func _place_labels(sim: ArenaSimulation, player_names: Array[String], my_seat: int) -> void:
	for seat in name_labels.size():
		var tag := name_labels[seat]
		var wall := sim.wall_of(seat) if seat < sim.seat_count else -1
		var shown := wall != -1 and not is_folding()
		_fade_label(tag, shown, _frame_delta)
		if not shown:
			continue
		var spot := Vector2.ZERO
		if sim.is_line():
			var side := -1.0 if sim.line_end(seat) * line_flip < 0.0 else 1.0
			if line_vertical:
				spot = CENTER + _along_line(side * (ArenaSimulation.LINE_LENGTH * 0.5 + 28.0))
			else:
				spot = CENTER + Vector2(side * (ArenaSimulation.LINE_LENGTH * 0.5 - 20.0), 70.0)
		else:
			var walls := sim.wall_count()
			var wall_middle := (ArenaSimulation.vertex(wall, walls) + ArenaSimulation.vertex(wall + 1, walls)) * 0.5
			var outward := wall_middle.rotated(view_rotation)
			spot = CENTER + outward + outward.normalized() * 22.0
		tag.text = "YOU" if seat == my_seat else (player_names[seat] if seat < player_names.size() else "")
		tag.size = tag.get_minimum_size()
		# Push the name out from the wall by half its own size, so wide names
		# beside slanted walls never touch them.
		var on_screen := camera.unproject_position(_to_world(spot, 0.0))
		var away := (on_screen - camera.unproject_position(_to_world(CENTER, 0.0))).normalized()
		var reach := absf(away.x) * tag.size.x * 0.5 + absf(away.y) * tag.size.y * 0.5
		var place := on_screen + away * reach - tag.size * 0.5
		# Never off the edge of the screen (long names on narrow phones).
		var screen := get_viewport().get_visible_rect().size
		tag.position = place.clamp(Vector2(10.0, 10.0), (screen - tag.size - Vector2(10.0, 10.0)).max(Vector2(10.0, 10.0)))


## Shows a label by fading it in; hides it at once (so it fades in again).
func _fade_label(label: Label, shown: bool, delta: float) -> void:
	if not shown:
		label.visible = false
		label.modulate.a = 0.0
		return
	label.visible = true
	label.modulate.a = move_toward(label.modulate.a, 1.0, delta * 4.0)


## A fading ribbon behind the ball.
func _update_trail(head: Vector3, shown: bool) -> void:
	var trail: ImmediateMesh = _trail.mesh
	trail.clear_surfaces()
	if not shown:
		_trail_points.clear()
		return
	if not _trail_points.is_empty() and _trail_points[0].distance_to(head) > 0.6:
		_trail_points.clear()
	_trail_points.push_front(head - Vector3(0.0, 0.03, 0.0))
	if _trail_points.size() > TRAIL_LENGTH:
		_trail_points.pop_back()
	var count := _trail_points.size()
	if count < 3:
		return
	trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in count:
		var point := _trail_points[index]
		var ahead := _trail_points[maxi(index - 1, 0)]
		var behind := _trail_points[mini(index + 1, count - 1)]
		var direction := ahead - behind
		direction.y = 0.0
		if direction.length() < 0.0001:
			direction = Vector3.RIGHT
		var across := Vector3(-direction.z, 0.0, direction.x).normalized()
		var left := 1.0 - float(index) / (count - 1)
		var width := 0.085 * left
		var color := Palette.mesh_color(Color(0.85, 0.86, 1.0, 0.42 * left * left))
		trail.surface_set_color(color)
		trail.surface_add_vertex(point + across * width)
		trail.surface_set_color(color)
		trail.surface_add_vertex(point - across * width)
	trail.surface_end()


# --- every frame --------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_frame_delta = delta
	for index in _paddle_bump.size():
		_paddle_bump[index] = maxf(_paddle_bump[index] - delta * 5.0, 0.0)
	_ball_pop = maxf(_ball_pop - delta * 6.0, 0.0)
	_shake = maxf(_shake - delta * 2.2, 0.0)
	var wobble := Vector3.ZERO
	if _shake > 0.0:
		wobble = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)) * 0.08 * _shake * _shake
	_aim_camera(wobble, delta)
	if _preview != null:
		_draw_preview(delta)


## A point on the court plane, as a position in the 3D world.
func _to_world(point: Vector2, height: float) -> Vector3:
	return Vector3((point.x - CENTER.x) * METRES, height, (point.y - CENTER.y) * METRES)
