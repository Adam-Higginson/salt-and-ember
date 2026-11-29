class_name HomeWalk
extends Node
## The last evening at home, on foot (#294): the title's pull-back ends on a
## held view over your shoulder, you standing at the jetty's end looking out
## into the sunset with the lantern floating beside you (a few seconds, room
## for the music to swell). Then the camera swings round into your own and
## you're in control, with the free camera and Interact as on the cove. The
## player's own [LanternSpirit] takes the lantern over once he has floated off
## the bow pole. The boat is the way out, but only once the evening's round is
## done: Interact on it says "not yet" until every flag in [member required]
## is set, then you get in, the lantern goes back on his pole, and the
## existing rowing beat ([HomeWaters]) starts.
##
## Where it's up to: [enum Phase]. ROWING is the old start (you at the oars,
## no walking): it's what home waters does on its own (F6) with no title.
## A new game's title turns walking on ([member HomeTitle.enabled]).
##
## Built to be extended: each errand (#297 to #301) sets its own flag and
## adds it to [member required] (or the stand-in below stops covering it).
##
## [b]The stand-in.[/b] Until the errands exist, visiting the mooring on the
## summit ([member summit]) sets every flag in [member stand_in_flags], so the
## opening can still be played through. Each errand takes its flag out of
## [member stand_in_flags] when it lands.

## Emitted when the held view is over and you're on foot, in control.
signal came_ashore
## Emitted when you tried the boat and the round isn't done: the flags missing.
signal refused(missing: Array[StringName])
## Emitted as you get into the boat, before the camera swings round: your twin
## waves from the door here (#299).
signal boarding_begun
## Emitted when you've got into the boat and the camera is on the rowing view:
## the rowing beat starts here.
signal rowed_out

## Where it's up to.
enum Phase { ROWING, ASHORE, BOARDING }

## The flags the round sets: the fish, the herbs, a hand on the chain, the stew.
const ERRANDS: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain", &"home_stew"]
## The moment the lantern says when the round isn't done.
const NOT_READY: StringName = &"not_ready"
## The conversation played over the held view, as the evening begins: a file
## in data/dialogue.
const VIEW_TALK: StringName = &"home_view"
## How far the player is from the summit mooring to count as having visited it.
const SUMMIT_REACH: float = 4.0

## Whether a new game's title is followed by a walk ashore. Off, it ends at
## the oars, as it did before #294.
@export var walk_after_title: bool = true
## The player on foot.
@export var player: Player3D
## The boat you row out in.
@export var boat: Rowboat
## The lantern on the boat's bow pole.
@export var lantern: BowLantern
## The title, whose pull-back ends on you.
@export var title: HomeTitle
## The rowing camera, which the rowing beat is seen through.
@export var rowing_camera: Camera3D
## Where you stand on the jetty (faces the way this node faces, -Z).
@export var stand: Marker3D
## The figure at the oars, hidden while you're ashore.
@export var rower: Node3D
## What Interact on the boat uses.
@export var boarding: Interactable3D
## The player's HUD, shown while you walk.
@export var hud: CanvasLayer
## Help text for rowing, hidden while you walk.
@export var rowing_help: CanvasItem
## Help text for walking, shown while you do.
@export var walking_help: CanvasItem
## The world's conversation engine: the lantern's talk over the held view is
## played by it, in the dialogue box, as everywhere else.
@export var conversation: Conversation
## The mooring on the summit: visiting it is the chain-tender's check.
@export var summit: Node3D
## The flags that must be set before the boat will take you.
@export var required: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain",
		&"home_stew"]
## The flags the stand-in sets on visiting the summit (each errand takes its
## own out as it lands: the stew, #299, is real, so it isn't here).
@export var stand_in_flags: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain"]
## Fall below this height and you're put back on the jetty.
@export var fall_below: float = -8.0

