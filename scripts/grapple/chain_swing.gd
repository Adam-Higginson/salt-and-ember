class_name ChainSwing
extends RefCounted
## A weight on a chain (#1141): it falls, the chain stops it going further than its
## length, and whatever the chain hangs from can move. The chain only ever pulls. Used
## for hanging from a ring ([Grapple]) and riding under a cargo line ([HookLine]).

## Sums a tick is split into, so a fast swing keeps its energy.
const STEPS: int = 4

## Where the weight is: the player's feet.
var at: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var length: float = 0.0
var feel: SwingFeel = null

var _pivot: Vector3 = Vector3.ZERO


func _init(how: SwingFeel, from: Vector3, moving: Vector3, pivot: Vector3) -> void:
	feel = how
	at = from
	velocity = moving
	_pivot = pivot
	length = maxf(0.1, from.distance_to(pivot))


## Moves on by [param delta], hung from [param pivot], while the chain winds in or out to
## [param goal] and [param push] accelerates it.
func step(pivot: Vector3, goal: float, push: Vector3, damping: float, delta: float) -> void:
	var tick: float = delta / STEPS
	var moved: Vector3 = (pivot - _pivot) / STEPS
	var carried: Vector3 = moved / tick
	for i: int in STEPS:
		_pivot += moved
		length = move_toward(length, goal, feel.winding * tick)
		velocity += (Vector3.DOWN * feel.gravity + push) * tick
		# Only the swinging dies away, never the ride itself.
		velocity = carried + (velocity - carried) * exp(-damping * tick)
		at += velocity * tick
		var out: Vector3 = at - _pivot
		if out.length() > length:
			var way: Vector3 = out.normalized()
			at = _pivot + way * length
			var parting: float = (velocity - carried).dot(way)
			if parting > 0.0:
				velocity -= way * parting


## Something was in the way: the weight is really at [param here], going [param moving].
func bumped(here: Vector3, moving: Vector3) -> void:
	at = here
	velocity = moving


## Which way the body lies: along the chain, from feet to hands.
func up() -> Vector3:
	return at.direction_to(_pivot)


## Leans [param model] to lie along [param way] and face [param ahead], no faster than
## [param ease_rate] allows.
static func lean(model: Node3D, way: Vector3, ahead: Vector3, ease_rate: float,
		delta: float) -> void:
	var yaw: Basis = Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))
	var goal: Basis = Basis(Quaternion(Vector3.UP, way.normalized())) * yaw
	var now: Quaternion = model.global_basis.get_rotation_quaternion()
	model.global_basis = Basis(now.slerp(goal.get_rotation_quaternion(),
			1.0 - exp(-ease_rate * delta)))


## Shifts [param model] so that the hand with the chain, at [param hand] in the model's own
## space, is in line with it: the weight hangs under the hand, not beside it.
static func hang_by(model: Node3D, hand: Vector3, way: Vector3, delta: float) -> void:
	var body: Node3D = model.get_parent() as Node3D
	var beside: Vector3 = (model.global_basis * hand).slide(way.normalized())
	var goal: Vector3 = body.global_basis.inverse() * -beside.limit_length(0.7)
	model.position = model.position.lerp(goal, 1.0 - exp(-9.0 * delta))


## Stands [param model] up straight again after a swing.
static func stand_up(model: Node3D) -> Tween:
	var tween: Tween = model.create_tween().set_parallel()
	tween.tween_property(model, ^"rotation:x", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	tween.tween_property(model, ^"rotation:z", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	tween.tween_property(model, ^"position", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_SINE)
	return tween
