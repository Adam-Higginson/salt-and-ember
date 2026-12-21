extends Node
## The last interaction before the night scene. Leave the picture black for
## the next director cue. Never start the ship's day cycle or write its save.

signal fell_asleep

const FADE: PackedScene = preload("res://ui/screen_fade.tscn")

var _beds: Array[Interactable3D] = []
var _fade: ScreenFade
var _sleeping: bool = false
var _who: Player3D
var _hud_visible: bool

@onready var _cottage: Node3D = get_parent() as Node3D
@onready var _walk: HomeWalk = get_node(^"../../Walk") as HomeWalk


func _ready() -> void:
	_fade = FADE.instantiate() as ScreenFade
	add_child(_fade)
	for bed: String in ["WindowBed", "MapBed"]:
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
		reach.describe_interact = func(_player: Player3D) -> String: return "Go to sleep"
		reach.interacted.connect(_sleep)
		_beds.append(reach)
	Game.dialogue.flag_changed.connect(_changed)
	Game.dialogue.restored.connect(_restore)
	_cottage.visibility_changed.connect(_refresh)
	_refresh()


func _changed(flag: StringName, _value: int) -> void:
	if flag in [&"home_bedtime", &"home_twins_asleep"]:
		_refresh()


func _refresh() -> void:
	var ready_for_bed: bool = _cottage.is_visible_in_tree() and not _sleeping \
			and Game.dialogue.is_set(&"home_bedtime") \
			and not Game.dialogue.is_set(&"home_twins_asleep")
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
	Game.dialogue.set_flag(&"home_twins_asleep")
	fell_asleep.emit()
