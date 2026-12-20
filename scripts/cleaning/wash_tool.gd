extends Node3D
## Camera-space props follow the contact point. Keep them out of the portal camera.
const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")
var models: Array[Node3D] = []
var finish: ShaderMaterial = ShaderMaterial.new()
var press: float = 0.0
var lean: float = 0.0
var last: Vector2 = Vector2.ZERO
var dipping: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	finish.shader = preload("res://scripts/cleaning/wash_tool.gdshader")
	for i: int in 4:
		var model: Node3D = Node3D.new()
		add_child(model)
		models.append(model)
		var body: SphereMesh = SphereMesh.new()
		body.radius = 1.0
		body.height = 2.0
		body.radial_segments = 80
		body.rings = 48
		var sizes: Array[Vector3] = [Vector3(.95,.78,.54), Vector3(.89,.58,.34),
				Vector3(.72,.81,.72), Vector3(1.04,.84,.32)]
		_part(model, body, sizes[i], Vector3.ZERO)
		if i == Surface.Tool.CLOTH:
			_part(model, body, Vector3(.99,.82,.26), Vector3(.06,-.11,-.32))
		if i == Surface.Tool.RINSE:
			var neck: CylinderMesh = CylinderMesh.new()
			neck.top_radius = .56
			neck.bottom_radius = .38
			neck.height = .57
			neck.cap_top = false
			_part(model, neck, Vector3.ONE, Vector3(0,.77,0))
			var handle: TorusMesh = TorusMesh.new()
			handle.outer_radius = .51
			handle.inner_radius = .32
			_part(model, handle, Vector3(.79,1,1), Vector3(.67,.15,0)).rotation.x = PI/2


func _part(model: Node3D, mesh: Mesh, size: Vector3, offset: Vector3) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = finish
	part.scale = size
	part.position = offset
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = 1 << (PortalWindow.HOUSE_LAYER - 1)
	model.add_child(part)
	return part


func follow(camera: Camera3D, point: Vector2, tool: Surface.Tool, used: float,
		pressure: float, radius: float, delta: float) -> void:
	for i: int in models.size():
		models[i].visible = i == tool
	dipping = maxf(0.0, dipping - delta)
	press = lerpf(press, pressure, 1.0 - exp(-20.0 * delta))
	lean = lerpf(lean, clampf((point.x - last.x) * .075, -.32, .32), 1.0 - exp(-12.0 * delta))
	last = point
	var depth: float = .62
	var origin: Vector3 = camera.project_position(point, depth)
	var size: float = origin.distance_to(camera.project_position(point + Vector2.RIGHT * radius, depth))
	global_position = origin
	scale = Vector3.ONE * size * (1.0 - .24 * sin(PI * dipping / .42))
	rotation = Vector3(.26 - press * .16, -.28 + lean, .24 + lean)
	if tool == Surface.Tool.RINSE:
		rotation.z = .42 + press * 1.32
		position -= transform.basis * Vector3(0,1.05,0)
	finish.set_shader_parameter("kind", tool)
	finish.set_shader_parameter("used", used)
	finish.set_shader_parameter("squeeze", press)
