class_name Grapple
extends Node3D
## The chain launchers (#873), one in each hand. Hold the right button to aim and click
## to fire: the hook bites wood, rope or iron, and hauls you straight there and stops you
## dead. You hang from it by that hand, and can climb up, drop, leap away, or aim and
## fire the other. Something light comes to you instead, and a big fish has to be fought
## in ([FishTug]). Something heavy ([HeavyBlock]) can be dragged by one hook while you hang
## by the other, and something wedged ([LooseEnd]) pulled out. [HookAim] decides what it would
## catch, and [HookLauncher] is the gun, its hook and its chain.
##
## The player is moved with [method CharacterBody3D.move_and_slide] the whole way,
## so it can never take them through anything.

signal bit(caught: HookCatch)
signal let_go

enum State {
	READY,
	## The hook is on its way out.
	OUT,
	## It has bitten, and the line snaps tight.
	TAUT,
	PULLING,
	HANGING,
	CLIMBING,
	## There's a fish on: see [FishTug].
	FISHING,
	## Hanging by one hook and dragging a [HeavyBlock] in with the other.
	HEAVING,
	## Hauling on a [LooseEnd] until it comes away.
	TUGGING,
	## The hook is on its way back.
	BACK,
}

const TOOL: HandTool = preload("res://data/tools/chain_launchers.tres")
const MARK: Shader = preload("res://shaders/hook_mark.gdshader")
## How long the chain stays on what it has pulled loose.
const TUG_FOLLOWS: float = 0.4
## How near the middle of the view a ring is one they could be going for, as a cosine.
const IN_VIEW: float = 0.7
const CLIPS: Dictionary[StringName, String] = {
	&"Hook_Aim": "res://assets/placeholder/anims/hook/Hook_Aim.glb",
	&"Hook_Yank": "res://assets/placeholder/anims/hook/Hook_Yank.glb",
	&"Hook_Fly": "res://assets/placeholder/anims/hook/Hook_Fly.glb",
	&"Hook_Stop": "res://assets/placeholder/anims/hook/Hook_Stop.glb",
	&"Hook_Hang": "res://assets/placeholder/anims/hook/Hook_Hang.glb",
	&"Hook_Haul": "res://assets/placeholder/anims/hook/Hook_Haul.glb",
	&"Hook_Haul_L": "res://assets/placeholder/anims/hook/Hook_Haul_L.glb",
	&"Hook_Slack": "res://assets/placeholder/anims/hook/Hook_Slack.glb",
	&"Hook_Slack_L": "res://assets/placeholder/anims/hook/Hook_Slack_L.glb",
	&"Hook_Shimmy": "res://assets/placeholder/anims/hook/Hook_Shimmy.glb",
	&"Hook_Shimmy_L": "res://assets/placeholder/anims/hook/Hook_Shimmy_L.glb",
	&"Hook_Climb": "res://assets/placeholder/anims/hook/Hook_Climb.glb",
	&"Hook_Brace": "res://assets/placeholder/anims/hook/Hook_Brace.glb",
	&"Hook_Kick": "res://assets/placeholder/anims/hook/Hook_Kick.glb",
	&"Hook_Kick_L": "res://assets/placeholder/anims/hook/Hook_Kick_L.glb",
	&"Hook_Grip": "res://assets/placeholder/anims/hook/Hook_Grip.glb",
	&"Hook_Aim_L": "res://assets/placeholder/anims/hook/Hook_Aim_L.glb",
	&"Hook_Yank_L": "res://assets/placeholder/anims/hook/Hook_Yank_L.glb",
	&"Hook_Fly_L": "res://assets/placeholder/anims/hook/Hook_Fly_L.glb",
	&"Hook_Stop_L": "res://assets/placeholder/anims/hook/Hook_Stop_L.glb",
	&"Hook_Hang_L": "res://assets/placeholder/anims/hook/Hook_Hang_L.glb",
}
## Whether the longer chain from Jo's is on (#908).
const LONG_CHAIN: StringName = &"home_long_chain"
const WINCH: String = "res://assets/third_party/elevenlabs/launcher/winch.ogg"
const TAUT: String = "res://assets/third_party/elevenlabs/launcher/taut.ogg"
const SLACK: String = "res://assets/third_party/elevenlabs/launcher/slack.ogg"
const FIRE_SOUND: AudioStream = preload("res://assets/audio/combat/clothBelt2.ogg")
const BITE_SOUND: AudioStream = preload("res://assets/audio/combat/impactWood_light_002.ogg")
const MISS_SOUND: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_001.ogg")
## The great chain's own note, played low.
const CHAIN_SOUND: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const STOP_SOUND: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
const TO_IT: Color = Color("ff6b10")
const TO_YOU: Color = Color("35c9c0")
## How far the hook biting, and you flying, can be heard, in metres.
const BITE_NOISE: float = 14.0
const FLY_NOISE: float = 9.0
const LAND_NOISE: float = 8.0
## Getting nowhere for this long, or on the line for this long, lets go.
const BLOCKED_SECONDS: float = 0.2
const LONGEST: float = 3.0
## Held for less than this, the button is a press, and does what it always does.
const TAP: float = 0.18
## How much of your walk you keep while aiming.
const AIM_PACE: float = 0.42
## How long the line takes to snap tight.
const TAUT_SECONDS: float = 0.13
const YANK_PULSE: float = 0.09
const LAND_PULSE: float = 0.16
const CLIMB_SECONDS: float = 0.62
## How fast you're still going as you're swung in over an edge, in metres per second.
const TURNING: float = 16.0
## How far out to lean to get round eaves, in metres, nearest first.
const EAVES: Array[float] = [0.0, 0.3, 0.6, 0.9]
## How fast you swing round a mast to face where you're aiming, in radians a second.
const SWING: float = 7.0
const SWING_CLEAR: float = 0.15
## How long you hang before pushing on climbs, so holding forward still stops you.
const SETTLE: float = 0.35
## How near the ground your feet must be to end standing, not hanging, in metres.
const STANDS: float = 0.3
## How far something in the way can hold you back from a moving ring before you lose it.
const SCRAPED_OFF: float = 0.8
## How fast you're going when the view is at its widest.
const RUSH_FROM: float = 6.5
const RUSH_FULL: float = 19.0
## How the lantern keeps up at full rush: out in front, on a tighter spring.
const LANTERN_AHEAD: float = -1.3
## And where he waits while you aim or fight a fish, out of the way of what you're looking at.
const LANTERN_ASIDE: Vector3 = Vector3(-1.1, 0.0, -0.2)
const LANTERN_STIFF: float = 420.0
const LANTERN_DAMPING: float = 40.0

@export var player: Player3D
@export var sneaker: Sneaker
## How fast the hook leaves the muzzle, and how slow the chain has made it by the end.
@export var hook_speed: float = 44.0
@export var hook_tires: float = 18.0
@export var pull_speed: float = 19.5
## How hard the line hauls at first and once you're moving, in metres per second
## per second: a body takes some shifting.
@export var heave: float = 210.0
@export var haul: float = 105.0
## How long the initial kick lasts before the winch takes over.
@export var heave_seconds: float = 0.16
## How quickly the line swings you round to its own way.
@export var straighten: float = 9.0
## How much of your speed you keep if you jump off part way, and how much it lifts.
@export_range(0.0, 1.0) var keep: float = 0.75
@export var lift: float = 4.0
## Hangs you from a ring until you choose to leave it, and lets the other launcher fire
## while the first still has you (#1141). Empty, a ring sets you on your feet.
@export var swing: SwingFeel = null

var state: State = State.READY
## What it would catch if you fired now, or null when you aren't aiming.
var aim: HookCatch = null
## Keeps the lantern out of the view for something else in hand, like the net.
var lantern_aside: bool = false
## Something is about to land on them: the button that dodges does only that.
var is_hurried: bool = false

