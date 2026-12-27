class_name Thrower
extends Node3D
## The player's throwing arm (#873, #1142). They can throw the food they're
## holding, and the knife is always ready: it's back in hand once the food has
## gone, and it cuts even beside something you could pick up.
## Tap Use for a quick short toss. Hold it and the camera comes in over the
## shoulder, the arc shows and the power builds, then stays full; where you look
## shapes the arc. Let go to throw, or Interact to put it away. The numbers are
## in [code]data/throwing.tres[/code] ([ThrowFeel]).

## Anything in this group can keep the throw off the button prompts while what's in hand is
## wanted for something else, with [code]hides_throw_prompt(held: ItemInstance) -> bool[/code].
## The throw itself still works.
const HUSH: StringName = &"throw_hushers"
const FEEL: ThrowFeel = preload("res://data/throwing.tres")
const DOTS: int = 16
const DOT_LOOK: Shader = preload("res://shaders/ember_dot.gdshader")
## The landing mark, in metres.
const RING: float = 0.55
## The mark's colour as the power builds, and when the landing would matter to something.
const RING_DULL: Color = Color("8a2204")
const RING_HOT: Color = Color("ff9a10")
const RING_LIT: Color = Color("ffd84a")
## How near a landing must be to stir a crab, or a person, in metres.
const CRAB_NEAR: float = 3.0
const PERSON_NEAR: float = 1.5
## How fast the throw takes up how the player is moving: high is at once. Eased so the
## mark doesn't jump as they set off or stop.
const CARRY_EASE: float = 10.0
## How long the flash at full power lasts, in seconds.
const FLASH_SECONDS: float = 0.3
## The soft chime at full power.
const CHIME: AudioStream = preload("res://assets/audio/combat/charged.tres")
## The rising hum as the power builds: its pitch from start to full, and how loud.
const HUM_PITCH: Vector2 = Vector2(1.0, 2.2)
const HUM_DB: Vector2 = Vector2(-30.0, -19.0)

@export var player: Player3D
## The story flags food can be thrown between, or empty for any time.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var from_flag: StringName = &""
@export_custom(PROPERTY_HINT_NONE, "story:flag") var until_flag: StringName = &""

var _aiming: bool = false
var _held: float = 0.0
# What was in hand, and in which slot, when the aim began.
var _aimed: ItemInstance = null
var _slot: int = -1
# How the player is moving, as the throw will take it up.
var _carry: Vector3 = Vector3.ZERO
# How big what's aimed is, for sweeping its arc.
var _radius: float = 0.0
var _full: bool = false
var _flash: float = 0.0
# Whether the prompts are showing how to let go or cancel.
var _prompting: bool = false
# The slot whose item was in hand last frame, or -1 for none.
var _food_slot: int = -1
var _ring: MeshInstance3D = null
var _ring_look: ShaderMaterial = null
var _dot_look: ShaderMaterial = null
var _dots: Array[MeshInstance3D] = []
var _hum: AudioStreamPlayer = null
var _chime: AudioStreamPlayer = null

@onready var _detector: InteractionDetector3D = \
		player.get_node("InteractionDetector") as InteractionDetector3D
@onready var _duellist: Duellist = player.get_node("Duellist") as Duellist


func _ready() -> void:
	_detector.describe_miss = _prompt
	_ring = MeshInstance3D.new()
	_ring_look = Smell.lay_ring(_ring, RING * 1.6)
	_ring_look.set_shader_parameter(&"radius", RING)
	_ring_look.set_shader_parameter(&"width", 0.16)
	_ring_look.set_shader_parameter(&"ink", 0.8)
	_ring_look.set_shader_parameter(&"ember", true)
	_ring.hide()
	add_child(_ring)
	var ember: QuadMesh = QuadMesh.new()
	ember.size = Vector2.ONE * 0.36
	_dot_look = ShaderMaterial.new()
	_dot_look.shader = DOT_LOOK
	for i: int in DOTS:
		var dot: MeshInstance3D = MeshInstance3D.new()
		dot.mesh = ember
		dot.material_override = _dot_look
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.hide()
		add_child(dot)
		_dots.append(dot)
	_hum = AudioStreamPlayer.new()
	_hum.name = "Hum"
	_hum.stream = _make_hum()
	add_child(_hum)
	_chime = AudioStreamPlayer.new()
	_chime.name = "Chime"
	_chime.stream = CHIME
	_chime.volume_db = -12.0
	add_child(_chime)
	_duellist.hurt.connect(cancel.unbind(1))


func _notification(what: int) -> void:
	# Pausing puts it away, so nothing leaves the hand by a button let go in a menu.
	if what == NOTIFICATION_PAUSED:
		cancel()


func _unhandled_input(event: InputEvent) -> void:
	if PadPress.released(event, &"use_tool") and _aiming:
		get_viewport().set_input_as_handled()
		throw()
	elif _aiming and event.is_action_pressed(&"interact"):
		# Before anything nearby can take the press as its own.
		get_viewport().set_input_as_handled()
		cancel()
	elif PadPress.pressed(event, &"use_tool") and can_throw() \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		_start()
	elif PadPress.pressed(event, &"use_tool") and _knife_is_blocked() \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		_duellist.press_knife()


