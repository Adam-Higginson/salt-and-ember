class_name KnifeGift
extends CueHandler
## Grandad's knife changing hands (#862, #989). [code]@knife offer[/code] lays it
## flat on Nell's open palm, handle towards you; [code]@knife pass[/code] closes
## your hand round the handle and the knife goes with it;
## [code]@knife away[/code] puts it away, for the hold-up. Their bodies are
## Blender clips (tools/anim/knife_clips.py): this puts the two hands on the
## knife over them.

## Seconds into your take that your fingers have it.
const PASS_AT: float = 0.45
## The handle's middle in the knife's own space, where the tip is at -Z, the edge
## at -Y and the flats at ±X; and the spot on one flat that lies on Nell's palm.
const GRIP: Vector3 = Vector3(0.0, 0.028, -0.46)
const REST: Vector3 = Vector3(-0.008, 0.005, -0.8)
## The handle's radius in the hand, in metres.
const HANDLE_RADIUS: float = 0.012
## How far round to your right the handle is turned, in degrees: towards you, and
## across enough that your wrist stays straight taking it.
const ANGLE: float = 80.0
## How far her hand drops from under the knife as you take it, in metres.
const SINK: float = 0.09
## How big the knife is in a hand.
const HELD_SCALE: float = 0.35
## Nell's fingers and thumb, nearly flat under the blade, in degrees.
const FLAT: Vector3 = Vector3(8, 10, 8)
const FLAT_THUMB: Vector3 = Vector3(4, 4, 4)

## Who is giving it.
@export var giver: StringName = &"nell"

var _knife: Node3D = null
var _nell: CharacterModel = null
var _you: CharacterModel = null
var _palm: HandHold = null
var _fist: HandClasp = null
## Where her palm and your handle are this frame.
var _rest_mark: Marker3D = null
var _grip_mark: Marker3D = null
## How far your hand has gone from where its clip has it to the handle.
var _meet: float = 0.0
## Whether your hand has the knife, how its handle lay in your fist as you took
## it, and how it lies once you hold it properly: tip past your thumb, edge
## the way your knuckles face.
var _taken: bool = false
var _took: Transform3D = Transform3D.IDENTITY
var _held: Transform3D = Transform3D.IDENTITY
## How far her hand has dropped away from under it since.
var _leave: float = 0.0
var _sunk: float = 0.0
## Which way your forearm runs once your arm has reached: its clip says otherwise,
## and it's the reached one your wrist must stay straight with.
var _forearm: Vector3 = Vector3.ZERO
var _steps: Tween = null
## Her arms' coat fit, set aside while she hands it over.
var _sleeves: Dictionary[ArmReach, float] = {}


func cues() -> Array[StringName]:
	return [&"knife"]


## The knife while it is out, or null.
func knife() -> Node3D:
	return _knife if is_instance_valid(_knife) else null


## Your hand on its handle, or null: for tests.
func your_hand() -> HandClasp:
	return _fist if is_instance_valid(_fist) else null


## Whether your hand has the knife.
func is_taken() -> bool:
	return _taken


