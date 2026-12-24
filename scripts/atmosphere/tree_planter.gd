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
##
## Under the crowns the ground is shaded (#655): the planter keeps a
## [CanopyShade] map, offers it to the near grass (which thins, shortens and
## cools under it), and lays a moss and leaf-litter tint over the soil with a
## [Decal]. Out in the open nothing changes. See [member shade].

## The group of nodes that can say what hides a line of sight: each has an
## [code]occluders_across(from: Vector3, to: Vector3) -> Array[String][/code]
## (world points), which the sightline check asks (#632).
const OCCLUDER_GROUP: StringName = &"sight_occluders"
## How much of its box a tree's crown fills for sight lines: a crown is rounder
## than the box that holds it.
const CROWN_FILL: float = 0.8
## The physics layer the thick trunks are also on, for [method CameraRig.stop_at_trunks].
const LENS_LAYER: int = 1 << 6
## How wide, from its middle, a trunk must be to fill a picture, in metres.
const THICK: float = 0.3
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
## The layer the trees are drawn on, for a light that should pass them by without a shadow.
@export_flags_3d_render var drawn_on: int = 1:
	set(value):
		drawn_on = value
		_rebuild_later()
@export_group("Canopy shade")
## Whether the crowns shade the ground: the grass changes under them and the
## soil is tinted. Off: the planter publishes nothing.
@export var shade: bool = true:
	set(value):
		shade = value
		_rebuild_later()
## How deep the shade is under a big old tree's crown, 0 to 1 (small trees give
## less).
@export_range(0.0, 1.0, 0.01) var shade_strength: float = 0.9:
	set(value):
		shade_strength = value
		_rebuild_later()
## How wide the shade is, as a multiple of the crown's size.
@export_range(0.3, 2.0, 0.05) var shade_reach: float = 1.0:
	set(value):
		shade_reach = value
		_rebuild_later()
## The size of a pixel of the shade map, in metres.
@export_range(0.25, 4.0, 0.05, "or_greater") var shade_cell: float = 0.5:
	set(value):
		shade_cell = value
		_rebuild_later()
## The soil's tint under shade: how strongly it shows (0 is none, no decal), and
## its two colours, mixed patchily.
@export_range(0.0, 1.0, 0.01) var soil_tint: float = 0.6:
	set(value):
		soil_tint = value
		_rebuild_later()
@export var moss_color: Color = Color(0.2, 0.34, 0.16, 1.0):
	set(value):
		moss_color = value
		_rebuild_later()
@export var litter_color: Color = Color(0.36, 0.25, 0.13, 1.0):
	set(value):
		litter_color = value
		_rebuild_later()

var _kinds: Dictionary[String, Kind] = {}
var _problems: PackedStringArray = PackedStringArray()
var _planted: int = 0
## Every planted tree: its label, where it stands (in this node's space) and its box.
var _trees: Array[Dictionary] = []
var _rebuild_queued: bool = false
var _ground_followed: bool = false
var _shade: CanopyShade = CanopyShade.new()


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


func _exit_tree() -> void:
	# Gone: the grass forgets its shade and grows again.
	_publish_shade(false)


func _notification(what: int) -> void:
	# Trees standing on the ground have to find it again when the planter moves.
	# The shade map is in world space, so a moved planter rebuilds it too.
	if what == NOTIFICATION_TRANSFORM_CHANGED and (_ground_followed or shade):
		_rebuild_later()


## Draws and makes solid every placement, replacing what was there.
func rebuild() -> void:
	_rebuild_queued = false
	Unsaved.clear(self)
	_problems = PackedStringArray()
	_planted = 0
	_trees.clear()
	_shade = CanopyShade.new()
	if not is_inside_tree():
		_publish_shade(false)
		return
	var terrain: Terrain3D = null
	if snap_to_ground:
		terrain = GroundSnap.terrain_in(get_tree())
	_ground_followed = terrain != null
	set_notify_transform(_ground_followed or shade)
	# Placements grouped by square and kind, as transforms in this node's space.
	var groups: Dictionary[Vector2i, Dictionary] = {}
	var solids: Dictionary[Vector2i, Array] = {}
	for index: int in placements.size():
		BuildWatch.breathe()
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
		BuildWatch.breathe()
		_draw_cell(cell, groups[cell])
		if solid_trunks:
			_make_solid_cell(cell, solids[cell])
	_build_shade(terrain)


## How shaded the ground at world ([param ground].x, [param ground].y) is, 0 to 1.
## Zero when [member shade] is off or there are no trees.
func shade_at(ground: Vector2) -> float:
	return _shade.shade_at(ground)


## The world rectangle (x, z) the shade map covers; empty with no shade.
func shade_rect() -> Rect2:
	return _shade.rect


## The shade map itself. Building the wood again makes a new one, so this one
## never changes.
func shade_map() -> CanopyShade:
	return _shade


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


