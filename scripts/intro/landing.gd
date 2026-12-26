extends Node3D
## The two volunteers leave their posts during supper. Their original bodies
## move with them so there is never a second Tess or Fern to talk to.

## How far from home somebody's round can take them, in metres.
const ROUND_REACH: float = 8.0
const Gathering = preload("res://scripts/intro/quay_gathering.gd")

var _crowd: Gathering
var _homes: Dictionary[Crewmate, Transform3D] = {}
var _spots: Dictionary[Crewmate, Marker3D] = {}
var _hud_was_visible: bool
var _shot: Camera3D
var _previous: Camera3D
var _berth: Vector3
var _arrival: Tween
var _posts: Dictionary[Crewmate, Transform3D] = {}
var _dot_shop: Transform3D
var _dot_errand: Node3D
# How Nell stood before she was left on the quay for bedtime.
var _nell_kept: bool = false
var _nell_at: Transform3D
var _nell_talk: StringName
var _nell_present: bool
var _nell_directed: bool
var _nell_at_ease: bool
var _nell_grounded: bool

@onready var _tess: CrewAnimator = $"../Neighbours/Tess/Animator"
@onready var _dot: Islander = get_node_or_null("../Neighbours/Dot/Routine") as Islander
@onready var _dot_beans: Marker3D = $DotAtBeans
@onready var _hud: Hud3D = get_node_or_null("../../Hud3D") as Hud3D
@onready var _stew: StewBeat = get_node_or_null("../../Stew") as StewBeat
@onready var _beans: Marker3D = $RunnerBeans
@onready var _launch: Node3D = $ReturnerLaunch
@onready var _vale: Crewmate = $Vale
@onready var _pilot: Crewmate = $Orrin
@onready var _bow: Node3D = $ReturnerLaunch/BowLine
@onready var _stern: Node3D = $ReturnerLaunch/SternLine


func _ready() -> void:
	_crowd = Gathering.new()
	add_child(_crowd)
	set_process_input(false)
	_berth = _launch.position
	if _dot != null:
		_dot_shop = _dot.crewmate.global_transform
		_dot_errand = _dot.errand
	if _stew != null:
		_stew.finished.connect(_arrive)
	for resident: String in ["Tess", "Fern"]:
		var person: Crewmate = get_node_or_null("../Neighbours/" + resident) as Crewmate
		if person != null:
			_homes[person] = person.global_transform
			_spots[person] = get_node(resident + "Spot") as Marker3D
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_stage)
	_stage()


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag in [&"home_stew", &"home_reported", &"home_notice", &"find_twins_flag", &"home_bedtime",
			&"home_twins_asleep"]:
		_stage()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_dock()


# Only the live walk out of the kitchen plays this. Loading a save puts
# everyone directly on the quay, even if the player skipped the crossing.
func _arrive() -> void:
	if Game.dialogue.is_set(&"find_twins_flag"):
		return
	if not visible or _shot != null or not Game.dialogue.is_set(&"home_first_watch"):
		return
	if Game.dialogue.is_set(&"home_roll_read") or not _stew.player.controls_enabled:
		return
	_previous = get_viewport().get_camera_3d()
	if _previous == null:
		return
	_stew.player.controls_enabled = false
	if _hud != null:
		_hud_was_visible = _hud.visible
		_hud.hide()
	begin_sail_in()
	_shot = Camera3D.new()
	_shot.fov = 46.0
	add_child(_shot)
	_shot.position = _berth + Vector3(-5.4, 2.2, 3.4)
	_approach(0.0)
	_shot.make_current()
	set_process_input(true)
	_arrival = create_tween()
	_arrival.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_arrival.tween_method(_approach, 0.0, 1.0, 3.7)
	_arrival.tween_callback(_dock)


## Where the launch ties up.
func berth() -> Vector3:
	return _launch.get_parent_node_3d().to_global(_berth)


## Puts Vale and Orrin back aboard, out beyond the berth, ready to row in.
func begin_sail_in() -> void:
	if not _posts.is_empty():
		return
	_posts = {_vale: _vale.transform, _pilot: _pilot.transform}
	_bow.hide()
	_stern.hide()
	sail_in(0.0)


## How far in they've rowed, from 0 to 1.
func sail_in(t: float) -> void:
	_launch.position = _berth + Vector3(-1.6, 0.0, -12.0) * (1.0 - t)
	_launch.position.y += sin(t * TAU * 2.0) * 0.07
	_vale.position = _launch.position + Vector3(0.0, 0.43, 1.1)
	_pilot.position = _launch.position + Vector3(0.0, 0.43, -1.1)
	_vale.rotation.y = PI
	_pilot.rotation.y = 2.6


## Ties up, and puts them back where they were. Safe to call twice.
func tie_up() -> void:
	_launch.position = _berth
	_bow.show()
	_stern.show()
	for actor: Crewmate in _posts:
		actor.transform = _posts[actor]
		actor.reset_physics_interpolation()
	_posts.clear()


