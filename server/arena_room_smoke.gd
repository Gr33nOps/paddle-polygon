extends SceneTree

const ROOM_MANAGER_SCRIPT = preload("res://room_manager.gd")

var failures: Array[String] = []
var sent: Array = []


func _initialize() -> void:
	_test_room_flow()
	_test_full_room()
	_test_held_hit()
	_test_public_rooms()
	_test_reported_blocks()
	if failures.is_empty():
		print("PONG arena room smoke: passed")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_room_flow() -> void:
	var manager = ROOM_MANAGER_SCRIPT.new()
	manager.configure(func(peer_id: int, message: Dictionary) -> void: sent.append([peer_id, message]))
	var code: String = manager.create_room(1, "ali")
	var room = manager.rooms[code]
	_check(_last_of(1, "arena_room").get("seat", -1) == 0 and room.host_peer == 1, "the creator takes the first seat and is the host")
	manager.handle_message(1, {"type": "start"})
	_check(not room.started and _last_of(1, "error").get("message", "") == "NEED AT LEAST 2 PLAYERS", "a match needs at least two players")
	_check(manager.join_room(2, code, "  sara!! "), "a friend joins with the code")
	_check(manager.join_room(3, code, ""), "a third friend joins")
	var lobby := _last_of(3, "arena_lobby")
	_check(lobby.get("names", []) == ["ALI", "SARA", "PLAYER 3"] and int(lobby.get("you", -1)) == 2 and int(lobby.get("host", -1)) == 0, "the lobby lists everyone's cleaned-up name")
	manager.handle_message(2, {"type": "start"})
	_check(not room.started, "only the host can start")
	manager.handle_message(1, {"type": "start"})
	_check(room.started and room.simulation.seat_count == 3 and room.simulation.wall_count() == 3, "three players start on a triangle")
	_check(_last_of(2, "arena_started").get("names", []) == ["ALI", "SARA", "PLAYER 3"], "everyone hears the match started, with the names")
	sent.clear()
	for _i in 30:
		manager.tick(1.0 / 60.0)
	_check(not _last_of(1, "arena_snapshot").is_empty(), "the room streams snapshots")
	_check(not manager.join_room(5, code, "late"), "nobody joins a match in progress")
	manager.disconnect_peer(2)
	_check(room.started and room.simulation.order == [0, 2], "a player who leaves mid-match is knocked out and the others play on")
	manager.disconnect_peer(1)
	_check(room.host_peer == 3, "the host passes on when the host leaves")
	manager.tick(1.0 / 60.0)
	_check(not room.started and room.simulation.winner == 2, "the last player left wins and the room waits again")
	_check(room.names == ["PLAYER 3"] and room.seats == [3], "people who left lose their seats after the match")
	_check(manager.join_room(6, code, "new"), "friends can join between matches")
	manager.disconnect_peer(3)
	manager.disconnect_peer(6)
	_check(not manager.rooms.has(code), "an empty room is removed")


func _test_full_room() -> void:
	var manager = ROOM_MANAGER_SCRIPT.new()
	manager.configure(func(_peer_id: int, _message: Dictionary) -> void: pass)
	var code: String = manager.create_room(1, "host")
	for peer_id in range(2, 11):
		manager.join_room(peer_id, code, "p%d" % peer_id)
	_check(manager.rooms[code].seats.size() == 10, "a room holds ten players")
	_check(not manager.join_room(11, code, "eleven"), "an eleventh player can't join")


func _test_held_hit() -> void:
	var manager = ROOM_MANAGER_SCRIPT.new()
	manager.configure(func(_peer_id: int, _message: Dictionary) -> void: pass)
	var code: String = manager.create_room(1, "a")
	manager.join_room(2, code, "b")
	manager.handle_message(1, {"type": "start"})
	var room = manager.rooms[code]
	var sim = room.simulation
	sim.state = sim.STATE_PLAY
	var end: float = sim.line_end(0)
	sim.ball_pos = Vector2(end + 120.0, 0.0)
	sim.ball_vel = Vector2(-600.0, 0.0)
	# The swing was made for a moment slightly ahead of the server's clock.
	manager.handle_message(1, {"type": "hit", "tick": sim.tick_number + 12})
	for _i in 14:
		room._apply_due_hits()
		sim.tick(1.0 / 120.0)
	_check(sim.ball_vel.x > 0.0, "a swing that reaches the server early is held until the moment the player saw")


