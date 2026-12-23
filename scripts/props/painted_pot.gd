@tool
class_name PaintedPot
extends Node3D
## A thrown clay flower pot with a painted band: one of the village's accent
## colours (rust red, dusty teal, mustard ochre, cream linen) as a small,
## repeated splash against the stone and wood. Pick the paint in the Inspector.
## The pot is filled with soil and carries its own clump of flowers (a
## [FlowerCluster] child) so it is full the moment you place it; pick which
## flower with the clump's own Kind setting.
##
## The pot is turned in code like a potter's: an outline swept round, wobbling
## a little. Every pot shares the same meshes, brushed with soft vertex shades.
## The turned parts are added when the scene starts and never saved into it.

const CLAY: Material = preload("res://scenes/props/home/pot_clay.tres")
const EARTH: Material = preload("res://scenes/props/home/pot_earth.tres")
const SIDES: int = 24
## The outlines, from the top down where they face out: how far from the
## middle and how high, in metres.
const BODY: PackedVector2Array = [Vector2(0.206, 0.33), Vector2(0.21, 0.27),
		Vector2(0.204, 0.2), Vector2(0.186, 0.12), Vector2(0.162, 0.05), Vector2(0.158, 0.03),
		Vector2(0.168, 0.018), Vector2(0.16, 0.0), Vector2(0.0, 0.0)]
const BAND: PackedVector2Array = [Vector2(0.207, 0.29), Vector2(0.2135, 0.28),
		Vector2(0.2145, 0.23), Vector2(0.2095, 0.175), Vector2(0.2, 0.166)]
const LIP: PackedVector2Array = [Vector2(0.18, 0.32), Vector2(0.186, 0.362),
		Vector2(0.204, 0.384), Vector2(0.226, 0.378), Vector2(0.238, 0.355),
		Vector2(0.232, 0.327), Vector2(0.204, 0.312)]
const SOIL: PackedVector2Array = [Vector2(0.0, 0.36), Vector2(0.04, 0.359),
		Vector2(0.08, 0.356), Vector2(0.12, 0.351), Vector2(0.16, 0.344), Vector2(0.194, 0.334)]

## The paint on the pot's band and lip.
@export var paint: Color = Color(0.25, 0.5, 0.5):
	set(value):
		paint = value
		_apply()

static var _meshes: Array[ArrayMesh] = []

var _band: MeshInstance3D
var _lip: MeshInstance3D


func _ready() -> void:
	if _meshes.is_empty():
		# How far each strays from round, and how much its brushing varies.
		_meshes = [_turned(BODY, 0.004, 0.4), _turned(BAND, 0.004, 0.5, 0.016),
				_turned(LIP, 0.005, 0.4), _turned(SOIL, 0.024, 0.9)]
	_part(&"Body", _meshes[0]).material_override = CLAY
	_band = _part(&"Band", _meshes[1])
	_lip = _part(&"Lip", _meshes[2])
	_part(&"Soil", _meshes[3]).material_override = EARTH
	_apply()


# One turned part, with no owner so the editor never saves its mesh.
func _part(part_name: StringName, turned: ArrayMesh) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = turned
	add_child(part)
	return part


func _apply() -> void:
	if not is_node_ready():
		return
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_color = paint
	material.roughness = 0.95
	_band.material_override = material
	_lip.material_override = material


# [param outline] swept round the middle. [param wobble] metres in and out,
# brushed by [param brushed] lighter and darker, and [param wave] metres up
# and down round its edges, as a hand-painted line goes.
static func _turned(outline: PackedVector2Array, wobble: float, brushed: float,
		wave: float = 0.0) -> ArrayMesh:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = outline.size()
	noise.frequency = 9.0
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in outline.size():
		for i: int in SIDES:
			var angle: float = TAU * i / SIDES
			var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
			var at: Vector3 = out * outline[r].x + Vector3.UP * outline[r].y
			var lump: float = noise.get_noise_3dv(at)
			# Long strokes, drawn out round the pot.
			var stroke: float = noise.get_noise_3d(at.x * 0.5, at.y * 4.0, at.z * 0.5)
			var shade: float = 0.8 + (lump + stroke) * brushed
			if outline[r].x > 0.0:
				at += out * lump * wobble * 2.0
			at.y += sin(angle * 3.0 + r) * wave * 0.3 + lump * maxf(wave, wobble) * 0.8
			tool.set_color(Color(shade, shade, shade))
			tool.set_smooth_group(0)
			tool.add_vertex(at)
	for r: int in outline.size() - 1:
		for i: int in SIDES:
			var next: int = (i + 1) % SIDES
			var a: int = r * SIDES + i
			var b: int = r * SIDES + next
			if outline[r].x > 0.0:
				for corner: int in [a, a + SIDES, b]:
					tool.add_index(corner)
			if outline[r + 1].x > 0.0:
				for corner: int in [b, a + SIDES, b + SIDES]:
					tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()
