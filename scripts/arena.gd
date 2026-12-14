extends Node2D
## Paddle Polygon: online Pong for 2 to 10 friends.
##
## This script runs the game flow: which screen is showing, what your keys
## do, and the room you're in. The other scripts do the actual work:
##   arena_simulation.gd - the rules (the server runs the real match)
##   court_view.gd       - drawing the court
##   menu_overlay.gd     - the menus
##   online_view.gd      - hiding network delay
##
## Screens: TITLE (settings, PLAY, create) -> NAME (only until you have one)
## -> JOIN (type a room code) or WAIT (creating the room) -> ROOM (code,
## invite, who's in) -> the match -> OVER (who won) -> back to the ROOM.
## SETTINGS holds your name and sound. A live match can't be paused.

const ArenaSimulation = preload("res://scripts/arena_simulation.gd")
const CourtView = preload("res://scripts/court_view.gd")
const MenuOverlay = preload("res://scripts/menu_overlay.gd")
const OnlineView = preload("res://scripts/online_view.gd")
const PolygonWipe = preload("res://scripts/ui/polygon_wipe.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")

enum Phase { TITLE, SETTINGS, NAME, JOIN, WAIT, ROOM, PLAYING, OVER }

const STICK_DEADZONE := 0.18
## Connecting longer than this means the free server is waking up.
const SLOW_CONNECT_SECONDS := 4.0
## The game is laid out for this many pixels on the short side of the screen,
## and this many on the long side (landscape 960 x 540, portrait 540 x 960),
## then scaled to fit. Touch screens use a smaller layout, so everything shows
## bigger on a phone and stays easy to read and tap.
const SCREEN_SHORT := 540
const SCREEN_LONG := 960
const TOUCH_SHORT := 430
const TOUCH_LONG := 764

var phase := Phase.TITLE
## A copy of the server's match, kept up to date by the online view.
var sim := ArenaSimulation.new()
var my_seat := 0
var player_names: Array[String] = []

# The room you're in.
var room_names: Array = []
var room_host := -1
## Whether our room is open to PLAY, and seconds until it starts by itself
## (-1: not counting down).
var room_public := false
var room_starts_in := -1
## A room code from an invite link, joined as soon as you have a name.
var invite_code := ""
## What to do once the NAME screen has a name: "play", "friends" or "invite".
var _after_name := ""
var _waiting_for := ""
## Whether the room we asked for is a public one (PLAY).
var _waiting_public := false
var _join_code := ""

var court: CourtView
var menu: MenuOverlay
## The triangle shatter between big screens.
var wipe: Control
var _started := false
var online_view := OnlineView.new()
## A touch screen (a phone or tablet): bigger layout and thumb controls.
var touch_screen := DisplayServer.is_touchscreen_available()
## Steering and swinging with thumbs on a phone.
var touch_controls: TouchControls


func _ready() -> void:
	court = CourtView.new()
	add_child(court)
	get_window().size_changed.connect(_fit_screen)
	_fit_screen()
	menu = MenuOverlay.new()
	add_child(menu)
	menu.opened.connect(court.pulse_backdrop)
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 6
	add_child(touch_layer)
	touch_controls = TouchControls.new()
	touch_layer.add_child(touch_controls)
	touch_controls.touched.connect(swing)
	var wipe_layer := CanvasLayer.new()
	wipe_layer.layer = 30
	add_child(wipe_layer)
	wipe = PolygonWipe.new()
	wipe_layer.add_child(wipe)
	menu.chosen.connect(_on_menu_choice)
	menu.text_entered.connect(_on_text_entered)
	Network.connection_changed.connect(_on_connection_changed)
	Network.online_error.connect(_on_online_error)
	Network.room_joined.connect(_on_room_joined)
	Network.lobby_changed.connect(_on_lobby_changed)
	Network.match_started.connect(_on_match_started)
	Network.snapshot_received.connect(_on_snapshot)
	invite_code = Settings.invite_code_from_page()
	show_title()
	if not invite_code.is_empty():
		_need_name_then("invite")