func _process(_delta: float) -> void:
	if knife() == null or not is_instance_valid(_palm) or not is_instance_valid(_fist):
		return
	var out: Vector3 = _you.global_position - _nell.global_position
	out = out.slide(Vector3.UP).normalized()
	# The way the handle points, towards you and your right.
	var butt: Vector3 = out.rotated(Vector3.UP, deg_to_rad(ANGLE))
	# Her wrist where the clip has it, the hand turned up, the blade lying on it.
	if not _taken:
		var hers: Transform3D = _clip_bone(_nell, "hand_r")
		var fingers: Vector3 = hers.basis.y.slide(Vector3.UP).normalized()
		_rest_mark.global_transform = Transform3D(
				Basis(fingers.cross(Vector3.UP), fingers, Vector3.UP),
				hers.origin + fingers * _palm.palm_along + Vector3.UP * _palm.palm_out)
		# Flat on her palm, not stood on its edge.
		var lies: Basis = Basis(Vector3.UP, butt.cross(Vector3.UP), butt) \
				.scaled(Vector3.ONE * HELD_SCALE)
		_knife.global_transform = Transform3D(lies, _rest_mark.global_position - lies * REST)
	else:
		# Her hand stays where it was and sinks, not up through the blade.
		_rest_mark.global_position.y -= (_leave - _sunk) * SINK
		_sunk = _leave
		_fist.carries_at = _took.interpolate_with(_held, _leave)
	# Your handle: from where the clip has your palm to the knife's own handle,
	# the thumb towards the blade, the wrist straight.
	var yours: Transform3D = _clip_bone(_you, "hand_r")
	var forearm: Vector3 = yours.origin - _clip_bone(_you, "lowerarm_r").origin
	var at: Vector3 = yours.origin + forearm.normalized() * 0.07 + Vector3.UP * 0.02
	if not _forearm.is_zero_approx():
		forearm = _forearm
	var thumb: Vector3 = -butt
	if not _taken:
		at = at.lerp(_knife.global_transform * GRIP, _meet)
	else:
		at = at.lerp(_grip_mark.global_position, _meet)
		# Yours now: the tip up, and the handle as far off your forearm as your
		# knuckles lie off your fingers, so your wrist is straight.
		var ahead: Vector3 = forearm.normalized()
		var square: float = _fist.finger_way().angle_to(Vector3.UP)
		var up: Vector3 = ahead * cos(square) + Vector3.UP.slide(ahead).normalized() * sin(square)
		thumb = thumb.lerp(up, 1.0 - _meet).normalized()
	_grip_mark.global_transform = Transform3D(
			HandClasp.rolled(thumb, _fist.finger_way(), forearm, Vector3.UP), at)


func _perform(_cue: StringName, args: PackedStringArray) -> void:
	var what: String = args[0] if not args.is_empty() else ""
	if what == "away" or is_skipping():
		_put_away()
	elif what == "offer":
		_offer()
	elif what == "pass":
		_pass()
	else:
		warn("@knife takes offer, pass or away, not '%s'" % what)


func _on_ended(_tree_id: StringName) -> void:
	_put_away()


func _on_skip_started() -> void:
	_put_away()


func _offer() -> void:
	_put_away()
	var player: Player3D = _player()
	if player == null:
		return
	# Wherever their knife is carried (it moves into the hand when they have one).
	var duellist: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	offer_between(_giver_model(),
			player.get_node_or_null(^"Model/Character") as CharacterModel,
			duellist.knife if duellist != null else null)


## Puts a copy of [param own] on [param nell]'s palm and starts [param you]
## reaching for it. Does nothing without both hands and the knife.
func offer_between(nell: CharacterModel, you: CharacterModel, own: Node3D) -> void:
	_put_away()
	_nell = nell
	_you = you
	if _nell == null or _you == null or _nell.skeleton == null or _you.skeleton == null \
			or own == null:
		return
	_rest_mark = Marker3D.new()
	add_child(_rest_mark)
	_grip_mark = Marker3D.new()
	add_child(_grip_mark)
	_palm = HandHold.take(_nell, false, _rest_mark)
	_palm.curl = FLAT
	_palm.thumb = FLAT_THUMB
	_palm.palm_out = 0.03
	_palm.body = _nell
	_palm.elbow_pole = Vector3(-0.7, -0.6, -0.4)
	_palm.amount = 0.0
	_fist = HandClasp.close_on(_you, false, _grip_mark, HANDLE_RADIUS)
	if _fist == null:
		_put_away()
		return
	_fist.body = _you
	_fist.elbow_pole = Vector3(0.5, -1.0, 0.4)
	_fist.closed = 0.0
	# Holding her sleeves clear of her cardigan swings her whole arm out, a hand's
	# width wide of yours. Reaching forward, they are clear of it anyway.
	for child: Node in _nell.skeleton.get_children():
		var arm: ArmReach = child as ArmReach
		if arm != null and arm.sleeve_clearance > 0.0:
			_sleeves[arm] = arm.sleeve_clearance
			arm.sleeve_clearance = 0.0
	_knife = own.duplicate() as Node3D
	add_child(_knife)
	_knife.top_level = true
	_knife.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_knife.show()
	_you.skeleton.skeleton_updated.connect(_note_forearm)
	_steps = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_steps.tween_property(_palm, "amount", 1.0, 0.45)
	_steps.tween_property(_fist, "amount", 1.0, 0.4)
	_steps.tween_property(self, "_meet", 1.0, 1.0).set_delay(0.45)