## Orrin waves back: Vale has a speech to give.
func wave_back() -> void:
	var animator: CrewAnimator = _pilot.get_node_or_null(^"Animator") as CrewAnimator
	if animator != null:
		animator.direct(&"Wave")


func _approach(t: float) -> void:
	sail_in(t)
	_shot.look_at(_launch.global_position + Vector3.UP * 1.15)


func _dock() -> void:
	if _shot == null:
		return
	set_process_input(false)
	_arrival.kill()
	tie_up()
	if is_instance_valid(_previous):
		_previous.make_current()
	_shot.queue_free()
	_shot = null
	_stew.player.controls_enabled = true
	if _hud != null:
		_hud.visible = _hud_was_visible


func fade_chatter(amount: float) -> void:
	_crowd.fade_chatter(amount)


func after_speech() -> void:
	_crowd.gather(true)


func close_quay() -> void:
	_crowd.dismiss()


# Still on the quay at bedtime, where you left her (#995), with the storm night yet to come.
func _keep_nell_down() -> void:
	var nell: Crewmate = get_node_or_null(^"../Neighbours/Nell") as Crewmate
	if nell == null:
		return
	var waits: bool = Game.dialogue.is_set(&"home_quay_heard") \
			and Game.dialogue.is_set(&"home_bedtime") \
			and not Game.dialogue.is_set(&"home_twins_asleep")
	var walker: GroundWalker = nell.get_node(^"Walker") as GroundWalker
	if not waits:
		if _nell_kept:
			_nell_kept = false
			walker.follow_ground = _nell_grounded
			nell.directed = _nell_directed
			nell.at_ease = _nell_at_ease
			nell.talk = _nell_talk
			nell.global_transform = _nell_at
			nell.set_present(_nell_present)
			nell.reset_physics_interpolation()
		return
	if not _nell_kept:
		_nell_kept = true
		_nell_at = nell.global_transform
		_nell_talk = nell.talk
		_nell_present = nell.is_present()
		_nell_directed = nell.directed
		_nell_at_ease = nell.at_ease
		_nell_grounded = walker.follow_ground
		walker.stop()
		walker.follow_ground = false
	nell.set_present(true)
	nell.directed = true
	nell.at_ease = true
	nell.talk = &"quay_nell"
	nell.global_position = Gathering.NELL
	nell.look_at(Vector3(Gathering.TWIN.x, Gathering.NELL.y, Gathering.TWIN.z))
	nell.rest()
	nell.reset_physics_interpolation()


func _stage() -> void:
	_dock()
	var here: bool = Game.dialogue.is_set(&"home_stew") and Game.dialogue.is_set(&"home_reported")
	var early: bool = Game.dialogue.is_set(&"find_twins_flag")
	var gathering: bool = early and not Game.dialogue.is_set(&"home_notice") and not here
	if not gathering:
		_crowd.dismiss()
	visible = here or early
	for visitor: Node in get_children():
		if visitor is Crewmate:
			(visitor as Crewmate).set_present(visible)
	if gathering:
		# Tess leaves the counter gesture behind when she joins the listeners.
		_tess.set_idle(&"Idle")
		_vale.face_towards(Gathering.START)
		_pilot.face_towards(Gathering.START)
		_crowd.gather(Game.dialogue.is_set(&"home_bedtime"))
		return
	_keep_nell_down()
	_vale.rest()
	_pilot.rest()
	for person: Crewmate in _homes:
		var post: Transform3D = _spots[person].global_transform if here else _homes[person]
		if person.name == &"Tess":
			# Tess minds the shop while the households get ready.
			var baking: bool = Game.dialogue.is_set(&"home_notice") \
					and not Game.dialogue.is_set(&"home_reported")
			var tending: bool = not here and not baking
			if tending:
				post = _beans.global_transform
			if _dot != null:
				# Dot practises letters with her mum. Pause the shop round at the beans.
				_dot.walker.stop()
				_dot.errand = null if tending else _dot_errand
				_dot.crewmate.global_transform = _dot_beans.global_transform if tending else _dot_shop
				_dot.crewmate.reset_physics_interpolation()
			var animator: CrewAnimator = person.get_node(^"Animator") as CrewAnimator
			if not tending:
				animator.set_idle(&"Idle")
		var routine: Islander = person.get_node_or_null(^"Routine") as Islander
		if routine != null and routine.stops != null and person.name == &"Tess":
			# Her round is along the beans: at the shop or the quay she keeps still.
			var picking: bool = post == _beans.global_transform
			if picking and not routine.is_resting() and not person.directed \
					and person.global_position.distance_to(post.origin) < ROUND_REACH:
				continue
			routine.move_home(post)
			routine.start_over(picking)
		elif routine != null and routine.stops != null:
			# Out on their round, they carry on with it: it ends back at home.
			if not here and not routine.is_resting() and not person.directed \
					and person.global_position.distance_to(post.origin) < ROUND_REACH:
				continue
			routine.start_over(not here)
		person.global_transform = post
		person.reset_physics_interpolation()