# --- screens ------------------------------------------------------------------

## Turns the layout to match the screen: landscape or portrait.
func _fit_screen() -> void:
	if not is_inside_tree():
		return
	var window := get_window()
	var portrait := window.size.y > window.size.x
	var touch := touch_screen
	var short := TOUCH_SHORT if touch else SCREEN_SHORT
	var long := TOUCH_LONG if touch else SCREEN_LONG
	window.content_scale_size = Vector2i(short, long) if portrait else Vector2i(long, short)
	# Phones (and phone browsers) play the 1v1 final top to bottom, the way
	# the phone is held; computers play it left to right.
	# Phones zoom out a little, so names around the court stay clear of the
	# screen's edges.
	court.view_scale = (1.14 if portrait else 1.06) if touch else 1.0
	court.line_vertical = portrait or touch or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func show_title() -> void:
	# Opening the game, or coming home from a room or match: the shatter.
	# Coming back from a small menu just ripples the background.
	if not _started or phase in [Phase.WAIT, Phase.ROOM, Phase.PLAYING, Phase.OVER]:
		wipe.play()
		Sound.play("shatter")
	_started = true
	phase = Phase.TITLE
	_waiting_for = ""
	if Network.state != Network.STATE_DISCONNECTED:
		Network.disconnect_from_server()
	menu.open("PADDLE POLYGON", "", [["settings", "settings"], ["play", "play"], ["friends", "friends"]], "play", true)
	court.clear()


## Your name and sound on/off.
func show_settings() -> void:
	phase = Phase.SETTINGS
	menu.open("SETTINGS", "", [["sound", "sound_off" if Sound.muted else "sound_on"], ["done", "ok"]], "done", false, "back")
	menu.show_text_box("YOUR NAME", Settings.MAX_NAME_LENGTH, Settings.player_name())
	court.clear()


## Asks for a name once; then does what was asked ("play", "friends", "invite").
func _need_name_then(next: String) -> void:
	_after_name = next
	if Settings.player_name().is_empty():
		phase = Phase.NAME
		menu.open("YOUR NAME", "", [["ok", "ok"]], "ok", false, "back")
		menu.show_text_box("YOUR NAME", Settings.MAX_NAME_LENGTH)
		court.clear()
	else:
		_continue_after_name()


func _continue_after_name() -> void:
	match _after_name:
		"play":
			show_wait("FINDING GAME")
			_ask_server("quick")
		"friends":
			show_join_screen()
		"invite":
			show_wait("JOIN")
			_join_room(invite_code)


## Playing with friends: type their room code, or make a room of your own.
func show_join_screen() -> void:
	phase = Phase.JOIN
	if Network.state == Network.STATE_DISCONNECTED:
		Network.connect_to_server()
	menu.open("FRIENDS", "", [["create", "create"], ["join_code", "play"]], "join_code", false, "back")
	menu.show_text_box("ROOM CODE", 6)
	court.clear()


## A card while the server is asked for something, or to show what went wrong.
func show_wait(heading: String, message: String = "") -> void:
	phase = Phase.WAIT
	menu.open(heading, message, [], "", false, "back")
	court.clear()


func show_room() -> void:
	# The room code is the title; INVITE shares a link with it in. The host
	# can open the room to anyone pressing PLAY (globe) or keep it to friends
	# (padlock). Public rooms count down and start by themselves.
	var keep := menu.selected() if phase == Phase.ROOM else ""
	phase = Phase.ROOM
	if Network.seat == room_host:
		menu.open(Network.room_code, _room_status(), [["privacy", "public" if room_public else "private"], ["start", "play"], ["invite", "invite"]], "start", false, "leave")
	else:
		menu.open(Network.room_code, _room_status(), [["invite", "invite"]], "invite", false, "leave")
	if keep in menu.options:
		menu.cursor = menu.options.find(keep)
		menu.move_cursor(0)
	menu.show_players(_player_chips())
	court.clear()


