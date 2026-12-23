class_name NoiseMeter
extends Control
## How much noise you're making (#873), as in Breath of the Wild: a thread of
## light in a brass-rimmed glass, still when you're silent and leaping when
## you're loud. It burns red while something can hear you. In a chase, the
## light in the rim runs down as they lose you. It reads every creature with a
## [SenseDial], whatever kind it is.
##
## Measured in the HUD's 480 by 270 design space.

const GLASS: Texture2D = preload("res://assets/placeholder/hud/sense_glass.svg")
const RADIUS: float = 16.0
## The groove in the rim, and the thread's room, as shares of the radius.
const GROOVE: float = 0.777
const ROOM: float = 0.56
const QUIET: Color = Color("ffb450")
const HEARD: Color = Color("ff3d1c")
const WORDS: int = 8
const POINTS: int = 40
## How near something has to be to be worth creeping up on, in metres: fish while the
## net's in hand, and anything with a [SenseDial].
const NEAR_FISH: float = 8.0
const NEAR_CREATURE: float = 14.0

@export var sneaker: Sneaker
## Shown only while there's something about to creep up on. Off, it's always there.
@export var only_when_wanted: bool = false

## How hard whatever is after you hardest still is, or 0 with nothing after you.
var chase: float = 0.0

var _time: float = 0.0
var _level: float = 0.0
var _heard: float = 0.0
## How far what the player is working at carries: the crate creaking.
var _nearby: float = 0.0
# What there was to creep up on, kept while the words fade.
## The dials of creatures you have set eyes on and not yet left behind.
var _seen: Dictionary[Node, bool] = {}
var _wanted: String = ""
# Whether they've ever crept here, so the words can go from the lesson to a reminder.
var _crept: bool = false
var _cap: StyleBoxFlat = HearthUI.panel(HearthUI.INK, HearthUI.BRASS, 3, 1)


func _ready() -> void:
	add_to_group(Sneaker.EARS)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Part of [constant Sneaker.EARS], to know when a noise reaches somebody.
func hear(at: Vector3, metres: float) -> void:
	if at.distance_to(sneaker.player.global_position) < 2.0:
		_nearby = maxf(_nearby, metres)
	for node: Node in get_tree().get_nodes_in_group(SenseDial.GROUP):
		if (node as SenseDial).hears(at, metres):
			_heard = 0.35
	for node: Node in get_tree().get_nodes_in_group(Sneaker.EARS):
		var shoal: Shoal = node as Shoal
		if shoal != null and shoal.near(at, metres) > 0:
			_heard = 0.35


## Whether something can hear you.
func is_heard() -> bool:
	return _heard > 0.0


## What there is to creep for now, in the lesson's words, or "" for nothing.
func quarry() -> String:
	var player: Player3D = sneaker.player
	if not player.controls_enabled:
		return ""
	var tool: HandTool = player.toolbar.selected_tool()
	for node: Node in get_tree().get_nodes_in_group(Sneaker.EARS):
		var shoal: Shoal = node as Shoal
		if shoal != null and tool == NetFishing.TOOL and shoal.size() > 0 \
				and shoal.middle().distance_to(player.global_position) < NEAR_FISH:
			return "Creep up on the herring"
	for node: Node in get_tree().get_nodes_in_group(SenseDial.GROUP):
		# The creature, not its dial, which only shows once it has noticed something.
		var creature: Node3D = node.get_parent() as Node3D
		var crab: Crab = creature as Crab
		if (node as SenseDial).called.is_empty() or creature == null \
				or not creature.is_visible_in_tree() \
				or (crab != null and crab.is_dead()) \
				or creature.global_position.distance_to(player.global_position) > NEAR_CREATURE:
			_seen.erase(node)
			continue
		if _seen.has(node) or _is_in_view(creature):
			_seen[node] = true
			return "Creep past %s" % (node as SenseDial).called
	return ""


# Whether [param creature] is on the screen with nothing in front of it: there's no
# teaching anyone to creep past what they haven't seen.
func _is_in_view(creature: Node3D) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var at: Vector3 = creature.global_position + Vector3.UP * 0.7
	if camera == null or not camera.is_position_in_frustum(at):
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			camera.global_position, at)
	query.exclude = [sneaker.player.get_rid()]
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] == creature


