@tool
class_name TreePlanter
extends Node3D
## Plants a wood from a list (#631): 100 or more of the island's trees (the
## scenes in [code]scenes/props/home/nature/[/code]) from [member placements],
## cheaply. Trees of the same kind in the same square of ground are drawn as
## one [MultiMeshInstance3D] (so a wood costs a few dozen draws, not hundreds),
## each square can disappear beyond [member draw_distance], and every trunk
## keeps a solid column the player can't walk through, like [IslandPiece]'s.
##
## A placement is a [Dictionary]:
## [codeblock]
## {"tree": "common_tree_1", "pos": Vector3(4, 0, -7), "yaw": 130.0, "scale": 1.2}
## [/codeblock]
## [code]tree[/code] is a scene's name in the nature folder (or its full path),
## [code]pos[/code] is in this node's space, [code]yaw[/code] is degrees (0 if
## left out) and [code]scale[/code] is 1 if left out. Where the island has
## terrain and [member snap_to_ground] is on, the tree stands on the ground
## under [code]pos[/code] whatever its y is.
##
## The trees are drawn and made solid when the scene starts and are never
## saved into it. Without the art, plain stand-ins are drawn instead.

## The group of nodes that can say what hides a line of sight: each has an
## [code]occluders_across(from: Vector3, to: Vector3) -> Array[String][/code]
## (world points), which the sightline check asks (#632).
const OCCLUDER_GROUP: StringName = &"sight_occluders"
## How much of its box a tree's crown fills for sight lines: a crown is rounder
## than the box that holds it.
const CROWN_FILL: float = 0.8
## Where the tree scenes are.
const NATURE_FOLDER: String = "res://scenes/props/home/nature/"

## The trees to plant. See the class description for what an entry holds.
@export var placements: Array[Dictionary] = []:
	set(value):
		placements = value
		_rebuild_later()
## Stand each tree on the island's ground.
@export var snap_to_ground: bool = true:
	set(value):
		snap_to_ground = value
		_rebuild_later()
## Trees this far from the camera (metres) are not drawn, in whole squares.
## Zero: always drawn.
@export var draw_distance: float = 0.0:
	set(value):
		draw_distance = value
		_rebuild_later()
## The side of a square of ground drawn as one, in metres. Smaller squares hide
## sooner and more tightly but cost more draws.
@export_range(4.0, 100.0, 1.0) var cell_size: float = 24.0:
	set(value):
		cell_size = value
		_rebuild_later()
## Whether trunks are solid.
@export var solid_trunks: bool = true:
	set(value):
		solid_trunks = value
		_rebuild_later()
## Whether the trees cast shadows.
@export var casts_shadow: bool = true:
	set(value):
		casts_shadow = value
		_rebuild_later()

var _kinds: Dictionary[String, Kind] = {}
var _problems: PackedStringArray = PackedStringArray()
var _planted: int = 0
## Every planted tree: its label, where it stands (in this node's space) and its box.
var _trees: Array[Dictionary] = []
var _rebuild_queued: bool = false
var _ground_followed: bool = false


## What one kind of tree is, read from its scene.
class Kind extends RefCounted:
	var info: IslandModelStore.Info = null
	var fitted: Transform3D = Transform3D.IDENTITY
	var box: AABB = AABB()
	var solid_middle: Vector2 = Vector2.ZERO
	var solid_half: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group(OCCLUDER_GROUP)
	rebuild()


func _notification(what: int) -> void:
	# Trees standing on the ground have to find it again when the planter moves.
	if what == NOTIFICATION_TRANSFORM_CHANGED and _ground_followed:
		_rebuild_later()


