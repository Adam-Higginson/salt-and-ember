@tool
class_name PassingBy
extends Node3D
## Makes a ship that never moves look under way: the sea and the banks of fog
## slide aft past her instead. She points along -Z.

## The speed at which her wake is at its strongest, in metres a second.
const FULL_SPEED: float = 4.0

## How fast the sea goes by, in metres a second.
@export var speed: float = 0.5
@export var sea: ShaderMaterial = null
@export var fog: ShaderMaterial = null
## How many banks of fog there are.
@export var banks: int = 26
## The nearest and furthest they pass from her middle, in metres.
@export var nearest: float = 14.0
@export var furthest: float = 58.0

var _travel: float = 0.0


func _ready() -> void:
	var cards: MultiMesh = MultiMesh.new()
	cards.transform_format = MultiMesh.TRANSFORM_3D
	cards.mesh = QuadMesh.new()
	cards.instance_count = banks
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 23
	for i: int in banks:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var size: Vector3 = Vector3(dice.randf_range(26.0, 44.0), dice.randf_range(9.0, 18.0), 1.0)
		var place: Vector3 = Vector3(side * dice.randf_range(nearest, furthest),
				size.y * dice.randf_range(0.2, 0.42), 170.0 * (i + dice.randf()) / banks)
		cards.set_instance_transform(i, Transform3D(Basis.from_scale(size), place))
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.name = "Banks"
	drawn.multimesh = cards
	drawn.material_override = fog
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves them, so tell Godot how far they roam.
	drawn.custom_aabb = AABB(Vector3(-250.0, -10.0, -110.0), Vector3(500.0, 60.0, 220.0))
	add_child(drawn)


func _process(delta: float) -> void:
	_travel += speed * delta
	if sea != null:
		sea.set_shader_parameter("gone_by", Vector2(0.0, _travel))
		var water: Sea = get_tree().get_first_node_in_group(&"sea") as Sea
		if water != null:
			water.gone_by = Vector2(0.0, _travel)
		sea.set_shader_parameter("wake", clampf(speed / FULL_SPEED, 0.0, 1.0))
	if fog != null:
		fog.set_shader_parameter("travel", _travel)
