extends Node3D
## A door of the watch house's. It opens inwards for anybody who comes up to it, player or not,
## stays open while anybody is in its way, and shuts behind the last of them.
##
## It can't trap or shove anybody: it's only solid when it is quite shut with nobody near, and
## stops being solid the moment somebody comes up, before it has begun to move.

## Shut, and standing open, in radians. Any wider and it would be in the wall.
const OPEN: float = 1.5
const SWING_SECONDS: float = 0.42
## The part of that it would sweep through them in.
const IN_THE_WAY: float = 1.2
## It doesn't wait for somebody who has only stopped near it.
const PATIENCE: float = 2.5
## Further up or down than this they're on another floor of the world.
const TALL: float = 2.4
## A camera this near the open leaf would see nothing else, so it isn't drawn.
const LENS: float = 0.9
const LEAF_WIDE: float = 0.97
const LATCH: AudioStream = preload("res://assets/audio/combat/impactWood_light_001.ogg")

## How near somebody is when it opens for them, from the middle of the doorway: to either side,
## before it and behind it. Somebody at the table or on the path isn't at the door.
@export var aside: float = 1.05
@export var out: float = 2.3
@export var indoors: float = 1.75

## How open it is, 0 to 1.
var openness: float = 0.0
## Whether it's open or opening.
var is_wanted: bool = false

var _still_for: float = 0.0
var _last_at: Vector3

@onready var _hinge: Node3D = $Hinge
@onready var _shape: CollisionShape3D = $Solid/Shape
@onready var _sound: AudioStreamPlayer3D = $Sound


func _process(_delta: float) -> void:
	var lens: Camera3D = get_viewport().get_camera_3d()
	if openness < 0.5 or lens == null:
		_hinge.visible = true
		return
	var from: Vector3 = _hinge.to_local(lens.global_position)
	from -= Vector3(clampf(from.x, 0.0, LEAF_WIDE), clampf(from.y, 0.0, 2.1), 0.0)
	_hinge.visible = from.length() > LENS


func _physics_process(delta: float) -> void:
	var was: bool = is_wanted
	is_wanted = _is_somebody_at_it(delta)
	if is_wanted and openness <= 0.0:
		_shape.disabled = true
	if is_wanted and not was:
		_latch(1.1)
	var goal: float = 1.0 if is_wanted else 0.0
	if openness == goal:
		return
	openness = move_toward(openness, goal, delta / SWING_SECONDS)
	_hinge.rotation.y = OPEN * smoothstep(0.0, 1.0, openness)
	if openness <= 0.0:
		_shape.disabled = false
		_latch(0.85)


## Whether anybody at all could walk through just now without touching it.
func is_solid() -> bool:
	return not _shape.disabled


func _is_somebody_at_it(delta: float) -> bool:
	var nearest: Vector3 = Vector3.INF
	for body: Node3D in _people():
		var here: Vector3 = to_local(body.global_position)
		if absf(here.y) > TALL or absf(here.x) > aside or here.z > out or here.z < -indoors:
			continue
		if Vector2(here.x, here.z).length() < IN_THE_WAY:
			_still_for = 0.0
			return true
		if here.length() < nearest.length():
			nearest = here
	if nearest == Vector3.INF:
		_still_for = 0.0
		return false
	_still_for = 0.0 if nearest.distance_to(_last_at) > 0.2 * delta else _still_for + delta
	_last_at = nearest
	return _still_for < PATIENCE


func _people() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(Player3D.GROUP):
		if node is Node3D:
			found.append(node as Node3D)
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var somebody: Crewmate = node as Crewmate
		if somebody != null and somebody.is_present():
			found.append(somebody)
	return found


func _latch(pitch: float) -> void:
	_sound.stream = LATCH
	_sound.pitch_scale = pitch * randf_range(0.95, 1.05)
	_sound.play()