func show_game_over(winner: int) -> void:
	phase = Phase.OVER
	wipe.play()
	Sound.play_win()
	var heading := "NO WINNER"
	if winner == my_seat:
		heading = "YOU WIN"
	elif winner >= 0 and winner < player_names.size():
		heading = "%s WINS" % player_names[winner]
	menu.open(heading, "", [["home", "home"], ["room", "room"], ["invite", "invite"]], "room")
	court.clear()


## Under the room code: how a public room is getting on.
func _room_status() -> String:
	if not room_public:
		return ""
	if room_starts_in > 0:
		return "STARTS IN %d" % room_starts_in
	return "WAITING FOR PLAYERS" if room_names.size() < 2 else ""


## [["ALI", 0], ["SARA", 1], ["YOU", 2]]: one chip per player, in the colour
## their paddle will have.
func _player_chips() -> Array:
	var chips := []
	for seat in room_names.size():
		chips.append(["YOU" if seat == Network.seat else str(room_names[seat]), seat])
	return chips


# --- menu choices -------------------------------------------------------------

func _on_menu_choice(id: String) -> void:
	match id:
		"settings":
			Sound.play("confirm")
			show_settings()
		"sound":
			_take_name(false)
			Sound.toggle_mute()
			Sound.play("confirm")
			show_settings()
			menu.cursor = 0
			menu.move_cursor(0)
		"done":
			Sound.play("confirm")
			_take_name(false)
			show_title()
		"play":
			Sound.play("confirm")
			_need_name_then("invite" if not invite_code.is_empty() else "play")
		"friends":
			Sound.play("confirm")
			_need_name_then("friends")
		"create":
			show_wait("CREATE")
			_ask_server("create")
		"privacy":
			Sound.play("confirm")
			room_public = not room_public
			Network.set_room_public(room_public)
			show_room()
		"ok":
			if _take_name():
				Sound.play("confirm")
				_continue_after_name()
		"join_code":
			_join_typed_code()
		"start":
			Sound.play("confirm")
			Network.start_match()
			menu.set_status("STARTING...")
		"invite":
			_share_invite()
		"leave", "home":
			Sound.play("back")
			Network.leave_room()
			show_title()
		"room":
			Sound.play("confirm")
			show_room()
		"back":
			_go_back()


## Enter in the text box: save settings, or use the highlighted button.
func _on_text_entered() -> void:
	if phase == Phase.SETTINGS:
		_on_menu_choice("back")
	else:
		menu.press()


## Android's back gesture / button: one step back, or close the game from
## the first screen. (project.godot turns off Godot's own quit-on-back.)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if phase == Phase.TITLE:
			get_tree().quit()
		else:
			_go_back()


## Esc / controller Start: one step back. Nothing during a live match, or on
## the title screen (there is nowhere further back to go).
func _go_back() -> void:
	if phase != Phase.PLAYING and phase != Phase.TITLE:
		Sound.play("back")
	match phase:
		Phase.SETTINGS:
			_take_name(false)
			show_title()
		Phase.NAME, Phase.JOIN, Phase.WAIT:
			invite_code = ""
			show_title()
		Phase.ROOM, Phase.OVER:
			Network.leave_room()
			show_title()


## Saves the name typed in the box. Returns false (and, if ask, asks for one)
## when it's empty.
func _take_name(ask: bool = true) -> bool:
	var player_name := Settings.clean_name(menu.text_box.text)
	if player_name.is_empty():
		if ask:
			menu.set_status("TYPE YOUR NAME FIRST")
			menu.text_box.grab_focus()
		return false
	Settings.save_player_name(player_name)
	return true


# --- keyboard and controller --------------------------------------------------

