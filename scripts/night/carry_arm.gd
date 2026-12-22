class_name CarryArm
extends Node3D
## One arm carrying one thing (#834). It rides on the model it was made for, so
## it turns and walks with them, and it moves the way a careful arm does: a
## little behind the body, and never quite still. What is carried is a child of
## [member grip], upright whatever the hand is doing. Free this to let go.

const Props = preload("res://scripts/night/night_props.gd")

## Where the arm rests, in the model's own space, and how much it bobs.
var rest: Vector3
var bob: float = 0.008
## Where the thing itself goes: at the hand, but not turned with it.
var grip: Node3D = Node3D.new()
var _where: Marker3D = Marker3D.new()
var _hold: HandHold
var _last: Vector3
var _speed: float = 0.0
var _stride: float = 0.0


## [param fingers] is the way the hand points and [param palm] the way it
## faces, both in the model's own space (forward is -Z).
static func carry(model: CharacterModel, left: bool, at: Vector3, fingers: Vector3,
		palm: Vector3, elbow: Vector3) -> CarryArm:
	var arm: CarryArm = CarryArm.new()
	arm._begin(model, left, at, lie(fingers, palm), elbow)
	return arm


## A hand lying with its fingers along [param fingers] and its palm to
## [param palm], as near as the two allow.
static func lie(fingers: Vector3, palm: Vector3) -> Basis:
	var y: Vector3 = fingers.normalized()
	var z: Vector3 = (palm - y * palm.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _begin(model: CharacterModel, left: bool, at: Vector3, how: Basis, elbow: Vector3) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = -1
	model.get_parent().add_child(self)
	rest = at
	position = at
	_where.basis = how
	add_child(_where)
	add_child(grip)
	_last = global_position
	if model.skeleton == null:
		return
	_hold = HandHold.take(model, left, _where)
	_hold.elbow_pole = elbow
	_hold.body = model.get_parent() as Node3D


## The hold itself, to say how the fingers close; null on a greybox.
func hold() -> HandHold:
	return _hold


func _exit_tree() -> void:
	if is_instance_valid(_hold):
		_hold.queue_free()


func _process(delta: float) -> void:
	var body: Node3D = get_parent_node_3d()
	var now: Vector3 = body.global_position
	if delta > 0.0:
		_speed = lerpf(_speed, minf(now.distance_to(_last) / delta, 4.0), 1.0 - exp(-8.0 * delta))
	_last = now
	_stride += delta * (1.4 + _speed * 3.6)
	var lift: float = bob * (0.35 + _speed)
	position = rest + Vector3(sin(_stride) * lift * 0.6, sin(_stride * 2.0) * lift, 0.0)


## The candle, on an open left hand held out in front.
static func candle(model: CharacterModel) -> CarryArm:
	var arm: CarryArm = carry(model, true, Vector3(-0.13, 0.94, -0.34), Vector3(0.55, 0.1, -1.0),
			Vector3(0.1, 1.0, 0.12), Vector3(-0.35, -1.0, 0.25))
	var fingers: HandHold = arm.hold()
	if fingers != null:
		fingers.palm_out = 0.03
		fingers.curl = Vector3(16, 22, 18)
		fingers.thumb = Vector3(-10, 10, 8)
	return arm


## A hand closed on a handle, for a rig whose hands are one flat piece: a
## modelled fist goes where the hand was. The handle is tipped by
## [param tipped] from upright.
static func fist(model: CharacterModel, left: bool, at: Vector3, fingers: Vector3,
		elbow: Vector3, tipped: Vector3, thing: Node3D) -> CarryArm:
	var side: float = 1.0 if left else -1.0
	var handle: Basis = Basis.from_euler(tipped)
	# A fist closes square to its handle, and the wrist follows the fist.
	fingers = (fingers - handle.y * fingers.dot(handle.y)).normalized()
	var arm: CarryArm = carry(model, left, at, fingers, handle.y.cross(fingers) * -side, elbow)
	arm.grip.add_child(thing)
	thing.basis = handle * thing.basis
	var closed: HandHold = arm.hold()
	if closed != null:
		closed.palm_out = 0.0
		closed.palm_along = 0.088
		closed.gone = true
		var glove: Node3D = Props.fist(left)
		arm.grip.add_child(glove)
		glove.basis = Basis(handle.y.cross(-fingers), handle.y, -fingers) * glove.basis
	return arm


## Both hands round a mug, for the warmth of it. Answers the two holds.
static func cup(model: CharacterModel, mug: Node3D, house: Node3D) -> Array[HandHold]:
	var both: Array[HandHold] = []
	if model.skeleton == null:
		return both
	for left: bool in [true, false]:
		var side: float = 1.0 if left else -1.0
		var where: Marker3D = Marker3D.new()
		mug.add_child(where)
		where.position.y = 0.055
		where.basis = lie(Vector3(-side * 0.35, 0.28, 0.9), Vector3(-side, 0.0, -0.1))
		var round_it: HandHold = HandHold.take(model, left, where)
		round_it.palm_out = 0.06
		round_it.palm_along = 0.06
		round_it.curl = HandHold.CUPPED
		round_it.body = house
		round_it.elbow_pole = Vector3(side * 0.5, -1.0, -0.3)
		both.append(round_it)
	return both