func _test_public_rooms() -> void:
	sent.clear()
	var manager = ROOM_MANAGER_SCRIPT.new()
	manager.configure(func(peer_id: int, message: Dictionary) -> void: sent.append([peer_id, message]))
	var private_code: String = manager.create_room(1, "friend")
	var first: String = manager.quick_join(2, "a")
	_check(first != private_code and manager.rooms[first].public, "PLAY never lands in a private room; it opens a public one")
	_check(int(_last_of(2, "arena_lobby").get("starts_in", 0)) == -1, "alone in a public room: no countdown yet")
	_check(manager.quick_join(3, "b") == first, "the next PLAY joins the waiting public room")
	var room = manager.rooms[first]
	_check(room.countdown > 0.0 and int(_last_of(3, "arena_lobby").get("starts_in", -1)) == 10, "two players start a countdown")
	for _i in 6 * 60:
		manager.tick(1.0 / 60.0)
	_check(manager.quick_join(4, "c") == first and room.countdown >= 3.9, "someone joining late still gets a few seconds")
	manager.handle_message(4, {"type": "set_public", "public": false})
	_check(room.public, "only the host can make a room private")
	for _i in 5 * 60:
		manager.tick(1.0 / 60.0)
	_check(room.started and room.simulation.seat_count == 3, "a public room starts by itself")
	_check(manager.quick_join(5, "d") != first, "PLAY skips a public room mid-match")
	var other: String = str(manager.peer_rooms[5])
	manager.quick_join(6, "e")
	manager.handle_message(5, {"type": "set_public", "public": false})
	_check(not manager.rooms[other].public and manager.rooms[other].countdown < 0.0, "the host can make a room private, which stops the countdown")
	_check(manager.quick_join(7, "f") != other, "PLAY skips private rooms")
	manager.handle_message(1, {"type": "set_public", "public": true})
	_check(manager.rooms[private_code].public, "a friends' room can be opened to everyone")


## "If you blocked it on your screen, it counts", within limits.
func _test_reported_blocks() -> void:
	var sim_script = load("res://arena_simulation.gd")
	_check(_block_case(sim_script, 0.0, 0) == true, "a block the player reported a moment ago counts even if the server's paddle is a bit behind")
	_check(_block_case(sim_script, 0.0, 40) == false, "a report older than the grace time doesn't count")
	_check(_block_case(sim_script, 200.0, 0) == false, "a reported position too far for the paddle to reach doesn't count")
	_check(_block_case(sim_script, NAN, 0) == false, "with no report, a ball past the paddle is still a miss")


## Fires the ball just past the server's paddle on wall 0. The player reported
## a block at the ball's spot (plus extra, to test reach) ticks_ago ticks ago.
func _block_case(sim_script, extra: float, ticks_ago: int) -> bool:
	var sim = sim_script.new()
	sim.reset_match(3)
	sim.state = sim.STATE_PLAY
	var frame: Array[Vector2] = sim.wall_frame(0, 3)
	var center: float = sim.paddle_pos[sim.order[0]]
	var half: float = sim.paddle_length(3) * 0.5
	var contact: float = center + half + sim.BALL_RADIUS + 12.0
	if not is_nan(extra):
		sim.tick_number = 100
		sim.set_target(sim.order[0], contact + extra)
		sim.tick_number = 100 + ticks_ago
	sim.ball_pos = frame[0] + frame[1] * contact + frame[2] * (sim.contact_plane() + 12.0)
	sim.ball_vel = -frame[2] * 400.0
	for _i in 12:
		sim.advance_ball(1.0 / 120.0, false)
	return sim.hits == 1


func _last_of(peer_id: int, message_type: String) -> Dictionary:
	for index in range(sent.size() - 1, -1, -1):
		var entry: Array = sent[index]
		if entry[0] == peer_id and entry[1].get("type", "") == message_type:
			return entry[1]
	return {}


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
