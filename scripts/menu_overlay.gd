extends CanvasLayer
## The menus. Every screen has the same layout, centred on an empty
## background: a big polygon-font title, then (when needed) a short status
## line, the players in the room as coloured polygon chips, or a text box,
## and a row of round octagon buttons with icons and no text. The screen's
## main action is the big button in the middle. Going back (or leaving a
## room) is a small chevron button in the top-left corner, as on a phone.
## Everything is kept inside the screen's safe area (clear of notches and
## camera holes) and shrinks to fit when a screen is short, like a phone
## held sideways. Everything pops in with a short animation and is sized to
## be easy to read and tap on a phone.
##
## It doesn't decide anything itself. When a button is used it emits
## `chosen(id)`; pressing Enter in the text box emits `text_entered`.

signal chosen(id: String)
signal text_entered
## A screen was just shown (the background ripples).
signal opened

const Palette = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/ui/fonts.gd")
const IconButton = preload("res://scripts/ui/icon_button.gd")
const PlayerTag = preload("res://scripts/ui/player_tag.gd")
const FieldStyle = preload("res://scripts/ui/field_style.gd")
const MAX_BUTTONS := 3
## One size of everything on every screen: the big main button, the small
## buttons beside it, the heading, the gaps. The text box is as wide as two
## player tags side by side.
const BIG := 150.0
const SMALL := 104.0
const CORNER := 64.0
const HEADING_SIZE := 60
const STATUS_SIZE := 19
const GAP := 28
const ROW_GAP := 22
const TAG_GAP := 10
const FIELD_WIDTH := 354.0
## The fullest screen (a room of ten) decides how much every screen shrinks
## on a small display, so buttons are the same size on every screen.
const MOST_PLAYERS := 10
const MAX_TAG_COLUMNS := 5
## Space kept clear around the edge of the screen.
const EDGE := 18.0

## Ids of the buttons currently shown, left to right.
var options: Array[String] = []
## Which button is highlighted.
var cursor := 0

var title: Label
var status: Label
var text_box: LineEdit

var _root: Control
var _column: VBoxContainer
## Player tags in rows; a last row that isn't full is centred.
var _players: VBoxContainer
var _row: HBoxContainer
var _center: CenterContainer
var _corner: Button
var _corner_id := ""
var _slots: Array[Control] = []
var _buttons: Array[Button] = []
var _fade: Tween


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_center = CenterContainer.new()
	var center := _center
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", GAP)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_column)

	_corner = IconButton.new()
	_corner.kind = "back"
	_corner.diameter = CORNER
	_corner.visible = false
	_corner.pressed.connect(func() -> void: chosen.emit(_corner_id))
	_root.add_child(_corner)

	title = _add_label(_column, Fonts.polygon(5), HEADING_SIZE, Palette.TEXT)
	title.resized.connect(func() -> void: title.pivot_offset = title.size * 0.5)
	status = _add_label(_column, Fonts.polygon(2), STATUS_SIZE, Palette.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(FIELD_WIDTH, 0.0)

	_players = VBoxContainer.new()
	_players.add_theme_constant_override("separation", TAG_GAP)
	_players.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_players.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_players)

	text_box = LineEdit.new()
	text_box.custom_minimum_size = Vector2(FIELD_WIDTH, 66.0)
	text_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	text_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_box.add_theme_font_override("font", Fonts.polygon(3))
	text_box.add_theme_font_size_override("font_size", 26)
	text_box.add_theme_color_override("font_color", Palette.TEXT)
	text_box.add_theme_color_override("font_placeholder_color", Color(1.0, 1.0, 1.0, 0.3))
	text_box.add_theme_color_override("caret_color", Palette.TEXT)
	text_box.add_theme_color_override("selection_color", Color(Palette.PLAYERS[1], 0.4))
	text_box.add_theme_stylebox_override("normal", _field_style(false))
	text_box.add_theme_stylebox_override("focus", _field_style(true))
	text_box.resized.connect(func() -> void: text_box.pivot_offset = text_box.size * 0.5)
	text_box.text_submitted.connect(func(_text: String) -> void: text_entered.emit())
	text_box.text_changed.connect(func(_text: String) -> void: _update_caret())
	_column.add_child(text_box)

	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", ROW_GAP)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_row)
	for index in MAX_BUTTONS:
		# Every button sits in a box as tall as the big one, so the small ones
		# line up with its middle.
		var slot := CenterContainer.new()
		slot.custom_minimum_size = Vector2(0.0, BIG)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(slot)
		var button: Button = IconButton.new()
		button.mouse_entered.connect(_on_button_hover.bind(index))
		button.pressed.connect(_on_button_pressed.bind(index))
		slot.add_child(button)
		_slots.append(slot)
		_buttons.append(button)


