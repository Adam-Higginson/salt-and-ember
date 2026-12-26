class_name HeldProp
extends Node3D
## Something an islander works with or carries (#885): a watering can, a mallet,
## a basket. Its handles are marks in it, each with its Y along the handle
## towards the thumb and its Z out of the palm; the hands close on those
## ([HandClasp]).
##
## It rests in the world where it was put. [method take] has a hand reach for
## the handle, close, and lift it; [method put_back] does the same the other way
## round, so it is never seen popping into a hand. A second handle brings the
## other hand to it.

const PaintedProp := preload("res://scripts/art/painted_prop.gd")

## Emitted once it's in the hand, and once it's back where it rests.
signal taken
signal returned

## The handle the leading hand holds, how thick it is (its radius, in metres),
## and which hand.
@export var grip: Marker3D
@export var grip_radius: float = 0.012
@export var left_hand: bool = false
## Whether it hangs from its handle, its own weight keeping it upright.
@export var hangs: bool = false
## The handle for the other hand, if it takes two.
@export var second_grip: Marker3D
@export var second_radius: float = 0.012
## Set for something carried on the shoulder: the mark on it that lies there. The
## hand steadies it from above at [member grip].
@export var shoulder: Marker3D
## Whether it's carried upright in one hand while they walk: a broom.
@export var walks_upright: bool = false
## Seconds for the hand to get to it, and to come away with it.
@export var reach_seconds: float = 0.45
@export var lift_seconds: float = 0.4

var _rests: Transform3D
## Where it stood when the scene began.
var _first: Transform3D
var _lead: HandClasp
var _second: HandClasp
var _busy: Tween


func _ready() -> void:
	_rests = transform
	_first = transform
	PaintedProp.dress(self)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Whether somebody has it, or is reaching for it.
func is_held() -> bool:
	return is_instance_valid(_lead)


## The hand it goes with, or null.
func leading_clasp() -> HandClasp:
	return _lead


## Puts it straight in [param model]'s hands. Returns whether they could hold it.
func hold_now(model: CharacterModel) -> bool:
	if not _clasp(model):
		return false
	if shoulder != null:
		_lead.shouldered = 1.0
		_lead.amount = 1.0
	else:
		_lead.leads = true
	if _second != null:
		_second.amount = 1.0
	return true


## Has [param model] reach for it, close on it and lift it. Returns whether
## they've hands to do it with. [param reaching] is how long the hand takes to get
## there, in seconds, for a body that has to go down to it: [member reach_seconds]
## if it's below nothing.
func take(model: CharacterModel, reaching: float = -1.0) -> bool:
	if not _clasp(model):
		return false
	_open(_lead)
	var steps: Tween = _start()
	steps.tween_property(_lead, "amount", 1.0, _or_usual(reaching))
	steps.tween_property(_lead, "closed", 1.0, 0.16)
	if shoulder != null:
		# Off at once: they are already straightening, and it would be left behind.
		steps.tween_property(_lead, "shouldered", 1.0, lift_seconds) \
				.set_ease(Tween.EASE_OUT)
		steps.tween_callback(taken.emit)
		return true
	steps.tween_callback(func() -> void:
		_lead.lifted_from = global_transform
		_lead.gathered = 0.0
		# Straight up beside them, as it's carried, not swung through them.
		_lead.walks = walks_upright
		_lead.leads = true)
	steps.tween_property(_lead, "gathered", 1.0, lift_seconds)
	if _second != null:
		_open(_second)
	if _second != null and not walks_upright:
		steps.parallel().tween_property(_second, "amount", 1.0, lift_seconds)
		steps.tween_property(_second, "closed", 1.0, 0.16)
	# The arm is the animation's again only once it's up: sooner, the hand would be
	# ahead of the thing in it.
	if not walks_upright:
		if _second != null:
			steps.parallel()
		steps.tween_property(_lead, "amount", 0.0, 0.16)
	steps.tween_callback(taken.emit)
	return true


