@tool
class_name UnderstoryPlanter
extends Node3D
## Scatters a wood's understory and deadwood by rules (#656): ferns, bushes,
## fungi, stumps and fallen logs, so a builder writes a few rules and places a
## handful of hero pieces by hand instead of hundreds of props.
##
## It covers a rectangle ([member area], centred on the node and turned with
## it). Each entry of [member rules] is a [Dictionary]:
## [codeblock]
## {"model": "res://assets/third_party/quaternius_stylized_nature/glTF/Fern_1.gltf",
##  "stand_in": "standin_shrub", "density": 6.0, "cluster": Vector2i(2, 5),
##  "radius": 1.2, "height": Vector2(0.4, 0.8), "likes": "shade", "solid": false}
## [/codeblock]
## [code]model[/code] is a model's path (write it out in full so the build finds
## it); [code]stand_in[/code] (default [code]standin_shrub[/code]) is the plain
## shape drawn when the art isn't there. [code]density[/code] is pieces per 100
## square metres where it is allowed to grow; [code]cluster[/code] the fewest and
## most pieces in a clump and [code]radius[/code] how far they spread from its
## middle; [code]height[/code] the shortest and tallest, in metres. [code]likes[/code]:
## [code]"any"[/code], [code]"shade"[/code] (in step with the canopy shade, #655),
## [code]"open"[/code] (where there is none) or [code]"trunks"[/code] (rings round
## the foot of the trees). [code]solid[/code] gives each piece a box collider the
## player can't walk through (a log, a stump).
##
## Nothing lands on a [GrassPath], in a [GrassClearing] or in [member exclusions].
## The same [member seed_value] gives the same wood. [member heroes] places pieces
## by hand: [code]{"model": ..., "pos": Vector3, "yaw": 20.0, "height": 0.9,
## "solid": true}[/code]. On a hillside a piece can also have a [code]"slope"[/code] (a
## [Vector2]: how far the ground rises over a metre of world x and of z), which lays its foot
## along the ground with its stems still upright, and a [code]"sink"[/code] in metres.
## Pieces are drawn as a few [MultiMeshInstance3D]s per
## kind and square, and are never saved into the scene.
##
## What the shade and the trees are is found when it builds, so it builds on the
## scene's first idle frame (when its sibling planters are ready). After moving
## a path or clearing, call [method rebuild].

## The most pieces one build makes, so a bad rule can't freeze the editor.
const MAX_PIECES: int = 4000
## How many places a clump tries before giving up (a rule asking for shade where
## there is none).
const TRIES: int = 30
## How much of a model's box a solid piece's collider fills.
const SOLID_FILL: float = 0.8
## Below this the ground counts as clear of a path or clearing's reach.
const KEEP_OFF: float = 0.05

## The rules. See the class description.
@export var rules: Array[Dictionary] = []:
	set(value):
		rules = value
		_rebuild_later()
## Pieces placed by hand.
@export var heroes: Array[Dictionary] = []:
	set(value):
		heroes = value
		_rebuild_later()
## The size (x, z) of the rectangle the rules cover, in metres.
@export var area: Vector2 = Vector2(30.0, 30.0):
	set(value):
		area = value
		_rebuild_later()
## Rectangles (x, z in this node's space) to keep clear.
@export var exclusions: Array[Rect2] = []:
	set(value):
		exclusions = value
		_rebuild_later()
## Where the scatter is the same from run to run.
@export var seed_value: int = 656:
	set(value):
		seed_value = value
		_rebuild_later()
## Stand each piece on the island's ground, where there is some.
@export var snap_to_ground: bool = true:
	set(value):
		snap_to_ground = value
		_rebuild_later()
## Pieces this far from the camera (metres) are not drawn, in whole squares.
## Zero: always drawn.
@export var draw_distance: float = 0.0:
	set(value):
		draw_distance = value
		_rebuild_later()
## The side of a square drawn as one, in metres.
@export_range(4.0, 100.0, 1.0) var cell_size: float = 24.0:
	set(value):
		cell_size = value
		_rebuild_later()

var _placed: Array[Dictionary] = []
var _problems: PackedStringArray = PackedStringArray()
var _rebuild_queued: bool = false


func _ready() -> void:
	# Siblings (the trees) are ready by the first idle frame.
	set_notify_transform(true)
	_rebuild_later()


