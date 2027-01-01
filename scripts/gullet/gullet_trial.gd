extends Node3D
## The Gullet by itself (#1180): open this scene and press F6. The fight is the one in the
## Great Mooring. [member from_part] starts at a later part.

const LensManners = preload("res://scripts/great_mooring/lens_manners.gd")
const Tones = preload("res://scripts/great_mooring/tones.gd")
const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")

## 1 wakes it up. 2 starts with the left plate gone, 3 with both.
@export_range(1, 3) var from_part: int = 1
## Goes through the long waking. Off, it is up in two seconds.
@export var wakes_slowly: bool = true

var _tones: Tones

@onready var _player: Player3D = $Player
@onready var _gullet: Gullet = $Gullet


func _ready() -> void:
	_tones = Tones.new()
	add_child(_tones)
	add_child(LensManners.of(_player.get_node(^"LanternSpirit") as LanternSpirit))
	# There is no dungeon behind the doorway here.
	var end: StaticBody3D = StaticBody3D.new()
	var block: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6, 8, 0.5)
	block.shape = box
	end.add_child(block)
	end.position = Vector3(0, 3, 33.5)
	add_child(end)
	_player.toolbar.add_tool(KNIFE)
	_player.toolbar.add_tool(Grapple.TOOL)
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == Grapple.TOOL:
			_player.toolbar.select(i)
	_player.camera_rig.look_along(Vector3.FORWARD)
	_gullet.is_first_look = wakes_slowly
	if from_part > 1:
		_player.global_position = (_gullet.arena).to_global(Vector3(0, 0.05, 5.5))
		_player.reset_physics_interpolation()
		_gullet.take_up(from_part, [true, from_part > 2] as Array[bool])


func _physics_process(delta: float) -> void:
	# The air of the place holds its breath while it is under the water.
	_tones.breathe(delta, 1.0, _gullet.is_hushed(), "nest")
	if _gullet.step == Gullet.Step.ASLEEP and _player.global_position.z < 8.5:
		_gullet.begin()
