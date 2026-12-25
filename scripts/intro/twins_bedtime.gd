extends Node
## Pass a black frame to the night sequence without advancing the ship's clock.

signal fell_asleep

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

@onready var _cottage: Node3D = get_parent() as Node3D
@onready var _twin: Crewmate = $"../../Islanders/Twin"
@onready var _walker: GroundWalker = $"../../Islanders/Twin/Walker"
@onready var _desk: Node3D = $"../Upstairs/Twins/WritingDesk"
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
		_walker.follow_ground = _grounded
		_twin.global_transform = _outside
		_twin.reset_physics_interpolation()
	if ready_for_bed and not _upstairs:
		# The cottage door fades through black. Clem got upstairs first.
		_upstairs = true
		_outside = _twin.global_transform
		_grounded = _walker.follow_ground
		_walker.stop()
		_walker.follow_ground = false
		_twin.global_position = _desk.to_global(Vector3(-1.42, 0, 1.58))
		_twin.face_towards(_beds[0].global_position)
		_twin.reset_physics_interpolation()
	for reach: Interactable3D in _beds:
		reach.enabled = ready_for_bed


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