func _add_label(parent: Control, font: Font, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _field_style(focused: bool) -> StyleBox:
	var box := FieldStyle.new()
	box.fill = Palette.FIELD.lightened(0.06) if focused else Palette.FIELD
	# A solid outline all the way round: white while typing.
	box.line = Palette.TEXT if focused else Palette.BUTTON
	box.line_width = 4.0
	box.cut = PlayerTag.CUT + 4.0
	box.content_margin_left = 30.0
	box.content_margin_right = 30.0
	return box


# --- showing menus ------------------------------------------------------------

## Shows a screen. buttons is a list of [id, icon] (left to right);
## main is the id of the big button in the middle (highlighted first). big
## is kept for older calls and changes nothing: every heading is the same
## size. corner is the id the top-left back button sends ("" for none).
func open(heading: String, status_text: String, buttons: Array, main: String = "", big: bool = false, corner: String = "") -> void:
	if _fade:
		_fade.kill()
	_root.visible = true
	_root.modulate.a = 1.0
	# A heading too wide for the screen goes on two lines.
	var font := title.get_theme_font("font")
	var wide := font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, HEADING_SIZE).x
	title.text = heading.replace(" ", "\n") if wide > _reference_size().x else heading
	set_status(status_text)
	_players.visible = false
	text_box.visible = false
	text_box.release_focus()
	_pop(title, 0.0, 0.8)

	options.clear()
	cursor = 0
	for index in MAX_BUTTONS:
		var shown := index < buttons.size()
		_slots[index].visible = shown
		if not shown:
			continue
		var entry: Array = buttons[index]
		var is_main: bool = entry[0] == main
		options.append(str(entry[0]))
		_buttons[index].setup(str(entry[1]), BIG if is_main else SMALL, is_main)
		if is_main:
			cursor = index
		_buttons[index].enter(0.08 + index * 0.06)
	_corner_id = corner
	_corner.visible = not corner.is_empty()
	if _corner.visible:
		_corner.enter(0.05)
	_highlight_cursor()
	opened.emit()


## Shows the text box with a hint inside it ("YOUR NAME", "ROOM CODE").
func show_text_box(placeholder: String, max_length: int, text: String = "") -> void:
	text_box.visible = true
	text_box.placeholder_text = placeholder
	text_box.max_length = max_length
	text_box.text = text
	text_box.caret_column = text.length()
	_update_caret()
	text_box.grab_focus()
	_pop(text_box, 0.05, 0.85)


## The text is centred, so in an empty box the caret would sit in the middle
## of the hint and split it ("ROOM|CODE"). It shows once something is typed.
func _update_caret() -> void:
	text_box.add_theme_color_override("caret_color", Color(Palette.TEXT, 0.0 if text_box.text.is_empty() else 1.0))


## Shows who is in the room as coloured polygon chips. players is a list of
## [name, seat] pairs; each chip takes that seat's colour.
func show_players(players: Array) -> void:
	_players.visible = true
	for row in _players.get_children():
		row.queue_free()
		_players.remove_child(row)
	var columns := tag_columns(players.size())
	var line: HBoxContainer
	for index in players.size():
		if index % columns == 0:
			line = HBoxContainer.new()
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			line.add_theme_constant_override("separation", TAG_GAP)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_players.add_child(line)
		var entry: Array = players[index]
		var tag := PlayerTag.new()
		tag.setup(str(entry[0]), Palette.player(int(entry[1])), str(entry[0]) == "YOU")
		line.add_child(tag)
		_pop(tag, 0.05 + index * 0.04, 0.8)


## The short line under the title, hidden when empty. It fades in.
func set_status(text: String) -> void:
	var changed := text != status.text
	status.text = text
	status.visible = not text.is_empty()
	if changed and status.visible:
		_fade_in(status, 0.25)


func close() -> void:
	text_box.release_focus()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_root, "modulate:a", 0.0, 0.18)
	_fade.tween_callback(func() -> void: _root.visible = false)


# --- choosing -----------------------------------------------------------------

## Up / down do the same as left / right: the buttons are one row.
func move_row(step: int) -> void:
	move_cursor(step)


func move_cursor(step: int) -> void:
	if options.is_empty():
		return
	cursor = posmod(cursor + step, options.size())
	Sound.play("nav")
	_highlight_cursor()


## Uses the highlighted button (Space / Enter / controller A).
func press() -> void:
	if not options.is_empty():
		chosen.emit(options[cursor])


func selected() -> String:
	return options[cursor] if not options.is_empty() else ""


