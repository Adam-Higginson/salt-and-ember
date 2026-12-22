extends Control
## An untimed echo of the lantern melody. Each push sounds one note.
signal shot_changed(shot: StringName)
signal learned
signal finished

const FONT: Font = preload("res://assets/fonts/title_font.tres")
const GOLD: Color = Color("ffce72")
const INK: Color = Color("16212a")
const DIRECTIONS: Array[Vector2] = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT]
const NOTES: int = 3

var next: int = 0
var shot: StringName = &"song"
var elapsed: float = 0.0
var _wait: float = 0.46
var _demo: int = -1
var _stick: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _cut(to: StringName) -> void:
	shot = to
	elapsed = 0.0
	shot_changed.emit(shot)


func _process(delta: float) -> void:
	elapsed += delta
	_wait -= delta
	queue_redraw()
	match shot:
		&"song":
			if _wait <= 0.0:
				_demo += 1
				if _demo == NOTES:
					_cut(&"echo")
				else:
					_sing(0, _demo)
					_wait = Hum.LENGTHS[_demo]
		&"together":
			modulate.a = 1.0 - smoothstep(0.0, 0.15, elapsed)
			if elapsed >= 1.42:
				_cut(&"draught")
		&"draught":
			if elapsed >= 4.2:
				set_process(false)
				finished.emit()


func _input(event: InputEvent) -> void:
	var stick: bool = event is InputEventJoypadMotion
	if stick:
		var push: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if push.length() < 0.3:
			_stick = false
		if _stick or push.length() < 0.65:
			return
	for i: int in NOTES:
		if not event.is_action_pressed(MusicBox.NOTES[i], false, stick):
			continue
		_stick = stick
		get_viewport().set_input_as_handled()
		if shot == &"echo" and i == next:
			_sing(1, next)
			next += 1
			if next == NOTES:
				_sing(2, i)
				_cut(&"together")
				learned.emit()
		return


func _sing(who: int, index: int) -> void:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.stream = tone(who, index)
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


## A quieter octave for Nell. The twins enter slightly apart in pitch and time.
static func tone(who: int, index: int) -> AudioStreamWAV:
	var length: float = Hum.LENGTHS[index]
	if who != 0 and index == NOTES - 1:
		length += 0.65
	var delay: float = 0.075 if who == 2 else 0.0
	var count: int = ceili((length + delay) * Hum.MIX_RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var pitch: float = Hum.pitch(Hum.MELODY[index]) * [0.5, 1.0, 1.004][who]
	var phase: float = 0.0
	for i: int in count:
		var t: float = i / Hum.MIX_RATE - delay
		if t < 0.0:
			continue
		var envelope: float = smoothstep(0, 0.085, t) * smoothstep(0, 0.21, length - t)
		phase += TAU * pitch / Hum.MIX_RATE * (1.0 - 0.02 * exp(-34.0 * t)
				+ 0.004 * sin(TAU * (4.6 + who * 0.32) * t))
		var warmth: float = 0.35 if who == 0 else 0.14
		var wave: float = sin(phase) + warmth * sin(2 * phase) + 0.06 * sin(3 * phase)
		var gain: float = [0.21, 0.135, 0.105][who]
		data.encode_s16(i * 2, roundi(32767.0 * wave * envelope * gain))
	return _recording(data)


## A pair of strokes across the water. The close pitches beat against each
## other as the brighter, inharmonic partials die away.
static func ship_bell() -> AudioStreamWAV:
	var gap: int = roundi(0.68 * Hum.MIX_RATE)
	var count: int = roundi(3.1 * Hum.MIX_RATE)
	var data: PackedByteArray = []
	data.resize((count + gap) * 2)
	for i: int in count:
		var t: float = i / Hum.MIX_RATE
		var phase: float = TAU * 521.0 * t
		var body: float = (sin(phase) + 0.65 * sin(phase * 1.003)) * exp(-1.76 * t)
		var rim: float = (sin(phase * 2.02) + 0.48 * sin(phase * 2.71)) * exp(-3.6 * t)
		var strike: float = sin(phase * 3.94) * exp(-15.0 * t)
		var wave: float = (0.081 * body + 0.095 * rim + 0.068 * strike) * smoothstep(0.0, 0.004, t)
		var sample: int = roundi(32767.0 * wave * (1.0 - smoothstep(2.8, 3.1, t)))
		data.encode_s16(i * 2, data.decode_s16(i * 2) + sample)
		data.encode_s16((i + gap) * 2, roundi(0.82 * sample))
	return _recording(data)


static func _recording(data: PackedByteArray) -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = int(Hum.MIX_RATE)
	sound.data = data
	return sound


func _draw() -> void:
	if shot == &"draught" or (shot == &"together" and elapsed > 0.15):
		return
	draw_set_transform(Vector2(size.x * 0.5, size.y - 29), 0.0, Vector2.ONE * 0.75)
	var centre: Vector2 = Vector2.ZERO
	var demo: bool = shot == &"song"
	var focus: int = _demo if demo else next
	var caption: String = "Listen to Nell" if demo else "Hum it back"
	if shot != &"together":
		for offset: int in [2, 0]:
			draw_string(FONT, centre + Vector2(-140, -35 + offset), caption,
					HORIZONTAL_ALIGNMENT_CENTER, 280, 18, Color.BLACK if offset else Color("ffebcb"))
	draw_line(centre + Vector2(-88, 0), centre + Vector2(88, 0), GOLD, 1.5, true)
	for i: int in NOTES:
		var point: Vector2 = centre + Vector2((i - 1) * 61, 0)
		var active: bool = i == focus
		var lit: bool = i < focus or (demo and active)
		if active:
			draw_circle(point, 26.0 + sin(elapsed * 5.0) * 2.0, Color(1, 0.68, 0.22, 0.24))
		draw_circle(point, 21, GOLD if active or lit else Color("af9678"), true, -1, true)
		draw_circle(point, 19, GOLD if lit else INK, true, -1, true)
		var dir: Vector2 = DIRECTIONS[i]
		var tip: Vector2 = point + dir * 9
		var base: Vector2 = point + dir
		var wing: Vector2 = dir.orthogonal() * 8
		var ink: Color = INK if lit else (GOLD if active else Color("af9678"))
		draw_line(point - dir * 9, tip, ink, 3, true)
		draw_polyline(PackedVector2Array([base - wing, tip, base + wing]), ink, 3, true)
