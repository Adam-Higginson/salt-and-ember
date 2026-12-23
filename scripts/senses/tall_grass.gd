@tool
class_name TallGrass
extends Node3D
## A patch of grass tall enough to crouch in and not be seen (#873).

const GROUP: StringName = &"tall_grass"
const HEIGHT: float = 1.25

@export var size: Vector2 = Vector2(4, 3):
	set(value):
		size = value
		if is_inside_tree():
			_grow()

var _blades: MultiMeshInstance3D = null


## Whether [param at] is in any patch.
static func covers(tree: SceneTree, at: Vector3) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var patch: TallGrass = node as TallGrass
		if patch == null:
			continue
		var by: Vector3 = patch.to_local(at)
		if absf(by.x) < patch.size.x * 0.5 and absf(by.z) < patch.size.y * 0.5 and by.y < HEIGHT:
			return true
	return false


func _ready() -> void:
	add_to_group(GROUP)
	_grow()


func _grow() -> void:
	if _blades == null:
		_blades = MultiMeshInstance3D.new()
		add_child(_blades)
	var blade: PrismMesh = PrismMesh.new()
	blade.size = Vector3(0.11, HEIGHT, 0.02)
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.albedo_color = Color("6f9c46")
	look.vertex_color_use_as_albedo = true
	blade.material = look
	var field: MultiMesh = MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_colors = true
	field.mesh = blade
	field.instance_count = int(size.x * size.y * 45.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in field.instance_count:
		var tall: float = rng.randf_range(0.65, 1.0)
		var turned: Basis = Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15),
				rng.randf() * TAU, rng.randf_range(-0.15, 0.15))).scaled(Vector3(1.0, tall, 1.0))
		field.set_instance_transform(i, Transform3D(turned, Vector3(
				rng.randf_range(-0.5, 0.5) * size.x, HEIGHT * tall * 0.5,
				rng.randf_range(-0.5, 0.5) * size.y)))
		field.set_instance_color(i, Color.WHITE.darkened(rng.randf() * 0.35))
	_blades.multimesh = field
