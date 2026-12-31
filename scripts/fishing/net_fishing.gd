class_name NetFishing
extends Node3D
## The landing net (#873): hold Use to hold it out over the water, creep up on some fish,
## and let go to scoop. It gets every fish that showed inside the ring as you let go, which
## light up while it's held out, and the splash sends off the rest.

signal scooped(caught: int)
## Emitted when a swing is over and the net is back, with where it dipped.
signal swung(at: Vector3)

const TOOL: HandTool = preload("res://data/tools/landing_net.tres")
const HERRING: Item = preload("res://data/items/herring.tres")
const MODEL: PackedScene = preload("res://assets/placeholder/tools/net.glb")
## How far ahead it dips and how wide it sweeps.
const AHEAD: float = 1.1
const SWEEP: float = 0.8
## How far over the water the ring lies, in metres.
const RING_LIFT: float = 0.05
## How many of a catch are seen lying in the net.
const SHOWN: int = 3
## How long a scoop takes, and when in it the net is under the fish, in seconds.
const SECONDS: float = 1.07
const DIPS: float = 0.34
## How long you admire the catch before it's put away.
const ADMIRE: float = 0.75
const PACE: float = 0.6
## How far the splash of it can be heard, in metres.
const SPLASH_NOISE: float = 7.0
## The hoop's middle in the net's own space.
const HOOP: Vector3 = Vector3(0, -0.2, -1.25)

@export var player: Player3D
## Moves the lantern aside while the net is in hand.
@export var grapple: Grapple

## Somebody who has a use for the catch: takes how many were caught, and answers how
## many of them they've had, so those don't go in the bag.
var put_by: Callable = Callable()
## What else a swing is for, away from water: a function returning the prompt, or "".
var elsewhere: Callable = Callable()

## Whether it's held out ready.
var is_ready: bool = false

var _swing: float = -1.0
var _dipped: bool = false
var _caught: int = 0
var _spot: Vector3 = Vector3.ZERO
var _net: Node3D = null
var _ring: MeshInstance3D = null
var _pose: NetPose = null
var _reselect: int = -1
var _reselect_in: int = 0

@onready var _detector: InteractionDetector3D = \
		player.get_node("InteractionDetector") as InteractionDetector3D
@onready var _character: CharacterModel = player.get_node("Model/Character") as CharacterModel


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var others: Callable = _detector.describe_miss
	_detector.describe_miss = func(who: Player3D) -> String:
		return _prompt() if is_in_hand() else str(others.call(who)) if others.is_valid() else ""
	(player.get_node("Duellist") as Duellist).hurt.connect(func(_halves: int) -> void: _drop())
	_net = MODEL.instantiate() as Node3D
	_net.top_level = true
	add_child(_net)
	_ring = MeshInstance3D.new()
	_ring.top_level = true
	var look: ShaderMaterial = Smell.lay_ring(_ring, SWEEP * 1.3)
	look.render_priority = 3
	look.set_shader_parameter(&"radius", SWEEP)
	look.set_shader_parameter(&"width", 0.1)
	look.set_shader_parameter(&"ink", 0.5)
	look.set_shader_parameter(&"tint", Color("fff1c4"))
	add_child(_ring)


func _unhandled_input(event: InputEvent) -> void:
	if PadPress.released(event, &"use_tool") and is_ready:
		get_viewport().set_input_as_handled()
		scoop()
	elif PadPress.pressed(event, &"use_tool") and can_use() \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		is_ready = true


func _physics_process(delta: float) -> void:
	# Let go while the game was paused, and nobody would have said.
	if is_ready and not (can_use() and Input.is_action_pressed("use_tool")):
		_drop()
	if is_ready:
		player.stride_factor *= PACE
		player.face_towards(player.global_position
				+ Vector3.FORWARD.rotated(Vector3.UP, player.camera_rig.view_yaw) * 4.0)
	if _swing < 0.0:
		return
	_swing += delta
	player.stride_factor = 0.0
	if not _dipped and _swing >= DIPS:
		_dipped = true
		_dip()
	if _swing >= SECONDS + (ADMIRE if _caught > 0 else 0.0):
		_swing = -1.0
		_put_away()
		swung.emit(_spot)


func _process(delta: float) -> void:
	if _reselect >= 0:
		_reselect_in -= 1
		if _reselect_in <= 0:
			player.toolbar.select(_reselect)
			_reselect = -1
	if grapple != null:
		grapple.lantern_aside = is_in_hand()
	_show(delta)


func is_in_hand() -> bool:
	var tool: HandTool = player.toolbar.selected_tool()
	return tool != null and tool.id == TOOL.id


func can_use() -> bool:
	return is_in_hand() and player.controls_enabled and not player.is_stumbling() and _swing < 0.0


## Whether there's water in front of them to dip it in.
func is_by_water() -> bool:
	var at: Vector3 = player.global_position + player.facing * AHEAD
	return FishingCove.at(get_tree(), at) != null


## Where it would dip now.
func spot() -> Vector3:
	var at: Vector3 = player.global_position + player.facing * AHEAD
	var cove: FishingCove = FishingCove.at(get_tree(), at)
	return cove.surface(at) if cove != null else at


func scoop() -> void:
	is_ready = false
	if not can_use():
		return
	_swing = 0.0
	_dipped = false
	_caught = 0
	# Settled now, by what the ring showed: the net takes a moment to come down.
	_spot = spot()
	for shoal: Shoal in _shoals():
		shoal.hold(_in_ring(shoal, _spot))


