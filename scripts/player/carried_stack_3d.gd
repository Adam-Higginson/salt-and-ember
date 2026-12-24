class_name CarriedStack3D
extends Node3D
## Shows what's selected on the player's toolbar (what they hold) as a small
## model in the hero's left hand, the one the knife doesn't use. Until #206 it
## floated above his head, a leftover from the restaurant game; with no hand to
## hold it (the greybox body), it isn't shown at all.
##
## It turns with the hero (#207). A pot or pan is held by its handle, the
## bowl out in front of the hand; anything else sits in the palm. A tool
## other than the knife (the recipe book) is held the same way; the knife is
## the [Duellist]'s, in the other hand.
##
## Display only: it reads the player's [Arms] and rebuilds when they change,
## or when what's in the held pot changes (filled at the butt). A model that
## hasn't been shown yet is read on another thread first, so it comes to the
## hand a moment later rather than stopping the game.

## How far below the wrist the middle of the palm is, in metres: the item's
## middle sits there, so it's in the hand with the arm hanging.
@export var palm_drop: float = 0.08
## How big the item is in the hand, as a share of its model's size: the
## models are made for a table, a little big for one hand.
@export var held_scale: float = 0.55
## Where a pot's or pan's handle is gripped, along its length from the bowl's
## middle, in the model's own metres (before [member held_scale]).
@export var handle_grip: float = 0.42
## Where a tool held in the hand sits, in the hand bone's own space: the bone
## runs from the wrist along +Y to the knuckles, and the left hand's palm
## faces +X. The book stands along the fingers, its face against the palm,
## its middle just past the knuckles.
@export var tool_grip: Transform3D = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.04, 0.02, 0.0))
## Where a piece of food sits in the hand, in the hand bone's space: its base
## against the palm (+X), its middle level with the middle of the fingers.
@export var food_grip: Transform3D = Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(0.02, 0.07, 0.0))
## How high the handle is above the pot's base, in the model's own metres.
@export var handle_height: float = 0.12

## Where something carried in both hands stands, from the hero's feet, and where
## they hold it: its rim, out to each side and up from its base.
@export var front_place: Vector3 = Vector3(0.0, 0.62, -0.27)
@export var front_rim: Vector2 = Vector2(0.185, 0.175)

## Where the hand that holds something up like a torch goes, from the hero's feet, how
## far up its stem it's gripped, in the model's own metres, and how it leans.
@export var aloft_place: Vector3 = Vector3(-0.27, 0.98, -0.34)
@export var aloft_grip: float = 0.09
@export var aloft_lean: Vector3 = Vector3(-0.3, 0.0, 0.16)
@export var aloft_scale: float = 0.95

@export_group("Flask or jar")
## How far up from its foot a flask or jar is held, how far its middle is out from the
## wrist's side of the palm, and past the knuckles. tools/anim/drink_clips.py puts the
## hand round it with the same numbers: change one, change the other.
@export var flask_grip: Vector3 = Vector3(0.06, 0.012, 0.06)
## How the fingers and thumb close round it (see [HandHold]): a short hand, then a long one.
@export var flask_curl: Array[Vector3] = [Vector3(20, 10, 30), Vector3(26, 10, 15)]
@export var flask_thumb: Vector3 = Vector3(75, 59, 59)
@export var flask_thumb_axis: Array[Vector3] = [Vector3(-0.781, 0.396, 0.482),
		Vector3(-0.48, 0.386, 0.788)]
