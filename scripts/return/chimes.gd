extends Node

## Ogg data stays compressed. Preload at scene load so arches never need a
## file read. The two pausable decks alternate during equal-power fades.
enum Cue { WINDOW, SPROUT, BELFRY, SUNDIAL, NURSERY, TIDE, CROWN, THUNDERFLOWER, DAWN }
const SCORE := [
	preload("res://assets/return/score/window.ogg"),
	preload("res://assets/return/score/sprout.ogg"),
	preload("res://assets/return/score/belfry.ogg"),
	preload("res://assets/return/score/sundial.ogg"),
	preload("res://assets/return/score/nursery.ogg"),
	preload("res://assets/return/score/tide.ogg"),
	preload("res://assets/return/score/crown.ogg"),
	preload("res://assets/return/score/thunderflower.ogg"),
	preload("res://assets/return/score/dawn.ogg"),
]
# Midpoints of the crossings into the glade, sun garden, three echo
# gardens and the court. Walking back changes the music at the same bridge.
const CROSSINGS := [-40.0, -63.0, -133.0, -233.0, -333.0, -433.0]
const FADE_SECONDS := 1.8
const MUSIC_GAIN := 0.36
enum Tone { PEEL, LAND }
# In ascending order of priority. A phrase is one pre-rendered sample, so
# there are no delayed notes to cancel or to leak through a pause.
enum Accent { BUD, SPIRE, SEED, CROSSING, LEARN, HOME }
const PHRASES := [
	preload("res://assets/return/signals/bud.wav"),
	preload("res://assets/return/signals/spire.wav"),
	preload("res://assets/return/signals/seed.wav"),
	preload("res://assets/return/signals/crossing.wav"),
	preload("res://assets/return/signals/learn.wav"),
	preload("res://assets/return/signals/home.wav"),
]
const ATTACK := 0.055
const RETIRE := 0.045
const MOTION := [
	preload("res://assets/return/contact/leap.wav"),
	preload("res://assets/return/contact/land.wav"),
]
var _voices: Array[AudioStreamPlayer] = []
var _front := AudioStreamPlayer.new()
var _tail := AudioStreamPlayer.new()
var _lead := AudioStreamPlayer.new()
var _previous := AudioStreamPlayer.new()
var _cue := -1
var _fade := 1.0
var _accent := -1
var _elapsed := 0.0
var _hold := 0.0
var _release := 0.0
var _duck := 1.0
var _start_gain := 1.0
var _target_gain := 1.0
var _home := false
var _hero: Node3D
var _sanctuary := false
var whale_gain := 1.0:
	set(value):
		whale_gain = value
		_update_decks()


func follow(hero: Node3D, sanctuary: bool) -> void:
	_hero = hero
	_sanctuary = sanctuary


static func preview_note() -> AudioStreamWAV:
	return PHRASES[Accent.BUD]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# A --script entry or scene change can inherit a live dungeon player.
	# A manually paused player resumes together with the whole tree on Esc.
	var cavern := SlimeGameSettings.current().get_node_or_null("CavernAmbience") as AudioStreamPlayer
	if cavern:
		cavern.stop()
	add_to_group(&"garden_music")
	get_tree().root.close_requested.connect(silence)
	for i in range(4):
		var player := AudioStreamPlayer.new()
		player.bus = &"Effects"
		add_child(player)
		_voices.append(player)
	for voice in [_lead, _previous]:
		voice.bus = &"Effects"
		add_child(voice)
	for deck in [_front, _tail]:
		deck.bus = &"Ambience"
		add_child(deck)
	_process(0.0)


func _exit_tree() -> void:
	silence()


func silence() -> void:
	# Stop before the settings service's quit delay so the mixer can drain.
	set_process(false)
	for deck in [_front, _tail, _lead, _previous]:
		deck.stop()
		deck.stream = null
	for voice in _voices:
		voice.stop()
		voice.stream = null


func _location() -> int:
	if _home:
		return Cue.DAWN
	if not _hero:
		return Cue.WINDOW
	if _sanctuary:
		return Cue.THUNDERFLOWER
	var z := _hero.position.z
	var here := Cue.SPROUT
	for boundary: float in CROSSINGS:
		# Two metres of leeway on either side prevent repeated starts when
		# the player doubles back for a seed or dodges on the bridge.
		if z > boundary + (2.0 if _cue > here else -2.0):
			break
		here += 1
	return here


