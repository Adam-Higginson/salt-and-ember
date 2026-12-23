class_name Grapple
extends Node3D
## The line and hook (#873): fire it at wood, rope or iron and it takes you there.
## Let go part way, or fly past a mast, and you keep your speed, and you can fire
## again in the air. Something light comes to you instead. [HookAim] decides what
## it would catch.
##
## The player is moved with [method CharacterBody3D.move_and_slide] the whole way,
## so it can never take them through anything.

signal bit(caught: HookCatch)
signal let_go

enum State { READY, OUT, PULLING, BACK }

const TOOL: HandTool = preload("res://data/test_beach/hook.tres")
const MODEL: PackedScene = preload("res://assets/placeholder/tools/hook.glb")
const MARK: Shader = preload("res://shaders/hook_mark.gdshader")
const TO_IT: Color = Color("ff6b10")
const TO_YOU: Color = Color("35c9c0")
## How far the hook biting, and you flying, can be heard, in metres.
const BITE_NOISE: float = 14.0
const FLY_NOISE: float = 9.0
const LAND_NOISE: float = 8.0
## Getting nowhere for this long, or on the line for this long, lets go.
const BLOCKED_SECONDS: float = 0.2
const LONGEST: float = 3.0
## How fast you're going when the view is at its widest.
const RUSH_FROM: float = 6.5
const RUSH_FULL: float = 17.0
## How the lantern keeps up at full rush: out in front, on a tighter spring.
const LANTERN_AHEAD: float = -1.3
const LANTERN_STIFF: float = 420.0
const LANTERN_DAMPING: float = 40.0

@export var player: Player3D
@export var sneaker: Sneaker
@export var hook_speed: float = 75.0
@export var pull_speed: float = 19.0
@export var pull_gain: float = 75.0
## How much of your speed you keep as you fly on, and how much it lifts you.
@export_range(0.0, 1.0) var keep: float = 0.75
@export var lift: float = 5.5

var state: State = State.READY
## What it would catch if you fired now, or null.
var aim: HookCatch = null

var _finder: HookAim = null
var _caught: HookCatch = null
var _carrying: ItemInstance = null
var _tip: Vector3 = Vector3.ZERO
var _was_at: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _blocked: float = 0.0
var _flying: bool = false
var _flat_speed: Vector3 = Vector3.ZERO
var _look: int = 0
var _hook: Node3D = null
var _rope: MeshInstance3D = null
var _mark: MeshInstance3D = null
var _mark_look: ShaderMaterial = null
var _food: Node3D = null
var _arms_up: bool = false
# The slot to go back to, and in how many frames. Not at once: the toolbar would
# build a model of what's held and throw it away before it was drawn.
var _reselect: int = -1
var _reselect_in: int = 0
var _spirit: LanternSpirit = null
var _spirit_ahead: float = 0.0
var _spirit_keen: float = 0.0
var _spirit_stiff: float = 0.0
var _spirit_damping: float = 0.0

@onready var _detector: InteractionDetector3D = \
		player.get_node("InteractionDetector") as InteractionDetector3D
@onready var _character: CharacterModel = player.get_node("Model/Character") as CharacterModel


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_finder = HookAim.new(player)
	_spirit = player.get_node_or_null("LanternSpirit") as LanternSpirit
	if _spirit != null:
		_spirit_ahead = _spirit.follow_offset.z
		_spirit_stiff = _spirit.stiffness
		_spirit_damping = _spirit.damping
	var others: Callable = _detector.describe_miss
	_detector.describe_miss = func(who: Player3D) -> String:
		return _prompt() if is_in_hand() else str(others.call(who)) if others.is_valid() else ""
	(player.get_node("Duellist") as Duellist).hurt.connect(func(_halves: int) -> void: release(0.0))
	_hook = MODEL.instantiate() as Node3D
	add_child(_hook)
	_rope = MeshInstance3D.new()
	var cord: BoxMesh = BoxMesh.new()
	cord.size = Vector3(0.035, 0.035, 1.0)
	_rope.mesh = cord
	var hemp: StandardMaterial3D = StandardMaterial3D.new()
	hemp.albedo_color = Color("6b4a30")
	_rope.material_override = hemp
	add_child(_rope)
	_mark = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	_mark.mesh = quad
	_mark_look = ShaderMaterial.new()
	_mark_look.shader = MARK
	_mark_look.render_priority = 10
	_mark.material_override = _mark_look
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.extra_cull_margin = 20.0
	add_child(_mark)
	_show()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.PULLING:
		if event.is_action_pressed("jump") or event.is_action_pressed("use_tool"):
			get_viewport().set_input_as_handled()
			release(keep, lift * 0.7)
	elif is_in_hand() and player.controls_enabled and event.is_action_pressed("use_tool") \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		fire()