var _finder: HookAim = null
var _caught: HookCatch = null
# What you're hanging from, while the other launcher is out looking for more.
var _anchor: HookCatch = null
# The launchers, right hand first, which was fired last, and which has hold.
var _guns: Array[HookLauncher] = []
var _firing: int = 0
var _holding: int = -1
var _carrying: ItemInstance = null
var _was_at: Vector3 = Vector3.ZERO
var _time: float = 0.0
# Since what they were hauling on stopped.
var _eased: float = 0.0
# Whether what they hang from moved this tick.
var _rides: bool = false
var _winch: AudioStream
var _taut: AudioStream
var _slack: AudioStream
var _splash_distance: float = 0.0
var _hauling: bool = false
var _setting_down: bool = false
var _blocked: float = 0.0
var _flying: bool = false
# Whether the hook has the player, rather than their own two feet.
var _held: bool = false
var _controls: int = 0
var _hanging: bool = false
var _flat_speed: Vector3 = Vector3.ZERO
var _climb_from: Vector3 = Vector3.ZERO
var _climb_out: Vector3 = Vector3.ZERO
# The button aiming is held with, or empty.
var _aim_button: StringName = &""
var _aim_time: float = 0.0
var _fired: bool = false
var _mark: MeshInstance3D = null
var _mark_look: ShaderMaterial = null
var _food: Node3D = null
var _tug: FishTug = null
var _pose: HookPose = null
var _clip: StringName = &""
# The slot to go back to, and in how many frames. Not at once: the toolbar would
# build a model of what's held and throw it away before it was drawn.
var _reselect: int = -1
# Where the hook bit the heavy thing, in its own space.
var _grip: Vector3 = Vector3.ZERO
## And where the first hook has the other one of a pair.
var _hold_grip: Vector3 = Vector3.ZERO
# Whether the loose thing has come away yet.
var _yanked: bool = false
var _reselect_in: int = 0
# The weight on the chain, while hanging from a ring.
var _weight: ChainSwing = null
# Which way the body faces on a chain, and which way it was flying, flat.
var _ahead: Vector3 = Vector3.FORWARD
var _heading: Vector3 = Vector3.ZERO
# The other hook, on its way out while the first still has hold.
var _second: HookCatch = null
var _second_gun: int = 0
var _pushed: float = 0.0
# The cargo line a launcher's hook is holding on to.
var _riding: HookLine = null
var _level: Tween = null
var _spirit: LanternSpirit = null
var _spirit_offset: Vector3 = Vector3.ZERO
var _spirit_keen: float = 0.0
var _spirit_aside: float = 0.0
var _spirit_stiff: float = 0.0
var _spirit_damping: float = 0.0

@onready var _detector: InteractionDetector3D = \
		player.get_node("InteractionDetector") as InteractionDetector3D
@onready var _character: CharacterModel = player.get_node("Model/Character") as CharacterModel
@onready var _model: Node3D = player.get_node("Model") as Node3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(HomeKeeper.BUSY)
	_winch = _foley(WINCH, MISS_SOUND)
	_taut = _foley(TAUT, MISS_SOUND)
	_slack = _foley(SLACK, MISS_SOUND)
	_finder = HookAim.new(player)
	_spirit = player.get_node_or_null("LanternSpirit") as LanternSpirit
	if _spirit != null:
		_spirit_offset = _spirit.follow_offset
		_spirit_stiff = _spirit.stiffness
		_spirit_damping = _spirit.damping
	var others: Callable = _detector.describe_miss
	_detector.describe_miss = func(who: Player3D) -> String:
		return _prompt() if is_in_hand() else str(others.call(who)) if others.is_valid() else ""
	_detector.describe_hold = func(_who: Player3D) -> String:
		return "Hold to aim" if _may_aim() and _aim_button.is_empty() else ""
	(player.get_node("Duellist") as Duellist).hurt.connect(func(_halves: int) -> void: release(0.0))
	for left: bool in [false, true]:
		var gun: HookLauncher = HookLauncher.new()
		gun.left = left
		gun.reach = _finder.reach
		_guns.append(gun)
		add_child(gun)
	Game.dialogue.flag_changed.connect(func(flag: StringName, _value: int) -> void:
		if flag == LONG_CHAIN:
			_fit_chain())
	Game.dialogue.restored.connect(_fit_chain)
	_fit_chain()
	_tug = FishTug.new()
	add_child(_tug)
	_tug.landed.connect(_on_fish_landed)
	_tug.lost.connect(func() -> void: release(0.0))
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
	if not InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		return
	if event.is_action_pressed("jump") and _held:
		get_viewport().set_input_as_handled()
		_leap()
	elif PadPress.pressed(event, &"use_tool") and (_held or _line() != null
			or (is_in_hand() and player.controls_enabled and not _detector.duelling)):
		get_viewport().set_input_as_handled()
		if state == State.HANGING and not is_aiming():
			if not _passes_another():
				release(0.0)
		elif state == State.FISHING:
			_tug.yank()
		else:
			fire()
	elif _aim_button.is_empty() and _may_aim():
		for button: StringName in [&"interact", &"lock_on"]:
			# On a pad the left trigger aims, and only that: its X is for what is in front.
			# Nor on a keyboard while something is coming: then it has to be a dodge, and at once.
			if button == &"interact" and (event is InputEventJoypadButton or is_hurried):
				continue
			if PadPress.pressed(event, button):
				get_viewport().set_input_as_handled()
				_aim_button = button
				# The same button locks on: holding a creature in view, you couldn't aim or let go.
				(player.get_node(^"LockOn") as LockOn).stop()
				_aim_time = 0.0
				_fired = false


func _physics_process(delta: float) -> void:
	_time += delta
	if _held and player.global_position.distance_to(_was_at) > 3.0:
		# A defeat or a scene moved them, so they stay where they were put.
		_free_player()
		player.reset_motion()
		_let_go()
	elif _held and not player.holds_controls(_controls):
		# A conversation or a scene wants them.
		release(0.0)
	if _hanging:
		_ride()
	_hold_aim(delta)
	match state:
		State.OUT:
			_fly_out(delta)
		State.TAUT:
			if swing != null and _time < TAUT_SECONDS:
				_drift(delta)
			if _time >= TAUT_SECONDS:
				_weight = null
				# Only now does the other hand let go.
				_drop_first()
				_enter(State.PULLING)
				# The ring rang out at contact. Feel the winch pull at this end now.
				_sound(STOP_SOUND, _hand(), 0.62, -3.0)
				player.camera_rig.shake(0.09, (_caught.point - _hand()).normalized())
				HookLauncher.rumble(0.35, 1.0, YANK_PULSE)
		State.PULLING:
			_pull(delta)
		State.HANGING:
			_hang(delta)
		State.CLIMBING:
			_climb()
		State.FISHING:
			_tug.step(delta)
		State.HEAVING:
			_heave(delta)
		State.TUGGING:
			_tug_loose()
		State.BACK:
			if _guns[_firing].mode == HookLauncher.Mode.HOME:
				_come_home()
	_ride_along()
	if _riding != null:
		_hang_by_hand(_riding.lean_of_rider(), delta)
	_carry_second(delta)
	if _held:
		_was_at = player.global_position
	# Hauled or gliding on after letting go: people watch you go by (#949).
	if _flying or state == State.PULLING:
		Commotion.flying(get_tree(), player.global_position, player.velocity)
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
	# Fall behind as the chain bites. Keep the gentler camera on slides.
	var goal: float = smoothstep(RUSH_FROM, RUSH_FULL, fast)
	var response: float = 13.0 if state == State.PULLING else 7.0
	rig.rush = lerpf(rig.rush, goal, 1.0 - exp(-(response if goal > rig.rush else 12.0) * delta))
	# Stay across from the firing hand until the links have pulled straight.
	var watching: bool = state in [State.OUT, State.TAUT, State.HEAVING,
			State.TUGGING] and _hauling
	var sighted: bool = is_aiming() or watching
	rig.shoulder = move_toward(rig.shoulder, 1.0 if sighted else 0.0, delta * (6.0 if sighted else 4.5))
	if _spirit != null:
		# He's off the moment the hook bites, or the camera would run into him.
		var keen: float = 1.0 if state in [State.TAUT, State.PULLING] else rig.rush
		_spirit_keen = move_toward(_spirit_keen, keen, delta * (20.0 if keen > _spirit_keen else 3.0))
		_spirit_aside = move_toward(_spirit_aside,
				1.0 if sighted or state == State.FISHING or lantern_aside else 0.0,
				delta * 6.0)
		var place: Vector3 = _spirit_offset.lerp(
				Vector3(LANTERN_ASIDE.x, _spirit_offset.y, LANTERN_ASIDE.z), _spirit_aside)
		place.z = lerpf(place.z, LANTERN_AHEAD, _spirit_keen)
		_spirit.follow_offset = place
		_spirit.stiffness = lerpf(_spirit_stiff, LANTERN_STIFF, _spirit_keen * _spirit_keen)
		_spirit.damping = lerpf(_spirit_damping, LANTERN_DAMPING, _spirit_keen)


