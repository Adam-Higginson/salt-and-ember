@tool
class_name IslandModelStore
extends RefCounted
## The home island's models, ready to draw (#260, #317): each kit or Meshy
## model's meshes in the island's materials ([IslandLeaves]), with its size.
## Loaded once and shared by everything that draws them: [IslandPlants] (the
## scatter, in MultiMeshes) and [IslandPiece] (the trees, rocks and cliffs
## placed by hand). It runs in the editor too, so placed pieces show there.
##
## A key is a model's path, or a stand-in's name ([code]standin_tree[/code],
## [code]standin_shrub[/code], [code]standin_rock[/code],
## [code]standin_cliff[/code], [code]standin_boulder[/code]): a plain shape
## for when the art isn't there (CI, or a checkout without the art repo).

## Whether the kit's models are there.
static var has_art: bool = ResourceLoader.exists(IslandModels.PROBE)

static var _models: Dictionary[String, Info] = {}


## A model ready to be drawn.
class Info extends RefCounted:
	var meshes: Array[Mesh] = []
	## The meshes' height and the height of their lowest point, in model units.
	var height: float = 1.0
	var base: float = 0.0
	## For a cliff piece or boulder: the size it is stretched to fit (zero for
	## plants) and the box its meshes fill, in model units.
	var fit: Vector3 = Vector3.ZERO
	var box: AABB = AABB()


## The model for [param key], or null if it can't be loaded.
static func info(key: String) -> Info:
	if _models.has(key):
		return _models[key]
	var made: Info = _stand_in(key) if key.begins_with("standin_") else _load_art(key)
	_models[key] = made
	return made


## The kit's model at [param path]: its meshes with the island material.
static func _load_art(path: String) -> Info:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var root: Node = scene.instantiate()
	var loaded: Info = Info.new()
	var low: float = INF
	var high: float = -INF
	var fit: Vector3 = IslandModels.FIT.get(path, Vector3.ZERO)
	var box: AABB = AABB()
	var first: bool = true
	for found: Node in root.find_children("*", "MeshInstance3D", true, false):
		var source: MeshInstance3D = found as MeshInstance3D
		var made: Mesh = source.mesh.duplicate() as Mesh
		var here: AABB = source.transform * source.mesh.get_aabb()
		box = here if first else box.merge(here)
		first = false
		for surface: int in made.get_surface_count():
			var material: BaseMaterial3D = made.surface_get_material(surface) as BaseMaterial3D
			# The Meshy rock keeps its own painted texture, in the island's
			# rock palette; the Meshy tree its own texture, its leaves olive.
			if material != null and fit != Vector3.ZERO:
				made.surface_set_material(surface, IslandLeaves.rock_material_for(material))
			elif material != null and path == IslandModels.LANDMARK:
				made.surface_set_material(surface, IslandLeaves.landmark_material_for(material,
						maxf(source.mesh.get_aabb().size.y, 0.001)))
			elif material != null:
				made.surface_set_material(surface, IslandLeaves.material_for(material,
						maxf(source.mesh.get_aabb().size.y, 0.001)))
		loaded.meshes.append(made)
		low = minf(low, source.mesh.get_aabb().position.y)
		high = maxf(high, source.mesh.get_aabb().end.y)
	root.free()
	if loaded.meshes.is_empty():
		return null
	loaded.base = low
	loaded.height = maxf(high - low, 0.001)
	loaded.fit = fit
	loaded.box = box
	return loaded


## A stand-in, one unit tall with its foot at 0.
static func _stand_in(key: String) -> Info:
	var made: Info = Info.new()
	match key:
		"standin_tree":
			var trunk: CylinderMesh = CylinderMesh.new()
			trunk.top_radius = 0.05
			trunk.bottom_radius = 0.08
			trunk.height = 0.6
			trunk.material = _flat(Color(0.34, 0.24, 0.2))
			var trunk_part: ArrayMesh = _lifted(trunk, 0.3)
			var crown: SphereMesh = SphereMesh.new()
			crown.radius = 0.32
			crown.height = 0.64
			crown.radial_segments = 8
			crown.rings = 4
			crown.material = _flat(Color(0.36, 0.5, 0.22))
			made.meshes.append(trunk_part)
			made.meshes.append(_lifted(crown, 0.68))
		"standin_cliff", "standin_boulder":
			var rock: BoxMesh = BoxMesh.new()
			var size: Vector3 = Vector3(8.0, 6.0, 4.0) if key == "standin_cliff" else Vector3(4.5, 2.25, 5.0)
			rock.size = size
			rock.material = _flat(Color(0.45, 0.4, 0.5))
			made.meshes.append(_lifted(rock, size.y * 0.5))
			made.fit = size
			made.box = AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size)
		"standin_shrub":
			var blob: SphereMesh = SphereMesh.new()
			blob.radius = 0.5
			blob.height = 0.9
			blob.radial_segments = 8
			blob.rings = 4
			blob.material = _flat(Color(0.4, 0.5, 0.25))
			made.meshes.append(_lifted(blob, 0.45))
		_:
			var rock: SphereMesh = SphereMesh.new()
			rock.radius = 0.6
			rock.height = 1.0
			rock.radial_segments = 8
			rock.rings = 4
			rock.material = _flat(Color(0.45, 0.42, 0.4))
			made.meshes.append(_lifted(rock, 0.5))
	return made


## A copy of [param mesh] moved up by [param by], so it stands on y = 0.
static func _lifted(mesh: Mesh, by: float) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i: int in points.size():
		points[i] += Vector3(0.0, by, 0.0)
	arrays[Mesh.ARRAY_VERTEX] = points
	var lifted: ArrayMesh = ArrayMesh.new()
	lifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	lifted.surface_set_material(0, mesh.surface_get_material(0))
	return lifted


static func _flat(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.95
	return material
