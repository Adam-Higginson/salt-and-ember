@tool
class_name IslandPlants
extends Node3D
## Draws what [IslandMeadow] and [IslandSpot] plans: trees, shrubs, flowers, grass and rocks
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
	IslandSpot.Kind.TREE: 0.15,
	IslandSpot.Kind.SAPLING: 0.1,
	IslandSpot.Kind.SHRUB: 0.08,
	IslandSpot.Kind.SCRUB: 0.05,
	IslandSpot.Kind.FLOWER: 0.03,
	IslandSpot.Kind.GRASS: 0.03,
	IslandSpot.Kind.ROCK: 0.12,
	IslandSpot.Kind.CLIFF: 0.0,
	IslandSpot.Kind.BOULDER: 0.0,
	IslandSpot.Kind.LANDMARK: 0.3,
	IslandSpot.Kind.PEBBLE: 0.03,
	IslandSpot.Kind.TUFT: 0.03,
	IslandSpot.Kind.PROP: 0.0,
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


## Draws [param spots]. Call once, after adding this node to the tree.
func populate(spots: Array[IslandSpot]) -> void:
	var groups: Dictionary[String, Array] = {}
	for spot: IslandSpot in spots:
		# Props are scenes of their own, stood on the ground by the island.
		if spot.kind == IslandSpot.Kind.PROP:
			continue
		var model: String = _key_for(spot)
		if model == "":
			continue
		# One draw per model and kind: a kind decides how far off it is drawn
		# (the same pebbles are a loose rock and a path's edge, #281).
		var key: String = "%s#%d" % [model, spot.kind]
		if not groups.has(key):
			var fresh: Array[IslandSpot] = []
			groups[key] = fresh
		(groups[key] as Array[IslandSpot]).append(spot)
	for key: String in groups:
		var group: Array[IslandSpot] = groups[key]
		var info: IslandModelStore.Info = _info(key.get_slice("#", 0))
		if info == null:
			continue
		for mesh_index: int in info.meshes.size():
			_instance_group(key, mesh_index, info, group)
		if use_art and key.get_slice("#", 0) == IslandModels.LANDMARK and not info.meshes.is_empty():
			_crown(group, info)


## The model's path, or a stand-in's name; empty for what has no stand-in.
func _key_for(spot: IslandSpot) -> String:
	if use_art:
		return spot.model
	match spot.kind:
		IslandSpot.Kind.CLIFF:
			return "standin_cliff"
		IslandSpot.Kind.BOULDER:
			return "standin_boulder"
		IslandSpot.Kind.TREE, IslandSpot.Kind.SAPLING, IslandSpot.Kind.LANDMARK:
			return "standin_tree"
		IslandSpot.Kind.SHRUB, IslandSpot.Kind.SCRUB:
			return "standin_shrub"
		IslandSpot.Kind.ROCK:
			return "standin_rock"
	return ""


func _instance_group(key: String, mesh_index: int, info: IslandModelStore.Info,
		group: Array[IslandSpot]) -> void:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	# Rock is told the ground's height at its foot, to sink into it (see
	# shaders/island_rock.gdshader).
	var rock: bool = info.fit != Vector3.ZERO
	multi.use_custom_data = rock
	multi.mesh = info.meshes[mesh_index]
	multi.instance_count = group.size()
	for i: int in group.size():
		var placed: Transform3D = transform_for(group[i], info)
		multi.set_instance_transform(i, placed)
		if rock:
			# And the height of its top, for the grass draped over it (#281).
			multi.set_instance_custom_data(i, Color(group[i].ground, (placed * info.box).end.y, 1.0,
					0.0 if group[i].ledge else 1.0))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "%s_%d" % [key.get_slice("#", 0).get_file().get_basename(), mesh_index]
	node.multimesh = multi
	var kind: int = group[0].kind
	if kind == IslandSpot.Kind.GRASS or kind == IslandSpot.Kind.FLOWER:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = SMALL_RANGE
		node.visibility_range_end_margin = 12.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	elif kind == IslandSpot.Kind.PEBBLE or kind == IslandSpot.Kind.TUFT:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = CLUTTER_RANGE
		node.visibility_range_end_margin = 8.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	elif kind == IslandSpot.Kind.SCRUB or kind == IslandSpot.Kind.ROCK:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = SCRUB_RANGE
		node.visibility_range_end_margin = 20.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(node)


## Leafy crowns over the landmark trees' painted canopies (#306, [TreeCrowns]).
func _crown(group: Array[IslandSpot], info: IslandModelStore.Info) -> void:
	var placements: Array[Transform3D] = []
	for spot: IslandSpot in group:
		placements.append(transform_for(spot, info))
	var crowns: MultiMeshInstance3D = TreeCrowns.build(info.meshes[0], placements, LEAF_CARDS)
	if crowns != null:
		add_child(crowns)


## Where one plant goes: turned, leaned, scaled to its height, its lowest
## point on the ground (and a little under).
static func transform_for(spot: IslandSpot, info: IslandModelStore.Info) -> Transform3D:
	if info.fit != Vector3.ZERO:
		var stretch: Vector3 = info.fit / info.box.size * spot.scale3
		var turned: Basis = IslandSpot.piece_turn(spot) * Basis.from_scale(stretch)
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
	var plant_basis: Basis = Basis.from_euler(Vector3(spot.lean.x, spot.yaw, spot.lean.y)) \
			* Basis.from_scale(spot.scale3 * size)
	var sink: float = SINK[spot.kind]
	var origin: Vector3 = spot.position - Vector3(0.0, sink, 0.0)
	origin.y -= info.base * size * spot.scale3.y
	return Transform3D(plant_basis, origin)


func _info(key: String) -> IslandModelStore.Info:
	return IslandModelStore.info(key)