## Settles it for walking with, as [method take] leaves something that walks
## upright, or gets it ready to work with.
func carry(walking: bool) -> void:
	if not walks_upright or not is_held() or _lead.walks == walking:
		return
	var steps: Tween = _start().set_parallel()
	if walking:
		_lead.walks = true
	steps.tween_property(_lead, "amount", 1.0 if walking else 0.0, lift_seconds)
	if _second != null:
		steps.tween_property(_second, "closed", 0.0 if walking else 1.0, lift_seconds)
		steps.tween_property(_second, "amount", 0.0 if walking else 1.0, lift_seconds)
	if not walking:
		steps.chain().tween_callback(func() -> void: _lead.walks = false)


## Has whoever holds it set it down and let go: where it rests, or at
## [param there], which is where it rests from then on. [param reaching] is as for
## [method take].
func put_back(there: Node3D = null, reaching: float = -1.0) -> void:
	if there != null:
		var parent: Node3D = get_parent_node_3d()
		_rests = there.global_transform if parent == null \
				else parent.global_transform.affine_inverse() * there.global_transform
	if not is_held():
		returned.emit()
		return
	var steps: Tween = _start()
	if shoulder != null:
		steps.tween_callback(func() -> void: _lead.lifted_from = _rests_in_world())
		# It leaves the shoulder no sooner than they're on their way down.
		steps.tween_property(_lead, "shouldered", 0.0, _or_usual(reaching)) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		steps.tween_property(_lead, "closed", 0.0, 0.16)
		steps.tween_property(_lead, "amount", 0.0, lift_seconds * 0.5)
		steps.tween_callback(drop)
		return
	var going: float = _or_usual(reaching)
	if _second != null:
		steps.tween_property(_second, "closed", 0.0, 0.12)
		steps.tween_property(_second, "amount", 0.0, 0.2)
		going = maxf(going - 0.32, 0.3)
	steps.tween_callback(func() -> void: _lead.lifted_from = _rests_in_world())
	steps.tween_property(_lead, "gathered", 0.0, going)
	steps.parallel().tween_property(_lead, "amount", 1.0, 0.12)
	steps.tween_callback(func() -> void:
		_lead.leads = false
		_lead.gathered = 1.0
		_lead.walks = false
		transform = _rests)
	steps.tween_property(_lead, "closed", 0.0, 0.16)
	steps.tween_property(_lead, "amount", 0.0, lift_seconds)
	steps.tween_callback(drop)


## Where its handle is when it lies where it rests, or at [param there], in the world.
func handle_at_rest(there: Node3D = null) -> Vector3:
	var lies: Transform3D = _rests_in_world() if there == null else there.global_transform
	return lies.origin if grip == null else lies * (global_transform.affine_inverse() * grip.global_position)


## Lets go at once: it's back where it rests.
func drop() -> void:
	if _busy != null:
		_busy.kill()
	# Variant: a typed list of freed nodes kills a release build (#1063).
	for thing: Variant in [_lead, _second]:
		if is_instance_valid(thing):
			var hand: HandClasp = thing
			hand.queue_free()
	_lead = null
	_second = null
	transform = _rests
	returned.emit()


## Lets go of it and stands it where the scene has it, wherever a round has left it.
func start_again() -> void:
	_rests = _first
	drop()


func _clasp(model: CharacterModel) -> bool:
	if is_held() or grip == null:
		return false
	_lead = HandClasp.close_on(model, left_hand, grip, grip_radius)
	if _lead == null:
		return false
	_lead.thing = self
	_lead.hangs = hangs
	_lead.body = model
	_lead.shoulder = shoulder
	_lead.lifted_from = global_transform
	if second_grip != null:
		_second = HandClasp.close_on(model, not left_hand, second_grip, second_radius)
		_second.body = model
	return true


func _or_usual(reaching: float) -> float:
	return reach_seconds if reaching < 0.0 else reaching


func _rests_in_world() -> Transform3D:
	var parent: Node3D = get_parent_node_3d()
	return _rests if parent == null else parent.global_transform * _rests


func _open(hand: HandClasp) -> void:
	hand.closed = 0.0
	hand.amount = 0.0


func _start() -> Tween:
	if _busy != null:
		_busy.kill()
	_busy = create_tween()
	_busy.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _busy
