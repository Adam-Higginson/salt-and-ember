class_name FishingCove
extends StaticBody3D
## Shallows to fish in (#873): sand sloping down under the sea, to wade into. It knows how
## deep the water is anywhere, for whoever wades, swims or floats there.
##
## Its own +Z runs out to sea from the middle of the shoreline. Given some [member
## terrain] it goes by that; without any it makes a plain bed of its own.

const GROUP: StringName = &"fishing_cove"
const SAND: Material = preload("res://assets/placeholder/materials/greybox_sand.tres")
## The bed it makes for itself: how far out, and how high, in metres.
const BED: Array[Vector2] = [Vector2(0, 0), Vector2(4, -0.32), Vector2(9, -0.75),
		Vector2(13, -1.12), Vector2(16, -2.4), Vector2(32, -3.4)]
## How deep you can wade, in metres.
const DEEPEST: float = 0.8
## How much of your pace you keep out there.
const WADE: float = 0.55
## How far apart the ripples you leave are, in metres.
const STEP: float = 0.8

@export var player: Player3D
## How high the water stands, in this node's own space.
@export var level: float = -0.35
## How far it reaches either side, and out to sea, in metres.
@export var half_width: float = 14.0
@export var reach: float = 32.0
## The ground its bed is part of. A [ShoreGuard] keeps the player out of the deep there.
@export var terrain: Terrain3D
## The sea it's sheltered from, how far from [member calm_middle] (across and out) the
## water is still, and where the waves are whole again.
@export var sea: Sea
@export var calm_middle: Vector2 = Vector2.ZERO
@export var calm_radius: float = 8.0
@export var calm_edge: float = 18.0

var _stepped: Vector3 = Vector3.INF
# In the water, or jumping from it. Not on a jetty over it, or carried across.
var _wading: bool = false


## The cove [param at] is in, or null.
static func at(tree: SceneTree, where: Vector3) -> FishingCove:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var cove: FishingCove = node as FishingCove
		if cove != null and cove.depth(where) > 0.0:
			return cove
	return null


## How high the bed it makes is [param out] metres from the shoreline, in its own space.
static func bed(out: float) -> float:
	for i: int in range(1, BED.size()):
		if out <= BED[i].x:
			return remap(maxf(out, 0.0), BED[i - 1].x, BED[i].x, BED[i - 1].y, BED[i].y)
	return BED[BED.size() - 1].y


func _ready() -> void:
	add_to_group(GROUP)
	if sea != null:
		var middle: Vector3 = to_global(Vector3(calm_middle.x, 0.0, calm_middle.y))
		sea.calm = Vector4(middle.x, middle.z, calm_radius, calm_edge)
	if terrain == null:
		_make_bed()


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var here: Vector3 = to_local(player.global_position)
	var wet: float = depth(player.global_position)
	var above: bool = here.y > level
	if not above:
		_wading = true
	elif wet <= 0.0 or player.is_on_floor() or not player.controls_enabled:
		_wading = false
	if wet <= 0.0:
		return
	if _wading and player.controls_enabled:
		hold_back(player)
		here = to_local(player.global_position)
	if above:
		return
	player.stride_factor *= lerpf(1.0, WADE, clampf(wet / DEEPEST, 0.0, 1.0))
	if _stepped.distance_to(here) > STEP:
		_stepped = here
		WaterSplash.make(get_parent(), surface(player.global_position), 0.45, false)


## As far as they can go: the water holds [param who] at the edge of the deep. Not
## while something carries them over it.
func hold_back(who: Player3D) -> void:
	if terrain == null and is_under(who.global_position) and depth(who.global_position) > DEEPEST:
		var here: Vector3 = to_local(who.global_position)
		here.z = minf(here.z, wading_limit())
		who.global_position = to_global(here)


## How deep the water is at [param where], in metres: 0 or less on land.
func depth(where: Vector3) -> float:
	var here: Vector3 = to_local(where)
	if absf(here.x) > half_width or here.z < 0.0 or here.z > reach:
		return 0.0
	return level - _bed_at(here)


## The top of the water over or under [param where].
func surface(where: Vector3) -> Vector3:
	return Vector3(where.x, to_global(Vector3.UP * level).y, where.z)


## How high the water is at [param where] just now, with the swell.
func waterline(where: Vector3) -> float:
	return FloatOnSea.surface_height(sea, where) if sea != null else surface(where).y


func is_under(where: Vector3) -> bool:
	return depth(where) > 0.0 and where.y < surface(where).y


## How far out you can wade over a bed it made, in metres from the shoreline.
func wading_limit() -> float:
	var out: float = 0.0
	while out < reach and level - bed(out) < DEEPEST:
		out += 0.1
	return out


## The nearest place to [param where], straight out to sea, with [param least] metres of
## water, clear of the sides.
func keep_in(where: Vector3, least: float) -> Vector3:
	var here: Vector3 = to_local(where)
	here.x = clampf(here.x, -half_width + 1.0, half_width - 1.0)
	here.z = clampf(here.z, 0.0, reach - 1.0)
	while here.z < reach - 1.0 and level - _bed_at(here) < least:
		here.z += 0.1
	return to_global(here)


# How high the bed is at a place in its own space, in that space.
func _bed_at(here: Vector3) -> float:
	if terrain == null:
		return bed(here.z)
	var where: Vector3 = to_global(here)
	var ground: float = GroundSnap.height_at(terrain, where.x, where.z)
	return -INF if is_nan(ground) else ground - global_position.y


func _make_bed() -> void:
	add_to_group(&"sand_floor")
	var faces: PackedVector3Array = PackedVector3Array()
	var side: Vector3 = Vector3.RIGHT * half_width
	for i: int in range(1, BED.size()):
		var near: Vector3 = Vector3(0, BED[i - 1].y, BED[i - 1].x)
		var far: Vector3 = Vector3(0, BED[i].y, BED[i].x)
		faces.append_array([near - side, near + side, far - side,
				near + side, far + side, far - side])
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in faces:
		tool.set_uv(Vector2(point.x, point.z))
		tool.add_vertex(point)
	tool.generate_normals()
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = tool.commit()
	ground.material_override = SAND
	add_child(ground)
	var solid: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(faces)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = solid
	add_child(shape)