func _process(delta: float) -> void:
	_draw_knife_when_empty()
	_flash = maxf(0.0, _flash - delta / FLASH_SECONDS)
	# Let go while the game was paused, and nobody would have said.
	if _aiming and not (_still_good() and Input.is_action_pressed(&"use_tool")):
		cancel()
	var rig: CameraRig = player.camera_rig
	var sighting: bool = is_sighted() and not is_instance_valid(player.lock_target)
	rig.throw_shoulder = move_toward(rig.throw_shoulder, 1.0 if sighting else 0.0,
			delta * (5.0 if sighting else 4.0))
	if _aiming:
		_held += delta
	_show_arc()


func _physics_process(delta: float) -> void:
	_carry = _carry.lerp(player.velocity.slide(Vector3.UP), 1.0 - exp(-CARRY_EASE * delta))
	# After the player has turned the way they walk: they face where they'll throw.
	if _aiming:
		player.face_towards(player.global_position + _way())


## Whether Use is held on something to throw, a tap or an aim.
func is_aiming() -> bool:
	return _aiming


## Whether it's been held long enough to show the arc.
func is_sighted() -> bool:
	return _aiming and _held >= FEEL.tap_seconds


## How much of the full throw the hold has built up, 0 to 1.
func power() -> float:
	if not _aiming:
		return 0.0
	return clampf((_held - FEEL.tap_seconds) / FEEL.heft(_thrown()).wind_up, 0.0, 1.0)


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
	if _aiming:
		return true
	if not _detector.here_prompt().is_empty():
		return false
	return not is_instance_valid(_detector.focused) \
			or _detector.focused.use_prompt(player).is_empty()


## How fast it would leave the hand now.
func speed() -> Vector3:
	var what: Item = _thrown()
	var heft: ThrowHeft = FEEL.heft(what)
	var way: Vector3 = _way()
	var angle: float = deg_to_rad(FEEL.toss_degrees)
	var pace: float = minf(FEEL.toss_speed, heft.speed)
	var carry: Vector3 = _carry
	if is_sighted():
		angle = FEEL.angle(what, player.camera_rig.pitch)
		pace = lerpf(pace, heft.speed, power())
		if is_instance_valid(player.lock_target):
			pace = minf(pace, _pace_to(player.lock_target.global_position, angle, what))
			# Aimed at the target, so their own movement is allowed for.
			carry = Vector3.ZERO
	return (way * cos(angle) + Vector3.UP * sin(angle)) * pace + carry


## Where what's in hand would go if it were let go now, a point for each physics tick.
func arc() -> PackedVector3Array:
	return ThrownFood.path(get_world_3d(), _hand(), speed(), [player.get_rid()],
			FEEL.drag(_thrown()), _radius)


## Lets go of it, along the arc. Without an aim it's the short toss.
func throw() -> ThrownFood:
	var may: bool = can_throw() and (not _aiming or _still_good())
	var at_speed: Vector3 = speed() if may else Vector3.ZERO
	_end()
	if not may:
		return null
	return ThrownFood.throw(player.get_parent(), _hand(), at_speed, _take_some())


## Puts the throw away, keeping what's in hand.
func cancel() -> void:
	if _aiming:
		_end()


func _start() -> void:
	_aiming = true
	_held = 0.0
	_full = false
	_aimed = player.toolbar.top()
	_slot = player.toolbar.selected_index
	_carry = player.velocity.slide(Vector3.UP)
	_radius = ThrownFood.radius_of(self, ItemInstance.new(_thrown()))
	player.face_towards(player.global_position + _way())


func _end() -> void:
	_aiming = false
	_aimed = null
	_full = false
	_flash = 0.0
	if _hum != null:
		_hum.stop()
	if _prompting:
		_prompting = false
		_detector.clear_busy()
	_ring.hide()
	for dot: MeshInstance3D in _dots:
		dot.hide()


# Whether the aim that was begun can go on: the same thing in the same hand, and nothing
# has knocked them or taken them away.
func _still_good() -> bool:
	return can_throw() and player.toolbar.selected_index == _slot \
			and player.toolbar.top() == _aimed and not player.is_stumbling()


# What would fly: a pinch out of the tin, or the thing itself.
func _thrown() -> Item:
	var held: ItemInstance = player.toolbar.top()
	if held == null:
		return null
	return held.item.helping if held.item.helping != null else held.item


# The flat way it goes: where the camera looks, or at what's locked on to.
func _way() -> Vector3:
	if is_instance_valid(player.lock_target):
		var to: Vector3 = (player.lock_target.global_position - player.global_position) \
				.slide(Vector3.UP)
		if to.length_squared() > 0.0001:
			return to.normalized()
	return Vector3.FORWARD.rotated(Vector3.UP, player.camera_rig.view_yaw)


