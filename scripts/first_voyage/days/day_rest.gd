class_name DayRest
extends Node
## Sleeping till morning, or waiting for an hour you'd like, at a [RestSpot]. Always the player's
## own choice, at a place they picked: nothing sends them here, and nothing is lost by it.
##
## The clock is moved once, telling everything daily about each night that went by, then the
## village is stood where it should be and the light changed, all behind the dark.

## The player has rested here, and everybody is where the new hour has them.
signal rested(spot: RestSpot, asleep: bool)

const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const TICK: AudioStream = preload("res://assets/audio/ui/click_002.wav")
const LIE_DOWN: AudioStream = preload("res://assets/audio/ui/linen.wav")
const SIT: AudioStream = preload("res://assets/audio/ui/leather.wav")
## The click is a much louder recording than the cloth and the leather.
const TICK_DB: float = -16.0

## The hours to choose from: what they're called, and when.
const HOURS: Array[String] = ["first light", "noon", "dusk", "midnight"]
## Noon is in time to hear the bell.
const MINUTES: PackedInt32Array = [6 * 60 + 20, 11 * 60 + 50, 18 * 60 + 40, 0]
const TO_DARK: float = 0.7
const IN_THE_DARK: float = 0.9
const TO_LIGHT: float = 1.1
## Sooner than this isn't worth choosing, in minutes: it's that time already.
const NOW: float = 20.0
## Standing right on the spot, resting comes before the boat beside it. In metres.
const ON_THE_SPOT: float = 1.0

## Whether they're choosing, or it's dark.
var is_busy: bool:
	get:
		return _choosing or _dark
var can_rest: Callable = func() -> bool: return true

var _choosing: bool = false
var _dark: bool = false
var _choice: int = 0
var _spot: RestSpot
var _spots: Array[RestSpot] = []
var _player: Player3D
var _clock: VoyageClock
var _notes: Notes
var _controls: int = 0
var _step: StickStep = StickStep.new()
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _shade: ColorRect = ColorRect.new()
var _fade: Tween


func setup(player: Player3D, clock: VoyageClock, notes: Notes, spots: Array[RestSpot]) -> void:
	_player = player
	_clock = clock
	_notes = notes
	_spots = spots
	var layer: CanvasLayer = CanvasLayer.new()
	# Under the notes, so the time shows on the dark.
	layer.layer = 84
	add_child(layer)
	add_child(_sound)
	layer.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.035, 0.03, 0.07, 0.0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.hide()


## The spot in reach, or null.
func here() -> RestSpot:
	for spot: RestSpot in _spots:
		if _player.is_on_floor() and _player.global_position.distance_to(spot.stands_at()) < spot.reach:
			return spot
	return null


## Whether they're standing right where they'd sit.
func is_on_the_spot() -> bool:
	var spot: RestSpot = here()
	return spot != null and _player.global_position.distance_to(spot.stands_at()) < ON_THE_SPOT \
			and not prompt().is_empty()


func prompt() -> String:
	if is_busy:
		return ""
	var spot: RestSpot = here()
	if spot == null or not can_rest.call():
		return ""
	return "Lie down for a while" if spot.bed else "Sit and watch the time go by"


## Asks which hour. A bed offers morning first; anywhere else, whatever comes next.
func use() -> void:
	if prompt().is_empty():
		return
	_spot = here()
	_choosing = true
	_controls = _player.take_controls()
	_choice = 0
	if not _spot.bed:
		for i: int in MINUTES.size():
			if _wait_for(i) < _wait_for(_choice):
				_choice = i


func choosing_prompt() -> String:
	if not _choosing:
		return ""
	return "◂  %s  ▸       %s   %s       %s   Get up" % [_says(_choice),
			InputGlyphs.name_of(&"interact"), "Sleep" if _spot.bed else "Wait",
			InputGlyphs.name_of(&"back")]


## Takes what the player pressed while choosing.
func choose(event: InputEvent) -> void:
	if not _choosing:
		return
	var step: int = _step.read(event)
	if step != 0:
		_choice = posmod(_choice + step, HOURS.size())
		_play(TICK, TICK_DB)
	elif event.is_action_pressed("interact"):
		_rest()
	elif event.is_action_pressed("menu_back") or event.is_action_pressed("ui_cancel"):
		_choosing = false
		_player.give_back_controls(_controls)


func _play(stream: AudioStream, volume_db: float) -> void:
	_sound.volume_db = volume_db
	_sound.stream = stream
	_sound.play()


func _says(i: int) -> String:
	if _spot.bed and i == 0:
		return "Until morning"
	return "Until %s" % HOURS[i]


# Minutes until an hour. One that's all but here means tomorrow's.
func _wait_for(i: int) -> float:
	var left: float = _clock.until(MINUTES[i])
	return left if left > NOW else left + VoyageClock.DAY


func _rest() -> void:
	_choosing = false
	_dark = true
	_play(LIE_DOWN if _spot.bed else SIT, 0.0)
	_notes.tell("", 0.0)
	# The last rest may still be coming to light.
	if _fade != null:
		_fade.kill()
	_shade.show()
	_fade = create_tween()
	_fade.tween_property(_shade, ^"color:a", 1.0, TO_DARK)
	await _fade.finished
	if _clock.until(MINUTES[_choice]) <= NOW:
		_clock.wait_until(MINUTES[_choice])
	_clock.wait_until(MINUTES[_choice])
	_player.global_position = _spot.global_position
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.camera_rig.look_along(-_spot.global_basis.z)
	rested.emit(_spot, _spot.bed)
	_notes.tell(_clock.says(), IN_THE_DARK + TO_LIGHT + 2.0)
	await get_tree().create_timer(IN_THE_DARK).timeout
	_fade = create_tween()
	_fade.tween_property(_shade, ^"color:a", 0.0, TO_LIGHT)
	_fade.tween_callback(_shade.hide)
	_player.give_back_controls(_controls)
	_dark = false