@export_group("The flight")
## The lantern's way from his hook to your side. Without one he glides.
@export var flight: LanternFlight
## How long he takes to wake on his hook before he flies, in seconds.
@export var wake_seconds: float = 1.2
## How far behind him the camera follows while he flies, in metres.
@export var chase_back: float = 3.2
## How far above him it follows, in metres.
@export var chase_up: float = 1.1
## How quickly the following camera catches up: higher is tighter.
@export var chase_response: float = 3.0
## The share of the flight from which the camera starts settling on the view
## over your shoulder, and from which it's set on reaching it exactly.
@export var settle_from: Vector2 = Vector2(0.45, 0.75)
## The fastest the following camera may turn, in degrees a second, so it
## never whips round.
@export var max_turn_degrees: float = 120.0

@export_group("The view")
## Where the held view stands, from where you stand, in your space (-Z is
## the way you face): to your left, above and behind, over your shoulder.
@export var shot_offset: Vector3 = Vector3(-0.95, 1.9, 2.4)
## What it looks at, from where you stand: out over the sea, a little left of
## ahead and above the horizon, towards the sun.
@export var shot_look: Vector3 = Vector3(3.0, -5.4, -40.0)
## The held view's field of view, in degrees.
@export var shot_fov: float = 50.0
## The least seconds the view is held before it swings into your own camera:
## the moment the music swells under. It's held longer while the lantern is
## still talking.
@export var hold_seconds: float = 6.0
## The conversation played over the view (see [constant VIEW_TALK]). Empty
## for none.
@export var view_talk: StringName = VIEW_TALK
## How far the held view creeps in over the hold, in metres.
@export var push_in: float = 0.35
## Where the lantern hangs while the view is held, from where you stand: at
## your left and a little ahead, in the picture beside you, so his words
## have room to the right.
@export var lantern_beside: Vector3 = Vector3(-1.7, 1.75, -0.9)
## Seconds the camera takes to swing from the held view to your own camera.
@export var hand_over_seconds: float = 2.0

@export_group("Rowing out")
## Seconds the camera takes to swing from the jetty to the rowing view.
@export var boarding_seconds: float = 1.8

## Where it's up to.
var phase: Phase = Phase.ROWING
## Whether this run walks the island first: there's a title, and
## [member walk_after_title]. Decided when the scene starts.
var walks: bool = false

## Whether the view over your shoulder is being held.
var _holding: bool = false
var _hold_time: float = 0.0
## Whether the conversation over the held view has been started.
var _talking: bool = false
var _shot_camera: Camera3D = null
var _blend_camera: Camera3D = null
var _blend_goal: Camera3D = null
var _blend_then: Callable = Callable()
var _blend_from: Transform3D = Transform3D.IDENTITY
var _blend_fov: float = 60.0
var _blend: float = 0.0
var _blend_tween: Tween = null
## The marker on the player where the lantern floats to: beside you for the
## held view, then at his shoulder.
var _shoulder: Marker3D = null
var _swapped: bool = false
## Whether the camera is following his flight, and where it's got to.
var _following: bool = false
var _chase_spot: Vector3 = Vector3.ZERO
var _chase_yaw: float = 0.0
var _chase_pitch: float = 0.0
var _start_fov: float = 40.0
## The following camera's turn last frame: its left-right and up-down angles.
var _shown_yaw: float = 0.0
var _shown_pitch: float = 0.0
## Whether he has been sent off his pole to you.
var _lantern_sent: bool = false


func _ready() -> void:
	walks = walk_after_title and title != null and title.enabled
	if boarding != null:
		boarding.interacted.connect(_on_boarding_used)
		boarding.describe_interact = func(_who: Player3D) -> String: return prompt()
	if not walks:
		_stand_down()
		return
	_stand_ready()
	if title != null:
		title.pull_handed_off = flight != null and lantern != null
		title.pulling_back.connect(_on_pulling_back)
		title.started.connect(_on_title_started)


func _process(delta: float) -> void:
	if _blend_camera != null:
		_place_blend()
	elif _shot_camera != null:
		_place_shot()
	if _following:
		_follow_the_flight(delta)


func _physics_process(delta: float) -> void:
	if phase != Phase.ASHORE:
		return
	if _holding:
		_hold_time += delta
		if _hold_is_over():
			_end_the_hold()
	if player.global_position.y < fall_below:
		Island.stand_at(player, stand)
	if _lantern_sent and not _swapped and lantern != null and lantern.has_arrived():
		_swap_to_spirit()
	if not stand_in_flags.is_empty() and summit != null and at_summit():
		_visit_summit()


