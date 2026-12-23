class_name Starback
extends Node3D
## One passing whale. Each Marker3D child locates the middle of a crossing.
## The baked clip travels along local +Z. It never moves the player or camera.

const Passage := preload("res://scripts/sea/starback_passage.gd")
const MODEL: String = "res://assets/third_party/tripo/starback/Starback_01.glb"
const RETRY: float = 2.0

@export var walk: HomeWalk
@export var sea: Sea
## Seconds of free exploration before the first opportunity.
@export_range(0, 300, 1) var first_delay: float = 30.0
## Minimum seconds between sightings. Up to half as much again is added at random.
@export_range(1, 900, 1) var interval: float = 180.0
## Furthest route centre to consider, measured from the player in metres.
@export_range(1, 250, 1) var distance: float = 85.0
## In the Remote inspector, choose a marker then tick this once while exploring.
@export var preview_route: Marker3D
@export var preview_now: bool = false

var _wait: float
var _last: Marker3D
var _model: PackedScene
var _passage: Passage
## The sounds and the splash's baked points, held from the start: each passage lets
## go of them when it ends, and reading them again froze the game for 15 ms.
var _kept: Array[Resource] = []
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_wait = first_delay
	if not ResourceLoader.exists(MODEL):
		set_physics_process(false)
		return
	_model = load(MODEL) as PackedScene
	for path: String in Passage.SOUNDS.values() + [Passage.Spray.BAKE]:
		if ResourceLoader.exists(path):
			_kept.append(load(path))
	set_physics_process(_model != null)


func _physics_process(delta: float) -> void:
	var requested: bool = preview_now
	preview_now = false
	if not _exploring():
		if is_instance_valid(_passage):
			_finish()
		return
	if is_instance_valid(_passage):
		if _passage.advance(delta):
			_finish()
		return
	_wait -= delta
	if _wait > 0.0 and not requested:
		return
	var route: Marker3D = preview_route if requested else _choose_route()
	if not is_instance_valid(route):
		_wait = RETRY
		return
	_last = route
	_passage = Passage.new()
	add_child(_passage)
	_passage.global_transform = route.global_transform.orthonormalized()
	_passage.begin(sea, _model)


func _exploring() -> bool:
	return walk != null and sea != null and walk.phase == HomeWalk.Phase.ASHORE \
			and not walk.is_holding() and not walk.is_handing_over() \
			and walk.player != null and walk.player.controls_enabled \
			and walk.player.is_visible_in_tree() and is_visible_in_tree() \
			and (walk.conversation == null or not walk.conversation.is_active())


func _finish() -> void:
	_passage.stop()
	_passage.queue_free()
	_passage = null
	_wait = _random.randf_range(interval, interval * 1.5)


func _choose_route() -> Marker3D:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return null
	var choices: Array[Marker3D] = []
	for child: Node in get_children():
		var route: Marker3D = child as Marker3D
		if route == null or not route.visible:
			continue
		var centre: Vector3 = route.global_position + Vector3.UP
		if walk.player.global_position.distance_to(centre) > distance:
			continue
		if not camera.is_position_in_frustum(centre):
			continue
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				camera.global_position, centre, 1 | IslandPiece.SOLID_LAYER, [walk.player.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			choices.append(route)
	if choices.size() > 1:
		choices.erase(_last)
	if choices.is_empty():
		return null
	return choices[_random.randi_range(0, choices.size() - 1)]
