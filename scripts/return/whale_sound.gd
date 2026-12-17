extends Node
## Each cue starts from the same clock as its corresponding animation.
## Short tails may overlap, but a delayed frame never shifts the next attack.

const Chimes = preload("res://scripts/return/chimes.gd")
const START := [0.0, 3.0, 7.32, 10.6, 14.0]
const CUES := [
	preload("res://assets/return/whale/shadow.ogg"),
	preload("res://assets/return/whale/dive.ogg"),
	preload("res://assets/return/whale/jaws.ogg"),
	preload("res://assets/return/whale/fall.ogg"),
	preload("res://assets/return/whale/drop.ogg"),
]
const ECHO := preload("res://assets/return/whale/echo.ogg")

var _music: Chimes
var _next := 0
var _echo_time := -1.0


func build(game) -> void:
	_music = game.music
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_process(false)
	add_to_group(&"garden_music")


func _play(stream: AudioStream, late := 0.0) -> void:
	if late >= stream.get_length():
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = &"Effects"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	# Keep the transient on normal frames, align long skips with the picture.
	voice.play(late if late > 0.12 else 0.0)


func advance(t: float) -> void:
	while _next < START.size() and t >= START[_next]:
		_play(CUES[_next], t - START[_next])
		_next += 1
	# The orchard slowly disappears. Leave the loudest moment almost bare,
	# then let the score seep back in as the camera finds the falling drop.
	var gain := 1.0 - 0.65 * smoothstep(0.0, 1.42, t)
	gain -= 0.29 * smoothstep(2.98, 4.65, t)
	gain = lerpf(gain, 0.46, smoothstep(9.27, 12.3, t))
	_music.whale_gain = lerpf(gain, 1.0, smoothstep(13.71, 14.6, t))


func distant() -> void:
	# The whale may circle indefinitely while the player stays at the lookout.
	if _echo_time >= 0.0:
		return
	_echo_time = 0.0
	_play(ECHO)
	set_process(true)


func _process(delta: float) -> void:
	_echo_time += delta
	var depth := smoothstep(0.0, 0.42, _echo_time)
	_music.whale_gain = 1.0 - 0.51 * depth * (1.0 - smoothstep(2.4, 4.4, _echo_time))
	if _echo_time >= 4.4:
		_echo_time = -1.0
		set_process(false)


func silence() -> void:
	set_process(false)
	if is_instance_valid(_music):
		_music.whale_gain = 1.0
	for voice in get_children():
		voice.stop()
		voice.queue_free()


func _exit_tree() -> void:
	silence()