func _physics_process(delta: float) -> void:
	_time += delta
	_look += 1
	if _look % 3 == 0:
		aim = _find() if can_fire() else null
	match state:
		State.OUT:
			_fly_out(delta)
		State.PULLING:
			_pull(delta)
		State.BACK:
			_tip = _tip.move_toward(_hand(), hook_speed * delta)
			if _tip.distance_to(_hand()) < 0.3:
				_come_home()
	if _flying:
		_glide()


func _process(delta: float) -> void:
	_show()
	if _reselect >= 0:
		_reselect_in -= 1
		if _reselect_in <= 0:
			player.toolbar.select(_reselect)
			_reselect = -1
	var rig: CameraRig = player.camera_rig
	var fast: float = 0.0
	if state == State.PULLING or _flying:
		fast = player.velocity.length()
	else:
		for node: Node in get_tree().get_nodes_in_group(HookLine.GROUP):
			if (node as HookLine).is_ridden():
				fast = (node as HookLine).pace
	rig.rush = lerpf(rig.rush, smoothstep(RUSH_FROM, RUSH_FULL, fast), 1.0 - exp(-6.0 * delta))
	if _spirit != null:
		# He's off the moment the hook bites, or the camera would run into him.
		var keen: float = 1.0 if state == State.PULLING else rig.rush
		_spirit_keen = move_toward(_spirit_keen, keen, delta * (20.0 if keen > _spirit_keen else 3.0))
		_spirit.follow_offset.z = lerpf(_spirit_ahead, LANTERN_AHEAD, _spirit_keen)
		_spirit.stiffness = lerpf(_spirit_stiff, LANTERN_STIFF, _spirit_keen)
		_spirit.damping = lerpf(_spirit_damping, LANTERN_DAMPING, _spirit_keen)


func _exit_tree() -> void:
	if state == State.PULLING:
		_free_player()


func is_in_hand() -> bool:
	var tool: HandTool = player.toolbar.selected_tool()
	return tool != null and tool.id == TOOL.id


func can_fire() -> bool:
	return is_in_hand() and player.controls_enabled and not player.is_stumbling() \
			and (state == State.READY or (state == State.BACK and _carrying == null))


## Whether you're in the air with speed from the hook or a line.
func is_flying() -> bool:
	return _flying


## Fires at whatever's marked. Returns whether there was anything.
func fire() -> bool:
	if not can_fire():
		return false
	aim = _find()
	return fire_at(aim)


func fire_at(caught: HookCatch) -> bool:
	if caught == null or not can_fire():
		return false
	_caught = caught
	_tip = _hand()
	aim = null
	player.face_towards(caught.point)
	_enter(State.OUT)
	return true


## Lets go of a pull, keeping [param share] of the speed. Does nothing otherwise.
func release(share: float = 0.75, up: float = 0.0) -> void:
	if state != State.PULLING:
		return
	var speed: Vector3 = player.velocity * share
	speed.y = maxf(speed.y * 0.4, 0.0) + up
	_free_player()
	player.launch(speed)
	_flying = true
	_enter(State.BACK)
	let_go.emit()


func _find() -> HookCatch:
	return _finder.find(player.camera_rig.camera.global_transform)


func _fly_out(delta: float) -> void:
	if _caught.kind == HookCatch.Kind.FETCH:
		if not is_instance_valid(_caught.food) or not _caught.food.is_in_group(Smell.GROUP):
			_enter(State.BACK)
			return
		_caught.point = _caught.food.global_position
	_tip = _tip.move_toward(_caught.point, hook_speed * delta)
	if not _tip.is_equal_approx(_caught.point):
		return
	Sneaker.noise(get_tree(), _tip, BITE_NOISE)
	bit.emit(_caught)
	if _caught.kind == HookCatch.Kind.FETCH:
		_carrying = _caught.food.take()
		_food = Smell.show_food(_carrying)
		add_child(_food)
		_enter(State.BACK)
	elif not player.controls_enabled:
		# Somebody started a conversation, or knocked them down.
		_enter(State.BACK)
	else:
		_take_player()


func _take_player() -> void:
	var speed: Vector3 = player.velocity
	player.reset_motion()
	player.velocity = speed
	player.controls_enabled = false
	# The hook moves the player from here.
	player.set_physics_process(false)
	_was_at = player.global_position
	_blocked = 0.0
	_flying = false
	_detector.set_busy("", "Let go")
	_enter(State.PULLING)


