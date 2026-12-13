@tool
class_name PanSling
extends Node3D
## Where the frying pan hangs on the player's back (#561), and the strap that
## holds it there: left shoulder to right hip. It sits on [member
## CharacterModel.back], whose axes are the character's own: +X to its right,
## +Z behind it. Everything here can be tried in the inspector.

const STYLE: CharacterStyle = preload("res://data/art/styles/character.tres")
## Pieces each stretch of the strap is drawn in, to round its corners.
const SMOOTHING: int = 6

@export_group("Pan")
## Where the middle of the pan hangs, from the mount, in metres.
@export var pan_position: Vector3 = Vector3(-0.03, -0.125, 0.14)
## How far the handle leans from upright towards the right shoulder.
@export_range(-180.0, 180.0) var lean_degrees: float = 58.0
## How far the face is turned off flat, so the rim catches the light.
@export_range(-45.0, 45.0) var tip_degrees: float = 12.0
@export_range(0.1, 1.0) var pan_scale: float = 0.43

@export_group("Strap")
## The strap's path round the body, from the mount: a closed loop.
@export var strap_path: PackedVector3Array = PackedVector3Array([
		Vector3(-0.078, 0.105, 0.005), Vector3(-0.055, 0.055, -0.098),
		Vector3(0.0, -0.05, -0.108), Vector3(0.055, -0.15, -0.106),
		Vector3(0.082, -0.215, -0.082), Vector3(0.1, -0.232, -0.012),
		Vector3(0.078, -0.21, 0.06), Vector3(0.03, -0.12, 0.095),
		Vector3(-0.05, 0.02, 0.108), Vector3(-0.082, 0.1, 0.072)]):
	set(value):
		strap_path = value
		_build_strap()
@export var strap_width: float = 0.032:
	set(value):
		strap_width = value
		_build_strap()
@export var strap_thickness: float = 0.008:
	set(value):
		strap_thickness = value
		_build_strap()
@export var strap_colour: Color = Color(0.36, 0.21, 0.12):
	set(value):
		strap_colour = value
		_build_strap()

var _strap: MeshInstance3D = null


func _ready() -> void:
	_build_strap()


## Where the pan goes, as a child of this node: its underside out (the pan's
## own +Y is its inside) and its handle (+Z) leaning over the right shoulder.
func pan_transform() -> Transform3D:
	var lean: float = deg_to_rad(lean_degrees)
	var handle: Vector3 = Vector3(sin(lean), cos(lean), 0.0)
	var inside: Vector3 = Vector3(0.0, 0.0, -1.0)
	var flat: Basis = Basis(inside.cross(handle), inside, handle)
	var turned: Basis = Basis(Vector3.UP, deg_to_rad(tip_degrees)) * flat
	return Transform3D(turned.scaled(Vector3.ONE * pan_scale), pan_position)


func _build_strap() -> void:
	if not is_inside_tree() or strap_path.size() < 3:
		return
	if _strap == null:
		_strap = get_node_or_null("Strap") as MeshInstance3D
	if _strap == null:
		_strap = MeshInstance3D.new()
		_strap.name = "Strap"
		add_child(_strap)
	var rings: Array[PackedVector3Array] = []
	var count: int = strap_path.size()
	for i: int in count:
		for step: int in SMOOTHING:
			var weight: float = float(step) / SMOOTHING
			var at: Vector3 = _along(i, weight)
			var tangent: Vector3 = (_along(i, weight + 0.05) - at).normalized()
			# Out from the body's middle, square to the way the strap runs.
			var out: Vector3 = Vector3(at.x, 0.0, at.z + 0.01)
			out = (out - tangent * out.dot(tangent)).normalized()
			var side: Vector3 = tangent.cross(out).normalized() * (strap_width / 2.0)
			var up: Vector3 = out * (strap_thickness / 2.0)
			rings.append(PackedVector3Array([at + up - side, at + up + side,
					at - up + side, at - up - side]))
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i: int in rings.size():
		var here: PackedVector3Array = rings[i]
		var next: PackedVector3Array = rings[(i + 1) % rings.size()]
		for edge: int in 4:
			var other: int = (edge + 1) % 4
			for corner: Vector3 in [here[edge], next[edge], next[other],
					here[edge], next[other], here[other]]:
				tool.add_vertex(corner)
	tool.generate_normals()
	_strap.mesh = tool.commit()
	var leather: StandardMaterial3D = StandardMaterial3D.new()
	leather.albedo_color = strap_colour
	_strap.material_override = STYLE.make_material(leather)


# The point [param weight] of the way from strap point [param index] to the
# next, on a smooth curve through them all.
func _along(index: int, weight: float) -> Vector3:
	var count: int = strap_path.size()
	var from: Vector3 = strap_path[index % count]
	var to: Vector3 = strap_path[(index + 1) % count]
	return from.cubic_interpolate(to, strap_path[posmod(index - 1, count)],
			strap_path[(index + 2) % count], weight)
