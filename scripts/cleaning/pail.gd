extends Node3D
## Open oak bucket, iron hoops and a separate free surface.
const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")
var liquid: MeshInstance3D
var ripple: float = 0.0
var bloom: float = 0.0
var zoom: float = 0.0
var tilt: float = 0.0
var flow: float = 0.0
var spout: Vector2


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cylinder(1.0, 1.52, 0, 0.0, false)
	_cylinder(.939, 1.5, 0, 0.0, false)
	_cylinder(.95, .09, 2, -.736, true)
	for y: float in [-.54, .48]:
		_cylinder(1.017, .122, 1, y, false)
	var rim: TorusMesh = TorusMesh.new()
	rim.inner_radius = .936
	rim.outer_radius = 1.002
	rim.rings = 80
	_part(rim, 4, .752)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.subdivide_depth = 80
	plane.subdivide_width = 80
	liquid = _part(plane, 3, 0.0)


func _cylinder(radius: float, height: float, part: int, y: float, caps: bool) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.cap_top = caps
	mesh.cap_bottom = caps
	_part(mesh, part, y)


func _part(mesh: Mesh, kind: int, y: float) -> MeshInstance3D:
	var item: MeshInstance3D = MeshInstance3D.new()
	item.mesh = mesh
	item.layers = 1 << (PortalWindow.HOUSE_LAYER - 1)
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://scripts/cleaning/pail.gdshader")
	mat.set_shader_parameter("part", kind)
	item.material_override = mat
	item.position.y = y
	add_child(item)
	return item


func update_view(camera: Camera3D, surface: Surface, opened: bool, delta: float) -> void:
	zoom = move_toward(zoom, float(opened), delta * 3.2)
	var t: float = smoothstep(0.0, 1.0, zoom)
	var centre: Vector2 = camera.get_viewport().get_visible_rect().size * .5
	var point: Vector2 = centre + Vector2(-157, 74).lerp(Vector2(0, -8 - tilt*26), t)
	var depth: float = .96
	var radius: float = lerpf(26.0, 74.0, t)
	global_position = camera.project_position(point, depth)
	scale = Vector3.ONE * global_position.distance_to(camera.project_position(
			point + Vector2.RIGHT * radius, depth))
	rotation.x = .68 + tilt * 1.36
	spout = camera.unproject_position(to_global(Vector3(0,.765,.976)))
	bloom = move_toward(bloom, 0.0, delta*.68)
	ripple = move_toward(ripple, 0.0, delta*.85)
	liquid.visible = surface.water > 0.0
	var mat: ShaderMaterial = liquid.material_override as ShaderMaterial
	mat.set_shader_parameter("fill", surface.water)
	mat.set_shader_parameter("tilt", tilt)
	mat.set_shader_parameter("ripple", ripple)
	mat.set_shader_parameter("bloom", bloom)
	mat.set_shader_parameter("grime", sqrt(surface.dirt))
