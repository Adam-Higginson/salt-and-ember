extends Node3D
## Open oak bucket, iron hoops and a separate water surface.
const Kit := preload("res://scripts/cleaning/cleaning_kit.gd")
## How far the bucket reaches behind its middle at any tilt, in its own radii.
const REACH: float = 1.32
var liquid: MeshInstance3D
var ripple: float = 0.0
var bloom: float = 0.0
var zoom: float = 0.0
## How far it is dipped down out of the way of the eye, 0 to 1.
var lower: float = 0.0
var tilt: float = 0.0
var flow: float = 0.0
const Pour := preload("res://scripts/cleaning/pour.gd")
var stream: Pour
var slosh: float = 0.
var velocity: float = 0.
var previous_tilt: float = 0.


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stream = Pour.new()
	add_child(stream)
	stream.top_level = true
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


## How far from the camera the bucket can be held, up to [param wanted], and still
## clear a floor [param room] metres away. [param spread] is its radius over its depth.
static func held_at(wanted: float, room: float, spread: float) -> float:
	return minf(wanted, room * 0.96 / (1.0 + spread * REACH))


## [param room] is how far the floor or the glass is from the camera.
func update_view(camera: Camera3D, kit: Kit, opened: bool, delta: float, room: float = INF) -> void:
	zoom = move_toward(zoom, float(opened), delta * 3.2)
	var t: float = smoothstep(0.0, 1.0, zoom)
	var centre: Vector2 = camera.get_viewport().get_visible_rect().size * .5
	var point: Vector2 = centre + Vector2(-157, 74).lerp(Vector2(12, -8 - tilt*22), t)
	point.y += lower * 190.0
	var depth: float = lerpf(.46, .96, t)
	var radius: float = lerpf(26.0, 74.0, t)
	var spread: float = camera.project_position(centre, 1.0).distance_to(
			camera.project_position(centre + Vector2.RIGHT * radius, 1.0))
	depth = held_at(depth, room, spread)
	global_position = camera.project_position(point, depth)
	scale = Vector3.ONE * global_position.distance_to(camera.project_position(
			point + Vector2.RIGHT * radius, depth))
	rotation.x = .68 + tilt * 1.565
	stream.global_transform = camera.global_transform
	var lip: Vector3 = camera.to_local(to_global(Vector3(0,.855,.96)))
	lip += Vector3(0.,.019 + .029*tilt*tilt,.035)
	if opened:
		stream.advance(lip, flow, kit.dirt, delta)
	elif not stream.rings.is_empty() or not stream.beads.is_empty():
		stream.clear()
	var dt: float = minf(delta, .04)
	velocity += (tilt - previous_tilt)*6.0 - (slosh*90. + velocity*6.)*dt
	slosh = clampf(slosh + velocity*dt, -.08, .08)
	previous_tilt = tilt
	bloom = move_toward(bloom, 0.0, delta*.68)
	ripple = move_toward(ripple, 0.0, delta*.85)
	liquid.visible = kit.water > 0.0
	var mat: ShaderMaterial = liquid.material_override as ShaderMaterial
	# Resolve the sheet near vertical without stretching a single grid row
	# across the whole bottom of the bucket.
	var slope: float = tan(clampf(tilt*1.565 + slosh, -.12, 1.39 + .14*(1.-kit.water)))
	var level: float = kit.level(absf(slope)) - .69
	mat.set_shader_parameter("level", level)
	mat.set_shader_parameter("slope", slope)
	mat.set_shader_parameter("flow_rate", flow)
	mat.set_shader_parameter("ripple", ripple)
	mat.set_shader_parameter("bloom", bloom)
	mat.set_shader_parameter("grime", sqrt(kit.dirt))