## Touch screens: during a match the thumbs steer (see touch_controls.gd).
## Menus are tapped directly.
func _input(event: InputEvent) -> void:
	touch_controls.active = phase == Phase.PLAYING and sim.is_alive(my_seat)
	touch_controls.handle(event)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.physical_keycode)
	elif event is InputEventJoypadButton and event.pressed:
		_handle_pad_button(event.button_index)


func handle_key(key: int) -> void:
	if key == KEY_ESCAPE:
		_go_back()
	elif phase == Phase.PLAYING:
		if key in [KEY_SPACE, KEY_W, KEY_UP, KEY_ENTER, KEY_KP_ENTER]:
			swing()
	elif key in [KEY_UP, KEY_W]:
		menu.move_row(-1)
	elif key in [KEY_DOWN, KEY_S]:
		menu.move_row(1)
	elif key in [KEY_LEFT, KEY_A] and not menu.text_box.has_focus():
		menu.move_cursor(-1)
	elif key in [KEY_RIGHT, KEY_D] and not menu.text_box.has_focus():
		menu.move_cursor(1)
	elif key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		menu.press()


func _handle_pad_button(button: int) -> void:
	if button == JOY_BUTTON_START or button == JOY_BUTTON_BACK or button == JOY_BUTTON_B:
		_go_back()
	elif phase == Phase.PLAYING:
		if button == JOY_BUTTON_A:
			swing()
	elif button == JOY_BUTTON_DPAD_UP:
		menu.move_row(-1)
	elif button == JOY_BUTTON_DPAD_DOWN:
		menu.move_row(1)
	elif button == JOY_BUTTON_DPAD_LEFT:
		menu.move_cursor(-1)
	elif button == JOY_BUTTON_DPAD_RIGHT:
		menu.move_cursor(1)
	elif button == JOY_BUTTON_A:
		menu.press()


## Left/right as a number from -1 to 1. Your wall is drawn at the bottom and
## the paddle's position along it grows to the left, so right is negative.
func paddle_input() -> float:
	var axis := 0.0
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		axis += 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		axis -= 1.0
	axis += touch_controls.axis()
	for pad in Input.get_connected_joypads():
		var dpad := float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT)) - float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT))
		axis += dpad if dpad != 0.0 else -_stick(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X))
	return clampf(axis, -1.0, 1.0)