## Draws and makes solid every placement, replacing what was there.
func rebuild() -> void:
	_rebuild_queued = false
	Unsaved.clear(self)
	_problems = PackedStringArray()
	_planted = 0
	_trees.clear()
	if not is_inside_tree():
		return
	var terrain: Terrain3D = null
	if snap_to_ground:
		terrain = GroundSnap.terrain_in(get_tree())
	_ground_followed = terrain != null
	set_notify_transform(_ground_followed)
	# Placements grouped by square and kind, as transforms in this node's space.
	var groups: Dictionary[Vector2i, Dictionary] = {}
	var solids: Dictionary[Vector2i, Array] = {}
	for index: int in placements.size():
		var placed: Dictionary = placements[index]
		var kind: Kind = _kind_of(str(placed.get("tree", "")))
		if kind == null:
			_problems.append(("placement %d: '%s' can't be planted (not a tree in the nature "
					+ "folder; rocks, cliffs and the landmark tree are placed as pieces)") % [
					index, str(placed.get("tree", ""))])
			continue
		var at: Vector3 = placed.get("pos", Vector3.ZERO)
		if terrain != null:
			var world: Vector3 = global_transform * at
			at.y = to_local(Vector3(world.x,
					GroundSnap.height_or_sea(terrain, world.x, world.z), world.z)).y
		var yaw: float = placed.get("yaw", 0.0)
		var size: float = placed.get("scale", 1.0)
		var turned: Basis = Basis(Vector3.UP, deg_to_rad(yaw)) \
				* Basis.from_scale(Vector3.ONE * size)
		var where: Transform3D = Transform3D(turned, at)
		var cell: Vector2i = Vector2i(floori(at.x / cell_size), floori(at.z / cell_size))
		var key: String = str(placed.get("tree", ""))
		var by_kind: Dictionary = groups.get(cell, {})
		var list: Array = by_kind.get(key, [])
		list.append(where)
		by_kind[key] = list
		groups[cell] = by_kind
		var in_cell: Array = solids.get(cell, [])
		in_cell.append([kind, where])
		solids[cell] = in_cell
		_trees.append({"label": "%s/%s#%d" % [name, key.get_file().get_basename(), index],
				"where": where, "box": kind.box})
		_planted += 1
	for cell: Vector2i in groups:
		_draw_cell(cell, groups[cell])
		if solid_trunks:
			_make_solid_cell(cell, solids[cell])


## How many trees were planted by the last build.
func planted_count() -> int:
	return _planted


## What was wrong with the placements at the last build, one line each (an
## unknown tree name). Empty when all was well.
func problems() -> PackedStringArray:
	return _problems


## How many [MultiMeshInstance3D]s draw the trees: the cost of the wood.
func draw_count() -> int:
	var count: int = 0
	for child: Node in get_children(true):
		if child is MultiMeshInstance3D and child.has_meta(Unsaved.DRAWN):
			count += 1
	return count


## The trees whose crowns the line from [param from] to [param to] (world
## points) passes through, nearest [param from] first, each as
## [code]"Wood/common_tree_1#17"[/code] (the planter's name, the tree, its
## place in [member placements]). Crowns are taken as ellipsoids filling
## [constant CROWN_FILL] of the tree's box, so this is a close estimate and not
## a picture.
func occluders_across(from: Vector3, to: Vector3) -> Array[String]:
	var found: Array[Dictionary] = []
	var start: Vector3 = to_local(from)
	var end: Vector3 = to_local(to)
	for tree: Dictionary in _trees:
		var where: Transform3D = tree["where"]
		var box: AABB = tree["box"]
		var inverse: Transform3D = where.affine_inverse()
		var half: Vector3 = box.size * 0.5 * CROWN_FILL
		if half.x <= 0.0 or half.y <= 0.0 or half.z <= 0.0:
			continue
		var a: Vector3 = (inverse * start - box.get_center()) / half
		var b: Vector3 = (inverse * end - box.get_center()) / half
		if _segment_in_unit_sphere(a, b):
			found.append({"label": tree["label"], "gap": start.distance_to(where.origin)})
	found.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			var near: float = x["gap"]
			var far: float = y["gap"]
			return near < far)
	var names: Array[String] = []
	for one: Dictionary in found:
		names.append(str(one["label"]))
	return names


## The scene a tree name stands for, or an empty string if there is none.
static func scene_path(tree: String) -> String:
	var path: String = tree if tree.begins_with("res://") \
			else NATURE_FOLDER + tree + ".tscn"
	return path if ResourceLoader.exists(path) else ""


