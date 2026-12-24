class_name HeatherSmoke
extends Node3D
## The smoke off a lit bundle of heather (#907). It goes where the bundle goes: in your
## hand, or lying where you threw it. Put away, it only smoulders. It burns for
## [member burn_seconds] and then there's nothing left of it.
##
## The bundle is an ordinary thing on the toolbar. Which one is lit isn't saved: come back
## to a voyage and it has gone out, and can be lit again.

signal lit
signal burnt_out

const GROUP: StringName = &"heather_smoke"
const HEATHER: Item = preload("res://data/items/heather.tres")
## How far up the bundle the ember is, in metres, before the hand's own scale.
const TIP: float = 0.31
## The last of it burns thin, for this many seconds, so you can see it's going.
const GUTTERS: float = 12.0

@export var player: Player3D
@export var burn_seconds: float = 60.0

var _bundle: ItemInstance = null
var _left: float = 0.0
var _out: bool = false
var _place: Vector3 = Vector3.ZERO

@onready var _puffs: GPUParticles3D = $Puffs
@onready var _ribbon: GPUParticles3D = $Ribbon
@onready var _ember: MeshInstance3D = $Ember
@onready var _hiss: AudioStreamPlayer3D = get_node_or_null(^"Hiss") as AudioStreamPlayer3D


func _ready() -> void:
	add_to_group(GROUP)
	top_level = true
	_show()


## Whether [param thing] is heather that isn't lit already.
func can_light(thing: ItemInstance) -> bool:
	return thing != null and thing.item.id == HEATHER.id and thing != _bundle


func light(thing: ItemInstance) -> void:
	if not can_light(thing):
		return
	_bundle = thing
	_left = burn_seconds
	_follow()
	_show()
	lit.emit()


func put_out() -> void:
	_bundle = null
	_left = 0.0
	_out = false
	_show()


## Whether there's smoke in the air now.
func is_smoking() -> bool:
	return _bundle != null and _out


func is_lit() -> bool:
	return _bundle != null


## How much of it is left to burn, from 1 to 0.
func left() -> float:
	return _left / burn_seconds


## Where the smoke is coming from.
func at() -> Vector3:
	return _place


func _physics_process(delta: float) -> void:
	if _bundle == null:
		return
	# Being read to, or shown something, shouldn't cost you your minute.
	if player.controls_enabled:
		_left -= delta
	_follow()
	if _left <= 0.0:
		_burn_out()
	_show()


func _process(_delta: float) -> void:
	if not is_smoking():
		return
	var held: Node3D = _in_hand()
	if held != null:
		_place = held.global_transform * Vector3(0.0, TIP, 0.0)
	global_position = _place


# Finds the bundle, wherever it has got to.
func _follow() -> void:
	_out = false
	if player.toolbar.top() == _bundle:
		_out = true
		if _in_hand() == null:
			_place = player.global_position + Vector3.UP
		return
	for index: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_item(index) == _bundle:
			return
	var lying: Smell = _on_the_ground()
	if lying != null:
		_out = true
		_place = lying.global_position + Vector3.UP * 0.1


func _in_hand() -> Node3D:
	if player.toolbar.top() != _bundle:
		return null
	var carried: CarriedStack3D = player.get_node_or_null(^"CarriedStack") as CarriedStack3D
	return carried.shown() if carried != null and carried.visible else null


func _on_the_ground() -> Smell:
	for node: Node in get_tree().get_nodes_in_group(Smell.GROUP):
		var smell: Smell = node as Smell
		if smell != null and smell.item == _bundle:
			return smell
	return null


func _burn_out() -> void:
	var lying: Smell = _on_the_ground()
	if lying != null:
		lying.take()
	for index: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_item(index) == _bundle:
			player.toolbar.take_item(index)
	put_out()
	burnt_out.emit()


func _show() -> void:
	var smoking: bool = is_smoking()
	var strong: float = clampf(_left / GUTTERS, 0.25, 1.0)
	_puffs.emitting = smoking
	_ribbon.emitting = smoking
	_puffs.amount_ratio = strong
	_ember.visible = smoking
	_ember.scale = Vector3.ONE * strong
	if _hiss != null and _hiss.playing != smoking:
		_hiss.playing = smoking
