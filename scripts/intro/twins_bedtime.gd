extends Node
## Pass a black frame to the night sequence without advancing the ship's clock.

signal fell_asleep

const Facade = preload("res://scripts/intro/nells_facade.gd")
## Set once Nell has come in and sent you both up (#1060).
const SENT_UP: StringName = &"home_sent_up"
## Clem's way up from just inside the door to their own bed, in the cottage's space.
const CLIMB: Array[Vector3] = [Vector3(-1.8, 0, -3.0), Vector3(-3.225, 0, -3.21),
		Vector3(-3.225, 0, -2.63), Vector3(-3.225, 3.63, 2.3), Vector3(-2.6, 3.63, 2.9),
		Vector3(-1.56, 3.63, 2.7), Vector3(-1.56, 3.63, 0.2), Vector3(-1.55, 3.63, -1.0)]
const CLIMB_SPEED: float = 2.0
## How long you've been free in the house before Nell comes in, in seconds: long enough for
## the view to have followed you up there.
const BEFORE_NELL: float = 1.2
const FADE: PackedScene = preload("res://ui/screen_fade.tscn")
## The bed by the window is yours: it's the one you wake in on the storm night. The one by
## the map is Clem's.
const MINE: String = "WindowBed"
const CLEMS: String = "MapBed"
## What Clem says if you try theirs.
const NOT_THAT_ONE: String = "That one's mine. Yours is the other one."

var _beds: Array[Interactable3D] = []
var _fade: ScreenFade
var _sleeping: bool = false
var _who: Player3D
var _hud_visible: bool
var _upstairs: bool = false
var _outside: Transform3D
var _grounded: bool
var _pace: float
var _sending: bool = false
var _free: float = 0.0

@onready var _cottage: Node3D = get_parent() as Node3D
@onready var _twin: Crewmate = $"../../Islanders/Twin"
@onready var _walker: GroundWalker = $"../../Islanders/Twin/Walker"
@onready var _desk: Node3D = $"../Upstairs/Twins/WritingDesk"
@onready var _nell: Crewmate = $"../../Islanders/Neighbours/Nell"
@onready var _nell_walker: GroundWalker = $"../../Islanders/Neighbours/Nell/Walker"
@onready var _facade: Facade = get_node_or_null(^"../../NellsCottageViews") as Facade
@onready var _talk: Conversation = Conversation.find(self)
@onready var _walk: HomeWalk = get_node(^"../../Walk") as HomeWalk


func _ready() -> void:
	_fade = FADE.instantiate() as ScreenFade
	add_child(_fade)
	for bed: String in [MINE, CLEMS]:
		var body: CollisionShape3D = _cottage.get_node(
				"Upstairs/Collision/" + bed + "Body") as CollisionShape3D
		var reach: Interactable3D = Interactable3D.new()
		reach.name = bed
		reach.focus_height = 0.85
		add_child(reach)
		reach.global_transform = body.global_transform
		var shape: CollisionShape3D = CollisionShape3D.new()
		# Let a child reach the quilt without walking into the bed frame.
		var quilt: BoxShape3D = BoxShape3D.new()
		quilt.size = (body.shape as BoxShape3D).size + Vector3(0.46, 0.2, 0.32)
		shape.shape = quilt
		reach.add_child(shape)
		if bed == MINE:
			reach.describe_interact = func(_player: Player3D) -> String: return "Go to sleep"
			reach.interacted.connect(_sleep)
		else:
			reach.describe_interact = func(_player: Player3D) -> String: return "Clem's bed"
			reach.interacted.connect(_turned_away.unbind(1))
		_beds.append(reach)
	Game.dialogue.flag_changed.connect(_changed)
	Game.dialogue.restored.connect(_restore)
	_cottage.visibility_changed.connect(_refresh)
	_refresh()


func _physics_process(delta: float) -> void:
	if _upstairs and not _sending and not Game.dialogue.is_set(SENT_UP) \
			and not Game.dialogue.is_set(&"home_twins_asleep") and not _talk.is_active() \
			and _walk.player != null and _walk.player.controls_enabled:
		_free += delta
		if _free >= BEFORE_NELL:
			_send_up()
	else:
		_free = 0.0


## Let the bells play over black before we see the bedroom.
func wake_up() -> void:
	await _fade.fade_in(0.85)


## Goes to sleep without walking up to a bed, for starting the night there.
func go_to_sleep(player: Player3D) -> void:
	_sleep(player)