## What Interact on the boat would do, for the HUD: "" when it can't be used.
func prompt() -> String:
	if phase != Phase.ASHORE:
		return ""
	return "Row out" if is_ready() else "Get in the boat"


## Whether every flag in [member required] is set.
func is_ready() -> bool:
	return missing().is_empty()


## The flags in [member required] not set yet.
func missing() -> Array[StringName]:
	var left: Array[StringName] = []
	for flag: StringName in required:
		if not Game.dialogue.is_set(flag):
			left.append(flag)
	return left


## Whether the held view over your shoulder is up (you can't move yet).
func is_holding() -> bool:
	return _holding


## Whether the player is up at the summit mooring.
func at_summit() -> bool:
	if summit == null or player == null:
		return false
	return Vector2(player.global_position.x, player.global_position.z).distance_to(
			Vector2(summit.global_position.x, summit.global_position.z)) < SUMMIT_REACH \
			and absf(player.global_position.y - summit.global_position.y) < 6.0


## Tries to get in the boat: if the round is done, the lantern goes back on his
## pole and the rowing begins; otherwise he says it isn't time. Returns whether
## you got in.
func board() -> bool:
	if phase != Phase.ASHORE or _holding or _blend_camera != null:
		return false
	var left: Array[StringName] = missing()
	if not left.is_empty():
		_say_not_ready()
		refused.emit(left)
		return false
	_begin_boarding()
	return true


# The place you stand and the things that go with it, before the title ends.
func _stand_ready() -> void:
	phase = Phase.ASHORE
	if rower != null:
		rower.visible = false
	if player != null:
		player.controls_enabled = false
		var model: Node3D = player.get_node_or_null("Model") as Node3D
		if model != null:
			model.visible = false
		Island.stand_at(player, stand)
		_hide_spirit()
		_shoulder = Marker3D.new()
		_shoulder.name = "Shoulder"
		_shoulder.position = lantern_beside
		player.add_child(_shoulder)
		_shot_camera = Camera3D.new()
		_shot_camera.name = "ViewOverShoulder"
		_shot_camera.fov = shot_fov
		_shot_camera.far = rowing_camera.far if rowing_camera != null else 1200.0
		add_child(_shot_camera)
		_place_shot()
		if title != null:
			title.landing_camera = _shot_camera
	if hud != null:
		hud.visible = false
	if walking_help != null:
		walking_help.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# Rowing from the start: the player isn't part of this.
func _stand_down() -> void:
	phase = Phase.ROWING
	if player != null:
		player.visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.controls_enabled = false
	if hud != null:
		hud.visible = false
	if walking_help != null:
		walking_help.visible = false
	if rowing_camera != null:
		rowing_camera.make_current()


func _on_pulling_back() -> void:
	var model: Node3D = player.get_node_or_null("Model") as Node3D
	if model != null:
		model.visible = true
	if title != null and title.pull_handed_off:
		_wake_and_fly()


# You've said who you are: he wakes on his hook, then flies the long way round
# to your side, the title's camera following him; when he lands, the title
# hands over to the view over your shoulder.
func _wake_and_fly() -> void:
	title.release_lantern()
	var camera: Camera3D = title.title_camera()
	if camera == null:
		title.end_pull()
		return
	_chase_spot = camera.global_position
	var ahead: Vector3 = -camera.global_basis.z
	_chase_yaw = atan2(-ahead.x, -ahead.z)
	_chase_pitch = asin(clampf(ahead.y, -1.0, 1.0))
	_shown_yaw = _chase_yaw
	_shown_pitch = _chase_pitch
	_start_fov = camera.fov
	lantern.woken.connect(_on_woken, CONNECT_ONE_SHOT)
	lantern.landed.connect(_on_landed, CONNECT_ONE_SHOT)
	lantern.wake(wake_seconds)


func _on_woken() -> void:
	_following = true
	lantern.fly(flight, _shoulder)


func _on_landed() -> void:
	_following = false
	var camera: Camera3D = title.title_camera()
	if camera != null:
		camera.global_transform = _shot_camera.global_transform
		camera.fov = shot_fov
	title.end_pull()


