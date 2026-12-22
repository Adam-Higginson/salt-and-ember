extends Node
## Dot bolts for the bank as the lamps go out. Tom follows her up the jetty.
## Otis was in Nell's house that night (#834).

const SURGE: Shader = preload("res://shaders/jetty_surge.gdshader")

var _cloud: FogVolume
var _jetty: Node3D
var _dot: Islander
var _tom: Islander
var _cues: Tween
var _restore: Array[Callable] = []


func setup(world: HomeWaters) -> void:
	_jetty = world.get_node(^"Island/Jetty") as Node3D
	_dot = world.get_node(^"Islanders/Neighbours/Dot/Routine") as Islander
	_tom = world.get_node(^"Islanders/Fisherman/Routine") as Islander


func start() -> void:
	var fog: ShaderMaterial = ShaderMaterial.new()
	fog.shader = SURGE
	_cloud = FogVolume.new()
	_cloud.material = fog
	_cloud.size = Vector3(32, 18, 32)
	add_child(_cloud)
	_cloud.global_position = _jetty.global_position + Vector3(0, 2, 2)
	_cues = create_tween().set_parallel()
	var roll: Callable = func(front: float) -> void:
		fog.set_shader_parameter(&"front", front)
	_cues.tween_method(roll, 3.0, 19.0, 2.35).set_delay(16.95)
	_place(_dot, -0.42, -1.9, 15.95, 3.05)
	_place(_tom, -0.18, -4.15, 16.94, 3.5)
	# Once the fog has him there must be no line drawn round where he was.
	_cues.tween_callback(_tom.crewmate.set_present.bind(false)).set_delay(17.95)


func finish() -> void:
	_cues.kill()
	_cloud.queue_free()
	for restore: Callable in _restore:
		restore.call()
	_restore.clear()


func _place(resident: Islander, lane: float, along: float, delay: float, speed: float) -> void:
	var actor: Crewmate = resident.crewmate
	var walker: GroundWalker = resident.walker
	var reach: Interactable3D = actor.get_node(^"Reach") as Interactable3D
	var home: Transform3D = actor.global_transform
	var directed: bool = actor.directed
	var enabled: bool = reach.enabled
	var ground: bool = walker.follow_ground
	var pace: float = walker.speed
	_restore.append(func() -> void:
		actor.set_present(false)
		walker.stop()
		resident.animator.release_pose()
		walker.speed = pace
		walker.follow_ground = ground
		actor.global_transform = home
		actor.directed = directed
		reach.enabled = enabled)

	# Place them before the wide shot so nobody materialises halfway down the dock.
	actor.directed = true
	reach.enabled = false
	walker.stop()
	walker.follow_ground = false
	walker.speed = speed
	actor.global_position = _jetty.to_global(Vector3(lane, 1.1 + 0.023 * along, along))
	actor.look_at(actor.global_position - _jetty.global_basis.z)
	actor.rest()
	actor.set_present(true)
	actor.reset_physics_interpolation()
	# Follow the planks and the short ramp up to the bank, above the seabed.
	var route: PackedVector3Array = PackedVector3Array([
		_jetty.to_global(Vector3(lane, 1.16, 0.65)),
		_jetty.to_global(Vector3(lane, 1.17, 4.0)),
		_jetty.to_global(Vector3(lane, 1.62, 4.75)),
		_jetty.to_global(Vector3(lane, 1.6, 5.7)),
		_jetty.to_global(Vector3(-2.5, 1.6, 7.0 + lane)),
		_jetty.to_global(Vector3(-3.9, 2.35, 9.3 + lane)),
	])
	_cues.tween_callback(func() -> void:
		walker.walk_via(route)
		resident.animator.direct(&"Jog_Fwd", &"loop")
	).set_delay(delay)