## Ignores tiny stick drift and makes small pushes a bit gentler.
func _stick(value: float) -> float:
	var amount := absf(value)
	if amount <= STICK_DEADZONE:
		return 0.0
	return signf(value) * pow((amount - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 1.15)


## Space in the line finale.
func swing() -> void:
	if not sim.is_line() or not sim.is_alive(my_seat):
		return
	court.flash_swing()
	Sound.play("swing", randf_range(0.96, 1.04))
	buzz(12)
	Network.send_swing(online_view.swing())


## A short vibration on phones (does nothing elsewhere).
func buzz(milliseconds: int) -> void:
	if DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(milliseconds)


# --- rooms --------------------------------------------------------------------

func _ask_server(action: String) -> void:
	Sound.play("confirm")
	_waiting_for = action
	_waiting_public = action == "quick"
	menu.set_status({"join": "JOINING ROOM...", "quick": "FINDING A GAME...", "create": "CREATING ROOM..."}[action])
	if Network.state == Network.STATE_DISCONNECTED:
		Network.connect_to_server()
	if Network.state == Network.STATE_CONNECTING:
		_hint_if_slow(action)
	_send_waiting_request()


## If the server is slow to answer, it is probably waking up: say so.
func _hint_if_slow(action: String) -> void:
	get_tree().create_timer(SLOW_CONNECT_SECONDS).timeout.connect(func() -> void:
		if Network.state == Network.STATE_CONNECTING and _waiting_for == action and phase in [Phase.WAIT, Phase.JOIN]:
			menu.set_status("WAKING UP THE SERVER\nTHIS CAN TAKE A MINUTE"))


func _send_waiting_request() -> void:
	if _waiting_for.is_empty() or Network.state != Network.STATE_CONNECTED:
		return
	var action := _waiting_for
	_waiting_for = ""
	if action == "create":
		Network.create_room(Settings.player_name())
	elif action == "quick":
		Network.quick_join(Settings.player_name())
	else:
		Network.join_room(_join_code, Settings.player_name())


func _join_room(code: String) -> void:
	_join_code = code
	_ask_server("join")


func _join_typed_code() -> void:
	var typed := menu.text_box.text.strip_edges().to_upper()
	if typed.length() != 6:
		menu.set_status("CODE HAS 6 CHARACTERS")
		return
	menu.text_box.release_focus()
	_join_room(typed)


## INVITE: on a phone, opens the share sheet (WhatsApp, messages...) with the
## room link; on a computer, copies the link.
func _share_invite() -> void:
	if Network.room_code.is_empty():
		return
	Sound.play("confirm")
	var link := Settings.invite_link(Network.room_code)
	var message := "Play Paddle Polygon with me! Room %s\n%s" % [Network.room_code, link]
	if OS.has_feature("android") and _share_on_android(message):
		return
	if OS.has_feature("web"):
		# Phone browsers have a share sheet; desktop browsers copy instead.
		var result = JavaScriptBridge.eval("""
			(function (text, url) {
				if (navigator.share) {
					navigator.share({ title: 'Paddle Polygon', text: text, url: url }).catch(function () {});
					return 'shared';
				}
				if (navigator.clipboard) { navigator.clipboard.writeText(url); }
				return 'copied';
			})(%s, %s)""" % [JSON.stringify("Play Paddle Polygon with me! Room %s" % Network.room_code), JSON.stringify(link)], true)
		menu.set_status("" if str(result) == "shared" else "LINK COPIED")
		return
	DisplayServer.clipboard_set(link)
	menu.set_status("LINK COPIED")


## Android's own share sheet. Returns false if it couldn't be opened.
func _share_on_android(message: String) -> bool:
	var android_runtime = Engine.get_singleton("AndroidRuntime")
	if android_runtime == null:
		return false
	var activity = android_runtime.getActivity()
	var intent_class = JavaClassWrapper.wrap("android.content.Intent")
	if activity == null or intent_class == null:
		return false
	var intent = intent_class.Intent()
	intent.setAction(intent_class.ACTION_SEND)
	intent.setType("text/plain")
	intent.putExtra(intent_class.EXTRA_TEXT, message)
	activity.startActivity(intent_class.createChooser(intent, "Invite friends"))
	return true


func _on_connection_changed(state: int, message: String) -> void:
	if phase == Phase.TITLE:
		return
	if state == Network.STATE_DISCONNECTED:
		# Show why, and forget any waiting request so the player can try again.
		_waiting_for = ""
		if phase in [Phase.JOIN, Phase.WAIT]:
			menu.set_status(message)
		elif phase != Phase.SETTINGS and phase != Phase.NAME:
			show_wait("OFFLINE", message)
	elif phase in [Phase.JOIN, Phase.WAIT]:
		if state == Network.STATE_CONNECTED and not _waiting_for.is_empty():
			_send_waiting_request()


func _on_online_error(message: String) -> void:
	_waiting_for = ""
	if phase in [Phase.JOIN, Phase.WAIT, Phase.ROOM, Phase.OVER]:
		menu.set_status(message)


## The server put us in a room; the full list of names follows right after.
func _on_room_joined() -> void:
	invite_code = ""
	room_host = Network.seat
	room_public = _waiting_public
	room_starts_in = -1
	room_names = [Settings.player_name()]
	menu.cursor = 0
	show_room()


func _on_lobby_changed(lobby: Dictionary) -> void:
	var names = lobby.get("names", room_names)
	var before := room_names.size()
	var names_before := room_names.duplicate()
	room_names = names.duplicate() if names is Array else room_names
	if phase == Phase.ROOM and room_names.size() > before:
		Sound.play("join")
	var layout_before := [before, room_host, room_public]
	room_host = int(lobby.get("host", room_host))
	room_public = bool(lobby.get("public", room_public))
	var counted := room_starts_in
	room_starts_in = int(lobby.get("starts_in", -1))
	if phase != Phase.ROOM:
		return
	if layout_before != [room_names.size(), room_host, room_public] or names_before != room_names:
		show_room()
	else:
		menu.set_status(_room_status())
	# The last three seconds tick.
	if room_starts_in != counted and room_starts_in > 0 and room_starts_in <= 3:
		Sound.play("nav")


func _on_match_started(names: Array) -> void:
	my_seat = Network.seat
	player_names.clear()
	for seat_name in names:
		player_names.append(str(seat_name))
	online_view.start(my_seat)
	sim = online_view.sim
	phase = Phase.PLAYING
	menu.close()
	wipe.play()
	Sound.play("start")


# --- playing ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not online_view.have_snapshot or not phase in [Phase.PLAYING, Phase.OVER]:
		return
	online_view.move_my_paddle(paddle_input() if phase == Phase.PLAYING else 0.0, delta)
	online_view.fade_corrections(delta)
	var ball_position := Vector2.ZERO
	if sim.state == ArenaSimulation.STATE_PLAY:
		var ball := online_view.predict_ball(Time.get_ticks_usec() / 1000000.0, delta)
		ball_position = ball["position"]
		_react_to(ball["events"])
	draw_frame(ball_position, online_view.paddle_position, delta)


func draw_frame(ball_position: Vector2, paddle_position: Callable, delta: float) -> void:
	touch_controls.active = phase == Phase.PLAYING and sim.is_alive(my_seat)
	# The game-over menu stands on an empty background.
	if phase == Phase.OVER:
		court.clear()
		return
	court.draw_match(sim, my_seat, player_names, ball_position, paddle_position, _hint_text(), delta)


## The only text during a match.
func _hint_text() -> String:
	return "YOU'RE OUT" if phase == Phase.PLAYING and not sim.is_alive(my_seat) else ""


## Sounds and shard bursts for things that just happened.
func _react_to(events: Array) -> void:
	var speed := clampf((sim.ball_vel.length() - ArenaSimulation.START_SPEED) / (ArenaSimulation.MAX_SPEED - ArenaSimulation.START_SPEED), 0.0, 1.0)
	for event in events:
		var where := Vector2(float(event.get("x", 0.0)), float(event.get("y", 0.0)))
		match str(event.get("type", "")):
			"paddle":
				Sound.play("paddle", 0.95 + speed * 0.85)
				court.paddle_hit(sim, where, int(event.get("seat", -1)))
				if int(event.get("seat", -1)) == my_seat:
					buzz(18)
			"wall":
				Sound.play("wall", 0.9 + speed * 0.35)
				court.wall_hit(sim, where)
			"whiff":
				if int(event.get("seat", -1)) == my_seat:
					Sound.play("whiff")


func _on_snapshot(data: Dictionary) -> void:
	if not phase in [Phase.PLAYING, Phase.OVER]:
		return
	var corners_before := court.corners_on_screen(sim.wall_count()) if sim.wall_count() >= 3 else PackedVector2Array()
	var change := online_view.take_snapshot(data)
	if change["first"]:
		court.start_match(sim)
		touch_controls.active = sim.is_alive(my_seat)
		if DisplayServer.is_touchscreen_available():
			touch_controls.show_hint()
		return
	if sim.wall_count() != change["order_before"].size():
		court.start_fold(sim, change["order_before"], corners_before)
		Sound.play("point")
		buzz(45)
	if sim.state == ArenaSimulation.STATE_OVER and phase != Phase.OVER:
		show_game_over(sim.winner)