func _exit_tree() -> void:
	if _held:
		_free_player()


## You can't save in mid-air, hanging off a cliff, or with something on its way in.
func is_busy() -> bool:
	return _held or _flying or _carrying != null


func is_in_hand() -> bool:
	var tool: HandTool = player.toolbar.selected_tool()
	return tool != null and tool.id == TOOL.id


func can_fire() -> bool:
	return is_in_hand() and not _detector.duelling and not player.is_stumbling() and _carrying == null \
			and ((player.controls_enabled or _hanging) \
			and state in [State.READY, State.HANGING, State.BACK] or _is_handing_over())


## Whether the hook is up and sighted.
func is_aiming() -> bool:
	return not _aim_button.is_empty() and _may_aim()


## Whether you're in the air with speed from the hook or a line.
func is_flying() -> bool:
	return _flying


## Fires where the view is centred. Returns whether it could.
func fire() -> bool:
	if not can_fire():
		return false
	return fire_at(_find())


func fire_at(caught: HookCatch) -> bool:
	if caught == null or not can_fire():
		return false
	_fired = true
	if _is_handing_over():
		return _fire_second(caught)
	_caught = caught
	_firing = _gun_for(caught)
	if caught.heavy != null:
		caught.rim = caught.heavy.bite(caught.point, _hand()) - caught.point
	var gun: HookLauncher = _guns[_firing]
	_hauling = caught.kind in [HookCatch.Kind.LAND, HookCatch.Kind.HANG,
			HookCatch.Kind.LINE, HookCatch.Kind.HEAVE, HookCatch.Kind.TUG]
	# Let the eye follow the outgoing links. Keep moving catches at their usual speed.
	var rate: float = 0.72 if _hauling else 1.0
	gun.quick = hook_speed * rate
	gun.slow = hook_tires * rate
	gun.fire(gun.muzzle() if gun.visible else _hand())
	if not _holds_a_pair():
		player.face_towards(caught.point)
	player.camera_rig.shake(0.05, player.camera_rig.camera.global_basis.z)
	if _pose != null:
		_pose.recoil(_firing == 1)
	_sound(FIRE_SOUND, _hand(), 0.8)
	if _hauling:
		_sound(_winch, _hand(), 1.0, -1.0)
	else:
		_sound(MISS_SOUND, _hand(), 0.7, -9.0)
	_enter(State.OUT)
	return true


## Lets go of the hook, keeping [param share] of the speed. Does nothing if it
## hasn't got you.
func release(share: float = 0.75, up: float = 0.0, quiet_seconds: float = 0.0) -> void:
	if not _held:
		return
	var speed: Vector3 = player.velocity * share
	speed.y = maxf(speed.y * 0.4, 0.0) + up
	_free_player()
	if speed.is_zero_approx():
		player.reset_motion()
	else:
		player.launch(speed)
		_flying = true
	_let_go(quiet_seconds)
	let_go.emit()


## The moving ring you're hanging from, or null.
func hangs_from() -> Grip:
	return _anchor.carrier if _hanging and _anchor != null else null


# On something that moves, with another ring ahead to go to: a press too early is an attempt at
# that one, and shouldn't drop them. A jump still lets go.
func _passes_another() -> bool:
	if hangs_from() == null or not (_rides or _anchor.carrier.travels):
		return false
	var lens: Transform3D = player.camera_rig.camera.global_transform
	for node: Node in get_tree().get_nodes_in_group(Grip.GROUP):
		var other: Grip = node as Grip
		if other == null or other == _anchor.carrier or not other.is_visible_in_tree():
			continue
		var way: Vector3 = other.ring() - lens.origin
		if other.ring().distance_to(_hand()) < _finder.reach \
				and way.normalized().dot(-lens.basis.z) > IN_VIEW:
			return true
	return false


## The launcher that would fire next: the free hand if you're hanging by the other,
## or whichever has its hook home.
func _next_gun() -> int:
	if _second != null:
		return _second_gun
	if _hanging or (swing != null and _holding >= 0):
		return 1 - _holding
	return 0 if _guns[0].mode == HookLauncher.Mode.HOME \
			or _guns[1].mode != HookLauncher.Mode.HOME else 1


# One of a pair is taken by the hand on its own side, or the chains would cross.
func _gun_for(caught: HookCatch) -> int:
	if _hanging or caught.heavy == null or caught.heavy.pair == null:
		return _next_gun()
	var across: Vector3 = caught.heavy.pair.global_position - caught.heavy.global_position
	var right: Vector3 = (_between(caught.heavy) - player.global_position).cross(Vector3.UP)
	return 1 if across.dot(right) > 0.0 else 0


func _between(heavy: HeavyBlock) -> Vector3:
	return (heavy.global_position + heavy.pair.global_position) * 0.5


## Whether they're stood holding one of a pair.
func _holds_a_pair() -> bool:
	return _hanging and _anchor != null and _anchor.heavy != null


# Both hooks let go of whatever they had.
func _let_go(quiet_seconds: float = 0.0) -> void:
	for gun: HookLauncher in _guns:
		gun.reel(quiet_seconds)
	_enter(State.BACK)


# This shot came to nothing. If you were hanging, you still are.
func _wind_back() -> void:
	_guns[_firing].reel()
	if _hanging:
		_caught = _anchor
	_enter(State.BACK)


func _find() -> HookCatch:
	_finder.moving_help = swing.moving_help if _is_on_chain() else 0.0
	var found: HookCatch = _finder.find(player.camera_rig.camera.global_transform)
	if found.heavy != null and (_hanging or found.heavy.pair != null or found.heavy.stands_off):
		found.kind = HookCatch.Kind.HEAVE
	return found


# Never in a duel: the buttons that aim and fire are the ones that lock on and cut (#1060).
func _may_aim() -> bool:
	return is_in_hand() and not _detector.duelling and not player.is_stumbling() \
			and ((player.controls_enabled or _hanging) \
			and state in [State.READY, State.OUT, State.HANGING, State.BACK] \
			or _is_on_chain())


func _hold_aim(delta: float) -> void:
	aim = null
	if _aim_button.is_empty():
		return
	_aim_time += delta
	if not Input.is_action_pressed(_aim_button):
		var tapped: bool = _aim_button == &"interact" and _aim_time < TAP and not _fired
		_aim_button = &""
		# Only a tap: do what the button does without the hook.
		if tapped and player.controls_enabled \
				and (_detector.duelling or not _detector.try_interact()):
			_detector.interact_missed.emit()
		return
	if not is_aiming():
		return
	player.stride_factor *= AIM_PACE
	var ahead: Vector3 = -player.camera_rig.camera.global_basis.z
	if not _is_on_chain():
		player.face_towards(player.global_position + ahead * 5.0)
	if state != State.OUT:
		aim = _find()


