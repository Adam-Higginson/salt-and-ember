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
## The open leaf fades out between these distances from the camera, or it would be all you saw,
## and wherever it comes between the camera and the player.
const LENS: float = 1.1
const LENS_CLEAR: float = 1.7
const FADE_SECONDS: float = 0.15
const CHEST: float = 1.1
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

var _faded: float = 0.0
var _shown_faded: float = 0.0
var _still_for: float = 0.0
var _last_at: Vector3

@onready var _hinge: Node3D = $Hinge
@onready var _shape: CollisionShape3D = $Solid/Shape
@onready var _sound: AudioStreamPlayer3D = $Sound


func _process(delta: float) -> void:
	var goal: float = 0.0
	var lens: Camera3D = get_viewport().get_camera_3d()
	if openness > 0.3 and lens != null:
		goal = _hides(lens.global_position)
	_faded = move_toward(_faded, goal, delta / FADE_SECONDS)
	if is_equal_approx(_faded, _shown_faded):
		return
	_shown_faded = _faded
	_hinge.visible = _faded < 0.98
	for node: Node in _hinge.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).transparency = _faded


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


# How much the open leaf is in the way of a camera there, 0 to 1.
func _hides(eye: Vector3) -> float:
	var from: Vector3 = _hinge.to_local(eye)
	var nearest: Vector3 = Vector3(clampf(from.x, 0.0, LEAF_WIDE), clampf(from.y, 0.0, TALL), 0.0)
	var amount: float = 1.0 - smoothstep(LENS, LENS_CLEAR, from.distance_to(nearest))
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	if player == null:
		return amount
	var to: Vector3 = _hinge.to_local(player.global_position + Vector3.UP * CHEST)
	if from.z * to.z < 0.0:
		var across: Vector3 = from.lerp(to, from.z / (from.z - to.z))
		if across.x > 0.0 and across.x < LEAF_WIDE and across.y < TALL:
			return 1.0
	return amount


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