func _process(delta: float) -> void:
	if only_when_wanted:
		var near: String = quarry()
		# It keeps its words while it fades.
		_wanted = _wanted if near.is_empty() else near
		modulate.a = move_toward(modulate.a, 0.0 if near.is_empty() else 1.0, delta * 4.0)
	_crept = _crept or sneaker.is_sneaking()
	if not GameSettings.steady_hud:
		_time += delta
	_heard = maxf(0.0, _heard - delta)
	_nearby = move_toward(_nearby, 0.0, 16.0 * delta)
	_level = lerpf(_level, clampf(maxf(sneaker.loudness, _nearby) / Sneaker.RUN, 0.0, 1.0),
			1.0 - exp(-10.0 * delta))
	chase = 0.0
	for node: Node in get_tree().get_nodes_in_group(SenseDial.GROUP):
		chase = maxf(chase, (node as SenseDial).chase)
	queue_redraw()


func _draw() -> void:
	var middle: Vector2 = Vector2(size.x * 0.5, RADIUS + 1.0)
	if GameSettings.high_contrast:
		draw_circle(middle, RADIUS + 1.5, HearthUI.INK, true, -1, true)
	draw_texture_rect(GLASS, Rect2(middle - Vector2.ONE * RADIUS, Vector2.ONE * RADIUS * 2.0),
			false)
	if chase > 0.0:
		_draw_chase(middle)
	_draw_thread(middle)
	_draw_words(middle + Vector2(0.0, RADIUS + 4.0))


func _draw_chase(middle: Vector2) -> void:
	var out: float = RADIUS * GROOVE
	var light: Color = HEARD if chase >= 1.0 else SenseDial.SAFE
	var from: float = -PI * 0.5 + TAU * (1.0 - chase)
	draw_arc(middle, out, from, PI * 1.5, 48, Color(light, 0.35), 2.9, true)
	draw_arc(middle, out, from, PI * 1.5, 48, light, 1.6, true)
	draw_arc(middle, out, from, PI * 1.5, 48, Color(HearthUI.IVORY, 0.6), 0.5, true)
	if chase < 1.0:
		HearthUI.ember(self, middle + Vector2.from_angle(from) * out, 1.2)


func _draw_thread(middle: Vector2) -> void:
	var light: Color = HEARD if is_heard() else QUIET
	var thread: PackedVector2Array = PackedVector2Array()
	for i: int in POINTS + 1:
		var x: float = i / float(POINTS) * 2.0 - 1.0
		var tall: float = pow(1.0 - x * x, 1.5) * _level * RADIUS * ROOM
		var y: float = sin(x * 9.0 + _time * 13.0) * 0.72 + sin(x * 19.0 - _time * 8.0) * 0.28
		thread.append(middle + Vector2(x * RADIUS * ROOM, y * tall))
	var glow: float = 1.0 if is_heard() else lerpf(0.55, 1.0, _level)
	draw_polyline(thread, Color(light, 0.22 * glow), 3.8, true)
	draw_polyline(thread, Color(light, 0.75 * glow), 1.7, true)
	draw_polyline(thread, Color(HearthUI.IVORY, lerpf(0.7, 1.0, glow)), 0.7, true)


# A keycap and what it does, as the corner prompt draws them.
func _draw_words(top: Vector2) -> void:
	var prompt: ActionPrompt = get_tree().get_first_node_in_group(&"hud_actions") as ActionPrompt
	var on_pad: bool = prompt != null and prompt.device == ActionPrompt.Device.PAD
	var key: String = "LS" if on_pad \
			else ActionPrompt.button_name(Sneaker.ACTION, ActionPrompt.Device.KEYBOARD_MOUSE)
	var words: String = "Stand up" if sneaker.is_sneaking() else "Sneak"
	if on_pad:
		words = "Ease to sneak"
	if only_when_wanted and not _crept:
		words = _wanted
	var font: Font = HearthUI.BODY
	var key_wide: float = maxf(12.0, ceilf(_width(font, key)) + 6.0)
	var wide: float = key_wide + 4.0 + _width(font, words)
	# The key keeps its place whatever the words, and they stay on the screen.
	var left: float = minf(top.x - RADIUS, size.x - wide)
	draw_style_box(_cap, Rect2(left, top.y, key_wide, 12.0))
	draw_string(font, Vector2(left + (key_wide - _width(font, key)) * 0.5, top.y + 9.0), key,
			HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, HearthUI.IVORY)
	var at: Vector2 = Vector2(left + key_wide + 4.0, top.y + 9.0)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, 2, HearthUI.INK)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, HearthUI.IVORY)


func _width(font: Font, words: String) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS).x
