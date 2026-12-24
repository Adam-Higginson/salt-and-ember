extends MultiMeshInstance3D
## The fog that has hold of Clem: torn wisps drawn out of the dark, slack
## between pulls and straight in them, a coil of it closing round Clem's
## forearm, and more of it feeling along the other arm for the player's grip.

const SHADER: Shader = preload("res://shaders/fog_rope.gdshader")
const STRANDS: int = 5
const COILS: int = 4
const FEELERS: int = 3

## How far it has come out of the dark to the wrist, 0 to 1.
var reach: float = 1.0
## How far the coil has closed up the arm, how thick it is, and how hard the
## strands pull: each 0 to 1.
var coil: float = 0.0
var thickness: float = 1.0
var tight: float = 0.0
## How far it has crept along the other arm, and how far it has sprung back
## once it breaks: each 0 to 1.
var grab: float = 0.0
var snap: float = 0.0

var _ink: ShaderMaterial = ShaderMaterial.new()


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ink.shader = SHADER
	material_override = _ink
	var ribbon: PlaneMesh = PlaneMesh.new()
	ribbon.size = Vector2.ONE
	ribbon.subdivide_width = 56
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = ribbon
	multimesh.instance_count = STRANDS + COILS + FEELERS
	for i: int in multimesh.instance_count:
		var kind: float = 0.0 if i < STRANDS else (0.5 if i < STRANDS + COILS else 1.0)
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i,
				Color(kind, fposmod(i * 0.618, 1.0), 0.75 + 0.5 * fposmod(i * 0.37, 1.0), 0.0))


## Lays the fog from [param far] to the caught [param hand], round the forearm
## between [param elbow] and the hand, and from the other [param shoulder]
## towards the [param clasp]. All in the world.
func lay(elbow: Vector3, hand: Vector3, far: Vector3, shoulder: Vector3, clasp: Vector3) -> void:
	custom_aabb = AABB(hand - Vector3.ONE * 6.0, Vector3.ONE * 12.0)
	var said: Dictionary[StringName, Variant] = {
		&"elbow": elbow, &"hand": hand, &"far": far, &"shoulder": shoulder, &"clasp": clasp,
		&"reach": reach, &"coil": coil, &"thick": thickness, &"tight": tight,
		&"grab": grab, &"snap": snap,
	}
	for dial: StringName in said:
		_ink.set_shader_parameter(dial, said[dial])
