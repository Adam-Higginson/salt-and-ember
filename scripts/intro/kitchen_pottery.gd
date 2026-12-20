@tool
extends MeshInstance3D
## Small wheel-thrown vessels for the kitchen. The profile runs from foot to
## lip and back down inside. Slightly uneven bands follow the glaze.
enum Form { CROCK, BOWL, FLASK }

@export var form: Form = Form.CROCK
@export var glaze: Color = Color("efe0bf")
@export var slip: Color = Color("37566b")

const PROFILES: Array = [
	[Vector2(0, 0), Vector2(55, 0), Vector2(57, 8), Vector2(72, 35),
		Vector2(82, 112), Vector2(78, 146), Vector2(60, 165), Vector2(55, 171),
		Vector2(61, 175), Vector2(61, 183), Vector2(50, 184), Vector2(48, 172),
		Vector2(68, 142), Vector2(66, 56), Vector2(0, 24)],
	[Vector2(0, 0), Vector2(53, 0), Vector2(54, 9), Vector2(76, 17),
		Vector2(104, 40), Vector2(119, 69), Vector2(124, 83), Vector2(121, 87),
		Vector2(115, 86), Vector2(96, 46), Vector2(66, 22), Vector2(0, 15)],
	[Vector2(0, 0), Vector2(49, 0), Vector2(52, 8), Vector2(70, 33),
		Vector2(81, 94), Vector2(71, 136), Vector2(36, 181), Vector2(25, 195),
		Vector2(23, 232), Vector2(29, 236), Vector2(29, 246), Vector2(19, 246),
		Vector2(17, 236), Vector2(18, 193), Vector2(0, 141)]
]
const SIDES: int = 40


func _ready() -> void:
	var profile: Array = PROFILES[form]
	var clay: SurfaceTool = SurfaceTool.new()
	clay.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in profile.size():
		var point: Vector2 = profile[i]
		var band: bool = i == 2 or i == 5 or i == profile.size() - 5
		for j: int in SIDES:
			var angle: float = TAU * j / SIDES
			var r: float = point.x * (1.0 + 0.014 * sin(3.0 * angle + i * 0.2))
			var h: float = point.y + (1.5 * sin(angle * 2.0 + i * 0.5) if i > 1 else 0.0)
			var colour: Color = slip if band else glaze
			colour = colour.darkened(0.06 + 0.05 * sin(7.0 * angle + i))
			if i > profile.size() - 4:
				colour = colour.darkened(0.55)
			clay.set_color(colour)
			clay.add_vertex(Vector3(r * cos(angle), h, r * sin(angle)) * 0.001)
			if i > 0:
				var a: int = (i - 1) * SIDES + j
				var b: int = (i - 1) * SIDES + (j + 1) % SIDES
				for index: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
					clay.add_index(index)
	clay.generate_normals()
	var enamel: StandardMaterial3D = StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.vertex_color_is_srgb = true
	enamel.roughness = 0.34
	clay.set_material(enamel)
	mesh = clay.commit()
