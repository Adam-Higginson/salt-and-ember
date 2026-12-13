extends RefCounted
## Resolve a footprint from the supporting floor, not a map of world positions.
## Authored bodies can set String metadata "step_surface" on themselves or a parent.

# Terrain3D drops the texture resources on a headless server, but retains
# the control map. These slots belong only to this shared palette.
const HOME_PALETTE: String = "res://data/terrain/home_island/assets.tres"
const HOME: Array[StringName] = [
	&"grass", &"stone", &"wet_rock", &"shingle", &"stone", &"earth", &"wet_rock", &"grass"
]
const KINDS: Array[StringName] = [
	&"earth", &"grass", &"stone", &"shingle", &"wood", &"water", &"wet_rock", &"sand"
]


static func at(player: Player3D, point: Vector3) -> StringName:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * 0.34, point - Vector3.UP * 0.48,
			player.collision_mask, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	var body: Object = hit.get("collider")
	var floor_node: Node = body as Node
	var node: Node = floor_node
	while node != null:
		if node.has_meta(&"step_surface"):
			var tag: StringName = StringName(str(node.get_meta(&"step_surface")))
			if tag in KINDS:
				return tag
		if node is Ship:
			return &"wood"
		if node is IslandGround:
			return _beach(node as IslandGround, point)
		node = node.get_parent()
	if is_instance_valid(player.shore) and player.shore.in_shallows(point):
		return &"water"
	# Material patches over a shared collision plane, e.g. arena clearings.
	for patch: Node in player.get_tree().get_nodes_in_group(&"grass_floor"):
		var mesh: MeshInstance3D = patch as MeshInstance3D
		if mesh != null and mesh.is_visible_in_tree() \
				and mesh.get_aabb().grow(0.025).has_point(mesh.to_local(point)):
			return &"grass"
	if floor_node != null and floor_node.is_in_group(&"sand_floor"):
		return &"sand"
	var terrain: Terrain3D = body as Terrain3D
	if terrain == null and is_instance_valid(player.shore):
		terrain = player.shore.terrain
	if terrain == null and floor_node == null:
		terrain = player.get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) as Terrain3D
	if terrain != null and terrain.data != null and terrain.assets != null:
		for path: Node in player.get_tree().get_nodes_in_group(IslandPath.GROUP):
			var stones: PathStones = path.get_node_or_null("PathStones") as PathStones
			if stones != null and _on_stone(stones, point):
				return &"stone"
		var layers: Vector3 = terrain.data.get_texture_id(point)
		if layers.is_finite():
			var id: int = int(layers.y if layers.z >= 0.5 else layers.x)
			var textures: Array = terrain.assets.get_texture_list()
			if id >= 0 and id < textures.size():
				var texture: Terrain3DTextureAsset = textures[id]
				if texture != null:
					return painted(texture.name)
			if terrain.assets.resource_path == HOME_PALETTE and id >= 0 and id < HOME.size():
				return HOME[id]
	return &"earth"


static func painted(texture: String) -> StringName:
	match texture.to_lower():
		"grass", "meadow":
			return &"grass"
		"grey-violet rock", "rock", "flagstones", "stone":
			return &"stone"
		"wet rock", "stream bed":
			return &"wet_rock"
		"shingle", "gravel":
			return &"shingle"
		"sand":
			return &"sand"
		"water":
			return &"water"
		"wood":
			return &"wood"
	return &"earth"


static func _beach(ground: IslandGround, point: Vector3) -> StringName:
	# Match the height bands in island_sand, ignoring the small noise at the edges.
	for child: Node in ground.get_parent().get_children():
		var shore: Shore = child as Shore
		if shore != null and shore.ground == ground:
			if point.y < shore.water_level(Time.get_ticks_msec() * 0.001):
				return &"water"
			break
	if point.y >= 2.3:
		return &"grass"
	return &"earth" if point.y >= 1.5 else &"sand"


static func _on_stone(stones: PathStones, point: Vector3) -> bool:
	for kind: String in ["Steps", "SteppingStones"]:
		var spots: Array = stones.placed.get(kind, [])
		for spot: Transform3D in spots:
			if point.distance_squared_to(spot.origin) > 2.25:
				continue
			var local: Vector3 = spot.affine_inverse() * point
			if absf(local.x) <= 0.5 and absf(local.z) <= 0.5:
				return true
	return false