func _fly_out(delta: float) -> void:
	if _caught.kind == HookCatch.Kind.FETCH:
		if not is_instance_valid(_caught.food) or not _caught.food.is_in_group(Smell.GROUP):
			_wind_back()
			return
		_caught.point = _caught.food.global_position
	elif _caught.kind == HookCatch.Kind.FISH:
		if not _caught.fish.can_be_hooked():
			_wind_back()
			return
		_caught.point = _caught.fish.mouth()
	elif _caught.kind == HookCatch.Kind.TUG:
		# A moving creature may have flown on or left the room with its pack.
		if not _can_tug():
			_wind_back()
			return
		_caught.point = _caught.loose.global_position
	var gun: HookLauncher = _guns[_firing]
	if not gun.carry(_caught.bite(), delta):
		return
	bit.emit(_caught)
	if _caught.kind == HookCatch.Kind.MISS:
		get_tree().call_group(TugCatch.GROUP, &"missed")
		_clang()
		_wind_back()
		return
	Sneaker.noise(get_tree(), gun.tip, BITE_NOISE)
	_sound(BITE_SOUND, gun.tip, 0.8)
	if _caught.kind == HookCatch.Kind.FETCH:
		_carrying = _caught.food.take()
		_food = Smell.show_food(_carrying)
		add_child(_food)
		_wind_back()
	elif not player.controls_enabled and not _hanging:
		# Somebody started a conversation, or knocked them down.
		_wind_back()
	elif _caught.kind == HookCatch.Kind.FISH:
		_take_fish()
	elif _caught.kind == HookCatch.Kind.HEAVE:
		_take_heavy()
	elif _caught.kind == HookCatch.Kind.TUG:
		_take_loose()
	else:
		_take_player()


# The hook has them from here. A stumble or a shove would otherwise wait, frozen, for as long as
# they hung there, and leave them unable to aim.
func _still_player() -> void:
	player.knock_back(Vector3.ZERO, 0.0)
	player.set_physics_process(false)


# Off stone it rings out, and anything near hears it.
func _clang() -> void:
	if _smashes():
		return
	var at: Vector3 = _guns[_firing].tip
	var cove: FishingCove = FishingCove.at(get_tree(), at)
	if cove != null and cove.is_under(at):
		Sneaker.noise(get_tree(), at, BITE_NOISE)
		WaterSplash.make(player.get_parent(), cove.surface(at), 0.9)
		return
	if _caught.is_great_chain:
		Sneaker.noise(get_tree(), at, BITE_NOISE)
		_sound(CHAIN_SOUND, at, 0.45, 2.0)
		_sound(MISS_SOUND, at, 0.6)
		return
	if at.distance_to(_hand()) < _finder.reach - 0.1:
		Sneaker.noise(get_tree(), at, BITE_NOISE)
		_sound(MISS_SOUND, at, 1.3)


# A pot, a barrel or a crate gives way to it, where stone would ring (#1209).
func _smashes() -> bool:
	var from: Vector3 = _hand()
	var tip: Vector3 = _guns[_firing].tip
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, tip + from.direction_to(tip) * 0.2, HookAim.SOLID, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(look)
	if not hit.is_empty() and hit["collider"] is Breakable:
		var prop: Breakable = hit["collider"]
		if prop.smash(from):
			player.camera_rig.shake(Breakable.JOLT)
			return true
	return false


func _take_player() -> void:
	var speed: Vector3 = player.velocity if not _held or swing != null else Vector3.ZERO
	player.reset_motion()
	player.velocity = speed * (0.5 if swing == null else 1.0)
	if swing != null:
		if _level != null:
			_level.kill()
		_heading = Vector3.ZERO
		_ahead = _flat(player.facing, _ahead)
	_controls = player.take_controls()
	# The hook moves the player from here.
	_still_player()
	_was_at = player.global_position
	_blocked = 0.0
	_setting_down = false
	_splash_distance = 0.0
	_flying = false
	_held = true
	_hanging = false
	if swing == null:
		player.face_towards(_caught.point)
	player.camera_rig.shake(0.05, (_caught.point - _hand()).normalized())
	_sound(_taut, _hand(), 1.05)
	_guns[_firing].hold(_caught.bite(), true)
	_holding = _firing
	_play(&"Hook_Yank", &"hold")
	_enter(State.TAUT)


# The fish has the hook, so they have a fight on, with both feet on the ground.
func _take_fish() -> void:
	if _hanging:
		_wind_back()
		return
	player.reset_motion()
	_controls = player.take_controls()
	_still_player()
	_was_at = player.global_position
	_flying = false
	_held = true
	_aim_button = &""
	_guns[_firing].hold(_caught.bite())
	_holding = _firing
	_enter(State.FISHING)
	_tug.begin(player, _guns[_firing], _caught.fish, _play)


# You're held where you are, so it's the other thing that has to come.
func _take_heavy() -> void:
	if not _hanging and _caught.heavy.stands_off:
		_caught.heavy.refused.emit()
	elif not _hanging and _caught.heavy.pair != null:
		if player.is_on_floor() and _caught.heavy.next_stop(player.global_position) >= 0:
			_stand_fast()
			return
		_caught.heavy.refused.emit()
	# Nobody can drag the thing they are hanging from.
	if not _hanging or _anchor.heavy == _caught.heavy \
			or not _caught.heavy.haul_towards(player.global_position):
		# It rocks and won't come this way.
		player.camera_rig.shake(0.05, (_caught.point - _hand()).normalized())
		_wind_back()
		return
	if _is_pair():
		_anchor.heavy.haul_towards(player.global_position)
	_guns[_firing].hold(_caught.bite(), true)
	_grip = _caught.heavy.to_local(_caught.bite())
	_sound(_taut, _hand(), 0.8)
	_sound(_winch, _hand(), 0.72)
	if not _holds_a_pair():
		_play(&"Hook_Haul", &"hold")
	player.camera_rig.shake(0.08, (_caught.point - _hand()).normalized())
	_enter(State.HEAVING)


# One of a pair has the hook, and nothing gives until the other has one too.
func _stand_fast() -> void:
	player.reset_motion()
	_controls = player.take_controls()
	_still_player()
	_was_at = player.global_position
	_flying = false
	_held = true
	_hanging = true
	_anchor = _caught
	_hold_grip = _caught.heavy.to_local(_caught.bite())
	_holding = _firing
	_guns[_firing].hold(_caught.bite(), true)
	_sound(_taut, _hand(), 0.8)
	player.camera_rig.shake(0.06, (_caught.point - _hand()).normalized())
	player.face_towards(_between(_caught.heavy))
	_play(&"Hook_Brace", &"loop")
	_enter(State.HANGING)


# Whether there is a hook in each of two that belong together.
func _is_pair() -> bool:
	return _anchor != null and _anchor.heavy != null and _anchor.heavy.pair == _caught.heavy


func _heave(_delta: float) -> void:
	if not is_instance_valid(_caught.heavy):
		_wind_back()
		return
	_guns[_firing].tip = _caught.heavy.to_global(_grip)
	_guns[_firing].strain(0.7)
	if _is_pair():
		_guns[_holding].tip = _anchor.heavy.to_global(_hold_grip)
		_guns[_holding].strain(0.7)
	if not _caught.heavy.is_moving():
		_sound(STOP_SOUND, _guns[_firing].tip, 0.6)
		player.camera_rig.shake(0.08, Vector3.DOWN)
		if _is_pair():
			release(0.0)
			return
		if not _holds_a_pair():
			_play(&"Hook_Slack", &"hold")
			_eased = 0.0
		_wind_back()


func _can_tug() -> bool:
	return is_instance_valid(_caught.loose) and _caught.loose.is_loose()


