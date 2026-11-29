class_name HomeWalk
extends Node
## The last evening at home, on foot (#294): after the title's pull-back you
## stand on the jetty beside the moored rowboat, in control, with the free
## camera and Interact as on the cove. The lantern hops off the bow pole and
## floats at your shoulder (the player's own [LanternSpirit] takes over once
## he arrives). The boat is the way out, but only once the evening's round is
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
## summit ([member summit]) sets every flag in [constant ERRANDS] that has no
## errand of its own yet, so the opening can still be played through. Each
## errand takes its flag out of [member stand_in_flags] when it lands.

## Emitted when the pull-back is done and you're on foot.
signal came_ashore
## Emitted when you tried the boat and the round isn't done: the flags missing.
signal refused(missing: Array[StringName])
## Emitted when you've got into the boat and the camera is on the rowing view:
## the rowing beat starts here.
signal rowed_out

## Where it's up to.
enum Phase { ROWING, ASHORE, BOARDING }

## The flags the round sets: the fish, the herbs, a hand on the chain, the stew.
const ERRANDS: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain", &"home_stew"]
## The moment the lantern says when the round isn't done.
const NOT_READY: StringName = &"not_ready"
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
## The mooring on the summit: visiting it is the chain-tender's check.
@export var summit: Node3D
## The flags that must be set before the boat will take you.
@export var required: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain", &"home_stew"]
## The flags the stand-in sets on visiting the summit (wave 2 shrinks this).
@export var stand_in_flags: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain",
		&"home_stew"]
## Seconds the camera takes to swing from the jetty to the rowing view.
@export var boarding_seconds: float = 1.8
## Fall below this height and you're put back on the jetty.
@export var fall_below: float = -8.0

## Where it's up to.
var phase: Phase = Phase.ROWING
## Whether this run walks the island first: there's a title, and
## [member walk_after_title]. Decided when the scene starts.
var walks: bool = false

var _blend_camera: Camera3D = null
var _blend_from: Transform3D = Transform3D.IDENTITY
var _blend_fov: float = 60.0
var _blend: float = 0.0
var _blend_tween: Tween = null
## The marker on the player where the lantern floats to: at his shoulder.
var _shoulder: Marker3D = null
var _swapped: bool = false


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
		title.pulling_back.connect(_on_pulling_back)
		title.started.connect(_on_title_started)
	else:
		_on_pulling_back()
		_on_title_started()


func _process(_delta: float) -> void:
	if phase == Phase.BOARDING and _blend_camera != null:
		_place_blend()


func _physics_process(_delta: float) -> void:
	if phase != Phase.ASHORE:
		return
	if player.global_position.y < fall_below:
		Island.stand_at(player, stand)
	if not _swapped and lantern != null and lantern.has_arrived():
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
	if phase != Phase.ASHORE:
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
		_shoulder.position = _spirit_offset()
		player.add_child(_shoulder)
		if title != null:
			title.landing_camera = player.camera_rig.camera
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


func _on_title_started() -> void:
	if phase != Phase.ASHORE:
		return
	player.controls_enabled = true
	if hud != null:
		hud.visible = true
	if walking_help != null:
		walking_help.visible = true
	if rowing_help != null:
		rowing_help.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if lantern != null and _shoulder != null:
		lantern.carry_to(_shoulder)
	came_ashore.emit()


# He has floated to your shoulder: the walking lantern takes over, where he is.
func _swap_to_spirit() -> void:
	_swapped = true
	var spirit: LanternSpirit = _spirit()
	if spirit == null:
		return
	spirit.global_position = lantern.face.global_position
	spirit.reset_physics_interpolation()
	spirit.visible = true
	lantern.set_shown(false)


func _on_boarding_used(_who: Player3D) -> void:
	board()


func _say_not_ready() -> void:
	var spirit: LanternSpirit = _spirit()
	var speaker: Speaker = spirit.get_node_or_null("Voice") as Speaker if spirit != null else null
	if speaker == null or speaker.is_busy():
		return
	for line: DialogueStep in HomeWaters.lines_for(NOT_READY):
		speaker.say(line.text, Speaker.style_for(line.tag))


# You get in: the lantern goes back on his pole and the camera swings round to
# the rowing view.
func _begin_boarding() -> void:
	phase = Phase.BOARDING
	player.controls_enabled = false
	var seen_from: Camera3D = player.camera_rig.camera
	_blend_from = seen_from.global_transform
	_blend_fov = seen_from.fov
	_blend_camera = Camera3D.new()
	_blend_camera.name = "BoardingCamera"
	_blend_camera.far = rowing_camera.far
	add_child(_blend_camera)
	_blend_camera.global_transform = _blend_from
	_blend_camera.fov = _blend_fov
	_blend_camera.make_current()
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
	_blend = 0.0
	_blend_tween = create_tween()
	_blend_tween.tween_property(self, "_blend", 1.0, boarding_seconds)
	_blend_tween.tween_callback(_finish_boarding)


func _place_blend() -> void:
	var eased: float = ease(_blend, -2.0)
	var goal: Transform3D = rowing_camera.global_transform
	_blend_camera.global_transform = Transform3D(
			_blend_from.basis.slerp(goal.basis, eased),
			_blend_from.origin.lerp(goal.origin, eased))
	_blend_camera.fov = lerpf(_blend_fov, rowing_camera.fov, eased)


func _finish_boarding() -> void:
	rowing_camera.make_current()
	if _blend_camera != null:
		_blend_camera.queue_free()
		_blend_camera = null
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
