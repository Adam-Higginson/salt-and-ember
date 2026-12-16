class_name PropEdits
extends RefCounted
## Props moved while the game runs (#602): found by where they are in the
## picture, moved as their scene file would place them, so what is seen is what
## a save and a restart would show. Nothing is written to any file here.

## Anything longer than this is scenery (sea, ground, a whole island), not
## something to pick up and put somewhere else.
const TOO_BIG: float = 15.0
## How many things are named at one spot, nearest first.
const MOST_HITS: int = 4
## What a clip can key that would put a node somewhere else again.
const PLACING: Array[String] = ["position", "rotation", "rotation_degrees", "quaternion", "basis",
		"transform", "scale", "global_position", "global_rotation", "global_rotation_degrees",
		"global_basis", "global_transform"]

# What has been moved, by scene file and path within it: its transform in the
# file, the one wanted, and what to call it.
var _moved: Dictionary[String, Dictionary] = {}
# The scene they were moved in: another one reads them afresh.
var _in: Node = null


## What is drawn at [param fraction] of [param camera]'s picture (0 to 1, from
## its top left): for each thing, nearest first, the outermost node of [param
## scene] that could be moved ([code]node[/code]) and any parts of it that could
## be moved on their own ([code]or[/code]).
func at(scene: Node, camera: Camera3D, fraction: Vector2) -> Array[Dictionary]:
	var point: Vector2 = fraction * camera.get_viewport().get_visible_rect().size
	var from: Vector3 = camera.project_ray_origin(point)
	var along: Vector3 = camera.project_ray_normal(point)
	var found: Array[Dictionary] = []
	for node: Node in scene.find_children("*", "GeometryInstance3D", true, false):
		var seen: GeometryInstance3D = node as GeometryInstance3D
		# Grass, spray and the like are many things in one box.
		if seen is GPUParticles3D or seen is CPUParticles3D or seen is MultiMeshInstance3D \
				or not seen.is_visible_in_tree():
			continue
		# Another viewport is another world (a stage, open or not).
		if seen.get_viewport() != camera.get_viewport():
			continue
		var box: AABB = seen.get_aabb()
		var world: AABB = seen.global_transform * box
		if world.get_longest_axis_size() > TOO_BIG or world.has_point(from):
			continue
		var back: Transform3D = seen.global_transform.affine_inverse()
		var met: Variant = box.intersects_ray(back * from, back.basis * along)
		if met == null:
			continue
		var local: Vector3 = met
		found.append({"distance": from.distance_to(seen.global_transform * local), "node": seen})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["distance"] < b["distance"])
	var hits: Array[Dictionary] = []
	var named: Array[String] = []
	for hit: Dictionary in found:
		var seen: GeometryInstance3D = hit["node"]
		var chain: Array[String] = _movable(scene, seen)
		if chain.is_empty() or named.has(chain.back()):
			continue
		var whole: String = chain.pop_back()
		named.append(whole)
		var distance: float = hit["distance"]
		var said: Dictionary = {"distance": snappedf(distance, 0.1), "node": whole}
		if not chain.is_empty():
			said["or"] = chain
		hits.append(said)
		if hits.size() == MOST_HITS:
			break
	return hits


