extends RefCounted
## Both pieces use the same painted plank atlas. The grain runs along each curved stave.
const GRAIN: Texture2D = preload("res://assets/first_voyage/bay_timber.png")
const SHELF: PackedScene = preload("res://assets/first_voyage/tideline_shelf.glb")
const WRECK: PackedScene = preload("res://assets/first_voyage/tideline_wreck.glb")
const STONE: PackedScene = preload("res://assets/first_voyage/honey_stone.glb")
const GLASS: PackedScene = preload("res://assets/first_voyage/sea_glass.glb")
const MARINER: PackedScene = preload("res://assets/first_voyage/mariner.glb")
const SHELL: PackedScene = preload("res://assets/first_voyage/tide_shell.glb")


static func place(parent: Node3D, scene: PackedScene) -> Node3D:
	var root: Node3D = scene.instantiate() as Node3D
	parent.add_child(root)
	for child: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = child as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var original: Material = part.mesh.surface_get_material(i)
			if scene == GLASS or scene == STONE:
				var gem := ShaderMaterial.new()
				gem.shader = preload("res://shaders/tideline_stone.gdshader")
				gem.set_shader_parameter(&"amber", scene == STONE)
				part.set_surface_override_material(i, gem)
			elif original != null and original.resource_name.begins_with("Timber"):
				var wood: StandardMaterial3D = original.duplicate() as StandardMaterial3D
				wood.albedo_texture = GRAIN
				wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				part.set_surface_override_material(i, wood)
	return root
