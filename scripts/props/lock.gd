class_name Lock
extends Node3D
## A lock on a door or a hatch. With [member key_flag] set (or none asked for),
## Interact opens it: the leaves swing, and what stood in the way is gone. Without
## it, it rattles, and says so once a try. [member opened_flag] remembers it.
##
## One key can open any number of these: give them the same [member key_flag].

signal opened
## Tried without the key.
signal rattled

## The flag that says you have the key: empty for a door that only wants opening.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var key_flag: StringName = &""
@export_custom(PROPERTY_HINT_NONE, "story:flag") var opened_flag: StringName = &""
@export var locked_words: String = "Locked"
@export var open_words: String = "Unlock"
## What swings, and how far each turns about its own origin, in degrees.
@export var leaves: Array[Node3D] = []
@export var turns: PackedVector3Array = PackedVector3Array()
## Hidden once it's open: the padlock.
@export var padlock: Node3D
## Solid until it's open.
@export var barrier: CollisionObject3D
@export var reach: Interactable3D
@export var swing_seconds: float = 1.5
@export var key_sound: AudioStream
@export var swing_sound: AudioStream
@export var rattle_sound: AudioStream
## How loud it all is, and the most it can be with your ear to it, in decibels.
@export var volume_db: float = -8.0
@export var loudest_db: float = -6.0

var is_open: bool = false

var _shut: Array[Basis] = []
var _rattle: float = 0.0
var _voice: AudioStreamPlayer3D
var _tween: Tween


func _ready() -> void:
	for leaf: Node3D in leaves:
		_shut.append(leaf.basis)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 5.0
	_voice.volume_db = volume_db
	_voice.max_db = loudest_db
	add_child(_voice)
	reach.interacted.connect(try_open)
	reach.describe_interact = func(_who: Player3D) -> String:
		return open_words if has_key() else locked_words
	Game.dialogue.flag_changed.connect(func(flag: StringName, value: int) -> void:
		if flag == opened_flag and (value != 0) != is_open:
			stand(value != 0))
	stand(opened_flag != &"" and Game.dialogue.is_set(opened_flag))


func _process(delta: float) -> void:
	if _rattle <= 0.0 or padlock == null:
		return
	_rattle = maxf(_rattle - delta, 0.0)
	padlock.rotation.z = 0.28 * sin(_rattle * 42.0) * _rattle


func has_key() -> bool:
	return key_flag == &"" or Game.dialogue.is_set(key_flag)


## Opens it for [param who] if they have the key. Returns whether it did.
func try_open(who: Player3D = null) -> bool:
	if is_open:
		return false
	if who != null:
		who.reach_out()
	if not has_key():
		_rattle = 0.6
		_play(rattle_sound)
		rattled.emit()
		return false
	is_open = true
	reach.enabled = false
	_play(key_sound)
	_tween = create_tween()
	# The hand gets there first.
	_tween.tween_interval(0.55 if key_sound != null else 0.3 if who != null else 0.0)
	_tween.tween_callback(func() -> void:
		if padlock != null:
			padlock.hide()
		_play(swing_sound))
	_tween.tween_method(_swing, 0.0, 1.0, swing_seconds).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_clear_the_way)
	if opened_flag != &"":
		Game.dialogue.set_flag(opened_flag)
	opened.emit()
	return true


## Open or shut at once, as a loaded voyage finds it.
func stand(open: bool) -> void:
	if _tween != null:
		_tween.kill()
	is_open = open
	reach.enabled = not open
	if padlock != null:
		padlock.visible = not open
	_swing(1.0 if open else 0.0)
	if barrier != null:
		barrier.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT


func _swing(share: float) -> void:
	for i: int in leaves.size():
		var turn: Vector3 = turns[i] * share
		leaves[i].basis = _shut[i] * Basis.from_euler(turn * (PI / 180.0))


func _clear_the_way() -> void:
	if barrier != null:
		barrier.process_mode = Node.PROCESS_MODE_DISABLED


func _play(sound: AudioStream) -> void:
	if sound != null:
		_voice.stream = sound
		_voice.play()