func _notification(what: int) -> void:
	# Ground heights and what is kept clear are worked out in the world, so a
	# moved planter places everything again.
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_rebuild_later()


## Places and draws everything again, replacing what was there.
func rebuild() -> void:
	_rebuild_queued = false
	Unsaved.clear(self)
	_placed.clear()
	_problems = PackedStringArray()
	if not is_inside_tree():
		return
	var terrain: Terrain3D = null
	if snap_to_ground:
		terrain = GroundSnap.terrain_in(get_tree())
	var context: Dictionary = _context()
	for index: int in rules.size():
		_scatter(index, rules[index], terrain, context)
	for index: int in heroes.size():
		_place_hero(index, heroes[index], terrain)
	_draw_all()


## Every piece of the last build: [code]rule[/code] (the rule's place, -1 for a
## hero), [code]model[/code], [code]pos[/code] (world), [code]height[/code] and
## [code]solid[/code].
func placed() -> Array[Dictionary]:
	return _placed


## What was wrong at the last build, one line each. Empty when all was well.
func problems() -> PackedStringArray:
	return _problems


## How many [MultiMeshInstance3D]s draw the understory.
func draw_count() -> int:
	var count: int = 0
	for child: Node in get_children(true):
		if child is MultiMeshInstance3D and child.has_meta(Unsaved.DRAWN):
			count += 1
	return count


## Whether the ground at world ([param at].x, [param at].y) is somewhere nothing
## may be put: on a path, in a clearing or in an exclusion.
func is_kept_clear(at: Vector2) -> bool:
	return _is_kept(at, _kept_clear())


## Lays a piece's foot along ground that rises by [param slope] over a metre of x and of z, and
## leaves what stands up from it standing up.
static func laid_along(slope: Vector2) -> Basis:
	return Basis(Vector3(1.0, slope.x, 0.0), Vector3.UP, Vector3(0.0, slope.y, 1.0))


# The paths and clearings as they lie now, each with the rectangle it stays in.
# Found once a build: a wood asks about thousands of places, and copying every
# clearing's outline out of its node for each took most of a second (#964).
func _kept_clear() -> Dictionary[RefCounted, Rect2]:
	var found: Dictionary[RefCounted, Rect2] = {}
	for node: Node in get_tree().get_nodes_in_group(GrassPath.GROUP):
		if node is GrassPath:
			var ribbon: GrassPath.Ribbon = (node as GrassPath).ribbon()
			found[ribbon] = ribbon.bounds()
		elif node is GrassClearing:
			var footprint: GrassClearing.Footprint = (node as GrassClearing).copied()
			found[footprint] = footprint.bounds()
	return found


func _is_kept(at: Vector2, kept: Dictionary[RefCounted, Rect2]) -> bool:
	for shape: RefCounted in kept:
		if not kept[shape].has_point(at):
			continue
		var weight: float = (shape as GrassPath.Ribbon).weight_at(at) if shape is GrassPath.Ribbon \
				else (shape as GrassClearing.Footprint).weight_at(at)
		if weight > KEEP_OFF:
			return true
	var local: Vector3 = to_local(Vector3(at.x, global_position.y, at.y))
	for box: Rect2 in exclusions:
		if box.has_point(Vector2(local.x, local.z)):
			return true
	return false


func _rebuild_later() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	rebuild.call_deferred()


# What the rules look things up in: the shade sources and the trees' feet.
func _context() -> Dictionary:
	var shades: Array[Node] = []
	var trunks: PackedVector3Array = PackedVector3Array()
	for node: Node in get_tree().get_nodes_in_group(CanopyShade.GROUP):
		shades.append(node)
	# Trees count whether or not they cast shade.
	for node: Node in get_tree().get_nodes_in_group(TreePlanter.OCCLUDER_GROUP):
		if node.has_method(&"trunk_spots"):
			var spots: PackedVector3Array = node.call(&"trunk_spots")
			trunks.append_array(spots)
	return {"shades": shades, "trunks": trunks, "kept": _kept_clear()}


func _shade_at(at: Vector2, context: Dictionary) -> float:
	var shades: Array = context["shades"]
	var deepest: float = 0.0
	for source: Node in shades:
		if is_instance_valid(source):
			var here: float = source.call(&"shade_at", at)
			deepest = maxf(deepest, here)
	return deepest