# Whether the segment from a to b passes through the sphere of radius 1 at the origin.
static func _segment_in_unit_sphere(a: Vector3, b: Vector3) -> bool:
	var along: Vector3 = b - a
	var length_squared: float = along.length_squared()
	var t: float = 0.0 if length_squared <= 0.0 else clampf(-a.dot(along) / length_squared,
			0.0, 1.0)
	return (a + along * t).length_squared() <= 1.0


func _rebuild_later() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	rebuild.call_deferred()


func _kind_of(tree: String) -> Kind:
	if _kinds.has(tree):
		return _kinds[tree]
	var made: Kind = _read_kind(tree)
	_kinds[tree] = made
	return made


# Reads a tree's model, size and solid column from its scene, without adding
# the scene to the world. Rocks and cliffs (which stretch to fit and tell their
# shader where the ground is) and the landmark tree are left to IslandPiece.
func _read_kind(tree: String) -> Kind:
	var path: String = scene_path(tree)
	if path.is_empty():
		return null
	var root: Node = (load(path) as PackedScene).instantiate()
	var piece: IslandPiece = root as IslandPiece
	if piece == null:
		root.free()
		return null
	var model: String = piece.model
	var stand_in: String = piece.stand_in
	var box: AABB = piece.model_box
	var kind: Kind = Kind.new()
	kind.box = box
	kind.solid_middle = piece.solid_middle
	kind.solid_half = Vector2.ZERO if piece.walk_through else piece.solid_half
	root.free()
	var art: bool = IslandModelStore.has_art and not model.is_empty() \
			and ResourceLoader.exists(model)
	kind.info = IslandModelStore.info(model if art else stand_in)
	# The landmark tree draws its leaves as cards its IslandPiece makes (a planted
	# one would be a bare trunk), so it is placed as a piece, not planted.
	if kind.info == null or kind.info.fit != Vector3.ZERO or model == IslandModels.LANDMARK:
		return null
	kind.fitted = Transform3D.IDENTITY if art \
			else IslandPiece.stand_in_fit(kind.info, stand_in, box)
	return kind


func _draw_cell(cell: Vector2i, by_kind: Dictionary) -> void:
	for key: String in by_kind:
		var kind: Kind = _kinds[key]
		var list: Array = by_kind[key]
		for mesh: Mesh in kind.info.meshes:
			var multi: MultiMesh = MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = mesh
			multi.instance_count = list.size()
			for i: int in list.size():
				var where: Transform3D = list[i]
				multi.set_instance_transform(i, where * kind.fitted)
			var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
			drawn.name = "Trees_%d_%d" % [cell.x, cell.y]
			drawn.multimesh = multi
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if draw_distance > 0.0:
				drawn.visibility_range_end = draw_distance
				drawn.visibility_range_end_margin = draw_distance * 0.1
				drawn.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			Unsaved.keep(self, drawn)


# One body for a square's trunks: a short upright cylinder for each, as wide as
# the tree's own solid column.
func _make_solid_cell(cell: Vector2i, entries: Array) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Trunks_%d_%d" % [cell.x, cell.y]
	body.collision_layer = IslandPiece.SOLID_LAYER
	body.collision_mask = 0
	for entry: Array in entries:
		var kind: Kind = entry[0]
		var where: Transform3D = entry[1]
		if kind.solid_half.x <= 0.0 or kind.solid_half.y <= 0.0:
			continue
		var scale: float = where.basis.get_scale().x
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = maxf(kind.solid_half.x, kind.solid_half.y) * scale
		shape.height = kind.box.size.y * scale
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = shape
		var middle: Vector3 = where.basis * Vector3(kind.solid_middle.x,
				kind.box.get_center().y, kind.solid_middle.y)
		collider.transform = Transform3D(Basis.IDENTITY, where.origin + middle)
		body.add_child(collider)
	if body.get_child_count() == 0:
		body.free()
		return
	Unsaved.keep(self, body)
