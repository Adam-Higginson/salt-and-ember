extends RefCounted
## Orient each prize in the gift camera. The inventory copy keeps its ordinary scale.

const TILT: Dictionary[StringName, float] = {
	&"fillet": 1.14, &"bay_coin": 1.22, &"crab_button": 1.06,
	&"amber_bee": 1.1, &"sea_glass": 0.7, &"launchers": 0.65,
}

const SCALE: Dictionary[StringName, float] = {
	&"crab_button": 0.83, &"amber_bee": 1.94, &"sea_glass": 1.6,
	&"launchers": 1.26, &"bait": 0.81, &"wax": 0.84, &"pitch": 0.84,
}


static func nacre() -> StandardMaterial3D:
	# Keep the vertex painting, without the reef’s near-camera cutaway.
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.38
	paint.emission_enabled = true
	paint.emission = Color("ffdda4")
	paint.emission_energy_multiplier = 0.13
	return paint


static func dress(treasure: Node3D, section: StringName, lens: MeshInstance3D) -> void:
	var turn: Node3D = treasure.get_node(^"Turn") as Node3D
	var model: Node3D = turn.get_node(^"Model") as Node3D
	var light: OmniLight3D = treasure.get_node(^"Light") as OmniLight3D
	light.light_energy = 0.11 if section == &"amber_bee" else 0.22
	if section == &"sound_plank":
		var board := ThirdPartyModel.new()
		board.path = preload("res://scripts/first_voyage/repair/boat_parts.gd").TREAD
		board.fit_size = Vector3(0.67, 0.052, 0.17)
		board.stretch = true
		board.rotation.x = 0.78
		turn.add_child(board)
		if board.model:
			model.hide()
		return
	if section == &"amber_bee":
		# Let the bee read through the two overlapping pieces of amber.
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			if node.name not in [&"Stone", &"Shoulder"]:
				continue
			var piece: MeshInstance3D = node as MeshInstance3D
			var sap: StandardMaterial3D = piece.get_active_material(0).duplicate() as StandardMaterial3D
			sap.albedo_color.a = 0.29 if node.name == &"Stone" else 0.14
			sap.emission_energy_multiplier = 0.18
			sap.metallic_specular = 0.24
			piece.material_override = sap
	if section == &"moon_shell":
		var shell: StandardMaterial3D = nacre()
		for part: Node in model.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = shell
	if section == &"voyage_lens":
		for part: Node in turn.get_children():
			(part as Node3D).hide()
		var glass: Node3D = lens.duplicate() as Node3D
		turn.add_child(glass)
		glass.position = Vector3.ZERO
		glass.scale *= 0.42
		glass.show()
	if section in [&"glass", &"resin"]:
		var gem := ShaderMaterial.new()
		gem.shader = preload("res://shaders/tideline_stone.gdshader")
		gem.set_shader_parameter(&"amber", section == &"resin")
		for part: Node in model.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = gem
	if section != &"gran":
		turn.position.y = 0.065 if section != &"fillet" else 0.015
	var tilt: float = TILT.get(section, 0.0)
	var size: float = SCALE.get(section, 1.0)
	var angle := Basis(Vector3.RIGHT, tilt).scaled(Vector3.ONE * size)
	if section == &"blackberries":
		angle = Basis(Vector3.BACK, -PI / 2)
	model.transform = Transform3D(angle, Vector3.ZERO) * model.transform
