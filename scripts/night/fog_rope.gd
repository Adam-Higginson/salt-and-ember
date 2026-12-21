extends MultiMeshInstance3D
## The fog that has hold of Clem: three strands twisting out of the dark, slack
## between pulls and straight in them, and a coil closing round her forearm.

const COIL: int = 80
const STRAND: int = 150
const TINT: Color = Color(0.6, 0.76, 0.8)

## How far the coil has closed up her arm, how thick it is, and how hard the
## strands pull: each 0 to 1.
var coil: float = 0.0
var thickness: float = 1.0
var tight: float = 0.0

var _turned: float = 0.0


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	var soft: Gradient = Gradient.new()
	soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	soft.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var puff: GradientTexture2D = GradientTexture2D.new()
	puff.gradient = soft
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var mist: StandardMaterial3D = StandardMaterial3D.new()
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist.billboard_keep_scale = true
	mist.vertex_color_use_as_albedo = true
	mist.vertex_color_is_srgb = true
	mist.albedo_texture = puff
	mist.disable_fog = true
	material_override = mist
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = COIL + STRAND


## Lays the fog from [param far] to her [param hand], and round the forearm
## between [param elbow] and the hand. [param towards] is the way the camera is.
func lay(elbow: Vector3, hand: Vector3, far: Vector3, towards: Vector3, delta: float) -> void:
	_turned += delta
	global_transform = Transform3D(Basis.IDENTITY, hand)
	var along: Vector3 = (hand - elbow).normalized()
	var side: Vector3 = along.cross(Vector3.UP).normalized()
	var over: Vector3 = side.cross(along)
	for i: int in COIL:
		var up: float = fposmod(i / float(COIL) + _turned * 0.25, 1.0)
		var angle: float = up * TAU * 2.2 + _turned * 1.2 + (PI if i % 2 == 0 else 0.0)
		var spot: Vector3 = elbow.lerp(hand, lerpf(0.05, 1.05, up))
		spot += (side * cos(angle) + over * sin(angle)) * lerpf(0.046, 0.038, tight)
		var seen: float = smoothstep(0.88 - coil, 1.02 - coil, up) * smoothstep(0.0, 0.35, up)
		_puff(i, spot - hand, 0.055 + 0.02 * sin(i * 2.3), thickness * seen)
	for i: int in STRAND:
		var out: float = fposmod(i / float(STRAND) + _turned * 0.08, 1.0)
		var sag: float = sin(PI * out) * lerpf(0.15, 0.0, tight)
		var apart: float = lerpf(0.02, 0.17, out) * lerpf(1.3, 0.7, tight)
		var twist: float = out * 8.0 - _turned * 2.6 + i % 3 * TAU / 3.0
		var spot: Vector3 = hand.lerp(far, out) + Vector3.DOWN * sag
		spot += (Vector3.UP * sin(twist) + towards * cos(twist)) * apart
		_puff(COIL + i, spot - hand, lerpf(0.07, 0.42, out) * (1.0 + 0.35 * sin(i * 1.7)),
				lerpf(0.3, 0.1, out) * smoothstep(0.0, 0.45, 1.0 - out))


func _puff(index: int, spot: Vector3, size: float, alpha: float) -> void:
	multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * size), spot))
	multimesh.set_instance_color(index, Color(TINT, alpha))