# Feet planted if they're on the ground, and by the other arm if they're hanging.
func _take_loose() -> void:
	# A listener to bit may have removed the target at impact.
	if not _can_tug() or not (_hanging or player.is_on_floor()):
		_wind_back()
		return
	if not _hanging:
		player.reset_motion()
		_controls = player.take_controls()
		_still_player()
		_was_at = player.global_position
		_flying = false
		_held = true
		_holding = _firing
		player.face_towards(_caught.point)
	_aim_button = &""
	_yanked = false
	_guns[_firing].hold(_caught.bite(), true)
	_sound(_taut, _hand(), 0.9)
	_sound(_winch, _hand(), 0.8)
	player.camera_rig.shake(0.06, (_caught.point - _hand()).normalized())
	_caught.loose.tugged.emit()
	_enter(State.TUGGING)


func _tug_loose() -> void:
	if not is_instance_valid(_caught.loose):
		_end_tug()
		return
	_guns[_firing].tip = _caught.loose.global_position
	if not _yanked:
		_guns[_firing].strain(1.0)
		if _time >= _caught.loose.holds:
			_yanked = true
			_time = 0.0
			if _pose != null:
				_pose.recoil(_firing == 1)
			HookLauncher.rumble(0.6, 1.0, 0.22)
			player.camera_rig.shake(0.1, -(_caught.point - _hand()).normalized())
			_caught.loose.give_way(player.global_position)
	elif _time >= TUG_FOLLOWS:
		_end_tug()


func _end_tug() -> void:
	if not _hanging:
		_free_player()
	_wind_back()


func _on_fish_landed(item: Item) -> void:
	_free_player()
	_carrying = ItemInstance.new(item) if item != null else null
	_come_home()


func _pull(delta: float) -> void:
	if swing != null and _caught.is_ring:
		_reel_in(delta)
		return
	var to: Vector3 = _caught.goal - player.global_position
	if _caught.has_over:
		# Up the outside first, or the edge would catch them.
		var up: Vector3 = _caught.over - player.global_position
		if up.y > 0.0 and up.length() > maxf(0.5, player.velocity.length() * delta * 1.1):
			to = up
		else:
			_caught.has_over = false
			# Turn the remaining momentum down towards the landing. Keeping the
			# old sideways velocity here sends us past offset landings.
			_setting_down = true
			player.velocity = to.normalized() * minf(TURNING, player.velocity.length())
	if not _setting_down and to.slide(Vector3.UP).length() > 1.6 \
			and (swing == null or player.is_on_floor()):
		# Off the ground, so nothing underfoot catches a toe.
		to.y = maxf(to.y, 0.25)
	if to.length() < maxf(0.2, player.velocity.length() * delta * 1.1):
		_arrive()
		return
	var way: Vector3 = to.normalized()
	var along: float = player.velocity.dot(way)
	# Whatever way they were going, the line swings them round to its own.
	var astray: Vector3 = (player.velocity - way * along) * exp(-straighten * delta)
	var pull: float = lerpf(heave, haul, smoothstep(0.0, heave_seconds, _time))
	var limit: float = TURNING if _setting_down else pull_speed
	if swing != null:
		# Near the end the chain has you wholly: no sailing past a line.
		astray *= smoothstep(0.0, 4.0, to.length())
		limit = minf(limit, sqrt(144.0 + 2.0 * swing.easing * to.length()))
	player.velocity = way * minf(along + pull * delta, limit) + astray
	var before: Vector3 = player.global_position
	player.move_and_slide()
	if swing != null:
		_face_ahead(to, 14.0, delta)
	else:
		player.face_towards(_caught.point if to.slide(Vector3.UP).length() > 0.5 \
				else player.global_position - _caught.out)
	sneaker.burst(FLY_NOISE)
	if _time >= YANK_PULSE:
		HookLauncher.rumble(0.3 * player.velocity.length() / pull_speed, 0.12, 0.05)
	if _clip == &"Hook_Yank" and _time > 0.085:
		_play(&"Hook_Fly", &"loop")
	var moved: float = before.distance_to(player.global_position)
	_skim(moved)
	_blocked = _blocked + delta if moved < 1.5 * delta else 0.0
	if _blocked > BLOCKED_SECONDS or _time > LONGEST:
		if to.length() < 1.2 and _caught.kind == HookCatch.Kind.HANG:
			_arrive()
		else:
			# Caught on the lip and set down just short still counts as landing.
			if _caught.kind == HookCatch.Kind.LAND and to.length() < 1.5:
				_look_to_the_next()
			release(0.0, 2.0)


func _skim(moved: float) -> void:
	_splash_distance += moved
	if _splash_distance < 1.4 or player.velocity.length() < 0.8 * pull_speed:
		return
	_splash_distance = 0.0
	var spray: SeaSplashes = get_tree().get_first_node_in_group(&"sea_splashes") as SeaSplashes
	if spray == null or spray.sea == null:
		return
	var at: Vector3 = player.global_position
	var surface: float = FloatOnSea.surface_height(spray.sea, at)
	if at.y < surface or at.y > surface + 1.8:
		return
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at, Vector3(at.x, surface, at.z), HookAim.SOLID, [player.get_rid()])
	if not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return
	at.y = surface
	var wake: Vector2 = -Vector2(player.velocity.x, player.velocity.z).normalized()
	spray.splash(at, SeaSplashes.Shape.SHEET, wake, 0.2, 0.85)


# Turns the view up to the next ring, where the one just used says there is one.
func _look_to_the_next() -> void:
	if _caught.shows != null:
		player.camera_rig.show_point(_caught.shows.ring())


func _arrive() -> void:
	if _caught.kind == HookCatch.Kind.LINE:
		var speed: float = player.velocity.dot(_caught.line.direction(_caught.along))
		var gun: int = _firing
		_free_player()
		_let_go()
		if _level != null:
			_level.kill()
		_firing = gun
		_caught.line.ride(player, _caught.along, speed)
		_ride_along()
		return
	# Dead stop.
	var way: Vector3 = player.velocity.normalized()
	var weight: float = clampf(player.velocity.length() / pull_speed, 0.2, 1.0)
	player.move_and_collide(_caught.goal - player.global_position)
	player.velocity = Vector3.ZERO
	var landing: bool = _caught.kind == HookCatch.Kind.LAND
	player.camera_rig.shake(0.13 * weight, Vector3.DOWN if landing else way)
	HookLauncher.rumble(0.5, 0.9 * weight, LAND_PULSE)
	_sound(STOP_SOUND, player.global_position + Vector3.UP, 0.75)
	sneaker.burst(LAND_NOISE)
	if _caught.kind == HookCatch.Kind.LAND or _has_ground_below():
		if _caught.kind == HookCatch.Kind.LAND:
			_look_to_the_next()
		release(0.0, 0.0, LAND_PULSE)
		_sound(_slack, _hand(), 0.97, -3.0)
		# A planted catch, never a forced step off a narrow ledge.
		if player.controls_enabled:
			var stick: Vector3 = player.stick_direction()
			if stick.is_zero_approx():
				# Borrow only the knee bend before a jump. Hook_Stop ends in a hang.
				_character.act(&"Jump_Start", 0.0, 0.14, 0.14, CharacterModel.Pose.IDLE, 0.05)
			else:
				player.lunge(stick * 2.0 * weight)
		return
	player.face_towards(player.global_position - _caught.out)
	_hanging = true
	_anchor = _caught
	_play(&"Hook_Stop", &"hold")
	_enter(State.HANGING)