## Your fingers close and the knife goes with them (see [constant PASS_AT]).
func _pass() -> void:
	if knife() == null:
		return
	var mine: Node3D = _knife
	await get_tree().create_timer(PASS_AT - 0.2, false).timeout
	if knife() != mine or not is_instance_valid(_fist):
		return
	# Lines hurried through: the reach must not go on driving what this does.
	if _steps != null:
		_steps.kill()
	_steps = create_tween().set_trans(Tween.TRANS_SINE)
	_steps.tween_property(_fist, "closed", 1.0, 0.2)
	_steps.parallel().tween_property(_fist, "amount", 1.0, 0.2)
	_steps.parallel().tween_property(self, "_meet", 1.0, 0.2)
	_steps.tween_callback(func() -> void:
		_took = _knife.global_transform.affine_inverse() * _grip_mark.global_transform
		var edge: Vector3 = Vector3.DOWN * signf(_fist.finger_way().x)
		var held: Basis = Basis(edge, Vector3.FORWARD, edge.cross(Vector3.FORWARD))
		_held = Transform3D(held.scaled(Vector3.ONE / HELD_SCALE), GRIP)
		_fist.carries_at = _took
		_fist.carries = _knife
		_taken = true)
	_steps.tween_property(self, "_leave", 1.0, 0.55)
	_steps.parallel().tween_property(self, "_meet", 0.0, 0.8).set_delay(0.2)
	_steps.tween_property(_palm, "amount", 0.0, 0.6)


# Read as the skeleton is drawn, with your arm where it has reached to.
func _note_forearm() -> void:
	_forearm = _clip_bone(_you, "hand_r").origin - _clip_bone(_you, "lowerarm_r").origin


# Where [param bone] is now: as the clip has it, but for while the skeleton is
# being drawn, when it is where the hands have put it.
func _clip_bone(model: CharacterModel, bone: String) -> Transform3D:
	var rig: Skeleton3D = model.skeleton
	return rig.global_transform * rig.get_bone_global_pose(rig.find_bone(model.bone_name(bone)))


func _put_away() -> void:
	if _steps != null:
		_steps.kill()
	if _you != null and is_instance_valid(_you.skeleton) \
			and _you.skeleton.skeleton_updated.is_connected(_note_forearm):
		_you.skeleton.skeleton_updated.disconnect(_note_forearm)
	_forearm = Vector3.ZERO
	# Variant, not Node: a list of a type holding anything already freed kills a
	# release build before is_instance_valid is ever asked (#1063).
	for thing: Variant in [_knife, _palm, _fist, _rest_mark, _grip_mark]:
		if is_instance_valid(thing):
			var made: Node = thing
			made.queue_free()
	_knife = null
	_palm = null
	_fist = null
	_rest_mark = null
	_grip_mark = null
	_meet = 0.0
	_taken = false
	_leave = 0.0
	_sunk = 0.0
	for arm: ArmReach in _sleeves:
		if is_instance_valid(arm):
			arm.sleeve_clearance = _sleeves[arm]
	_sleeves.clear()


func _player() -> Player3D:
	return get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D


func _giver_model() -> CharacterModel:
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate != null and crewmate.person != null and crewmate.person.id == giver:
			return crewmate.get_node_or_null(^"Model/Character") as CharacterModel
	return null
