class_name IslandPlants
extends Node3D
## Draws what [IslandPlanner] plans: trees, shrubs, flowers, grass and rocks
## from the Quaternius Stylized Nature kit, in the island's olive (see
## [IslandLeaves]). Every model is one [MultiMeshInstance3D] per mesh, so a
## hillside of a few hundred plants is a few dozen draw calls, however many
## there are of each.
##
## With no art (CI, or a checkout without the art repo) it draws plain
## stand-ins instead: a trunk and a ball for a tree, a ball for a shrub, a
## flattened one for a rock, and nothing for flowers and grass.

## How far down each kind is sunk into the ground, in metres.
const SINK: Dictionary[int, float] = {
	IslandPlanner.Kind.TREE: 0.15,
	IslandPlanner.Kind.SAPLING: 0.1,
	IslandPlanner.Kind.SHRUB: 0.08,
	IslandPlanner.Kind.SCRUB: 0.05,
	IslandPlanner.Kind.FLOWER: 0.03,
	IslandPlanner.Kind.GRASS: 0.03,
	IslandPlanner.Kind.ROCK: 0.12,
	IslandPlanner.Kind.CLIFF: 0.0,
	IslandPlanner.Kind.BOULDER: 0.0,
	IslandPlanner.Kind.LANDMARK: 0.3,
	IslandPlanner.Kind.PEBBLE: 0.03,
	IslandPlanner.Kind.TUFT: 0.03,
	IslandPlanner.Kind.PROP: 0.0,
}
## Beyond this many metres from the camera, grass and flowers are not drawn.
const SMALL_RANGE: float = 90.0
## Small shrubs and loose rocks: beyond this they're too small to matter.
const SCRUB_RANGE: float = 150.0
## The clutter (#281): pebbles and tufts by the paths, only seen close to.
const CLUTTER_RANGE: float = 55.0
## The landmark trees' leafy crowns (#306).
const LEAF_CARDS: ShaderMaterial = preload("res://assets/placeholder/materials/leaf_card.tres")

## Whether the kit's models are used. False draws the stand-ins.
var use_art: bool = ResourceLoader.exists(IslandModels.PROBE)

# What each model gives: its meshes (in the island's material) and its height.
var _models: Dictionary[String, ModelInfo] = {}


## A model ready to be instanced.
class ModelInfo extends RefCounted:
	var meshes: Array[Mesh] = []
	## The meshes' height and the height of their lowest point, in model units.
	var height: float = 1.0
	var base: float = 0.0
	## For a cliff piece or boulder: the size it is stretched to fit (zero for
	## plants) and the box its meshes fill, in model units.
	var fit: Vector3 = Vector3.ZERO
	var box: AABB = AABB()


## Draws [param spots]. Call once, after adding this node to the tree.
func populate(spots: Array[IslandPlanner.Spot]) -> void:
	var groups: Dictionary[String, Array] = {}
	for spot: IslandPlanner.Spot in spots:
		# Props are scenes of their own, stood on the ground by IslandDressing.
		if spot.kind == IslandPlanner.Kind.PROP:
			continue
		var model: String = _key_for(spot)
		if model == "":
			continue
		# One draw per model and kind: a kind decides how far off it is drawn
		# (the same pebbles are a loose rock and a path's edge, #281).
		var key: String = "%s#%d" % [model, spot.kind]
		if not groups.has(key):
			var fresh: Array[IslandPlanner.Spot] = []
			groups[key] = fresh
		(groups[key] as Array[IslandPlanner.Spot]).append(spot)
	for key: String in groups:
		var group: Array[IslandPlanner.Spot] = groups[key]
		var info: ModelInfo = _info(key.get_slice("#", 0))
		if info == null:
			continue
		for mesh_index: int in info.meshes.size():
			_instance_group(key, mesh_index, info, group)
		if use_art and key.get_slice("#", 0) == IslandModels.LANDMARK and not info.meshes.is_empty():
			_crown(group, info)


## The model's path, or a stand-in's name; empty for what has no stand-in.
func _key_for(spot: IslandPlanner.Spot) -> String:
	if use_art:
		return spot.model
	match spot.kind:
		IslandPlanner.Kind.CLIFF:
			return "standin_cliff"
		IslandPlanner.Kind.BOULDER:
			return "standin_boulder"
		IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING, IslandPlanner.Kind.LANDMARK:
			return "standin_tree"
		IslandPlanner.Kind.SHRUB, IslandPlanner.Kind.SCRUB:
			return "standin_shrub"
		IslandPlanner.Kind.ROCK:
			return "standin_rock"
	return ""