# Hung from something on the move, such as a turning wheel: where it goes, you go.
func _ride() -> void:
	# A swing keeps up with its own ring.
	if _anchor == null or _anchor.carrier == null or _weight != null:
		return
	if not is_instance_valid(_anchor.carrier):
		release(0.0)
		return
	var by: Vector3 = _anchor.carrier.ring() - _anchor.point
	_rides = not by.is_zero_approx()
	if by.is_zero_approx():
		return
	_anchor.point += by
	_anchor.goal += by
	player.move_and_collide(by)
	_guns[_holding].tip = _anchor.bite()
	if player.global_position.distance_to(_anchor.goal) > SCRAPED_OFF:
		release(0.0)


# Whether there's something right under your feet to stand on, rather than hang.
func _has_ground_below() -> bool:
	return player.test_move(player.global_transform, Vector3.DOWN * STANDS)


func _hang(delta: float) -> void:
	if _weight != null:
		_swing_on(delta)
		return
	_eased += delta
	if _clip == &"Hook_Slack" and _eased > _character.clip_length(&"Hook_Slack"):
		_play(&"Hook_Hang", &"loop")
	if _clip == &"Hook_Stop" and _time > _character.clip_length(&"Hook_Stop"):
		_play(&"Hook_Hang", &"loop")
	if _holds_a_pair():
		return
	if is_aiming():
		if _caught.is_slim:
			_swing_round(delta)
		return
	# Pushing on towards the wall climbs; pulling away does nothing until you jump.
	if _time > SETTLE and _caught.has_top \
			and player.stick_direction().dot(-_caught.out) > 0.6:
		_start_climb()


# The cargo line being ridden, where the launchers may fire from one.
func _line() -> HookLine:
	if swing == null or not is_in_hand():
		return null
	for node: Node in get_tree().get_nodes_in_group(HookLine.GROUP):
		var line: HookLine = node as HookLine
		if line != null and line.is_carrying(player):
			return line
	return null


# Whether a chain or a line has you, and the other launcher is free to use.
func _is_on_chain() -> bool:
	return swing != null and (state in [State.PULLING, State.TAUT] and _held
			or _weight != null or _line() != null)


# Riding a line: one launcher's hook has the bar, and you hang from its chain.
func _ride_along() -> void:
	var line: HookLine = _line()
	if line == _riding:
		return
	if line != null:
		_holding = _firing
		_guns[_holding].hold(line.bar())
		_play(&"Hook_Hang", &"loop")
	elif not _held:
		_guns[_holding].reel()
		_holding = -1
		_play(&"", &"")
		# Run it out on landing, as after letting go of a ring.
		_flat_speed = player.velocity.slide(Vector3.UP)
		_flying = true
	_riding = line


func _is_handing_over() -> bool:
	return _second == null and state != State.TAUT and _is_on_chain()


func _fire_second(caught: HookCatch) -> bool:
	# Pulling something to you takes two feet on the ground.
	if caught.kind in [HookCatch.Kind.FETCH, HookCatch.Kind.FISH, HookCatch.Kind.TUG]:
		return false
	_second_gun = _next_gun()
	_second = caught
	_hauling = caught.kind != HookCatch.Kind.MISS
	var gun: HookLauncher = _guns[_second_gun]
	gun.quick = hook_speed
	gun.slow = hook_tires
	gun.fire(gun.muzzle() if gun.visible else _hand())
	player.camera_rig.shake(0.05, player.camera_rig.camera.global_basis.z)
	if _pose != null:
		_pose.recoil(_second_gun == 1)
	_sound(FIRE_SOUND, _hand(), 0.8)
	return true


# Takes the other hook out. The first lets go only once this one has bitten.
func _carry_second(delta: float) -> void:
	if _second == null:
		return
	var gun: HookLauncher = _guns[_second_gun]
	if not gun.carry(_second.point, delta):
		return
	var caught: HookCatch = _second
	if caught.kind == HookCatch.Kind.MISS:
		_drop_second()
		_sound(MISS_SOUND, gun.tip, 1.3)
		return
	_second = null
	bit.emit(caught)
	Sneaker.noise(get_tree(), gun.tip, BITE_NOISE)
	_sound(BITE_SOUND, gun.tip, 0.8)
	var line: HookLine = _line()
	if line != null:
		player.velocity = line.hand_off()
		_riding = null
	elif _weight != null:
		player.velocity = _weight.velocity
	elif not _held and not player.controls_enabled:
		gun.reel()
		return
	_caught = caught
	_firing = _second_gun
	_hauling = true
	_take_player()


# The hand that was holding you lets go, now the other one has you.
func _drop_first() -> void:
	_guns[1 - _firing].reel(YANK_PULSE)


func _drop_second() -> void:
	if _second != null:
		_guns[_second_gun].reel()
	_second = null


# The beat while the new chain snaps tight: still swinging on the old one, or falling.
func _drift(delta: float) -> void:
	if _weight != null:
		_swing_step(Vector3.ZERO, delta)
	elif not player.is_on_floor():
		player.velocity += Vector3.DOWN * swing.gravity * 0.4 * delta
		player.move_and_slide()


# Winds you in to hang under the ring. The winch eases as you near it, and the chain
# brings you round from climbing to swinging through.
func _reel_in(delta: float) -> void:
	var here: Vector3 = player.global_position
	var to: Vector3 = _caught.point + Vector3.DOWN * swing.length - here
	var flat: Vector3 = to.slide(Vector3.UP)
	if _heading.is_zero_approx():
		_heading = _flat(flat, _ahead)
	var far: float = to.length()
	if far < 0.5 or flat.dot(_heading) < 0.15 and far < swing.length:
		_start_swinging()
		return
	var way: Vector3 = to / far
	if flat.length() > 1.6:
		way.y = maxf(way.y, 0.05)
	way = way.normalized().slerp(_heading, 0.75 * (1.0 - smoothstep(0.4, 3.2, far)))
	var along: float = player.velocity.dot(way)
	var astray: Vector3 = (player.velocity - way * along) * exp(-swing.straighten
			* (1.0 + 3.0 * (1.0 - smoothstep(1.0, 5.0, far))) * delta)
	var pull: float = lerpf(heave, haul, smoothstep(0.0, heave_seconds, _time))
	var limit: float = minf(pull_speed,
			sqrt(swing.arrive_speed * swing.arrive_speed + 2.0 * swing.easing * far))
	player.velocity = way * minf(along + pull * delta, limit) + astray
	player.move_and_slide()
	_face_ahead(_heading, 14.0, delta)
	sneaker.burst(FLY_NOISE)
	if _time >= YANK_PULSE:
		HookLauncher.rumble(0.3 * player.velocity.length() / pull_speed, 0.12, 0.05)
	if _clip == &"Hook_Yank" and _time > 0.085:
		_play(&"Hook_Fly", &"loop")
	var moved: float = here.distance_to(player.global_position)
	_skim(moved)
	_blocked = _blocked + delta if moved < 1.5 * delta else 0.0
	if _blocked > BLOCKED_SECONDS or _time > LONGEST:
		_start_swinging()


func _start_swinging() -> void:
	_weight = ChainSwing.new(swing, player.global_position, player.velocity, _caught.point)
	_hanging = true
	_anchor = _caught
	_pushed = 0.0
	player.camera_rig.shake(0.05, Vector3.DOWN)
	HookLauncher.rumble(0.4, 0.5, 0.12)
	_sound(_taut, _hand(), 0.8, -4.0)
	_play(&"Hook_Stop", &"hold")
	_enter(State.HANGING)


func _swing_on(delta: float) -> void:
	if _clip == &"Hook_Stop" and _time > _character.clip_length(&"Hook_Stop"):
		_play(&"Hook_Hang", &"loop")
	var stick: Vector3 = Vector3.ZERO if is_aiming() else player.stick_direction()
	_swing_step(stick * swing.pump, delta)
	if is_aiming() or _second != null:
		_ahead = _flat(-player.camera_rig.camera.global_basis.z, _ahead)
	# Pushing for the ledge: go as the swing comes round to it.
	var inward: Vector3 = -_caught.out
	if stick.dot(inward) < 0.5 or _second != null:
		_pushed = 0.0
		return
	_pushed += delta
	var past: float = (player.global_position - _caught.point).dot(inward)
	if _pushed >= swing.longest_wait or past > -0.4 and _weight.velocity.dot(inward) > 1.0:
		_swing_in()


