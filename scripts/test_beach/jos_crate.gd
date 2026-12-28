class_name JosCrate
extends Node3D
## Jo's crate of spice (#873). Prising it open takes a moment, too long with a
## crab at your heels.

signal opened

const SPICE: Item = preload("res://data/items/spice_packet.tres")

## How far the creaking carries, in metres.
const NOISE: float = 8.0
## How far the lid falls back when it gives, in radians.
const WIDE: float = -1.9

@export var reach: Interactable3D
@export var lid: Node3D
@export var prise_seconds: float = 2.0
@export var stay_within: float = 0.7

var is_open: bool = false

var _player: Player3D = null
var _from: Vector3 = Vector3.ZERO
var _done: float = 0.0
var _falling: Tween = null


func _ready() -> void:
	reach.describe_interact = func(_who: Player3D) -> String:
		return "" if is_open else "Prise open Jo's crate"
	reach.interacted.connect(func(who: Player3D) -> void:
		if not is_open and _player == null:
			_start(who))


## How far open it's been prised, from 0 to 1.
func progress() -> float:
	return clampf(_done / prise_seconds, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	if _player.global_position.distance_to(_from) > stay_within:
		_stop()
		return
	_done += delta
	Sneaker.noise(get_tree(), global_position, NOISE)
	lid.rotation.x = -0.35 * progress() + sin(_done * 30.0) * 0.03
	if _done < prise_seconds:
		return
	is_open = true
	_stop()
	_throw_back()
	Pickup3D.spawn(get_parent(), global_position + Vector3.BACK * 0.9, ItemInstance.new(SPICE))
	opened.emit()


func _start(who: Player3D) -> void:
	if _falling != null:
		_falling.kill()
	_player = who
	_from = who.global_position
	_done = 0.0
	(who.get_node("Duellist") as Duellist).hurt.connect(_on_hurt)
	(who.get_node("InteractionDetector") as InteractionDetector3D).set_busy("Prising it open...", "")


func _stop() -> void:
	(_player.get_node("Duellist") as Duellist).hurt.disconnect(_on_hurt)
	(_player.get_node("InteractionDetector") as InteractionDetector3D).clear_busy()
	_player = null
	if not is_open:
		_let_fall(0.0, 0.14)


func _on_hurt(_halves: int) -> void:
	_stop()


# Over it goes, with one small knock as it lands.
func _throw_back() -> void:
	_let_fall(WIDE, 0.34)
	_falling.tween_property(lid, ^"rotation:x", WIDE + 0.13, 0.08) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_falling.tween_property(lid, ^"rotation:x", WIDE, 0.08) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _let_fall(to: float, seconds: float) -> void:
	if _falling != null:
		_falling.kill()
	_falling = create_tween()
	_falling.tween_property(lid, ^"rotation:x", to, seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