## Where each tree's foot is, in world space: for the understory's rings round
## the trunks (#656).
func trunk_spots() -> PackedVector3Array:
	var spots: PackedVector3Array = PackedVector3Array()
	for tree: Dictionary in _trees:
		var where: Transform3D = tree["where"]
		spots.append(global_transform * where.origin)
	return spots


# Works out each crown's disc on the ground (world x and z), builds the map,
# tells the grass, and lays the soil tint.
func _build_shade(terrain: Terrain3D) -> void:
	var crowns: Array[Dictionary] = []
	if shade and shade_strength > 0.0:
		for tree: Dictionary in _trees:
			var where: Transform3D = tree["where"]
			var box: AABB = tree["box"]
			# The crown's size in the world: the planter's own scale counts too.
			var size: Vector3 = (global_transform.basis * where.basis).get_scale()
			var middle: Vector3 = global_transform * (where * box.get_center())
			var radius: float = 0.5 * maxf(box.size.x * size.x, box.size.z * size.z) \
					* CROWN_FILL * shade_reach
			if radius <= 0.05:
				continue
			# Big old trees shade more deeply than saplings.
			var depth: float = lerpf(0.5, 1.0, smoothstep(1.5, 5.0, radius))
			crowns.append({"at": Vector2(middle.x, middle.z), "radius": radius,
					"strength": shade_strength * depth})
	_shade = CanopyShade.build(crowns, shade_cell)
	_publish_shade(not _shade.is_empty())
	if not _shade.is_empty() and soil_tint > 0.0:
		_lay_soil_tint(terrain)


# Joins or leaves the shade group, and tells the grass either way so it grows again.
func _publish_shade(on: bool) -> void:
	if on:
		add_to_group(CanopyShade.GROUP)
	elif is_in_group(CanopyShade.GROUP):
		remove_from_group(CanopyShade.GROUP)
	if is_inside_tree():
		GrassPath.regrow(self)


# A moss and leaf-litter tint over the soil under the crowns: one Decal over the
# wood's rectangle (so the terrain shader is untouched), clear where there is
# no shade.
func _lay_soil_tint(terrain: Terrain3D) -> void:
	var map: Image = _shade.image()
	var picture: Image = Image.create(map.get_width(), map.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in map.get_height():
		BuildWatch.breathe()
		for x: int in map.get_width():
			var here: float = map.get_pixel(x, y).r
			if here <= 0.0:
				continue
			var at: Vector2 = _shade.rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * _shade.cell
			var patch: float = smoothstep(0.35, 0.65, IslandGrass.noise_at(at * 0.45))
			var colour: Color = moss_color.lerp(litter_color, patch)
			colour.a = here * soil_tint
			picture.set_pixel(x, y, colour)
	var low: float = INF
	var high: float = -INF
	var corners: Array[Vector2] = [_shade.rect.position, _shade.rect.end,
			Vector2(_shade.rect.position.x, _shade.rect.end.y),
			Vector2(_shade.rect.end.x, _shade.rect.position.y), _shade.rect.get_center()]
	for corner: Vector2 in corners:
		var ground: float = global_position.y
		if terrain != null:
			ground = GroundSnap.height_or_sea(terrain, corner.x, corner.y)
		low = minf(low, ground)
		high = maxf(high, ground)
	for tree: Dictionary in _trees:
		var where: Transform3D = tree["where"]
		var world: Vector3 = global_transform * where.origin
		low = minf(low, world.y)
		high = maxf(high, world.y)
	var decal: Decal = Decal.new()
	decal.name = "SoilTint"
	decal.texture_albedo = ImageTexture.create_from_image(picture)
	decal.size = Vector3(_shade.rect.size.x, high - low + 8.0, _shade.rect.size.y)
	decal.cull_mask = 1
	decal.normal_fade = 0.85
	decal.upper_fade = 0.4
	decal.lower_fade = 0.4
	Unsaved.keep_in_world(self, decal)
	var centre: Vector2 = _shade.rect.get_center()
	decal.global_position = Vector3(centre.x, (low + high) * 0.5 + 1.0, centre.y)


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
			drawn.layers = drawn_on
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
	_mark_thick(body)


# The thick ones again, on a layer of their own, for a camera that shouldn't go into them.
# Not the saplings: stopped by one, it rises into its leaves.
func _mark_thick(trunks: StaticBody3D) -> void:
	var thick: StaticBody3D = StaticBody3D.new()
	thick.name = "Thick" + trunks.name
	thick.collision_layer = LENS_LAYER
	thick.collision_mask = 0
	for child: Node in trunks.get_children():
		var trunk: CollisionShape3D = child as CollisionShape3D
		if (trunk.shape as CylinderShape3D).radius >= THICK:
			thick.add_child(trunk.duplicate())
	if thick.get_child_count() == 0:
		thick.free()
		return
	Unsaved.keep(self, thick)

