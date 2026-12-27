@tool
class_name ReefPatch
extends Node3D
## A patch of things growing on the bed (#1143): coral, weed, shells. It grows [member count] of
## its [member pieces] inside [member across], in clumps, each settled on the sand (or on the
## rocks there). Move it and it settles again when the game starts.

## Any of these, by their model's name. Said twice, it grows twice as often.
@export var pieces: PackedStringArray = ["coral_brain"]:
	set(value):
		pieces = value
		_again()
@export_range(1, 800) var count: int = 12:
	set(value):
		count = value
		_again()
## How far it spreads each way from here, in metres.
@export var across: Vector2 = Vector2(3.0, 3.0):
	set(value):
		across = value
		_again()
## The smallest and the biggest, against the model.
@export var sizes: Vector2 = Vector2(0.7, 1.3):
	set(value):
		sizes = value
		_again()
## How many clumps they gather in. 0: evenly.
@export_range(0, 30) var clumps: int = 3:
	set(value):
		clumps = value
		_again()
@export var seed_value: int = 1:
	set(value):
		seed_value = value
		_again()
## Grow on the rocks as well as the sand.
@export var on_rocks: bool = false
## Grow out of the walls round here instead: the ravine's sides, the drop. It looks for a wall up to
## [constant WALL_REACH] metres off, this far up and down from here.
@export_range(0.0, 20.0) var up_walls: float = 0.0
## The steepest it grows on: 1 is flat ground only, 0 anything.
@export_range(-1.0, 1.0) var steepness: float = 0.6
## Nothing grows higher than this, in the world.
@export var highest: float = -0.6
## How far off it can be seen, in metres.
@export var seen_from: float = 55.0

const WALL_REACH: float = 12.0

## How much of it is drawn, 0 to 1: a matter of speed.
var share: float = 1.0:
	set(value):
		share = clampf(value, 0.0, 1.0)
		for node: Node in _grown:
			var drawn: MultiMeshInstance3D = node as MultiMeshInstance3D
			if drawn != null:
				drawn.multimesh.visible_instance_count = ceili(
						drawn.multimesh.instance_count * share)

var _grown: Array[Node] = []


func _ready() -> void:
	if (on_rocks or up_walls > 0.0) and not Engine.is_editor_hint():
		# The rocks have to be there to be asked.
		for i: int in 3:
			await get_tree().physics_frame
	_grow()


func _again() -> void:
	if is_node_ready():
		_grow()


func _grow() -> void:
	for old: Node in _grown:
		old.queue_free()
	_grown.clear()
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = seed_value * 7919
	var middles: PackedVector2Array = []
	for i: int in clumps:
		middles.append(_inside(dice) * 0.8)
	var where: Dictionary[String, Array] = {}
	for i: int in count:
		var spot: Vector2 = _inside(dice)
		if not middles.is_empty():
			# Thick in the middle of a clump, a few strays at its edge.
			var pull: float = pow(dice.randf(), 0.6)
			spot = spot.lerp(middles[dice.randi() % middles.size()], pull * 0.85)
		var named: String = pieces[dice.randi() % pieces.size()]
		var size: float = lerpf(sizes.x, sizes.y, pow(dice.randf(), 1.6))
		var turn: float = dice.randf() * TAU
		var flat: Vector2 = Vector2(global_position.x, global_position.z) + spot * across
		var ground: Array[Vector3] = _wall(flat, dice) if up_walls > 0.0 else _ground(flat)
		var up: Vector3 = ground[1]
		if ground[0].y > highest or up.y < steepness:
			continue
		var model: Mesh = ReefKit.mesh(named)
		if model == null:
			continue
		# Coral stops short of the air: what won't fit under the water grows smaller, or not at all.
		size = minf(size, (highest - ground[0].y) / model.get_aabb().end.y)
		if size < sizes.x * 0.6:
			continue
		var stood: Basis = Basis(Quaternion(Vector3.UP, Vector3.UP.slerp(up, 0.7).normalized())) \
				* Basis(Vector3.UP, turn)
		var placed: Transform3D = Transform3D(stood.scaled(Vector3.ONE * size), ground[0])
		if not where.has(named):
			where[named] = []
		where[named].append(global_transform.affine_inverse() * placed)
	for named: String in where:
		_plant(named, where[named], dice)


func _plant(named: String, placed: Array, dice: RandomNumberGenerator) -> void:
	var model: Mesh = ReefKit.mesh(named)
	if model == null:
		return
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = model
	many.instance_count = placed.size()
	for i: int in placed.size():
		var at: Transform3D = placed[i]
		many.set_instance_transform(i, at)
		many.set_instance_custom_data(i, Color(dice.randf_range(-0.2, 0.22),
				dice.randf_range(-0.10, 0.12), 0.0, 0.0))
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.multimesh = many
	drawn.material_override = ReefKit.paint(named)
	drawn.layers = ReefKit.GROWTH_LAYER
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
			if named in ["eelgrass", "starfish", "scallop", "whelk", "barnacles"] \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	drawn.visibility_range_end = seen_from + maxf(across.x, across.y)
	add_child(drawn)
	_grown.append(drawn)


func _inside(dice: RandomNumberGenerator) -> Vector2:
	return Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf())


# Somewhere on the walls round a spot, and which way is out of them. Up, if there's none.
func _wall(flat: Vector2, dice: RandomNumberGenerator) -> Array[Vector3]:
	var way: Vector2 = Vector2.from_angle(dice.randf() * TAU) * WALL_REACH
	var from: Vector3 = Vector3(flat.x, global_position.y + dice.randf_range(-1.0, 1.0) * up_walls,
			flat.y)
	if Engine.is_editor_hint() or from.y < ReefBed.at(flat).x + 0.3:
		return [Vector3.UP, Vector3.DOWN]
	var ask: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
			from + Vector3(way.x, 0.0, way.y))
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ask)
	if hit.is_empty():
		return [Vector3.UP, Vector3.DOWN]
	var at: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	return [at, (normal + Vector3.UP * 0.45).normalized()]


# The ground at a spot, and which way is up from it.
func _ground(flat: Vector2) -> Array[Vector3]:
	if on_rocks and not Engine.is_editor_hint():
		var top: float = global_position.y
		var ask: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				Vector3(flat.x, top, flat.y), Vector3(flat.x, top - 25.0, flat.y))
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ask)
		if not hit.is_empty():
			var at: Vector3 = hit.position
			var normal: Vector3 = hit.normal
			return [at, normal]
	var high: float = ReefBed.at(flat).x
	var slope: Vector3 = Vector3(high - ReefBed.at(flat + Vector2(1.0, 0.0)).x, 1.0,
			high - ReefBed.at(flat + Vector2(0.0, 1.0)).x)
	return [Vector3(flat.x, high, flat.y), slope.normalized()]