func _swing_step(push: Vector3, delta: float) -> void:
	var here: Vector3 = player.global_position
	_weight.step(_anchor.point if _anchor != null else _caught.point, swing.length, push,
			swing.damping, delta)
	player.velocity = (_weight.at - here) / delta
	player.move_and_slide()
	if player.get_slide_collision_count() > 0:
		_weight.bumped(player.global_position, player.velocity)
	ChainSwing.lean(_model, _weight.up(), _ahead, 14.0, delta)
	_hang_by_hand(_weight.up(), delta)


# Hangs the body under the hand that has the chain.
func _hang_by_hand(way: Vector3, delta: float) -> void:
	var rig: Skeleton3D = _character.skeleton
	if rig == null:
		return
	var bone: int = rig.find_bone(_character.bone_name("hand_l" if _holding == 1 else "hand_r"))
	if bone < 0:
		return
	# From the bones, not the hand's own node: that is a frame old, and at speed it shows.
	var hand: Vector3 = _model.global_transform.affine_inverse() * rig.global_transform \
			* rig.get_bone_global_pose(bone).origin
	ChainSwing.hang_by(_model, hand, way, delta)


# Lets go on the way in, thrown just hard enough to come down on the landing.
func _swing_in() -> void:
	var to: Vector3 = _caught.goal - player.global_position
	var fall: float = player.get_gravity().length()
	var up: float = swing.land_rise + maxf(0.0, to.y) * 3.0
	var seconds: float = (up + sqrt(up * up + 2.0 * fall * maxf(0.0, -to.y))) / fall
	_look_to_the_next()
	# The stick goes on steering in the air, so leave room for what it adds.
	var flat: Vector3 = to.slide(Vector3.UP) / maxf(seconds, 0.2) \
			- player.stick_direction() * player.speed * 0.6
	_throw(flat.limit_length(8.0) + Vector3.UP * up)


# Lets go, off at [param speed].
func _throw(speed: Vector3) -> void:
	_free_player()
	player.launch(speed)
	_flying = true
	_sound(_slack, _hand(), 0.97, -3.0)
	_let_go()
	let_go.emit()


# Turns the body the way it's going, and stands it back up.
func _face_ahead(way: Vector3, rate: float, delta: float) -> void:
	var goal: Vector3 = _flat(way, _ahead)
	var turn: float = _ahead.signed_angle_to(goal, Vector3.UP)
	_ahead = _ahead.rotated(Vector3.UP, turn * (1.0 - exp(-rate * delta)))
	ChainSwing.lean(_model, Vector3.UP, _ahead, rate, delta)
	_model.position = _model.position.lerp(Vector3.ZERO, 1.0 - exp(-rate * delta))


static func _flat(way: Vector3, otherwise: Vector3) -> Vector3:
	var flat: Vector3 = way.slide(Vector3.UP)
	return otherwise if flat.length() < 0.05 else flat.normalized()


# Round a mast to the side you're aiming from, so it's never in the way.
func _swing_round(delta: float) -> void:
	var from: Vector3 = _caught.out
	var to: Vector3 = (-player.camera_rig.camera.global_basis.z).slide(Vector3.UP)
	if to.length() < 0.1:
		return
	var turn: float = clampf(from.signed_angle_to(to, Vector3.UP), -SWING * delta, SWING * delta)
	var girth: float = (_caught.point - _caught.middle).slide(Vector3.UP).length()
	var out: Vector3 = from.rotated(Vector3.UP, turn)
	var goal: Vector3 = _caught.middle + out * (girth + HookAim.OUT + SWING_CLEAR)
	goal.y = player.global_position.y
	if player.move_and_collide(goal - player.global_position) == null:
		_caught.out = out
		_caught.point = _caught.middle + out * girth
		_guns[_holding].tip = _caught.point


# Jumping: over the edge if there's one, off part way, or away from the wall.
func _leap() -> void:
	var stick: Vector3 = player.stick_direction()
	match state:
		State.FISHING, State.TUGGING:
			release(0.0)
		State.HEAVING when _caught.heavy.lets_go():
			release(0.0)
		State.PULLING:
			if swing != null:
				_throw(player.velocity * keep + Vector3.UP * swing.jump_rise * 0.5)
			else:
				release(keep, lift)
		State.HANGING when _weight != null:
			_throw(_weight.velocity + Vector3.UP * swing.jump_rise)
		State.HANGING:
			if _holds_a_pair():
				release(0.0)
			elif _caught.has_top and stick.dot(_caught.out) < 0.3:
				_start_climb()
			else:
				var away: Vector3 = stick if stick.length() > 0.2 else _caught.out
				if away.dot(_caught.out) < 0.0:
					away = away.slide(_caught.out)
				player.velocity = (away + _caught.out * 0.5).limit_length(1.0) * 5.5
				release(1.0, 6.0)


func _start_climb() -> void:
	_climb_from = player.global_position
	var up: Vector3 = Vector3.UP * (_caught.top.y + 0.05 - _climb_from.y)
	var clear: bool = false
	for lean: float in EAVES:
		_climb_out = _caught.out * lean
		clear = not player.test_move(player.global_transform, _climb_out) \
				and not player.test_move(player.global_transform.translated(_climb_out), up)
		if clear:
			break
	if not clear:
		_caught.has_top = false
		return
	_hanging = false
	player.face_towards(player.global_position - _caught.out)
	_play(&"Hook_Climb", &"hold")
	_enter(State.CLIMBING)


# Up past the edge, then in over it.
func _climb() -> void:
	var t: float = minf(_time / CLIMB_SECONDS, 1.0)
	var by: Vector3 = _caught.top + Vector3.UP * 0.05 - _climb_from
	var target: Vector3 = _climb_from + Vector3.UP * by.y * smoothstep(0.0, 0.66, t) \
			+ _climb_out * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.6, 1.0, t)) \
			+ by.slide(Vector3.UP) * smoothstep(0.6, 1.0, t)
	var stuck: bool = player.move_and_collide(target - player.global_position) != null and t < 0.95
	if stuck or t >= 1.0:
		player.velocity = Vector3.ZERO
		release(0.0)


# Flying on after letting go: a run out on landing, rather than a dead stop.
func _glide() -> void:
	if _held or not player.controls_enabled:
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
	_enter(State.HANGING if _hanging else State.READY)


func _free_player() -> void:
	_tug.stop()
	_held = false
	_hanging = false
	_holding = -1
	_anchor = null
	_weight = null
	_drop_second()
	if swing != null:
		_level = ChainSwing.stand_up(_model)
	player.set_physics_process(true)
	player.give_back_controls(_controls)
	_play(&"", &"")


func _enter(next: State) -> void:
	state = next
	_time = 0.0


# One of the hook's own moves, or back to the player's with none.
func _play(clip: StringName, mode: StringName) -> void:
	_clip = clip
	if clip.is_empty():
		_character.release_pose()
	else:
		# Each move is made for both hands, but climbing takes the two together.
		var sided: String = String(clip) + ("_L" if _holding == 1 else "")
		_character.direct(StringName(sided) if CLIPS.has(StringName(sided)) \
				or FishTug.CLIPS.has(StringName(sided)) else clip, mode)


func _foley(path: String, fallback: AudioStream) -> AudioStream:
	return load(path) as AudioStream if ResourceLoader.exists(path) else fallback


func _sound(stream: AudioStream, at: Vector3, pitch: float, loud: float = 0.0) -> void:
	var speaker: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.pitch_scale = pitch
	speaker.unit_size = 6.0
	speaker.volume_db = loud
	add_child(speaker)
	speaker.global_position = at
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


