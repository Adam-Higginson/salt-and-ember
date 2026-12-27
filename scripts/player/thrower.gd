class_name Thrower
extends Node3D
## The player's throwing arm (#873). They can throw the food they're
## holding, and the knife is always ready: it's back in hand once the food has
## gone, and it cuts even beside something you could pick up.
## Hold Use to throw
## further; dots and a ring on the sand show where it will go.

## Anything in this group can keep the throw off the button prompts while what's in hand is
## wanted for something else, with [code]hides_throw_prompt(held: ItemInstance) -> bool[/code].
## The throw itself still works.
const HUSH: StringName = &"throw_hushers"
const NEAR: float = 2.5
const FAR: float = 13.0
const FULL_SECONDS: float = 0.9
const DOTS: int = 12
const DOT_LOOK: Shader = preload("res://shaders/ember_dot.gdshader")
## The landing mark, in metres.
const RING: float = 0.55
## How steeply they throw, in degrees.
const THROW_DEGREES: float = 38.0
## How far down it looks for somewhere to land, in metres.
const DROP: float = 14.0

@export var player: Player3D
## The story flags food can be thrown between, or empty for any time.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var from_flag: StringName = &""
@export_custom(PROPERTY_HINT_NONE, "story:flag") var until_flag: StringName = &""

var _aiming: bool = false
var _held: float = 0.0
# The slot whose item was in hand last frame, or -1 for none.
var _food_slot: int = -1
var _ring: MeshInstance3D = null
var _dots: Array[MeshInstance3D] = []

@onready var _detector: InteractionDetector3D = \
		player.get_node("InteractionDetector") as InteractionDetector3D
@onready var _duellist: Duellist = player.get_node("Duellist") as Duellist


func _ready() -> void:
	_detector.describe_miss = _prompt
	_ring = MeshInstance3D.new()
	var look: ShaderMaterial = Smell.lay_ring(_ring, RING * 1.4)
	look.set_shader_parameter(&"radius", RING)
	look.set_shader_parameter(&"width", 0.16)
	look.set_shader_parameter(&"ink", 0.8)
	look.set_shader_parameter(&"tint", Color("ff5a10"))
	look.set_shader_parameter(&"ember", true)
	_ring.hide()
	add_child(_ring)
	var ember: QuadMesh = QuadMesh.new()
	ember.size = Vector2.ONE * 0.36
	var glow: ShaderMaterial = ShaderMaterial.new()
	glow.shader = DOT_LOOK
	for i: int in DOTS:
		var dot: MeshInstance3D = MeshInstance3D.new()
		dot.mesh = ember
		dot.material_override = glow
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.scale = Vector3.ONE * lerpf(0.55, 1.0, i / float(DOTS - 1))
		dot.hide()
		add_child(dot)
		_dots.append(dot)


func _unhandled_input(event: InputEvent) -> void:
	if PadPress.released(event, &"use_tool") and _aiming:
		get_viewport().set_input_as_handled()
		throw()
	elif PadPress.pressed(event, &"use_tool") and can_throw() \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		_aiming = true
		_held = 0.0
	elif PadPress.pressed(event, &"use_tool") and _knife_is_blocked() \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		_duellist.press_knife()


func _process(delta: float) -> void:
	_draw_knife_when_empty()
	# Let go while the game was paused, and nobody would have said.
	if _aiming and not (can_throw() and Input.is_action_pressed("use_tool")):
		_aiming = false
	_ring.visible = _aiming
	for dot: MeshInstance3D in _dots:
		dot.visible = _aiming
	if not _aiming:
		return
	_held += delta
	var path: PackedVector3Array = ThrownFood.path(get_world_3d(), _hand(), speed(),
			[player.get_rid()])
	_ring.global_position = path[path.size() - 1] + Vector3.UP * 0.05
	for i: int in DOTS:
		_dots[i].global_position = path[(path.size() - 1) * (i + 1) / (DOTS + 1)]
	player.face_towards(target())


func is_time() -> bool:
	return (from_flag.is_empty() or Game.dialogue.is_set(from_flag)) \
			and (until_flag.is_empty() or not Game.dialogue.is_set(until_flag))


## Whether there's food in hand and nothing in front that wants it more.
func can_throw() -> bool:
	var held: ItemInstance = player.toolbar.top()
	if held == null or held.is_vessel() or not held.item.throwable \
			or not player.controls_enabled or not is_time():
		return false
	# A throw already being aimed is finished, whatever they walk up to meanwhile.
	if not _aiming and not _detector.here_prompt().is_empty():
		return false
	return not is_instance_valid(_detector.focused) \
			or _detector.focused.use_prompt(player).is_empty()


## Where they mean it to come down. It goes further if they throw on the run,
## and a rock can stop it short.
func target() -> Vector3:
	var reach: float = lerpf(NEAR, FAR, clampf(_held / FULL_SECONDS, 0.0, 1.0))
	var away: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, player.camera_rig.view_yaw)
	if is_instance_valid(player.lock_target):
		away = (player.lock_target.global_position - player.global_position) \
				.slide(Vector3.UP).normalized()
	var to: Vector3 = player.global_position + away * reach
	to.y = _ground_under(to)
	return to


# What it would land on there: the first thing down from a little over their head.
func _ground_under(to: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			to + Vector3.UP * 2.5, to + Vector3.DOWN * DROP, ThrownFood.MASK, [player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return minf(player.global_position.y, 0.0)
	var on: Vector3 = hit["position"]
	return on.y


## How fast it leaves the hand.
func speed() -> Vector3:
	return ThrownFood.speed_to(_hand(), target(), deg_to_rad(THROW_DEGREES)) \
			+ player.velocity.slide(Vector3.UP)


func throw() -> ThrownFood:
	var may: bool = can_throw()
	_aiming = false
	if not may:
		return null
	return ThrownFood.throw(player.get_parent(), _hand(), speed(), _take_some())


# What leaves the hand: a pinch out of the tin, or the thing itself.
func _take_some() -> ItemInstance:
	var held: ItemInstance = player.toolbar.top()
	if held.item.helping == null:
		return player.toolbar.take_top()
	held.helped += 1
	if held.helpings_left() <= 0:
		player.toolbar.take_top()
	return ItemInstance.new(held.item.helping)


# Whether the detector would give the press to something the knife does nothing
# to, such as a fish on the sand.
func _knife_is_blocked() -> bool:
	return player.controls_enabled and _duellist.is_knife_out() \
			and is_instance_valid(_detector.focused) and _detector.tool_to_use() == null


# Only when the slot in hand has run out: choosing an empty slot leaves it chosen (#1133).
func _draw_knife_when_empty() -> void:
	var bar: Toolbar = player.toolbar
	if _food_slot == bar.selected_index and bar.top() == null and bar.selected_tool() == null:
		for i: int in Toolbar.SLOT_COUNT:
			var tool: HandTool = bar.get_tool(i)
			if tool != null and tool.element != null and tool.element.id == &"cut":
				bar.select(i)
				break
	_food_slot = bar.selected_index if bar.top() != null else -1


func _hand() -> Vector3:
	return player.global_position + Vector3.UP * 1.3


func _prompt(_player: Player3D) -> String:
	if not can_throw():
		return ""
	var held: ItemInstance = player.toolbar.top()
	for husher: Node in get_tree().get_nodes_in_group(HUSH):
		if husher.call(&"hides_throw_prompt", held):
			return ""
	if held.item.helping != null:
		return "Throw %s (%d left)" % [held.item.helping.display_name, held.helpings_left()]
	return "Throw %s (hold for further)" % held.item.display_name
