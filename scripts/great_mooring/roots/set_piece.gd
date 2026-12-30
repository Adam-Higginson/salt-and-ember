@tool
extends Node3D
## One piece of rock, root or masonry, placed by hand in the editor. The model
## fills [member size], centred on this node, whatever its own proportions are.
## Without the private art it is a plain block of the same size.

const Finish = preload("res://scripts/great_mooring/finish.gd")
const PLAIN: Color = Color("354354")

## A model under res://assets/third_party/. Studio models face +X, so the piece
## turns them to face this node's +Z.
@export_file("*.glb") var model: String = "":
	set(value):
		model = value
		_rebuild_if_ready()
## Width, height and depth in metres.
@export var size: Vector3 = Vector3.ONE:
	set(value):
		size = value.max(Vector3.ONE * 0.05)
		_rebuild_if_ready()
## Multiplies the model's own paint. Darker and more violet sinks it back.
@export var tint: Color = Color.WHITE:
	set(value):
		tint = value
		_rebuild_if_ready()
## Whether it casts a shadow from the shaft of daylight.
@export var shadow: bool = true:
	set(value):
		shadow = value
		_rebuild_if_ready()

# Pieces of one model and tint share a material, so repeats stay cheap.
static var _coats: Dictionary[String, StandardMaterial3D] = {}

var _view: Node3D


func _ready() -> void:
	_rebuild()


func _rebuild_if_ready() -> void:
	if is_node_ready():
		_rebuild()


func _rebuild() -> void:
	if _view:
		_view.free()
		_view = null
	var scene: PackedScene = null
	if not model.is_empty() and ResourceLoader.exists(model):
		scene = load(model) as PackedScene
	_view = _fitted(scene) if scene else _plain()
	add_child(_view)


func _fitted(scene: PackedScene) -> Node3D:
	var view: Node3D = scene.instantiate() as Node3D
	var turn: Basis = Basis(Vector3.UP, -PI / 2.0)
	var bounds: AABB = AABB()
	var first: bool = true
	for child: Node in view.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		var pose: Transform3D = mesh.transform
		var above: Node = mesh.get_parent()
		while above != view:
			if above is Node3D:
				pose = (above as Node3D).transform * pose
			above = above.get_parent()
		var box: AABB = Transform3D(turn, Vector3.ZERO) * pose * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
		mesh.material_override = _coat(mesh)
		if not shadow:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stretch: Basis = Basis.from_scale(size / bounds.size.max(Vector3.ONE * 0.001))
	view.transform = Transform3D(stretch * turn, -(stretch * bounds.get_center()))
	return view


func _coat(mesh: MeshInstance3D) -> StandardMaterial3D:
	var key: String = "%s/%s" % [model, tint.to_html()]
	if not _coats.has(key):
		var paint: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
		if not paint:
			return null
		paint = paint.duplicate() as StandardMaterial3D
		paint.albedo_color = tint
		paint.roughness_texture = null
		paint.roughness = 0.92
		paint.metallic_texture = null
		paint.metallic = 0.0
		paint.metallic_specular = 0.22
		_coats[key] = paint
	return _coats[key]


func _plain() -> MeshInstance3D:
	var cube: BoxMesh = BoxMesh.new()
	cube.size = size * 0.86
	cube.material = Finish.surface(PLAIN, false)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = cube
	return view