# One step of the camera following his flight: close behind and above him,
# turning to keep him in view, then settling exactly on the view over your
# shoulder as he lands. Turns are made as a left-right and an up-down angle,
# each eased the short way round, so the camera can't flip or spin.
func _follow_the_flight(delta: float) -> void:
	var camera: Camera3D = title.title_camera()
	if camera == null or lantern == null or lantern.face == null:
		return
	var share: float = lantern.flight_share()
	var him: Vector3 = lantern.face.global_position
	var final: Transform3D = _shot_camera.global_transform
	var final_ahead: Vector3 = -final.basis.z
	var settle: float = smoothstep(settle_from.x, 1.0, share)
	var behind: Vector3 = flight.heading_at(share) if flight != null else Vector3.FORWARD
	var chase: Vector3 = him - behind * chase_back + Vector3.UP * chase_up
	var catch_up: float = 1.0 - exp(-chase_response * delta)
	_chase_spot = _chase_spot.lerp(chase.lerp(final.origin, settle), catch_up)
	var exact: float = smoothstep(settle_from.y, 1.0, share)
	var eye: Vector3 = _chase_spot.lerp(final.origin, exact)
	var target: Vector3 = him.lerp(final.origin + final_ahead * 10.0, settle)
	var look: Vector3 = target - eye
	if look.length() > 0.001:
		var flat: float = Vector2(look.x, look.z).length()
		_chase_yaw = lerp_angle(_chase_yaw, atan2(-look.x, -look.z), catch_up)
		_chase_pitch = lerpf(_chase_pitch, atan2(look.y, flat), catch_up)
	var yaw: float = lerp_angle(_chase_yaw, atan2(-final_ahead.x, -final_ahead.z), exact)
	var pitch: float = lerpf(_chase_pitch, asin(clampf(final_ahead.y, -1.0, 1.0)), exact)
	var most: float = deg_to_rad(max_turn_degrees) * delta
	_shown_yaw += clampf(angle_difference(_shown_yaw, yaw), -most, most)
	_shown_pitch += clampf(pitch - _shown_pitch, -most, most)
	camera.global_transform = Transform3D(
			Basis.from_euler(Vector3(_shown_pitch, _shown_yaw, 0.0)), eye)
	camera.fov = lerpf(_start_fov, shot_fov, smoothstep(0.0, 1.0, share))
	title.set_blur_share(1.0 - share)


# The title's pull-back has ended on the view over your shoulder: it's held
# there while the lantern floats to your side, then it swings into your own
# camera and you're in control.
func _on_title_started() -> void:
	if phase != Phase.ASHORE:
		return
	_holding = true
	_hold_time = 0.0
	_talking = false
	# The conversation's Interact needs the mouse captured, as in play.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if hud != null:
		hud.visible = true
	_start_the_talk()
	if rowing_help != null:
		rowing_help.visible = false
	if lantern != null and _shoulder != null:
		lantern.carry_to(_shoulder)
		_lantern_sent = true


# The view is held for at least [member hold_seconds] and until the talk over
# it has ended (it can be skipped as any cutscene can).
func _hold_is_over() -> bool:
	return _hold_time >= hold_seconds and not is_talking()


## Whether the talk over the held view is still going.
func is_talking() -> bool:
	return _talking and conversation != null and conversation.is_active()


# The lantern talks over the held view, in the dialogue box, as everywhere.
func _start_the_talk() -> void:
	if view_talk == &"" or conversation == null:
		return
	_talking = conversation.play(view_talk, player)


# The held view is over: the lantern comes to his usual place, and the camera
# swings round to your own.
func _end_the_hold() -> void:
	_holding = false
	# The conversation gave you your feet back when it ended: not yet.
	player.controls_enabled = false
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		spirit.let_go()
	_shoulder.position = _spirit_offset()
	_swing_camera(player.camera_rig.camera, hand_over_seconds, _take_control)


func _take_control() -> void:
	player.controls_enabled = true
	if hud != null:
		hud.visible = true
	if walking_help != null:
		walking_help.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	came_ashore.emit()