func _process(delta: float) -> void:
	if _fade >= 1.0:
		var next := _location()
		if next != _cue:
			var previous := _front
			_front = _tail
			_tail = previous
			_fade = 1.0 if _cue == -1 else 0.0
			_cue = next
			_front.stream = SCORE[_cue]
			_front.volume_linear = MUSIC_GAIN if _fade == 1.0 else 0.0
			_front.play()
		elif _accent < 0:
			return
	if _accent >= 0:
		_mix_accent(delta)
	_fade = minf(1.0, _fade + delta / FADE_SECONDS)
	_update_decks()


func _update_decks() -> void:
	var gain := MUSIC_GAIN
	# Keep the stronger attenuation, even during a crossfade. Muting effects
	# also lifts their attenuation without changing the saved music setting.
	if _accent >= 0 or whale_gain < 1.0:
		gain *= lerpf(1.0, minf(_duck, whale_gain), _effects_level())
	_front.volume_linear = gain * sin(_fade * PI * 0.5)
	if _tail.stream:
		if _fade == 1.0:
			_tail.stop()
			_tail.stream = null
		else:
			_tail.volume_linear = gain * cos(_fade * PI * 0.5)


func leap(strength: float) -> void:
	if not _home:
		var power := clampf(strength, 0.0, 1.0)
		_play(Tone.PEEL, power * 2.0 - 1.0, -16.0 + power * 4.0)


func land(strength: float) -> void:
	if not _home:
		var power := clampf(strength, 0.0, 1.0)
		_play(Tone.LAND, 1.0 - power * 3.0, -20.0 + power * 10.0)


func bloom(index: int) -> void:
	_phrase(Accent.BUD, 0.77, 0.16, 0.37, [-5, 0, 4][posmod(index, 3)])


func spire(side: int) -> void:
	_phrase(Accent.SPIRE, 0.68, 0.31, 0.55, -5 if side == 0 else 0)


func opening() -> void:
	_phrase(Accent.CROSSING, 0.58, 0.56, 0.68)


func harvest() -> void:
	_phrase(Accent.SEED, 0.72, 0.79, 0.42)


func learned() -> void:
	_phrase(Accent.LEARN, 0.55, 0.75, 0.62)


func home() -> void:
	if _home:
		return
	_phrase(Accent.HOME, 0.50, 2.32, 0.92)
	_home = true


func _effects_level() -> float:
	var bus := AudioServer.get_bus_index(&"Effects")
	if bus < 0 or AudioServer.is_bus_mute(bus):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(bus)), 0.0, 1.0)


func _phrase(kind: Accent, gain: float, hold: float, release: float, pitch := 0) -> void:
	if _home or (kind <= _accent and _elapsed < _hold) or _effects_level() == 0.0:
		return
	# Never restart the envelope from full volume during a chain of triggers.
	_start_gain = _duck
	_target_gain = gain
	_hold = hold
	_release = release
	_accent = kind
	_elapsed = 0.0
	var spare := _previous
	_previous = _lead
	_lead = spare
	_lead.stream = PHRASES[kind]
	_lead.volume_linear = 1.0
	_lead.pitch_scale = pow(2.0, pitch / 12.0)
	_lead.play()


func _mix_accent(delta: float) -> void:
	_elapsed += delta
	if _previous.playing:
		_previous.volume_linear = 1.0 - smoothstep(0.0, RETIRE, _elapsed)
		if _elapsed >= RETIRE:
			_previous.stop()
	if _elapsed >= _hold + _release:
		_duck = 1.0
		_accent = -1
	elif _elapsed <= _hold:
		_duck = lerpf(_start_gain, _target_gain, smoothstep(0.0, ATTACK, _elapsed))
	else:
		_duck = lerpf(_target_gain, 1.0, smoothstep(_hold, _hold + _release, _elapsed))


func _play(tone: Tone, interval: float, db: float) -> void:
	for voice in _voices:
		if not voice.playing:
			voice.stream = MOTION[tone]
			voice.volume_db = db
			voice.pitch_scale = pow(2.0, interval / 12.0)
			voice.play()
			return