func _scatter(index: int, rule: Dictionary, terrain: Terrain3D, context: Dictionary) -> void:
	var model: String = str(rule.get("model", ""))
	if model.is_empty():
		_problems.append("rule %d has no model" % index)
		return
	var density: float = rule.get("density", 1.0)
	var cluster: Vector2i = rule.get("cluster", Vector2i(1, 1))
	var spread: float = rule.get("radius", 1.0)
	var height: Vector2 = rule.get("height", Vector2(0.4, 0.8))
	var likes: String = str(rule.get("likes", "any"))
	var solid: bool = rule.get("solid", false)
	var fewest: int = maxi(1, mini(cluster.x, cluster.y))
	var most: int = maxi(fewest, maxi(cluster.x, cluster.y))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + index
	var clumps: float = area.x * area.y / 100.0 * density / (0.5 * (fewest + most))
	var count: int = floori(clumps) + (1 if rng.randf() < clumps - floorf(clumps) else 0)
	var trunks: PackedVector3Array = context["trunks"]
	var kept: Dictionary[RefCounted, Rect2] = context["kept"]
	if likes == "trunks" and trunks.is_empty():
		# No trees to stand round: nothing, not a scatter over the whole area.
		return
	for _clump: int in count:
		BuildWatch.breathe()
		if _placed.size() >= MAX_PIECES:
			return
		var middle: Vector2 = Vector2.ZERO
		var found: bool = false
		for _try: int in TRIES:
			var candidate: Vector2 = _world_xz(Vector3(
					rng.randf_range(-0.5, 0.5) * area.x, 0.0, rng.randf_range(-0.5, 0.5) * area.y))
			if likes == "trunks" and trunks.size() > 0:
				var foot: Vector3 = trunks[rng.randi() % trunks.size()]
				var turn: float = rng.randf() * TAU
				var out: float = rng.randf_range(0.8, 2.6)
				candidate = Vector2(foot.x + cos(turn) * out, foot.z + sin(turn) * out)
				if not _in_area(candidate):
					continue
			if _is_kept(candidate, kept):
				continue
			var shade: float = _shade_at(candidate, context)
			var chance: float = 1.0
			if likes == "shade":
				chance = shade
			elif likes == "open":
				chance = 1.0 - shade
			if rng.randf() < chance:
				middle = candidate
				found = true
				break
		if not found:
			continue
		var members: int = rng.randi_range(fewest, most)
		for _member: int in members:
			var turn: float = rng.randf() * TAU
			var out: float = sqrt(rng.randf()) * spread
			var at: Vector2 = middle + Vector2(cos(turn), sin(turn)) * out
			var size: float = rng.randf_range(minf(height.x, height.y), maxf(height.x, height.y))
			var yaw: float = rng.randf() * TAU
			if not _in_area(at) or _is_kept(at, kept) or _placed.size() >= MAX_PIECES:
				continue
			_add(index, model, str(rule.get("stand_in", "standin_shrub")), at, size, yaw,
					solid, terrain, global_position.y)


func _place_hero(index: int, hero: Dictionary, terrain: Terrain3D) -> void:
	var model: String = str(hero.get("model", ""))
	if model.is_empty():
		_problems.append("hero %d has no model" % index)
		return
	var pos: Vector3 = hero.get("pos", Vector3.ZERO)
	var at: Vector3 = global_transform * pos
	var height: float = hero.get("height", 0.6)
	var yaw: float = hero.get("yaw", 0.0)
	var solid: bool = hero.get("solid", false)
	_add(-1, model, str(hero.get("stand_in", "standin_shrub")), Vector2(at.x, at.z),
			height, deg_to_rad(yaw), solid, terrain, at.y)
	var sink: float = hero.get("sink", 0.0)
	var stands: Vector3 = _placed[-1]["pos"]
	_placed[-1]["pos"] = stands + Vector3.DOWN * sink
	_placed[-1]["slope"] = hero.get("slope", Vector2.ZERO)


func _add(rule: int, model: String, stand_in: String, at: Vector2, height: float, yaw: float,
		solid: bool, terrain: Terrain3D, elevation: float) -> void:
	var ground: float = elevation
	if terrain != null:
		ground = GroundSnap.height_or_sea(terrain, at.x, at.y)
	_placed.append({"rule": rule, "model": model, "stand_in": stand_in,
			"pos": Vector3(at.x, ground, at.y), "height": height, "yaw": yaw, "solid": solid})