func _changed(flag: StringName, value: int) -> void:
	if flag == &"home_twins_asleep" and value == 0:
		_restore()
	elif flag in [&"home_bedtime", &"home_twins_asleep"]:
		_refresh()


func _refresh() -> void:
	var ready_for_bed: bool = _cottage.is_visible_in_tree() and not _sleeping \
			and Game.dialogue.is_set(&"home_bedtime") \
			and not Game.dialogue.is_set(&"home_twins_asleep")
	if _upstairs and (not _cottage.is_visible_in_tree() or not Game.dialogue.is_set(&"home_bedtime")):
		_upstairs = false
		_walker.stop()
		_walker.speed = _pace
		_walker.steps_round = true
		_walker.follow_ground = _grounded
		_twin.global_transform = _outside
		_twin.reset_physics_interpolation()
	if ready_for_bed and not _upstairs:
		_upstairs = true
		_outside = _twin.global_transform
		_grounded = _walker.follow_ground
		_pace = _walker.speed
		_walker.stop()
		_walker.follow_ground = false
		var spot: Vector3 = _desk.to_global(Vector3(-1.42, 0, 1.58))
		if Game.dialogue.is_set(SENT_UP):
			_twin.set_present(true)
			_twin.global_position = spot
			_twin.face_towards(_beds[0].global_position)
			_twin.reset_physics_interpolation()
		else:
			_climb(spot)
	for reach: Interactable3D in _beds:
		reach.enabled = ready_for_bed


# In at the door and up to bed where you can see it, not there already (#1060).
func _climb(spot: Vector3) -> void:
	_twin.set_present(true)
	_twin.global_position = (_cottage.get_node(^"Marks/kitchen_twin") as Node3D).global_position
	_twin.reset_physics_interpolation()
	var way: PackedVector3Array = []
	for point: Vector3 in CLIMB:
		way.append(_cottage.to_global(point))
	way.append(spot)
	_walker.speed = CLIMB_SPEED
	# A step to the side would be off the stairs.
	_walker.steps_round = false
	_walker.walk_via(way, _beds[0].global_position - spot)


# Nell comes in after you, says it, and goes back down to the boats.
func _send_up() -> void:
	_sending = true
	var player: Player3D = _walk.player
	var door: Node3D = _cottage.get_node(^"Marks/kitchen_entry") as Node3D
	var was: Transform3D = _nell.global_transform
	var grounded: bool = _nell_walker.follow_ground
	var about: bool = _nell.is_present()
	var faced: float = _nell.facing
	_nell_walker.stop()
	_nell_walker.follow_ground = false
	_nell.set_present(true)
	_nell.global_position = door.global_position
	_nell.face_towards(player.global_position)
	_nell.snap_turn()
	_nell.reset_physics_interpolation()
	player.face_towards(_nell.global_position)
	if _facade != null:
		_facade.swing_door(true)
	var told: bool = _talk.play(&"sent_up", player)
	if told:
		await _talk.ended
		Game.dialogue.set_flag(SENT_UP)
		# Gone while it's dark, not from in front of you.
		player.controls_enabled = false
		await _fade.fade_out(0.35)
	if _facade != null:
		_facade.swing_door(false)
	_nell_walker.follow_ground = grounded
	_nell.set_present(about)
	_nell.global_transform = was
	_nell.facing = faced
	_nell.snap_turn()
	_nell.reset_physics_interpolation()
	if told:
		await get_tree().create_timer(0.5).timeout
		await _fade.fade_in(0.35)
		player.controls_enabled = true
	_sending = false


func _restore() -> void:
	if _sleeping and not Game.dialogue.is_set(&"home_twins_asleep"):
		_sleeping = false
		_fade.uncover_now()
		if is_instance_valid(_who):
			_who.controls_enabled = true
		_walk.hud.visible = _hud_visible
	_refresh()


func _turned_away() -> void:
	var head: Speaker = _twin.get_node(^"Head") as Speaker
	head.hush()
	head.say_now(NOT_THAT_ONE)


func _sleep(player: Player3D) -> void:
	if _sleeping or not player.controls_enabled or not _beds[0].enabled:
		return
	_sleeping = true
	_who = player
	_refresh()
	_hud_visible = _walk.hud.visible
	_walk.hud.hide()
	player.controls_enabled = false
	player.reset_motion()
	await _fade.fade_out(1.25)
	if not _sleeping:
		return
	(player.get_node(^"Duellist") as Duellist).hearts.refill()
	Game.dialogue.set_flag(&"home_twins_asleep")
	fell_asleep.emit()