## Which way its foot points in the hand's own space: across to the little finger.
@export var flask_foot: Array[Vector3] = [Vector3(1, -0.216, -0.25), Vector3(1, -0.25, -0.109)]
## From the wrist to the knuckles, in metres, a hand counts as long.
@export var long_hand: float = 0.07
## Where it's carried, which way the fingers lie and which way its neck points,
## in the body's own space (forward is -Z). The drink begins from here.
@export var flask_place: Vector3 = Vector3(-0.19, 0.86, -0.27)
@export var flask_fingers: Vector3 = Vector3(0.25, -0.35, -1.0)
@export var flask_neck: Vector3 = Vector3(0.06, 1.0, -0.35)
@export var flask_elbow: Vector3 = Vector3(-0.75, -1.0, 0.45)
## How much of the arm the carry has: the rest swings with the stride.
@export_range(0.0, 1.0) var flask_steady: float = 0.88

## Whether what's held is being shown by something else just now ([HandCooking]).
var put_aside: bool = false

var _held: ItemInstance = null
# Whether what's held is still being read, so its model isn't built yet.
var _late: bool = false
# What each hand holds of it, while something's carried in both.
var _rims: Array[Node3D] = []
# Where the hand is, while something's held up like a torch.
var _torch: Marker3D = null
var _handle: Vector3 = Vector3.ZERO
# The arm that carries a flask or jar, while there's one in the hand.
var _flask_arm: CarryArm = null
# How the hand's own bone is turned from [member CharacterModel.left_hand]. Only told
# apart as the skeleton is posed, and always the same.
var _bone_lies: Basis = Basis.IDENTITY
var _knuckle: float = 0.0
# The cork while it's out, in the right hand, and how it lies there.
var _cork: Node3D = null
var _cork_lies: Transform3D = Transform3D.IDENTITY

@onready var _duel: Duellist = get_node_or_null("../Duellist") as Duellist

@onready var _player: Player3D = get_parent() as Player3D
@onready var _character: CharacterModel = \
		get_node_or_null("../Model/Character") as CharacterModel
@onready var _model: Node3D = get_node_or_null("../Model") as Node3D


func _ready() -> void:
	# Placed by hand every frame, where the hand is drawn: not interpolated.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	scale = Vector3.ONE * held_scale
	# The toolbar is the arms: one signal covers both what's held and which
	# slot is selected.
	_player.arms.changed.connect(_rebuild)
	if _character != null:
		_character.hands_placed.connect(_measure_hand)
		_character.hands_placed.connect(_place)
	# The scene is still loading: whatever is held can be read here and now.
	_hold(_player.arms.top())
	_build()


func _exit_tree() -> void:
	# For the toolbar's pictures and things on the ground too: they're only
	# read while there's a player.
	ThirdPartyModel.finish_fetching()


func _process(delta: float) -> void:
	if _late and _fetched():
		_late = false
		_build()
	_place()
	_carry_flask(delta)


