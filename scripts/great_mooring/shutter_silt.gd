extends RefCounted
## Dirt shaken from the iron strap and the lintel stays in the tunnel as the oak rises.

const Finish = preload("res://scripts/great_mooring/finish.gd")


static func trickle(door: Node3D, side: float) -> void:
	_scatter(door, Vector3(-side * 0.77, 1.58, side * 0.3), 0.39, 14, false)


static func shower(door: Node3D, side: float) -> void:
	for edge: float in [-1, 1]:
		var top: Vector3 = Vector3(edge * 0.82, 3.45, side * 0.4)
		_scatter(door, top, 0.67, 68, false)
		_scatter(door, top, 0.67, 48, true)
		var strap: Vector3 = Vector3(edge * 0.86, 1.62, side * 0.31)
		_scatter(door, strap, 0.56, 23, false)
		_scatter(door, strap, 0.56, 19, true)


static func _scatter(door: Node3D, origin: Vector3, width: float, count: int, fine: bool) -> void:
	var spray: CPUParticles3D = CPUParticles3D.new()
	spray.emitting = false
	spray.one_shot = true
	spray.amount = count
	spray.position = origin
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(width, 0.04, 0.05)
	spray.direction = Vector3(0, -0.5, signf(origin.z))
	spray.spread = 47.0
	spray.initial_velocity_min = 0.16
	spray.initial_velocity_max = 0.66 if fine else 1.07
	spray.explosiveness = 0.73 if fine else 0.68
	spray.lifetime = 2.45 if fine else sqrt(2 * origin.y / 9.8)
	spray.gravity = Vector3.DOWN * (0.68 if fine else 9.8)
	spray.scale_amount_min = 0.25
	spray.scale_amount_max = 1.62 if fine else 1.15
	spray.lifetime_randomness = 0.35 if fine else 0.05
	if fine:
		spray.mesh = _haze()
		var fade: Gradient = Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.12, 0.52, 1.0])
		fade.colors = PackedColorArray([Color.TRANSPARENT, Color("ffdb9890"),
				Color("dfb47255"), Color.TRANSPARENT])
		spray.color_ramp = fade
	else:
		spray.mesh = _chip()
		spray.particle_flag_rotate_y = true
		spray.angle_min = -180
		spray.angle_max = 180
		spray.angular_velocity_min = -420
		spray.angular_velocity_max = 420
	door.add_child(spray)
	spray.finished.connect(spray.queue_free)
	spray.restart()


static func _chip() -> ArrayMesh:
	# An off-centre splinter with four uneven faces. Wind each face outwards.
	var a: Vector3 = Vector3(-0.013, -0.009, -0.007)
	var b: Vector3 = Vector3(0.011, -0.006, -0.004)
	var c: Vector3 = Vector3(0.003, -0.002, 0.015)
	var d: Vector3 = Vector3(-0.005, 0.012, 0.002)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(Finish.surface(Color("734d2e"), false))
	tool.set_smooth_group(-1)
	for point: Vector3 in [a, c, b, a, b, d, b, c, d, c, a, d]:
		tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()


static func _haze() -> QuadMesh:
	var radial: GradientTexture2D = GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(1, 0.5)
	radial.gradient = Gradient.new()
	radial.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var veil: StandardMaterial3D = StandardMaterial3D.new()
	veil.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	veil.vertex_color_use_as_albedo = true
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.albedo_texture = radial
	veil.albedo_color = Color(0.86, 0.76, 0.62, 0.105)
	var puff: QuadMesh = QuadMesh.new()
	puff.size = Vector2(0.39, 0.34)
	puff.material = veil
	return puff
