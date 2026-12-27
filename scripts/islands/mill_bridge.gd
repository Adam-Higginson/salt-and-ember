@tool
extends Node3D
## The paper lamps warm up over the last stretch of the island evening.

## Bare grain, peeling paint and moss, told apart by the model.
const TIMBER: Material = preload("res://assets/placeholder/mill/old_bridge.tres")

var _evening: EveningLight
var _last_level: float = -1.0

@onready var _deck: StaticBody3D = $Deck
@onready var _lights: Array[Flicker] = [$East/Light, $West/Light]
@onready var _halos: Array[MeshInstance3D] = [$East/Halo, $West/Halo]
@onready var _shade: MeshInstance3D = $East
@onready var _paper: StandardMaterial3D = _shade.get_active_material(0) as StandardMaterial3D
@onready var _flies: Motes = $Fireflies
@onready var _insects: SoundSpot = $Cricket


func _ready() -> void:
	PaintedCrop.paint($Timber as Node3D, TIMBER)
	if Engine.is_editor_hint():
		set_process(false)
		return
	_add_walkway()
	# The island enters the tree before the evening controller.
	_find_evening.call_deferred()


# Match the Blender deck with a single smooth floor. The plank gaps are
# decorative and must never catch the player or interrupt a footstep.
func _add_walkway() -> void:
	var points: PackedVector3Array = PackedVector3Array()
	for side: float in [-1.0, 1.0]:
		for i: int in range(-4, 5):
			var x: float = i * 0.7
			points.append(Vector3(x, 0.465 - x * x / 16.0, side))
		points.append(Vector3(-2.8, -0.18, side))
		points.append(Vector3(2.8, -0.18, side))
	var floor_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	floor_shape.points = points
	var arch: CollisionShape3D = CollisionShape3D.new()
	arch.shape = floor_shape
	_deck.add_child(arch)


func _find_evening() -> void:
	if not is_inside_tree():
		return
	_evening = get_tree().get_first_node_in_group(EveningLight.GROUP) as EveningLight
	set_process(_evening != null)
	_process(0.0)


func _process(_delta: float) -> void:
	var level: float = 1.0
	if is_instance_valid(_evening):
		var end: float = float(_evening.dusk_step())
		level = smoothstep(end - 1.5, end, _evening.evening)
		level *= _evening.power_at(global_position)
	if is_equal_approx(level, _last_level):
		return
	_last_level = level
	for light: Flicker in _lights:
		light.level = level
	for halo: MeshInstance3D in _halos:
		halo.transparency = 1.0 - level
	_paper.emission_energy_multiplier = level * 3.0
	_flies.visible = level > 0.45
	_insects.automatic = _flies.visible
	if not _insects.automatic:
		_insects.stop()