func _place() -> void:
	var hand: Node3D = held_in()
	visible = hand != null and get_child_count() > 0 and _character.hold_up <= 0.0 and not put_aside \
			and (_duel == null or ((_duel.woodland_opponent == null or is_flask()) \
			and not _duel.showing_pan()))
	_hold_in_front(visible and _held != null and _held.item.both_hands)
	_hold_aloft(visible and _held != null and _held.item.held_aloft)
	# Put where the hand is drawn. Under the player it would be moved again, back to where
	# the player is drawn, and trail behind the hand on the run.
	if top_level != (visible and is_flask()):
		top_level = not top_level
	if not visible:
		return
	if _torch != null or not _rims.is_empty():
		return
	if is_flask():
		# Turns with the hand, all the way up to the mouth.
		var bone: Transform3D = Transform3D(hand.global_basis.orthonormalized() * _bone_lies,
				hand.global_position)
		var lies: Basis = _flask_lies()
		global_transform = bone * Transform3D(Basis(-lies.y, -lies.x, -lies.z),
				Vector3(0.0, _knuckle + flask_grip.y, _flask_out()) + lies.x * flask_grip.z)
		if is_instance_valid(_cork):
			_cork.global_transform = _character.right_hand.global_transform.orthonormalized() \
					* _cork_lies
		return
	var palm: Vector3 = _character.palm_contact(true)
	var centre: Vector3 = hand.global_position + Vector3.DOWN * palm_drop \
			if palm.is_zero_approx() else hand.to_global(palm)
	if _held == null or not _held.is_vessel():
		# A tool (the recipe book) or a piece of food moves with the hand
		# itself, swinging as he walks: the book flat against the palm, food
		# resting in it.
		var grip: Transform3D = tool_grip if _held == null else food_grip
		if not palm.is_zero_approx():
			grip.origin = palm + (Vector3(0.016, -0.065, 0.0) if _held == null \
					else Vector3(0.014, 0.0, 0.0))
		var hand_basis: Basis = hand.global_basis.orthonormalized()
		global_transform = Transform3D(hand_basis, hand.global_position) \
				* Transform3D(grip.basis.scaled(Vector3.ONE * held_scale), grip.origin)
		return
	# Turned the way the hero faces.
	if _model != null:
		global_basis = Basis(Vector3.UP, _model.global_rotation.y).scaled(Vector3.ONE * held_scale)
	if has_handle():
		# By the handle: the handle (+X) points back into the hand, the bowl
		# out in front of it, hanging a little below.
		global_basis = global_basis * Basis(Vector3.UP, deg_to_rad(-90.0))
		# The hanging hand closes below its knuckles on a horizontal handle.
		global_position = centre + Vector3.DOWN * 0.009 - global_basis * _handle
		return
	# Carry a level dish at its near rim, clear of the player's hip.
	var bowl: bool = _held.item.vessel_shape == Item.VesselShape.BOWL
	var rim: Vector3 = Vector3(0.0, 0.075, 0.13) if bowl else Vector3(0.0, 0.02, 0.18)
	global_position = centre - global_basis * rim


# Carries it in front, level, a hand on each side of its rim, or lets go.
func _hold_in_front(on: bool) -> void:
	if on:
		if _rims.is_empty():
			for side: float in [-1.0, 1.0]:
				var rim: Marker3D = Marker3D.new()
				rim.position = Vector3(side * front_rim.x, front_rim.y, 0.0)
				add_child(rim, false, Node.INTERNAL_MODE_BACK)
				_rims.append(rim)
			_character.grip_left = _rims[0]
			_character.grip_right = _rims[1]
			_character.grip = 1.0
		global_transform = _character.global_transform.orthonormalized().translated_local(front_place)
	elif not _rims.is_empty():
		if _character.grip_left == _rims[0]:
			_character.grip = 0.0
			_character.grip_left = null
			_character.grip_right = null
		for rim: Node3D in _rims:
			rim.queue_free()
		_rims.clear()


# Holds it up in front in the left hand, or lets go.
func _hold_aloft(on: bool) -> void:
	if on:
		if _torch == null:
			_torch = Marker3D.new()
			_torch.top_level = true
			add_child(_torch, false, Node.INTERNAL_MODE_BACK)
			_character.grip_left = _torch
			_character.grip = 1.0
		var stands: Transform3D = _character.global_transform.orthonormalized()
		_torch.global_transform = stands.translated_local(aloft_place)
		var leaning: Basis = stands.basis * Basis.from_euler(aloft_lean)
		var palm: Vector3 = held_in().to_global(_character.palm_contact(true))
		global_transform = Transform3D(leaning.scaled(Vector3.ONE * aloft_scale),
				palm - leaning.y * aloft_grip * aloft_scale)
	elif _torch != null:
		if _character.grip_left == _torch:
			_character.grip = 0.0
			_character.grip_left = null
		_torch.queue_free()
		_torch = null
		scale = Vector3.ONE * held_scale


