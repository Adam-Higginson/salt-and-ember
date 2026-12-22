extends RefCounted
## Props modelled by the scripts in tools/props, which carry their paint in their
## vertex colours. Godot's importer forgets to turn that on for the first
## material in a file, so everything made this way comes through here.


static func make(from: PackedScene) -> Node3D:
	var prop: Node3D = from.instantiate() as Node3D
	for part: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (part as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var coat: BaseMaterial3D = mesh.surface_get_material(i) as BaseMaterial3D
			if coat != null:
				coat.vertex_color_use_as_albedo = true
				coat.vertex_color_is_srgb = true
	return prop