func _process(_delta: float) -> void:
	# Keep the menu centred when a screen with less in it replaces a wider one.
	if _column.size != _column.get_combined_minimum_size():
		_center.queue_sort()
	var safe := safe_rect()
	_corner.position = safe.position + Vector2(EDGE, EDGE)
	# The menu sits in the safe area, clear of the corner button, and shrinks
	# to fit if it is taller or wider than the room it has.
	var room := _menu_room()
	# Centred on the room even when the menu is bigger than it (it is then
	# scaled down round its middle, which stays the room's middle).
	var box := room.size.max(_center.get_combined_minimum_size())
	_center.size = box
	_center.position = room.get_center() - box * 0.5
	# Every screen shrinks by the same amount (what the fullest screen needs),
	# and a screen that still doesn't fit shrinks a little more.
	var reference := _reference_size()
	var needed := _column.get_combined_minimum_size()
	var fit := minf(1.0, minf(room.size.x / reference.x, room.size.y / reference.y))
	fit = minf(fit, minf(room.size.x / maxf(needed.x, 1.0), room.size.y / maxf(needed.y, 1.0)))
	_column.pivot_offset = _column.size * 0.5
	_column.scale = Vector2(fit, fit)


## Where the menu goes: the safe area, less an edge, and less a strip for
## the corner button (always, so nothing moves when a screen has none):
## at the top and bottom of a tall screen, at the sides of a wide one.
func _menu_room() -> Rect2:
	var safe := safe_rect()
	var reserve := CORNER + EDGE
	if safe.size.x > safe.size.y:
		return safe.grow_individual(-EDGE - reserve, -EDGE, -EDGE - reserve, -EDGE)
	return safe.grow_individual(-EDGE, -EDGE - reserve, -EDGE, -EDGE - reserve)


## The size of the fullest screen: heading, status, a room of ten player
## tags (in as many columns as this screen gets), and the button row.
func _reference_size() -> Vector2:
	var columns := tag_columns(MOST_PLAYERS)
	var rows := ceili(float(MOST_PLAYERS) / columns)
	var heading := title.get_theme_font("font").get_height(HEADING_SIZE)
	var line := status.get_theme_font("font").get_height(STATUS_SIZE)
	var tags := rows * (PlayerTag.HEIGHT + PlayerTag.SIDE) + (rows - 1) * TAG_GAP
	var height := heading + line + tags + BIG + GAP * 3.0
	var width := maxf(maxf(columns * (PlayerTag.WIDTH + TAG_GAP) - TAG_GAP, FIELD_WIDTH), BIG + SMALL * 2.0 + ROW_GAP * 2.0)
	return Vector2(width, height)


## How many player tags go side by side: two on a portrait phone, up to
## five on a wide screen (so a full room of ten is two rows).
func tag_columns(count: int) -> int:
	var room := _menu_room().size.x
	var fits := int((room + TAG_GAP) / (PlayerTag.WIDTH + TAG_GAP))
	return clampi(mini(fits, MAX_TAG_COLUMNS), 1, maxi(count, 1))


## The part of the screen clear of notches, camera holes and rounded corners
## (on phones), in the menu's own units.
func safe_rect() -> Rect2:
	var visible := _root.get_viewport_rect()
	if not OS.has_feature("mobile"):
		return visible
	var window := get_window()
	var safe := DisplayServer.get_display_safe_area()
	if window == null or window.size.x <= 0 or safe.size.x <= 0:
		return visible
	var to_view := visible.size / Vector2(window.size)
	var rect := Rect2(Vector2(safe.position - window.position) * to_view, Vector2(safe.size) * to_view)
	return rect.intersection(visible) if rect.intersects(visible) else visible


func _highlight_cursor() -> void:
	for index in _buttons.size():
		_buttons[index].set("selected", index == cursor and index < options.size())


func _on_button_hover(index: int) -> void:
	if index < options.size() and cursor != index:
		cursor = index
		_highlight_cursor()


func _on_button_pressed(index: int) -> void:
	if index >= options.size():
		return
	cursor = index
	_highlight_cursor()
	chosen.emit(options[index])


# --- animation ----------------------------------------------------------------

## Fades and grows a control into place with a little overshoot.
func _pop(control: Control, delay: float, from_scale: float) -> void:
	control.modulate.a = 0.0
	control.scale = Vector2(from_scale, from_scale)
	var tween := control.create_tween().set_parallel(true)
	tween.tween_property(control, "modulate:a", 1.0, 0.2).set_delay(delay)
	tween.tween_property(control, "scale", Vector2.ONE, 0.38).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fade_in(control: CanvasItem, seconds: float, delay: float = 0.0) -> void:
	control.modulate.a = 0.0
	control.create_tween().tween_property(control, "modulate:a", 1.0, seconds).set_delay(delay)