## Moves the node at [code]node[/code] in [param values], a path from
## [param scene]: [code]by[/code] or [code]position[/code] (as its file places
## it), [code]turn[/code] in degrees about the upright, [code]scale[/code] as a
## factor, or [code]reset[/code]. With none of them it only says where it is.
## Every copy of the scene that holds it moves, as they would once saved.
## Refused: a node any clip keys the place of, and one that isn't where its file
## has it (a script or a scene around it places it). A save wouldn't show for
## either. A script that only moves it later can't be told from here.
func move(scene: Node, values: Dictionary) -> Dictionary:
	_look_at(scene)
	var path: String = str(values.get("node", ""))
	var node: Node3D = scene.get_node_or_null(NodePath(path)) as Node3D
	if node == null:
		return {"error": "There's no node at '%s' here." % path}
	if not _written(node) or node == node.owner:
		return {"error": "%s was made in code, or is a scene's own root: a move couldn't be saved."
				% path}
	if node is Camera3D:
		return {"error": "%s is a camera: use 'camera', which takes its clips along." % path}
	var clip: String = _clip_moving(scene, node)
	if not clip.is_empty():
		return {"error": "%s is moved by the clip '%s', which would undo a save." % [path, clip]}
	var file: String = node.owner.scene_file_path
	var inside: NodePath = node.owner.get_path_to(node)
	var key: String = "%s:%s" % [file, inside]
	var record: Dictionary = _moved.get(key, {})
	if record.is_empty():
		var found: Variant = authored(file, inside)
		if found == null:
			return {"error": "%s isn't in %s as it is now: restart." % [path, file.get_file()]}
		var held: Transform3D = found
		record = {"was": held, "becomes": held, "name": path, "file": file, "inside": inside}
	var before: Transform3D = record["becomes"]
	# Every time: another copy of it may stand elsewhere, or a script may have moved it since.
	if not _stands_at(node, before):
		return {"error": ("%s isn't where %s has it: something in the game places it, or the "
				+ "file has changed since (restart).") % [path, file.get_file()]}
	var next: Transform3D = before
	if str(values.get("reset", false)) == "true":
		next = record["was"]
	if values.has("position"):
		next.origin = _vector(values["position"], next.origin)
	if values.has("by"):
		next.origin += _vector(values["by"], Vector3.ZERO)
	if values.has("turn"):
		next.basis = Basis(Vector3.UP, deg_to_rad(str(values["turn"]).to_float())) * next.basis
	if values.has("scale"):
		var factor: float = clampf(str(values["scale"]).to_float(), 0.01, 100.0)
		next.basis = next.basis.scaled_local(Vector3.ONE * factor)
	# A copy something else has put elsewhere would stay there once saved.
	var copies: Array[Node3D] = []
	for copy: Node3D in _copies(scene, file, inside):
		if not _stands_at(copy, before):
			continue
		var moving: String = _clip_moving(scene, copy)
		if not moving.is_empty():
			return {"error": "%s is used again where the clip '%s' moves it: a save would change that."
					% [path, moving]}
		copies.append(copy)
	if next != before:
		record["becomes"] = next
		_moved[key] = record
		for copy: Node3D in copies:
			_place(scene, copy, next)
	var was: Transform3D = record["was"]
	var world: Vector3 = node.global_position
	var answer: Dictionary = {"node": path, "file": file, "inside": str(inside),
			"position": [next.origin.x, next.origin.y, next.origin.z],
			# Where it is standing now, for comparing with another run.
			"world": [snappedf(world.x, 0.001), snappedf(world.y, 0.001), snappedf(world.z, 0.001)],
			"size": next.basis.get_scale().x, "places": copies.size(),
			"snapped": _snapper(node) != null, "edited": not next.is_equal_approx(was),
			"was": var_to_str(was), "becomes": var_to_str(next)}
	return answer


## The nodes moved from where their files have them.
func edited() -> PackedStringArray:
	var names: PackedStringArray = []
	if not is_instance_valid(_in) or not _in.is_inside_tree():
		return names
	for record: Dictionary in _moved.values():
		var was: Transform3D = record["was"]
		var becomes: Transform3D = record["becomes"]
		if not was.is_equal_approx(becomes):
			names.append(str(record["name"]))
	return names


## The files hold what was moved in [param file] at [param inside] now.
func keep(file: String, inside: String) -> void:
	_moved.erase("%s:%s" % [file, inside])


func _look_at(scene: Node) -> void:
	if _in != scene:
		_moved.clear()
		_in = scene


# The nodes from what is seen outwards that a scene file places, as far as they
# are still small enough to be one thing.
func _movable(scene: Node, seen: Node) -> Array[String]:
	var chain: Array[String] = []
	var node: Node = seen
	while node != null and node != scene:
		var three: Node3D = node as Node3D
		if three != null and _written(three) and three != three.owner:
			if _size(three) > TOO_BIG:
				break
			chain.append(str(scene.get_path_to(three)))
		node = node.get_parent()
	return chain


# Whether a .tscn holds the line that places it: not what code made, and not the
# insides of a model file.
static func _written(node: Node) -> bool:
	return node.owner != null and node.owner.scene_file_path.ends_with(".tscn")


static func _size(node: Node3D) -> float:
	var all: AABB = AABB()
	var first: bool = true
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for found: Node in meshes:
		var mesh: MeshInstance3D = found as MeshInstance3D
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		all = box if first else all.merge(box)
		first = false
	return all.get_longest_axis_size()


