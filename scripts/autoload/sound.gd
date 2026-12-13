extends Node
## Plays the game's sound effects. Every one is made in LMMS (see
## tools/lmms/make_sounds.py): glassy tones tuned to A major pentatonic, so
## sounds that overlap stay in tune. Press M to mute.

const SOUNDS := {
	# name: volume 0..1 (the file is res://assets/audio/<name>.ogg)
	"paddle": 0.7,
	"wall": 0.4,
	"point": 0.6,
	"win": 0.6,
	"ui": 0.4,
	"nav": 0.3,
	"confirm": 0.45,
	"back": 0.4,
	"swing": 0.45,
	"whiff": 0.45,
	"start": 0.5,
	"shatter": 0.35,
	"join": 0.5,
}
## How many of one sound can ring at once (fast rallies overlap).
const VOICES := 4

var muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	muted = bool(Settings.load_config().get_value("audio", "muted", false))
	for sound_name in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.name = sound_name
		player.stream = load("res://assets/audio/%s.ogg" % sound_name)
		player.volume_db = linear_to_db(SOUNDS[sound_name])
		player.max_polyphony = VOICES
		add_child(player)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		toggle_mute()
		get_viewport().set_input_as_handled()


func play(sound_name: String, pitch: float = 1.0) -> void:
	if muted:
		return
	var player := get_node_or_null(sound_name) as AudioStreamPlayer
	if player:
		player.pitch_scale = clampf(pitch, 0.7, 1.9)
		player.play()


func play_win() -> void:
	play("win")


func toggle_mute() -> void:
	muted = not muted
	var config := Settings.load_config()
	config.set_value("audio", "muted", muted)
	Settings.save_config(config)
	play("ui")