func _hand() -> Vector3:
	return player.global_position + Vector3.UP * HookAim.HEAD


func _prompt() -> String:
	if state == State.FISHING:
		return "Yank!" if _tug.is_ready() else ""
	if state == State.HEAVING and is_instance_valid(_caught.heavy):
		return _caught.heavy.says()
	if state == State.HANGING and not is_aiming():
		return "" if _passes_another() else "Let go"
	if aim == null:
		return ""
	match aim.kind:
		HookCatch.Kind.FETCH:
			# Something may have eaten it since it was sighted.
			return "Pull %s to you" % aim.food.item.item.display_name \
					if is_instance_valid(aim.food) else ""
		HookCatch.Kind.LINE:
			return "Hook the line"
		HookCatch.Kind.HEAVE, HookCatch.Kind.TUG:
			if aim.heavy != null and aim.heavy.stands_off and not _hanging:
				return "Hang on to something first"
			return "Pull"
		HookCatch.Kind.FISH:
			return "Hook %s" % aim.fish.called()
		HookCatch.Kind.MISS:
			return "Too far" if aim.is_too_far else ""
	return "Fire"


func _show() -> void:
	if is_instance_valid(_riding) and _riding.is_ridden():
		_guns[_holding].tip = _riding.bar()
	_strike_pose(get_process_delta_time())
	_mark.visible = aim != null
	if aim != null:
		_mark.global_position = aim.point
		_mark_look.set_shader_parameter(&"ember",
				TO_YOU if aim.kind in [HookCatch.Kind.FETCH, HookCatch.Kind.FISH,
						HookCatch.Kind.HEAVE, HookCatch.Kind.TUG] else TO_IT)
		_mark_look.set_shader_parameter(&"holds",
				0.0 if aim.kind == HookCatch.Kind.MISS else 1.0)
	_aim_guns()
	if is_instance_valid(_food):
		_food.global_position = _guns[_firing].tip


# Which way each launcher should point: along the forearm, or down its chain, or where
# you're looking. The wrists do the rest.
func _aim_guns() -> void:
	var stack: CarriedStack3D = player.get_node_or_null("CarriedStack") as CarriedStack3D
	var drawn: Node3D = stack.get_node_or_null("Tool") as Node3D if stack != null else null
	if drawn != null and is_in_hand():
		# These stand in for the one model a tool is usually shown by.
		drawn.visible = false
	var hands: Array[Node3D] = [_character.right_hand, _character.left_hand]
	var ready_hands: bool = is_instance_valid(hands[0]) and is_instance_valid(hands[1])
	var chest: Vector3 = player.get_global_transform_interpolated().origin \
			+ Vector3.UP * HookAim.HEAD
	var right: Vector3 = player.facing.cross(Vector3.UP)
	for i: int in 2:
		var gun: HookLauncher = _guns[i]
		gun.visible = ready_hands and (_held or gun.mode != HookLauncher.Mode.HOME \
				or (is_in_hand() and player.arms.top() == null))
		var grip: Vector3 = chest
		var way: Vector3 = player.facing
		if ready_hands:
			grip = hands[i].global_position
			way = (hands[i].global_position - _elbow(i)).normalized()
		if i == _aiming_gun() and is_instance_valid(_pose):
			way = way.slerp(-player.camera_rig.camera.global_basis.z, _pose.amount)
		if gun.mode in [HookLauncher.Mode.OUT, HookLauncher.Mode.HELD] \
				and gun.tip.distance_to(grip) > 0.35:
			way = grip.direction_to(gun.tip)
		if is_instance_valid(_pose):
			_pose.aims[i] = gun.lie(way, right)
		else:
			gun.place(Transform3D(gun.lie(way, right), grip), player.global_position.y)


# Once the arms are posed, so a launcher never trails the hand it's in.
func _place_guns() -> void:
	if not is_instance_valid(_pose):
		return
	var rig: Skeleton3D = _character.skeleton
	var frame: Transform3D = rig.global_transform if Engine.is_in_physics_frame() \
			else rig.get_global_transform_interpolated()
	for i: int in 2:
		_guns[i].place(frame * _pose.gun_in(i), player.global_position.y)


func _elbow(side: int) -> Vector3:
	var rig: Skeleton3D = _character.skeleton
	var bone: int = rig.find_bone(_character.bone_name("lowerarm_l" if side == 1 else "lowerarm_r"))
	return rig.global_transform * rig.get_bone_global_pose(bone).origin if bone >= 0 \
			else _hand()


# The hand that's up: the one firing, or the one that would.
func _aiming_gun() -> int:
	return _firing if state in [State.OUT, State.HEAVING, State.TUGGING] and _second == null \
			else _next_gun()


# How that hand is closed: clenched when it has your weight, and a finger on the trigger
# only when it's this one's turn.
func _hand_shape(side: int, raised: bool) -> HookPose.Shape:
	var gun: HookLauncher = _guns[side]
	if gun.mode == HookLauncher.Mode.HELD or state == State.CLIMBING:
		return HookPose.Shape.HOLDING
	if gun.mode == HookLauncher.Mode.OUT and gun.kick > 0.3:
		return HookPose.Shape.FIRING
	if raised and side == _aiming_gun():
		return HookPose.Shape.AIMING
	return HookPose.Shape.READY


func _is_arm_up() -> bool:
	if state == State.HEAVING and _hanging:
		# Hauling has a clip of its own, with an arm along each chain already.
		return false
	return is_aiming() or state in [State.OUT, State.HEAVING, State.TUGGING] or _second != null


# Where the arm that's up points.
func _sight_line() -> Vector3:
	if state in [State.OUT, State.HEAVING, State.TUGGING]:
		return _caught.point - _hand()
	if _second != null:
		return _second.point - _hand()
	return -player.camera_rig.camera.global_basis.z


# The arm up while aiming, and the body along the line in flight.
func _strike_pose(delta: float) -> void:
	if _character == null or _character.skeleton == null:
		return
	if not is_instance_valid(_pose):
		for clip: StringName in CLIPS:
			BuildWatch.breathe()
			_character.learn(clip, CLIPS[clip])
		for clip: StringName in FishTug.CLIPS:
			BuildWatch.breathe()
			_character.learn(clip, FishTug.CLIPS[clip])
		_pose = HookPose.fit(_character)
		if _pose == null:
			return
		if not _character.hands_placed.is_connected(_place_guns):
			_character.hands_placed.connect(_place_guns)
	var raised: bool = _is_arm_up()
	_pose.amount = move_toward(_pose.amount, 1.0 if raised else 0.0, delta * 9.0)
	var still: bool = player.travel.length() < 0.2 and not _hanging and player.is_on_floor()
	_pose.braced = move_toward(_pose.braced, 1.0 if still else 0.0, delta * 6.0)
	_pose.one_handed = _hanging or _is_on_chain()
	if raised:
		_pose.left = _aiming_gun() == 1
	_pose.gripping = is_in_hand() or _held
	var shapes: Array[HookPose.Shape] = [_hand_shape(0, raised), _hand_shape(1, raised)]
	_pose.advance(delta, shapes)
	if raised:
		_pose.up = rad_to_deg(_sight_line().angle_to(Vector3.DOWN)) - 90.0
	var lean: float = 0.0
	if state in [State.TAUT, State.PULLING]:
		var line: Vector3 = _caught.point - _hand()
		lean = clampf(PI / 2.0 - line.angle_to(Vector3.UP), -0.5, 1.2)
	_pose.tilt = lerp_angle(_pose.tilt, lean, 1.0 - exp(-14.0 * delta))


# How far the hook goes, with the chain that's on.
func _fit_chain() -> void:
	_finder.reach = HookAim.LONGEST_REACH if Game.dialogue.is_set(LONG_CHAIN) else HookAim.REACH
	for gun: HookLauncher in _guns:
		gun.reach = _finder.reach