# Where the held view stands now: over your shoulder, creeping in over the hold.
func _place_shot() -> void:
	var progress: float = 0.0
	if _holding:
		progress = clampf(_hold_time / maxf(hold_seconds, 0.01), 0.0, 1.0)
	var here: Transform3D = stand.global_transform
	var offset: Vector3 = shot_offset + Vector3(0.0, 0.0, -push_in * ease(progress, 0.6))
	var eye: Vector3 = here * offset
	var target: Vector3 = here * shot_look
	_shot_camera.global_transform = Transform3D(
			Basis.looking_at(target - eye, Vector3.UP), eye)


# He has floated to his place: the walking lantern takes over, where he is.
func _swap_to_spirit() -> void:
	_swapped = true
	var spirit: LanternSpirit = _spirit()
	if spirit == null:
		return
	spirit.global_position = lantern.face.global_position
	spirit.reset_physics_interpolation()
	spirit.visible = true
	lantern.set_shown(false)
	if _holding:
		spirit.hold_at(_shoulder)


func _on_boarding_used(_who: Player3D) -> void:
	board()


func _say_not_ready() -> void:
	var spirit: LanternSpirit = _spirit()
	var speaker: Speaker = null
	if spirit != null:
		speaker = spirit.get_node_or_null("Voice") as Speaker
	if speaker == null or speaker.is_busy():
		return
	for line: DialogueStep in HomeWaters.lines_for(NOT_READY):
		speaker.say(line.text, Speaker.style_for(line.tag))


# You get in: the lantern goes back on his pole and the camera swings round to
# the rowing view.
func _begin_boarding() -> void:
	phase = Phase.BOARDING
	boarding_begun.emit()
	player.controls_enabled = false
	_swing_camera(rowing_camera, boarding_seconds, _finish_boarding)
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		if lantern != null:
			lantern.set_shown(true)
			lantern.jump_to(spirit.global_position)
		spirit.visible = false
	if lantern != null:
		lantern.send_home()
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	if rower != null:
		rower.visible = true
	if hud != null:
		hud.visible = false
	if walking_help != null:
		walking_help.visible = false
	if rowing_help != null:
		rowing_help.visible = true


# Swings the view from the camera on screen to [param goal] over [param seconds],
# then makes [param goal] the current camera and calls [param then].
func _swing_camera(goal: Camera3D, seconds: float, then: Callable) -> void:
	var from: Camera3D = get_viewport().get_camera_3d()
	_blend_from = from.global_transform
	_blend_fov = from.fov
	_blend_goal = goal
	_blend_then = then
	_blend_camera = Camera3D.new()
	_blend_camera.name = "SwingCamera"
	_blend_camera.far = goal.far
	add_child(_blend_camera)
	_blend_camera.global_transform = _blend_from
	_blend_camera.fov = _blend_fov
	_blend_camera.make_current()
	_blend = 0.0
	if _blend_tween != null and _blend_tween.is_valid():
		_blend_tween.kill()
	_blend_tween = create_tween()
	_blend_tween.tween_property(self, "_blend", 1.0, maxf(seconds, 0.01))
	_blend_tween.tween_callback(_end_swing)


func _place_blend() -> void:
	var eased: float = ease(_blend, -2.0)
	var goal: Transform3D = _blend_goal.global_transform
	_blend_camera.global_transform = Transform3D(
			_blend_from.basis.slerp(goal.basis, eased),
			_blend_from.origin.lerp(goal.origin, eased))
	_blend_camera.fov = lerpf(_blend_fov, _blend_goal.fov, eased)


func _end_swing() -> void:
	_blend_goal.make_current()
	_blend_camera.queue_free()
	_blend_camera = null
	_blend_then.call()


func _finish_boarding() -> void:
	phase = Phase.ROWING
	rowed_out.emit()


# The stand-in for the errands: a hand on the chain at the summit, once.
func _visit_summit() -> void:
	for flag: StringName in stand_in_flags:
		Game.dialogue.set_flag(flag)
	stand_in_flags = []


func _spirit() -> LanternSpirit:
	if player == null:
		return null
	return player.get_node_or_null("LanternSpirit") as LanternSpirit


func _spirit_offset() -> Vector3:
	var spirit: LanternSpirit = _spirit()
	return spirit.follow_offset if spirit != null else Vector3(0.55, 1.7, 0.45)


func _hide_spirit() -> void:
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		spirit.visible = false
