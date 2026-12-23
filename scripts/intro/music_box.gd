class_name MusicBox
extends CanvasLayer
## The twins' melody, first on the music box, then on the bells. No rhythm test.
## The opening conversations request a performance. Back lets the player ask again.

## Played the familiar phrase on the pocket flute outside either lesson.
signal home_tune_played

const OPEN: StringName = &"home_box_open"
const CLEAR: StringName = &"home_net_clear"
const AWAKE: StringName = &"home_lantern_awake"
const RING: StringName = &"home_bell_song_started"
const RUNG: StringName = &"home_bell_song"
const FREE: StringName = &"flute"
const NOTES: Array[StringName] = [
	&"move_left", &"move_up", &"move_right", &"move_down", &"interact",
]
## The same on the D-pad, which doesn't walk you about.
const PAD_NOTES: Array[StringName] = [
	&"ui_left", &"ui_up", &"ui_right", &"ui_down", &"interact",
]
const PITCHES: Array[int] = [69, 72, 71, 67, 76]

var _box_tone: AudioStreamWAV
var _flute_tone: AudioStreamWAV
var _player: Player3D
var _request: StringName = &""
var _next: int = 0
var _demo: int = -1
var _delay: float = 0.0
var _stick_held: bool = false

@onready var _face: MusicBoxFace = $Instrument
@onready var _tines: Array[AudioStreamPlayer] = [$A, $C, $B, $G, $E]


func _ready() -> void:
	hide()
	set_process_input(false)
	Game.dialogue.flag_changed.connect(_flag_changed)
	Game.dialogue.restored.connect(_restored)
	_check_request()


func _exit_tree() -> void:
	if is_playing():
		_close()


func _process(delta: float) -> void:
	if not is_playing():
		_begin(_pending())
		return
	if _demo < 0:
		return
	_delay -= delta
	if _delay <= 0.0:
		if _demo == Hum.MELODY.size():
			_demo = -1
			_face.display(_next)
		else:
			_strike(_demo, true)
			_delay = Hum.LENGTHS[_demo]
			_demo += 1


func _input(event: InputEvent) -> void:
	if not is_playing():
		return
	var back: bool = event is InputEventJoypadButton and event.is_pressed() and (
			event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if back or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()
		return
	if _request != FREE and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		_replay()
		return
	if event is InputEventJoypadMotion:
		# One note per deliberate push. Don't count the stream of axis updates.
		var stick: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var strength: float = stick.length()
		if strength < 0.3:
			_stick_held = false
		if _stick_held or strength < 0.65:
			return
	for index: int in _key_count():
		if plays(event, index):
			get_viewport().set_input_as_handled()
			_stick_held = event is InputEventJoypadMotion
			perform_note(index)
			return
	if event.is_pressed():
		get_viewport().set_input_as_handled()


## Whether [param event] plays note [param index].
static func plays(event: InputEvent, index: int) -> bool:
	if event is InputEventJoypadButton:
		return event.is_action_pressed(PAD_NOTES[index])
	return event.is_action_pressed(NOTES[index], false, event is InputEventJoypadMotion)


func is_playing() -> bool:
	return _request != &""


## The pocket flute is available after learning the tune. It never advances a quest.
func open_free_play() -> bool:
	if not Game.dialogue.is_set(AWAKE) or _pending() != &"":
		return false
	return _begin(FREE)


## The three keys from left to right are A, C and B. A new A can start a fresh try.
func perform_note(index: int) -> void:
	if not is_playing() or index < 0 or index >= _key_count():
		return
	_demo = -1
	if _request == FREE:
		_strike(index, false)
		_next = _next + 1 if index == _next else (1 if index == 0 else 0)
		if _next == Hum.MELODY.size():
			_next = 0
			home_tune_played.emit()
		return
	if index == _next:
		_next += 1
	else:
		_next = 1 if index == 0 else 0
	_strike(index, false)
	if _next == Hum.MELODY.size():
		var result: StringName = RUNG if _request == RING else AWAKE
		# The listener may immediately start the lantern's flight or a conversation.
		_close()
		Game.dialogue.set_flag(result)


## Leave the conversation available for another attempt.
func cancel() -> void:
	if is_playing():
		var request: StringName = _request
		_close()
		if request != FREE:
			Game.dialogue.clear(request)


func _key_count() -> int:
	return NOTES.size() if _request == FREE else Hum.MELODY.size()


func _begin(mode: StringName) -> bool:
	if mode == &"" or is_playing():
		return false
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.is_active():
		return false
	_player = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if not is_instance_valid(_player) or not _player.controls_enabled or not _player.can_process():
		return false
	_request = mode
	_player.controls_enabled = false
	_stick_held = false
	_next = 0
	_face.bells = mode == RING
	_face.flute = mode == FREE
	show()
	set_process_input(true)
	if mode == FREE:
		_face.display(0)
	else:
		_replay()
	return true


func _pending() -> StringName:
	if Game.dialogue.is_set(AWAKE):
		if Game.dialogue.is_set(RING) and not Game.dialogue.is_set(RUNG):
			return RING
	elif Game.dialogue.is_set(OPEN) and Game.dialogue.is_set(CLEAR):
		return OPEN
	return &""


func _flag_changed(flag: StringName, _value: int) -> void:
	if flag in [OPEN, CLEAR, AWAKE, RING, RUNG]:
		_check_request()


func _restored() -> void:
	if is_playing():
		_close()
	_check_request()


func _check_request() -> void:
	var pending: StringName = _pending()
	if is_playing() and pending != _request:
		_close()
	set_process(pending != &"")


func _close() -> void:
	hide()
	set_process_input(false)
	set_process(false)
	_request = &""
	if is_instance_valid(_player):
		_player.controls_enabled = true


func _replay() -> void:
	_demo = 0
	_delay = 0.05


func _strike(index: int, demo: bool) -> void:
	var tine: AudioStreamPlayer = _tines[index]
	if _request == FREE:
		if _flute_tone == null:
			_flute_tone = _tone(true)
		tine.stream = _flute_tone
	else:
		if _box_tone == null:
			_box_tone = _tone(false)
		tine.stream = _box_tone
	var octave: float = 0.5 if _request == RING else 1.0
	tine.pitch_scale = octave * Hum.pitch(PITCHES[index]) / 440.0
	tine.play()
	_face.display(_next, index, demo)


# A short brass attack over a ringing fundamental. The octave below is the tower.
static func _tone(flute: bool) -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.mix_rate = int(Hum.MIX_RATE)
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(sound.mix_rate * 2)
	for i: int in sound.mix_rate:
		var time: float = i / Hum.MIX_RATE
		var phase: float = TAU * 440.0 * time
		var level: float
		if flute:
			phase += 0.21 * sin(TAU * 5.2 * time)
			level = (sin(phase) + 0.09 * sin(2.0 * phase)) * exp(-3.5 * time)
			level *= minf(time * 38.0, 1.0)
		else:
			level = sin(phase) * exp(-4.5 * time) + 0.3 * sin(phase * 3.01) * exp(-13.0 * time)
			level *= minf(time * 200.0, 1.0)
		level *= minf(1.0, (1.0 - time) * 30.0)
		samples.encode_s16(i * 2, roundi(level * 20000.0))
	sound.data = samples
	return sound
