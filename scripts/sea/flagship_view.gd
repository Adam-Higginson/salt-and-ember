extends Node3D
## Close-up rig for the summit glass. The distant ship still drives the voyage and roll.

const Watch = preload("res://scripts/sea/flagship_watch.gd")
const MODEL: PackedScene = preload("res://assets/placeholder/fleet/flagship.glb")
const PAINT: Shader = preload("res://shaders/flagship.gdshader")
const WAKE: Shader = preload("res://shaders/flagship_wake.gdshader")
const CENTRE: Vector3 = Vector3(0, 0.384, -0.221)
const ARM: Vector3 = Vector3(-0.54, 0.029, -0.84)

var _flag: MeshInstance3D
var _was_visible: bool
var _lantern: Node3D
var _time: float = 0.0
var _ship: FarShip
var _model: Node3D
var _water: ShaderMaterial
var _body: Node3D


func _process(delta: float) -> void:
	_time += delta
	_model.transform = _body.transform
	_lantern.rotation.z = 0.065 * sin(_time * 1.6) - _body.rotation.z
	_lantern.rotation.x = 0.043 * sin(_time * 1.25)

	var flame: Vector3 = to_local(_lantern.to_global(Vector3(0, -0.126, 0))) / _ship.hull_length
	_water.set_shader_parameter("lamp_position", Vector2(flame.x, flame.z))


func _exit_tree() -> void:
	if is_instance_valid(_body):
		_body.visible = _was_visible


func build(ship: FarShip) -> void:
	_ship = ship
	_body = ship.get_node(^"Body") as Node3D
	_model = MODEL.instantiate() as Node3D
	add_child(_model)
	_model.transform = _body.transform
	_flag = _model.get_node(^"Standard") as MeshInstance3D
	_was_visible = _body.visible
	_body.hide()
	for child: Node in _model.get_children():
		var part: MeshInstance3D = child as MeshInstance3D
		if part == null:
			continue
		for i: int in part.mesh.get_surface_count():
			var old: StandardMaterial3D = part.mesh.surface_get_material(i) as StandardMaterial3D
			var paint: ShaderMaterial = ShaderMaterial.new()
			paint.shader = PAINT
			var key: String = old.resource_name
			paint.set_shader_parameter("pigment", old.albedo_color)
			paint.set_shader_parameter("brass", key in ["Gold", "Bronze"])
			paint.set_shader_parameter("lamp", key == "Fire")
			paint.set_shader_parameter("linen", key == "Canvas")
			paint.set_shader_parameter("pennant", key == "Flag")
			part.set_surface_override_material(i, paint)
	_model.add_child(Watch.new())
	_lantern = _model.get_node(^"Lantern") as Node3D
	var water: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.subdivide_width = 220
	plane.subdivide_depth = 220
	plane.size = Vector2(3, 3)
	water.mesh = plane
	water.position.y = 0.08 - ship.global_position.y
	water.scale = Vector3.ONE * ship.hull_length
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water = ShaderMaterial.new()
	_water.shader = WAKE
	water.material_override = _water
	add_child(water)
	for side: int in [-1, 1]:
		_spray(side)


## Pan in screen heights from the arch on the blue pennant.
func aim(camera: Camera3D, offset: Vector2, opening: bool = false) -> Vector2:
	var centre: Vector3 = to_global(CENTRE * _ship.hull_length)
	camera.global_position = to_global((CENTRE + ARM.normalized() * 5.34) * _ship.hull_length)
	camera.look_at(centre)
	var bounds: AABB = _flag.get_aabb()
	var target: Vector3 = _flag.to_global(bounds.position + bounds.size * Vector3(0.7, 0.5, 0.3))
	var local: Vector3 = camera.to_local(target)
	var height: float = -local.z * 2.0 * tan(deg_to_rad(camera.fov * 0.5))
	if opening:
		return Vector2(-local.x, local.y) / height
	var axes: Basis = camera.global_basis
	camera.look_at(target + (axes.x * offset.x - axes.y * offset.y) * height)
	return offset


func _spray(side: int) -> void:
	var foam: CPUParticles3D = CPUParticles3D.new()
	foam.position = Vector3(side * 0.044, 0.009, -0.435) * _ship.hull_length
	foam.scale = Vector3.ONE * _ship.hull_length
	foam.local_coords = true
	foam.amount = 130
	foam.lifetime = 0.62
	foam.preprocess = foam.lifetime
	foam.direction = Vector3(side * 0.6, 1, 0.74)
	foam.spread = 27.0
	foam.initial_velocity_min = 0.17
	foam.initial_velocity_max = 0.48
	foam.gravity = Vector3(0, -1.22, 0)
	foam.scale_amount_min = 0.22
	foam.scale_amount_max = 1.0
	var drop: QuadMesh = QuadMesh.new()
	drop.size = Vector2(0.004, 0.005)
	var shine: StandardMaterial3D = StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shine.billboard_keep_scale = true
	shine.disable_fog = true
	shine.albedo_color = Color(1.3, 1.0, 0.71)
	drop.material = shine
	foam.mesh = drop
	add_child(foam)
