extends MeshInstance3D
## A bolt out over the sea, and the cloud lit up round it (#834). Drawn afresh
## for each strike, and only as bright as the flash is.

const TALL: float = 170.0
const JOINTS: int = 17

var _ink: ImmediateMesh = ImmediateMesh.new()
var _hot: StandardMaterial3D = _unlit()
var _cloud: MeshInstance3D = MeshInstance3D.new()
var _glow: StandardMaterial3D = _unlit()


func _init() -> void:
	mesh = _ink
	material_override = _hot
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 200.0
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2(520, 260)
	_cloud.mesh = sheet
	var ring: Gradient = Gradient.new()
	ring.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ring.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0)])
	var soft: GradientTexture2D = GradientTexture2D.new()
	soft.gradient = ring
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	_glow.albedo_texture = soft
	_cloud.material_override = _glow
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cloud)
	hide()


## A new bolt coming down at [param foot], facing whoever is at [param eye].
func fall(foot: Vector3, eye: Vector3) -> void:
	global_position = foot
	look_at(Vector3(eye.x, foot.y, eye.z))
	_cloud.position = Vector3(0, TALL * 0.8, 3.0)
	_ink.clear_surfaces()
	_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_fork(Vector2(randf_range(-20, 20), TALL), 0.0, 1.5, JOINTS)
	_ink.surface_end()


func shine(brightness: float) -> void:
	visible = brightness > 0.02
	_hot.albedo_color = Color(0.86, 0.92, 1.0) * brightness * 2.6
	_glow.albedo_color = Color(0.5, 0.62, 0.95) * brightness * 0.75


func _fork(from: Vector2, foot: float, wide: float, joints: int) -> void:
	var at: Vector2 = from
	var drop: float = (from.y - foot) / joints
	var lean: float = randf_range(-3.0, 3.0)
	for i: int in joints:
		var next: Vector2 = at + Vector2(randf_range(-7.0, 7.0) + lean, -drop)
		_strip(at, next, wide)
		if wide > 1.0 and randf() < 0.3:
			_fork(next, next.y - randf_range(22.0, 60.0), wide * 0.45, 6)
		at = next


func _strip(a: Vector2, b: Vector2, wide: float) -> void:
	var across: Vector2 = (b - a).orthogonal().normalized() * wide * 0.5
	for p: Vector2 in [a - across, a + across, b + across, a - across, b + across, b - across]:
		_ink.surface_add_vertex(Vector3(p.x, p.y, 0.0))


func _unlit() -> StandardMaterial3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	coat.cull_mode = BaseMaterial3D.CULL_DISABLED
	coat.disable_fog = true
	return coat