func _world_xz(local: Vector3) -> Vector2:
	var world: Vector3 = global_transform * local
	return Vector2(world.x, world.z)


func _in_area(at: Vector2) -> bool:
	var local: Vector3 = to_local(Vector3(at.x, global_position.y, at.y))
	return absf(local.x) <= area.x * 0.5 and absf(local.z) <= area.y * 0.5


# The model for a piece: the art's, or the stand-in when the art isn't there.
func _info_for(model: String, stand_in: String) -> IslandModelStore.Info:
	var art: bool = IslandModelStore.has_art and not model.begins_with("standin_") \
			and ResourceLoader.exists(model)
	var info: IslandModelStore.Info = IslandModelStore.info(model if art else stand_in)
	if info == null:
		info = IslandModelStore.info("standin_shrub")
	return info


func _draw_all() -> void:
	# Pieces grouped by square and model, as transforms in this node's space.
	var groups: Dictionary[Vector2i, Dictionary] = {}
	var bodies: Dictionary[Vector2i, StaticBody3D] = {}
	for piece: Dictionary in _placed:
		var info: IslandModelStore.Info = _info_for(str(piece["model"]), str(piece["stand_in"]))
		var world: Vector3 = piece["pos"]
		var height: float = piece["height"]
		var yaw: float = piece["yaw"]
		var is_solid: bool = piece["solid"]
		var size: float = height / maxf(info.height, 0.001)
		var turned: Basis = Basis(Vector3.UP, yaw) \
				* Basis.from_scale(Vector3.ONE * size)
		var slope: Vector2 = piece.get("slope", Vector2.ZERO)
		turned = laid_along(slope) * turned
		# Stood on its lowest point, in this node's space.
		var foot: Vector3 = to_local(world)
		var where: Transform3D = Transform3D(turned, foot + Vector3.UP * (-info.base * size))
		var cell: Vector2i = Vector2i(floori(foot.x / cell_size), floori(foot.z / cell_size))
		var by_model: Dictionary = groups.get(cell, {})
		var key: String = str(piece["model"]) + "|" + str(piece["stand_in"])
		var list: Array = by_model.get(key, [])
		list.append([where, info])
		by_model[key] = list
		groups[cell] = by_model
		if is_solid:
			var body: StaticBody3D = bodies.get(cell, null)
			if body == null:
				body = StaticBody3D.new()
				body.name = "Solid_%d_%d" % [cell.x, cell.y]
				body.collision_layer = IslandPiece.SOLID_LAYER
				body.collision_mask = 0
				bodies[cell] = body
			_add_collider(body, info, turned, foot, size)
	for cell: Vector2i in groups:
		BuildWatch.breathe()
		var by_model: Dictionary = groups[cell]
		for key: String in by_model:
			var list: Array = by_model[key]
			var first: Array = list[0]
			var info: IslandModelStore.Info = first[1]
			for mesh: Mesh in info.meshes:
				var multi: MultiMesh = MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = mesh
				multi.instance_count = list.size()
				for i: int in list.size():
					var entry: Array = list[i]
					var where: Transform3D = entry[0]
					multi.set_instance_transform(i, where)
				var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
				drawn.name = "Understory_%d_%d" % [cell.x, cell.y]
				drawn.multimesh = multi
				if draw_distance > 0.0:
					drawn.visibility_range_end = draw_distance
					drawn.visibility_range_end_margin = draw_distance * 0.1
					drawn.visibility_range_fade_mode = \
							GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				Unsaved.keep(self, drawn)
	for cell: Vector2i in bodies:
		Unsaved.keep(self, bodies[cell])


# A box as big as the model's own, turned with it, standing on the piece's foot.
func _add_collider(body: StaticBody3D, info: IslandModelStore.Info, turned: Basis,
		foot: Vector3, size: float) -> void:
	var box: AABB = info.box if info.box.size != Vector3.ZERO \
			else AABB(Vector3(-0.5, info.base, -0.5), Vector3(1.0, info.height, 1.0))
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(box.size.x, box.size.y, box.size.z) * size * SOLID_FILL
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	var middle: Vector3 = Vector3(box.get_center().x, 0.0, box.get_center().z) * size
	collider.transform = Transform3D(turned.orthonormalized(),
			foot + turned.orthonormalized() * middle + Vector3.UP * (box.size.y * size * 0.5))
	body.add_child(collider)