## Pulls the cork of the flask in hand, which goes with the right hand, or puts it back.
func uncork(out: bool) -> void:
	if is_instance_valid(_cork):
		_cork.queue_free()
	_cork = null
	var stopper: Node3D = _stopper()
	if stopper == null:
		return
	stopper.visible = not out
	if out and is_instance_valid(_character) and is_instance_valid(_character.right_hand):
		_cork = stopper.duplicate() as Node3D
		_cork.visible = true
		_cork.top_level = true
		add_child(_cork, false, Node.INTERNAL_MODE_BACK)
		_cork.global_transform = stopper.global_transform
		_cork_lies = _character.right_hand.global_transform.orthonormalized().affine_inverse() \
				* stopper.global_transform


## The cork goes in a pocket: it's out of the flask still, but not in the hand.
func pocket_cork() -> void:
	if is_instance_valid(_cork):
		_cork.hide()


func _stopper() -> Node3D:
	return shown().find_child("Cork", true, false) as Node3D if shown() != null and is_flask() else null


# Ahead of there being a flask, so the hand is shut round it from its first frame.
func _measure_hand() -> void:
	if is_instance_valid(_flask_arm) or _character.skeleton == null:
		return
	var rig: Skeleton3D = _character.skeleton
	var wrist: int = rig.find_bone(_character.bone_name("hand_l"))
	var knuckle: int = rig.find_bone(_character.bone_name("middle_01_l"))
	if held_in() == null or wrist < 0 or knuckle < 0:
		return
	_knuckle = rig.get_bone_rest(knuckle).origin.y
	# The hand has just been put where the skeleton is drawn, which isn't always where it is.
	var drawn: Transform3D = rig.global_transform if Engine.is_in_physics_frame() \
			else rig.get_global_transform_interpolated()
	_bone_lies = held_in().global_basis.orthonormalized().inverse() \
			* (drawn * rig.get_bone_global_pose(wrist)).basis.orthonormalized()


# 0 for a short hand, 1 for a long one.
func _hand_size() -> int:
	return 1 if _knuckle > long_hand else 0


# A flask in the hand bone's own space, whose fingers go along Y and whose palm faces Z:
# X is the way to its foot, Y the way the fingers go round it and Z out from the palm.
func _flask_lies() -> Basis:
	var foot: Vector3 = flask_foot[_hand_size()].normalized()
	var round_it: Vector3 = Vector3.UP.slide(foot).normalized()
	return Basis(foot, round_it, foot.cross(round_it))


# How far the middle of it is from the wrist, out from the palm: a jar is wider.
func _flask_out() -> float:
	return flask_grip.x + (0.014 if _is_jar() else 0.0)


func _is_jar() -> bool:
	return _held.item.vessel_shape == Item.VesselShape.JAR


# Keeps the hand shut round a flask or jar, and the arm up with it unless a move
# (the drink itself, a roll, a jump) has the arm.
func _carry_flask(delta: float) -> void:
	if not visible or not is_flask():
		_let_go(delta)
		return
	if not is_instance_valid(_flask_arm):
		if _knuckle <= 0.0 and _character.skeleton != null:
			return
		var neck: Vector3 = flask_neck.normalized()
		var fingers: Vector3 = flask_fingers.slide(neck).normalized()
		var hand_lies: Basis = Basis(-neck, fingers, fingers.cross(neck)) * _flask_lies().inverse()
		_flask_arm = CarryArm.carry(_character, true, flask_place, hand_lies.y, hand_lies.z, flask_elbow)
		if _flask_arm.hold() == null:
			return
		_flask_arm.hold().amount = 0.0
	var hand: HandHold = _flask_arm.hold()
	if hand == null:
		return
	hand.palm_along = _knuckle + flask_grip.y
	hand.palm_out = _flask_out()
	var size: int = _hand_size()
	hand.curl = flask_curl[size]
	hand.thumb = flask_thumb * (0.8 if _is_jar() else 1.0)
	hand.thumb_axis = flask_thumb_axis[size].normalized()
	var free: bool = _character.pose in [CharacterModel.Pose.IDLE, CharacterModel.Pose.WALK] \
			and not _character.is_acting() and not _character.is_directed()
	hand.amount = move_toward(hand.amount, flask_steady if free else 0.0, delta * 8.0)