func _pull(delta: float) -> void:
	if player.global_position.distance_to(_was_at) > 3.0:
		# A defeat or a scene moved them.
		_free_player()
		_enter(State.BACK)
		return
	var landing: bool = _caught.kind == HookCatch.Kind.LAND
	var to: Vector3 = _caught.goal - player.global_position
	if landing:
		# Over the lip, then down onto it.
		to.y += 0.7 if to.slide(Vector3.UP).length() > 0.6 else 0.1
	if to.length() < maxf(0.35, player.velocity.length() * delta * 1.2):
		_arrive()
		return
	player.velocity = player.velocity.move_toward(to.normalized() * pull_speed, pull_gain * delta)
	if landing and player.is_on_wall() and player.global_position.y < _caught.goal.y + 0.15:
		player.velocity = Vector3.UP * pull_speed * 0.6
	var before: Vector3 = player.global_position
	player.move_and_slide()
	_was_at = player.global_position
	player.face_towards(_caught.point if to.slide(Vector3.UP).length() > 0.5 \
			else player.global_position + player.velocity)
	sneaker.burst(FLY_NOISE)
	_blocked = _blocked + delta if before.distance_to(_was_at) < 1.5 * delta else 0.0
	if _blocked > BLOCKED_SECONDS or _time > LONGEST:
		release(0.0, 2.0)


func _arrive() -> void:
	match _caught.kind:
		HookCatch.Kind.LAND:
			player.velocity = player.velocity.slide(Vector3.UP)
			release(0.35)
		HookCatch.Kind.FLING:
			release(keep, lift)
		HookCatch.Kind.LINE:
			var speed: float = player.velocity.dot(_caught.line.direction(_caught.along))
			_free_player()
			_enter(State.BACK)
			_caught.line.ride(player, _caught.along, speed)
		_:
			release(0.0, 3.0)


# Flying on after letting go: a run out on landing, rather than a dead stop.
func _glide() -> void:
	if state == State.PULLING or not player.controls_enabled:
		_flying = false
	elif player.is_on_floor():
		_flying = false
		player.lunge(_flat_speed.limit_length(9.0) * 0.6)
		sneaker.burst(LAND_NOISE)
	else:
		_flat_speed = player.velocity.slide(Vector3.UP)


func _come_home() -> void:
	if _carrying != null:
		var slot: int = player.toolbar.selected_index
		if player.toolbar.add(_carrying):
			# Still holding the hook, ready for another go.
			_reselect = slot
			_reselect_in = 3
		else:
			ThrownFood.throw(player.get_parent(), _hand(), Vector3.ZERO, _carrying)
		_carrying = null
	if is_instance_valid(_food):
		_food.queue_free()
	_food = null
	_enter(State.READY)


func _free_player() -> void:
	_detector.clear_busy()
	player.set_physics_process(true)
	player.controls_enabled = true


func _enter(next: State) -> void:
	state = next
	_time = 0.0


func _hand() -> Vector3:
	return player.global_position + Vector3.UP * HookAim.HEAD


func _prompt() -> String:
	if state == State.PULLING:
		return "Let go"
	if aim == null:
		return ""
	match aim.kind:
		HookCatch.Kind.FETCH:
			return "Pull %s to you" % aim.food.item.item.display_name
		HookCatch.Kind.LINE:
			return "Hook the line"
	return "Fire the hook"


func _show() -> void:
	var marked: bool = aim != null and state in [State.READY, State.BACK]
	if marked:
		if not _mark.visible or _mark.global_position.distance_to(aim.point) > 6.0:
			_mark.global_position = aim.point
		_mark.global_position = _mark.global_position.lerp(aim.point, 0.35)
		_mark_look.set_shader_parameter(&"ember",
				TO_YOU if aim.kind == HookCatch.Kind.FETCH else TO_IT)
	_mark.visible = marked
	var out: bool = state != State.READY
	_hook.visible = out
	_rope.visible = out
	if _character != null and _arms_up != (state == State.PULLING):
		_arms_up = state == State.PULLING
		if _arms_up or player.controls_enabled:
			_character.hold_up = 1.0 if _arms_up else 0.0
	if not out:
		return
	var hand: Vector3 = player.get_global_transform_interpolated().origin + Vector3.UP * HookAim.HEAD
	if _character != null and is_instance_valid(_character.right_hand):
		hand = _character.right_hand.global_position
	var line: Vector3 = _tip - hand
	if line.length() < 0.05:
		return
	var up: Vector3 = Vector3.UP if absf(line.normalized().y) < 0.98 else Vector3.RIGHT
	var facing: Basis = Basis.looking_at(line, up)
	_rope.global_transform = Transform3D(facing.scaled_local(Vector3(1, 1, line.length())),
			hand + line * 0.5)
	# The hook's model points along -X.
	_hook.global_transform = Transform3D(facing.rotated(facing.y, -PI / 2.0), _tip)
	if is_instance_valid(_food):
		_food.global_position = _tip