## Where [param file] itself has the node at [param inside], with whatever it
## inherits: loaded afresh and never run. Null if it has no such node.
static func authored(file: String, inside: NodePath) -> Variant:
	var packed: PackedScene = ResourceLoader.load(file, "PackedScene",
			ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	var node: Node3D = root.get_node_or_null(inside) as Node3D
	var held: Variant = null
	if node != null:
		held = node.transform
	root.free()
	return held


# The name of a clip that keys where [param node] is, or nothing.
static func _clip_moving(scene: Node, node: Node) -> String:
	for found: Node in scene.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = found as AnimationPlayer
		var base: Node = player.get_node_or_null(player.root_node)
		if base == null:
			continue
		for clip_name: StringName in player.get_animation_list():
			var clip: Animation = player.get_animation(clip_name)
			for track: int in clip.get_track_count():
				var path: NodePath = clip.track_get_path(track)
				if base.get_node_or_null(NodePath(path.get_concatenated_names())) != node:
					continue
				var kind: Animation.TrackType = clip.track_get_type(track)
				if kind in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D,
						Animation.TYPE_SCALE_3D] \
						or PLACING.has(path.get_concatenated_subnames().get_slice(":", 0)):
					return str(clip_name)
	return ""


# Whether [param node] is where [param where] would put it. One dropped to the
# ground has its own height (and lean).
static func _stands_at(node: Node3D, where: Transform3D) -> bool:
	if _snapper(node) == null:
		return node.transform.is_equal_approx(where)
	return Vector2(node.position.x, node.position.z).is_equal_approx(
			Vector2(where.origin.x, where.origin.z))


# Every copy in [param scene] of the node at [param inside] of [param file].
static func _copies(scene: Node, file: String, inside: NodePath) -> Array[Node3D]:
	# A scene's own root needn't be anywhere itself.
	var roots: Array[Node] = scene.find_children("*", "Node", true, false)
	roots.append(scene)
	var copies: Array[Node3D] = []
	for root: Node in roots:
		if root.scene_file_path != file:
			continue
		var copy: Node3D = root.get_node_or_null(inside) as Node3D
		if copy != null:
			copies.append(copy)
	return copies


static func _snapper(node: Node3D) -> GroundSnap:
	for child: Node in node.get_children():
		if child is GroundSnap:
			return child as GroundSnap
	return null


# As loading the scene would: the file's place, then everything dropped to the
# ground around it drops again, from where each was before dropping.
func _place(scene: Node, node: Node3D, where: Transform3D) -> void:
	node.transform = where
	# The outermost thing round it that is dropped: what's inside decides how far.
	var top: Node3D = node
	var above: Node = node.get_parent()
	while above != null and above != scene:
		if above is Node3D and _snapper(above as Node3D) != null:
			top = above as Node3D
		above = above.get_parent()
	var inside: Array[Node] = top.find_children("*", "Node", true, false)
	# The deepest first, as they are ready first.
	inside.reverse()
	var snappers: Array[GroundSnap] = []
	for found: Node in inside:
		if found is GroundSnap:
			snappers.append(found as GroundSnap)
	for snapper: GroundSnap in snappers:
		if snapper.get_parent() != node:
			_undrop(snapper.get_parent() as Node3D)
	for snapper: GroundSnap in snappers:
		snapper.snap()
	node.reset_physics_interpolation()


# Puts a dropped prop back where it is wanted, before dropping.
func _undrop(prop: Node3D) -> void:
	if prop == null or prop.owner == null:
		return
	var file: String = prop.owner.scene_file_path
	var inside: NodePath = prop.owner.get_path_to(prop)
	var record: Dictionary = _moved.get("%s:%s" % [file, inside], {})
	var wanted: Variant = record.get("becomes", null) if not record.is_empty() \
			else authored(file, inside)
	if wanted != null:
		var held: Transform3D = wanted
		prop.transform = held


static func _vector(value: Variant, otherwise: Vector3) -> Vector3:
	if value is Array:
		var parts: Array = value
		if parts.size() == 3:
			return Vector3(str(parts[0]).to_float(), str(parts[1]).to_float(),
					str(parts[2]).to_float())
	return otherwise
