class_name ClockworkCrab
extends CharacterBody3D
## Jo's clockwork crab (#908), wound up and set down: it trundles off the way you were
## facing, turning back from walls, drops and water, until its spring runs down. A real
## crab can't leave it alone and follows wherever it goes (see [member Smell.to_follow]).
##
## It's never lost or eaten: run down, it lies there to be picked up and wound again, on
## dry ground. You can't save while it's going, so it's always in a save.

signal ran_down(lying: Pickup3D)

const LOOK: PackedScene = preload("res://scenes/prototype/props/goods/clockwork_crab.tscn")
const MASK: int = 1 | IslandPiece.SOLID_LAYER
## How long the spring lasts, and how long before the end it begins to flag, in seconds.
const RUN_SECONDS: float = 18.0
const FLAGS: float = 3.0
const PACE: float = 1.1
const RADIUS: float = 0.13
## How far ahead it feels for the ground, and the biggest step down it will take, in metres.
const FEELS: float = 0.42
const STEP: float = 0.45
## How near the sea's level counts as wet, in metres.
const WET: float = 0.12
## How far round it turns from something in the way, in radians, and how fast.
const TURN: float = 2.0
const TURN_SPEED: float = 5.0
const STEP_RATE: float = 17.0
## How quickly it settles to the slope it is on, and how far its feet press into the sand.
const SETTLE: float = 9.0
const PRESS: float = 0.012

var item: ItemInstance = null
var left: float = RUN_SECONDS

var _smell: Smell = null
var _heading: float = 0.0
var _side: float = 1.0
var _dry: Vector3 = Vector3.ZERO
var _stuck: float = 0.0
var _model: Node3D = null
var _body: Node3D = null
var _key: Node3D = null
var _legs: Array[Node3D] = []


## Sets [param what] going at [param at], heading [param way].
static func wind_up(parent: Node, at: Vector3, way: Vector3, what: ItemInstance) -> ClockworkCrab:
	var toy: ClockworkCrab = (load("res://scenes/prototype/props/clockwork_crab.tscn") \
			as PackedScene).instantiate() as ClockworkCrab
	toy.item = what
	parent.add_child(toy)
	toy.global_position = at
	toy._heading = atan2(way.x, way.z)
	toy.rotation.y = toy._heading
	toy._dry = at
	toy.reset_physics_interpolation()
	return toy


func _ready() -> void:
	add_to_group(HomeKeeper.BUSY)
	collision_layer = 0
	collision_mask = MASK
	_model = LOOK.instantiate() as Node3D
	add_child(_model)
	_body = _model.find_child("Body*", true, false) as Node3D
	_key = _model.find_child("Key*", true, false) as Node3D
	for node: Node in _model.find_children("Legs*", "Node3D", true, false):
		_legs.append(node as Node3D)
	Traces.give(self, GroundPrints.Shape.PRICKS, 0.06, 0.15)
	if item == null:
		item = ItemInstance.new(load("res://data/items/clockwork_crab.tres") as Item)
	_smell = Smell.on(self, item)
	_smell.shows = false
	_smell.to_follow = true
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP) \
			+ get_tree().get_nodes_in_group(Player3D.GROUP):
		if node is PhysicsBody3D:
			add_collision_exception_with(node)
	var whir: AudioStreamPlayer3D = get_node_or_null(^"Whir") as AudioStreamPlayer3D
	if whir != null and whir.stream != null:
		whir.play()


## You can't save while it's on the move.
func is_busy() -> bool:
	return left > 0.0


## How much of its spring is left, from 1 to 0.
func wound() -> float:
	return clampf(left / RUN_SECONDS, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	left -= delta
	_smell.left = wound()
	if left <= 0.0 or global_position.y < _dry.y - 3.0:
		_run_down()
		return
	var pace: float = PACE * clampf(left / FLAGS, 0.25, 1.0)
	var way: Vector3 = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var turning: bool = absf(angle_difference(rotation.y, _heading)) > 0.1
	if not turning:
		if is_on_floor() and _can_stand(global_position):
			_dry = global_position
		if is_on_floor() and not _can_stand(global_position + way * FEELS) \
				or _stuck > 0.25:
			_turn_away()
	rotation.y = rotate_toward(rotation.y, _heading, TURN_SPEED * delta)
	var push: Vector3 = Vector3.ZERO if turning else way * pace
	velocity = Vector3(push.x, velocity.y - ThrownFood.gravity() * delta, push.z)
	var before: Vector3 = global_position
	move_and_slide()
	var went: float = (global_position - before).slide(Vector3.UP).length()
	_stuck = _stuck + delta if not turning and went < pace * delta * 0.3 else 0.0
	_lie_along_the_ground(delta)
	_scuttle(delta)


# Stands it on the slope, so that no foot hangs in the air.
func _lie_along_the_ground(delta: float) -> void:
	var up: Vector3 = get_floor_normal() if is_on_floor() else Vector3.UP
	var local_up: Vector3 = (global_basis.inverse() * up).normalized()
	var wanted: Quaternion = Quaternion(Vector3.UP, local_up)
	_model.quaternion = _model.quaternion.slerp(wanted, 1.0 - exp(-SETTLE * delta))
	# The ball it rolls on touches the slope beside its middle, not under it.
	_model.position = Vector3.UP * RADIUS - _model.basis.y * (RADIUS + PRESS)


# Round to one side, and the other side the next time, so it never paces a corner.
func _turn_away() -> void:
	_heading = wrapf(rotation.y + TURN * _side, -PI, PI)
	_side = -_side
	_stuck = 0.0


func _can_stand(at: Vector3) -> bool:
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.4, at + Vector3.DOWN * STEP, MASK, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(look)
	if hit.is_empty():
		return false
	var ground: Vector3 = hit["position"]
	var cove: FishingCove = FishingCove.at(get_tree(), ground)
	if cove != null and cove.is_under(ground + Vector3.UP * -WET):
		return false
	var sea: Sea = get_tree().get_first_node_in_group(&"sea") as Sea
	return sea == null or ground.y > FloatOnSea.surface_height(sea, ground) + WET


func _run_down() -> void:
	left = 0.0
	var lying: Pickup3D = Pickup3D.spawn(get_parent(), _dry, item)
	lying.rotation.y = rotation.y
	ran_down.emit(lying)
	queue_free()


func _scuttle(delta: float) -> void:
	var beat: float = left * STEP_RATE
	if _body != null:
		_body.rotation.z = sin(beat) * 0.05
	for i: int in _legs.size():
		_legs[i].position.y = maxf(0.0, sin(beat + PI * i)) * 0.02
	if _key != null:
		# It turns about its own shaft, which stands a little behind the middle.
		var shaft: Vector3 = Vector3(0.0, 0.0, -0.03)
		_key.basis = _key.basis.rotated(Vector3.UP, -delta * 5.0 * clampf(left / FLAGS, 0.2, 1.0))
		_key.position = shaft - _key.basis * shaft