func _instance_group(key: String, mesh_index: int, info: ModelInfo,
		group: Array[IslandPlanner.Spot]) -> void:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	# Rock is told the ground's height at its foot, to sink into it (see
	# shaders/island_rock.gdshader).
	var rock: bool = info.fit != Vector3.ZERO
	multi.use_custom_data = rock
	multi.mesh = info.meshes[mesh_index]
	multi.instance_count = group.size()
	for i: int in group.size():
		var placed: Transform3D = _transform_for(group[i], info)
		multi.set_instance_transform(i, placed)
		if rock:
			# And the height of its top, for the grass draped over it (#281).
			multi.set_instance_custom_data(i, Color(group[i].ground, (placed * info.box).end.y, 1.0,
					0.0 if group[i].ledge else 1.0))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "%s_%d" % [key.get_slice("#", 0).get_file().get_basename(), mesh_index]
	node.multimesh = multi
	var kind: int = group[0].kind
	if kind == IslandPlanner.Kind.GRASS or kind == IslandPlanner.Kind.FLOWER:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = SMALL_RANGE
		node.visibility_range_end_margin = 12.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	elif kind == IslandPlanner.Kind.PEBBLE or kind == IslandPlanner.Kind.TUFT:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = CLUTTER_RANGE
		node.visibility_range_end_margin = 8.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	elif kind == IslandPlanner.Kind.SCRUB or kind == IslandPlanner.Kind.ROCK:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = SCRUB_RANGE
		node.visibility_range_end_margin = 20.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(node)


## Leafy crowns over the landmark trees' painted canopies (#306, [TreeCrowns]).
func _crown(group: Array[IslandPlanner.Spot], info: ModelInfo) -> void:
	var placements: Array[Transform3D] = []
	for spot: IslandPlanner.Spot in group:
		placements.append(_transform_for(spot, info))
	var crowns: MultiMeshInstance3D = TreeCrowns.build(info.meshes[0], placements, LEAF_CARDS)
	if crowns != null:
		add_child(crowns)


## Where one plant goes: turned, leaned, scaled to its height, its lowest
## point on the ground (and a little under).
func _transform_for(spot: IslandPlanner.Spot, info: ModelInfo) -> Transform3D:
	if info.fit != Vector3.ZERO:
		var stretch: Vector3 = info.fit / info.box.size * spot.scale3
		var turned: Basis = IslandPlanner.piece_turn(spot) * Basis.from_scale(stretch)
		# Stand it so the middle of its footprint is at the spot and its lowest
		# point is on it, whichever way it is turned.
		var low: float = INF
		var middle: Vector3 = Vector3.ZERO
		for corner: int in 8:
			var at: Vector3 = info.box.get_endpoint(corner)
			var world: Vector3 = turned * at
			low = minf(low, world.y)
			middle += world / 8.0
		return Transform3D(turned, spot.position - Vector3(middle.x, low, middle.z))
	var size: float = spot.size / maxf(info.height, 0.001)
	# Scaled to its height, then stretched (a windswept tree is flattened and
	# widened), then turned.
	var basis: Basis = Basis.from_euler(Vector3(spot.lean.x, spot.yaw, spot.lean.y)) \
			* Basis.from_scale(spot.scale3 * size)
	var sink: float = SINK[spot.kind]
	var origin: Vector3 = spot.position - Vector3(0.0, sink, 0.0)
	origin.y -= info.base * size * spot.scale3.y
	return Transform3D(basis, origin)


func _info(key: String) -> ModelInfo:
	if _models.has(key):
		return _models[key]
	var info: ModelInfo = _load_art(key) if use_art else _stand_in(key)
	_models[key] = info
	return info


## The kit's model at [param path]: its meshes with the island material.
func _load_art(path: String) -> ModelInfo:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var root: Node = scene.instantiate()
	var info: ModelInfo = ModelInfo.new()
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
		info.meshes.append(made)
		low = minf(low, source.mesh.get_aabb().position.y)
		high = maxf(high, source.mesh.get_aabb().end.y)
	root.free()
	if info.meshes.is_empty():
		return null
	info.base = low
	info.height = maxf(high - low, 0.001)
	info.fit = fit
	info.box = box
	return info


## A stand-in, one unit tall with its foot at 0.
func _stand_in(key: String) -> ModelInfo:
	var info: ModelInfo = ModelInfo.new()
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
			info.meshes.append(trunk_part)
			info.meshes.append(_lifted(crown, 0.68))
		"standin_cliff", "standin_boulder":
			var rock: BoxMesh = BoxMesh.new()
			var size: Vector3 = Vector3(8.0, 6.0, 4.0) if key == "standin_cliff" else Vector3(4.5, 2.25, 5.0)
			rock.size = size
			rock.material = _flat(Color(0.45, 0.4, 0.5))
			info.meshes.append(_lifted(rock, size.y * 0.5))
			info.fit = size
			info.box = AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size)
		"standin_shrub":
			var blob: SphereMesh = SphereMesh.new()
			blob.radius = 0.5
			blob.height = 0.9
			blob.radial_segments = 8
			blob.rings = 4
			blob.material = _flat(Color(0.4, 0.5, 0.25))
			info.meshes.append(_lifted(blob, 0.45))
		_:
			var rock: SphereMesh = SphereMesh.new()
			rock.radius = 0.6
			rock.height = 1.0
			rock.radial_segments = 8
			rock.rings = 4
			rock.material = _flat(Color(0.45, 0.42, 0.4))
			info.meshes.append(_lifted(rock, 0.5))
	return info


## A copy of [param mesh] moved up by [param by], so it stands on y = 0.
func _lifted(mesh: Mesh, by: float) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i: int in points.size():
		points[i] += Vector3(0.0, by, 0.0)
	arrays[Mesh.ARRAY_VERTEX] = points
	var lifted: ArrayMesh = ArrayMesh.new()
	lifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	lifted.surface_set_material(0, mesh.surface_get_material(0))
	return lifted


func _flat(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.95
	return material