# How hard to throw at [param angle] to come down on [param at].
func _pace_to(at: Vector3, angle: float, what: Item) -> float:
	var from: Vector3 = _hand()
	var far: float = (at - from).slide(Vector3.UP).length()
	var low: float = 0.0
	var high: float = FEEL.heft(what).speed
	for i: int in 10:
		var middle: float = (low + high) / 2.0
		if ThrownFood.reach_of(middle, angle, from.y - at.y, FEEL.drag(what)) < far:
			low = middle
		else:
			high = middle
	return high


func _show_arc() -> void:
	var sighted: bool = is_sighted()
	if not sighted:
		_hum.stop()
		return
	if not _prompting:
		_prompting = true
		_detector.set_busy("Cancel", "Let go to throw")
	var heat: float = power()
	if heat >= 1.0 and not _full:
		_fill()
	var points: PackedVector3Array = arc()
	# Drawn from where the player is drawn, so it moves with them and not tick by tick.
	var drawn: Vector3 = player.get_global_transform_interpolated().origin - player.global_position
	var last: int = points.size() - 1
	for i: int in DOTS:
		var part: float = i / float(DOTS - 1)
		var at: int = last * (i + 1) / (DOTS + 1)
		_dots[i].global_position = points[at] + drawn * (1.0 - part)
		_dots[i].scale = Vector3.ONE * lerpf(0.45, 1.0, part) * lerpf(0.7, 1.15, heat) \
				* (1.0 + 0.5 * _flash)
		_dots[i].show()
	_dot_look.set_shader_parameter(&"heat", heat)
	_dot_look.set_shader_parameter(&"flash", _flash)
	_place_ring(points, heat)
	if not _hum.playing:
		_hum.play()
	_hum.pitch_scale = lerpf(HUM_PITCH.x, HUM_PITCH.y, heat)
	# Quieter once it's full: it has said what it has to.
	_hum.volume_db = -36.0 if _full else lerpf(HUM_DB.x, HUM_DB.y, heat)


# The mark lies on whatever the arc touches, floor or wall, and brightens where the
# landing would matter to something.
func _place_ring(points: PackedVector3Array, heat: float) -> void:
	var end: Vector3 = points[points.size() - 1]
	var along: Vector3 = (end - points[maxi(points.size() - 2, 0)]).normalized()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var hit: Dictionary = {}
	for toward: Vector3 in [along, Vector3.DOWN] as Array[Vector3]:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				end - toward * 0.1, end + toward * (_radius + 0.35), ThrownFood.MASK,
				[player.get_rid()])
		hit = space.intersect_ray(query)
		if not hit.is_empty():
			break
	var on: Vector3 = end
	var up: Vector3 = Vector3.UP
	if not hit.is_empty():
		on = hit["position"]
		up = hit["normal"]
	var lit: bool = would_stir(on)
	_ring.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), on + up * 0.05)
	_ring_look.set_shader_parameter(&"tint",
			RING_LIT if lit else RING_DULL.lerp(RING_HOT, heat))
	_ring_look.set_shader_parameter(&"radius", RING * (1.3 if lit else 1.0))
	_ring_look.set_shader_parameter(&"width", 0.26 if lit else 0.16)
	_ring.show()


## Whether something landing at [param at] would matter to a crab, a fire or a person.
func would_stir(at: Vector3) -> bool:
	var fire: CookFire = CookFire.near(get_tree(), at)
	if fire != null and fire.wants(ItemInstance.new(_thrown())):
		return true
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP):
		var crab: Node3D = node as Node3D
		if crab != null and crab.global_position.distance_to(at) < CRAB_NEAR:
			return true
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var person: Crewmate = node as Crewmate
		if person != null and person.reacts and person.is_visible_in_tree() \
				and person.global_position.distance_to(at) < PERSON_NEAR:
			return true
	return false


# Full power: a flash, a chime and a little rumble. Steady HUD & camera keeps only the chime.
func _fill() -> void:
	_full = true
	_chime.play()
	if not GameSettings.steady_hud:
		_flash = 1.0
		HookLauncher.rumble(0.3, 0.12, 0.1)


# A soft low tone, made here so that it can rise smoothly for as long as the hold lasts.
static func _make_hum() -> AudioStreamWAV:
	var rate: int = 22050
	# A whole number of cycles, so it loops without a click.
	var length: int = rate
	var data: PackedByteArray = PackedByteArray()
	data.resize(length * 2)
	for i: int in length:
		var at: float = i / float(rate)
		var wave: float = 0.6 * sin(TAU * 196.0 * at) + 0.25 * sin(TAU * 294.0 * at)
		wave *= 0.85 + 0.15 * sin(TAU * 8.0 * at)
		data.encode_s16(i * 2, int(wave * 0.6 * 32767.0))
	var hum: AudioStreamWAV = AudioStreamWAV.new()
	hum.format = AudioStreamWAV.FORMAT_16_BITS
	hum.mix_rate = rate
	hum.data = data
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = length
	return hum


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
	return "Throw %s (hold to aim)" % held.item.display_name