func _dip() -> void:
	if FishingCove.at(get_tree(), _spot) == null:
		scooped.emit(0)
		return
	for shoal: Shoal in _shoals():
		_caught += shoal.land()
	for i: int in mini(_caught, SHOWN):
		var fish: Node3D = Smell.show_food(ItemInstance.new(HERRING))
		fish.scale = Vector3.ONE * 1.1
		fish.position = HOOP + Vector3(0.06 * (i - 1), 0.05 * i - 0.08, 0.05 * (i % 2))
		fish.rotation = Vector3(0.4 * i, 1.9 * i, 0.5)
		fish.add_to_group(&"in_the_net")
		_net.add_child(fish)
	WaterSplash.make(player.get_parent(), _spot, 0.9)
	Sneaker.noise(get_tree(), _spot, SPLASH_NOISE)
	HookLauncher.rumble(0.3, minf(1.0, 0.2 + 0.25 * _caught), 0.15)
	scooped.emit(_caught)


## A checkpoint restores the bag. Discard an unfinished swing without paying it out.
func cancel_scoop() -> void:
	is_ready = false
	_swing = -1.0
	_dipped = false
	_caught = 0
	_reselect = -1
	_reselect_in = 0
	for shoal: Shoal in _shoals():
		shoal.hold([] as Array[int])
	for node: Node in get_tree().get_nodes_in_group(&"in_the_net"):
		if _net.is_ancestor_of(node):
			node.queue_free()
	_ring.hide()


func _put_away() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"in_the_net"):
		node.queue_free()
	var slot: int = player.toolbar.selected_index
	var gone: int = put_by.call(_caught) if put_by.is_valid() else 0
	for i: int in _caught - gone:
		var fish: ItemInstance = ItemInstance.new(HERRING)
		if player.toolbar.add(fish):
			_reselect = slot
			_reselect_in = 3
		else:
			# Fanned out, so a big catch doesn't land in one heap.
			var way: Vector3 = _ashore().rotated(Vector3.UP, (i % 7 - 3) * 0.3)
			ThrownFood.throw(player.get_parent(), player.global_position + Vector3.UP * 0.9,
					way * (1.6 + 0.4 * floorf(i / 7.0)), fish)
	_caught = 0


# Back up the beach, so a fish there's no room for doesn't go back in the sea.
func _ashore() -> Vector3:
	var cove: FishingCove = FishingCove.at(get_tree(), _spot)
	return -cove.global_basis.z if cove != null else player.facing


func _drop() -> void:
	is_ready = false
	# Nothing stays lit once it's down, whatever is in hand now.
	if _swing < 0.0:
		for shoal: Shoal in _shoals():
			shoal.light([] as Array[int])


func _shoals() -> Array[Shoal]:
	var found: Array[Shoal] = []
	for node: Node in get_tree().get_nodes_in_group(Sneaker.EARS):
		var shoal: Shoal = node as Shoal
		if shoal != null:
			found.append(shoal)
	return found


# The fish of [param shoal] that a net dipped at [param at] would take, as seen now.
func highlights(shoal: Shoal) -> bool:
	return is_ready and not _in_ring(shoal, spot()).is_empty()


func _in_ring(shoal: Shoal, at: Vector3) -> Array[int]:
	if FishingCove.at(get_tree(), at) != shoal.cove:
		return []
	var view: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = view.global_position if view != null else at + Vector3.UP * 10.0
	return shoal.seen_in(eye, at + Vector3.UP * RING_LIFT, SWEEP)


func _prompt() -> String:
	if is_ready:
		return "Let go to scoop"
	if not can_use():
		return ""
	if is_by_water():
		return "Hold out the net"
	return str(elsewhere.call()) if elsewhere.is_valid() else ""


func _show(delta: float) -> void:
	_ring.visible = is_ready
	if is_ready:
		_ring.global_position = spot() + Vector3.UP * RING_LIFT
	if _swing < 0.0 and is_in_hand():
		for shoal: Shoal in _shoals():
			var lit: Array[int] = []
			if is_ready:
				lit = _in_ring(shoal, spot())
			shoal.light(lit)
	var stack: CarriedStack3D = player.get_node_or_null("CarriedStack") as CarriedStack3D
	var drawn: Node3D = stack.get_node_or_null("Tool") as Node3D if stack != null else null
	if drawn != null and is_in_hand():
		# This stands in for the model a tool is usually shown by.
		drawn.visible = false
	if not is_instance_valid(_pose):
		_pose = NetPose.fit(_character, Game.look)
		# A change of clothes makes a new skeleton to fit it to, but it's the same character.
		if _pose != null and not _character.hands_placed.is_connected(_place):
			_character.hands_placed.connect(_place)
	# Out of the way while something else is being held up to look at.
	_net.visible = is_in_hand() and _pose != null and player.controls_enabled
	if _pose == null:
		return
	_pose.carry = move_toward(_pose.carry, 1.0 if _net.visible else 0.0, delta * 6.0)
	_pose.carried_for += delta
	var up: bool = is_ready or _swing >= 0.0
	_pose.amount = move_toward(_pose.amount, 1.0 if up else 0.0, delta * 6.0)
	_pose.braced = move_toward(_pose.braced,
			1.0 if up and player.travel.length() < 0.2 else 0.0, delta * 6.0)
	_pose.at = clampf(_swing, 0.0, _pose.length())


# Where the hands have hold of it.
func _place() -> void:
	if not is_instance_valid(_pose) or not _net.visible:
		return
	var rig: Skeleton3D = _character.skeleton
	var frame: Transform3D = rig.global_transform if Engine.is_in_physics_frame() \
			else rig.get_global_transform_interpolated()
	_net.global_transform = (frame * _pose.net()).orthonormalized()