# The arm drops and the hand opens, rather than jumping there.
func _let_go(delta: float) -> void:
	if not is_instance_valid(_flask_arm):
		return
	var hand: HandHold = _flask_arm.hold()
	if hand != null and (hand.amount > 0.0 or not hand.thumb.is_zero_approx()):
		hand.amount = move_toward(hand.amount, 0.0, delta * 8.0)
		hand.curl = hand.curl.move_toward(Vector3(12, 15, 6), delta * 180.0)
		hand.thumb = hand.thumb.move_toward(Vector3.ZERO, delta * 1200.0)
		return
	_flask_arm.queue_free()
	_flask_arm = null


## Whether it's a flask or jar, held round its middle.
func is_flask() -> bool:
	return _held != null and Eater.is_eaten_from(_held.item)


## Whether the selected prop calls for fingers wrapped around a handle.
func has_handle() -> bool:
	return not _handle.is_zero_approx()


## The hand the item is held in, or null when there's no hand to hold it
## (the greybox body), so it isn't shown.
func held_in() -> Node3D:
	if _character == null or not is_instance_valid(_character.left_hand):
		return null
	return _character.left_hand


## The model shown now, or null.
func shown() -> Node3D:
	return get_child(0) as Node3D if get_child_count() > 0 else null


# Shows what's held now: at once if its model is in, or as soon as it is.
func _rebuild() -> void:
	var before: ItemInstance = _held
	_hold(_player.arms.top())
	_late = not _fetched()
	if not _late:
		_build()
	elif _held == null or _held != before:
		_clear()


func _hold(item: ItemInstance) -> void:
	_watch(_held, false)
	_held = item
	_watch(_held, true)


# Whether the model of what's held can be built without a pause; if not, it's
# being read on another thread.
func _fetched() -> bool:
	if _held != null:
		return ItemModel.fetch(_held)
	var tool: HandTool = _player.toolbar.selected_tool()
	return tool == null or _drawn_elsewhere(tool) or ThirdPartyModel.fetch(tool.model_path)


func _clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_handle = Vector3.ZERO


# Throws the old model away and builds one of what's held.
func _build() -> void:
	_clear()
	if _held != null:
		var item: Node3D = ItemModel.build(_held)
		add_child(item)
		if is_instance_valid(_cork) and _stopper() != null:
			_stopper().hide()
		if _held.is_vessel() and not _held.item.carried_whole:
			# The stand-in pot has two ears. The fitted pot has one long handle.
			var real: bool = item.has_node("Model")
			match _held.item.vessel_shape:
				Item.VesselShape.PAN:
					_handle = Vector3(0.32, 0.079 if real else 0.04, 0.0)
				Item.VesselShape.POT:
					_handle = Vector3(handle_grip, handle_height, 0.0) if real \
							else Vector3(0.2, 0.15, 0.0)
		return
	var tool: HandTool = _player.toolbar.selected_tool()
	if tool != null and not _drawn_elsewhere(tool):
		add_child(ItemModel.tool_model(tool))


# Follows what's in a held pot, so filling it shows.
func _watch(item: ItemInstance, watching: bool) -> void:
	if item == null or not item.is_vessel():
		return
	var signal_: Signal = item.contents.contents_changed
	if watching and not signal_.is_connected(_rebuild):
		signal_.connect(_rebuild)
	elif not watching and signal_.is_connected(_rebuild):
		signal_.disconnect(_rebuild)


# The knife is the [Duellist]'s to draw, and some tools are their scene's.
func _drawn_elsewhere(tool: HandTool) -> bool:
	return tool.placed_by_scene or _is_knife(tool)


func _is_knife(tool: HandTool) -> bool:
	return tool.element != null and tool.element.id == &"cut"
