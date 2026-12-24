@tool
class_name IslandPiece
extends Node3D
## One tree, rock, boulder or cliff piece on the home island, placed by hand
## (#317). It is an ordinary node: move, turn, scale, copy or delete it in
## the editor like anything else. It draws its [member model] in the island's
## look ([IslandModelStore], [IslandLeaves]), in the editor as in the game.
##
## The model is loaded by its path when the scene starts and is never saved
## into the scene: third-party art isn't in this repo, so without it (CI) a
## plain [member stand_in] is drawn in its place, the same size.
##
## There is one small scene for each model under
## [code]scenes/props/home/nature/[/code]; drag one into the island to add
## another. Under a [code]Terrain3DObjects[/code] node a piece keeps its
## height over the ground when it is dragged or the ground is sculpted.

## Nature that can be sketched on the map.
const MAP_GROUP: StringName = &"island_map_piece"
## The group rock pieces (cliffs and boulders) are in, for whatever dresses
## the ground round them ([IslandGrime]'s moss).
const ROCK_GROUP: StringName = &"island_rock"
## The physics layer of what stands solid on the island (#495). The player
## collides with it; the camera and sight lines don't, so a trunk beside a
## path never pulls the view in. On the night climb the camera does stop at thick
## trunks, through a layer of their own ([constant TreePlanter.LENS_LAYER]).
const SOLID_LAYER: int = 1 << 3
## How many sides a piece's solid column has.
const SOLID_SIDES: int = 12
## The landmark trees' leafy crowns (#306).
const LEAF_CARDS: ShaderMaterial = preload("res://assets/placeholder/materials/leaf_card.tres")

## The model file, under res://assets/third_party/.
@export_file("*.gltf", "*.glb") var model: String = "":
	set(value):
		model = value
		if is_node_ready():
			build()
## What is drawn when the art isn't there.
@export_enum("standin_tree", "standin_shrub", "standin_rock", "standin_cliff",
		"standin_boulder") var stand_in: String = "standin_rock"
## The box the model's meshes fill, in the model's own units: the stand-in
## is made this size.
@export var model_box: AABB = AABB()
## Beyond this many metres from the camera it isn't drawn. Zero: as far as
## the player's draw distance draws a piece its size ([PictureDetail], #714).
@export var far_range: float = 0.0
## Whether it casts a shadow.
@export var casts_shadow: bool = true
## Drawn over every mesh instead of the island's look, when set: for a
## stand-in that needs a look of its own, like the shrine's placeholder stone,
## which the island's leaf look leaves nearly black in the wood's shade.
@export var surface: Material = null:
	set(value):
		surface = value
		if is_node_ready():
			build()

@export_group("Rock")
## For a cliff piece or boulder: how far above this node's origin the ground
## at its foot is, in metres. The rock's shader grows grass and damp from
## there.
@export var foot_offset: float = 0.0
## Whether it stands on the ground (a ledge laid on a cliff's face doesn't).
@export var on_the_ground: bool = true

@export_group("Solid")
## The middle (x, z) of the column you bump into, in the model's own units: a
## tree's trunk or a rock's body. It is as tall as [member model_box].
@export var solid_middle: Vector2 = Vector2.ZERO
## Half the column's width (x) and depth (z), in the model's own units. Zero:
## you walk through it (pebbles), unless [member solid_shape] is set.
@export var solid_half: Vector2 = Vector2.ZERO
## How wide the column still is at its top, as a share of [member solid_half]:
## 1 is straight, for a trunk. A rock narrows from halfway up, as it does.
@export_range(0.1, 1.0) var solid_top: float = 1.0
## The points of a solid body in the model's own units, used instead of the
## column when set: for a cliff piece, whose rock is much wider than any
## column standing inside it (#723). Its outline at a few heights, worked out
## by [code]tools/terrain/fit_solid_shape.gd[/code].
@export var solid_shape: PackedVector3Array = PackedVector3Array()
## Tick to walk through this one piece, where it is in the way.
@export var walk_through: bool = false:
	set(value):
		walk_through = value
		if is_node_ready():
			build()

var _meshes: Array[MeshInstance3D] = []
var _box: AABB = AABB()
var _is_rock: bool = false
## Its longest side as drawn, in metres: what the draw distance goes by.
var _size: float = 0.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(MAP_GROUP)
		add_to_group(PictureDetail.DISTANT_GROUP)
	build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _is_rock:
		_tell_the_rock()


## Draws the model (or the stand-in), replacing whatever was drawn before.
func build() -> void:
	Unsaved.clear(self)
	_meshes.clear()
	_make_solid()
	var art: bool = IslandModelStore.has_art and not model.is_empty() \
			and ResourceLoader.exists(model)
	var info: IslandModelStore.Info = IslandModelStore.info(model if art else stand_in)
	if info == null:
		return
	var fitted: Transform3D = Transform3D.IDENTITY if art else _stand_in_fit(info)
	for mesh: Mesh in info.meshes:
		var drawn: MeshInstance3D = MeshInstance3D.new()
		drawn.mesh = mesh
		drawn.transform = fitted
		drawn.material_override = surface
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Unsaved.keep(self, drawn)
		_meshes.append(drawn)
	_box = info.box
	var sides: Vector3 = ((info.box if art else model_box).size
			* (global_basis.get_scale() if is_inside_tree() else Vector3.ONE)).abs()
	_size = sides[sides.max_axis_index()]
	apply_draw_distance()
	_is_rock = art and info.fit != Vector3.ZERO
	set_notify_transform(_is_rock)
	if _is_rock:
		_tell_the_rock()
	if art and model == IslandModels.LANDMARK and not info.meshes.is_empty():
		_crown(info.meshes[0])


## How many meshes are drawn.
func drawn_count() -> int:
	return _meshes.size()


## How far from the camera it is drawn: [member far_range] if one is set
## (and nearer), else as far as the draw distance draws a piece its size. In
## the editor everything is drawn.
func draw_range() -> float:
	if Engine.is_editor_hint() or _size <= 0.0:
		return far_range
	var by_size: float = PictureDetail.reach(_size)
	return by_size if far_range <= 0.0 else minf(far_range, by_size)


## Draws its meshes out to [method draw_range] ([PictureDetail] calls this
## when the draw distance changes).
func apply_draw_distance() -> void:
	var far: float = draw_range()
	for drawn: MeshInstance3D in _meshes:
		PictureDetail.draw_out_to(drawn, far)


# A column round [member solid_middle], or [member solid_shape] when it is
# set. Written down per model, never read
# from the meshes: without the art the island must stop you in the same
# places. Its points carry the piece's scale and turn, and its body cancels
# them: physics shapes can't be stretched unevenly.
func _make_solid() -> void:
	var has_column: bool = solid_half.x > 0.0 and solid_half.y > 0.0
	if walk_through or not (has_column or solid_shape.size() >= 4) or not is_inside_tree():
		return
	var turned: Basis = global_basis
	var points: PackedVector3Array = PackedVector3Array()
	if solid_shape.size() >= 4:
		for point: Vector3 in solid_shape:
			points.append(turned * point)
	else:
		# Rings at the foot, halfway and the top.
		var rings: Array[Vector2] = [Vector2(model_box.position.y, 1.0),
				Vector2(model_box.get_center().y, 1.0), Vector2(model_box.end.y, solid_top)]
		for i: int in SOLID_SIDES:
			var angle: float = TAU * i / SOLID_SIDES
			var out: Vector2 = Vector2(cos(angle), sin(angle)) * solid_half
			for ring: Vector2 in rings:
				var at: Vector2 = solid_middle + out * ring.y
				points.append(turned * Vector3(at.x, ring.x, at.y))
	var column: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	column.points = points
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = column
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = SOLID_LAYER
	body.collision_mask = 0
	body.transform = Transform3D(turned.inverse(), Vector3.ZERO)
	body.add_child(shape)
	Unsaved.keep(self, body)


## Tells the rock's shader where the ground at its foot and its own top are
## (world heights), which it grows grass and damp from.
func _tell_the_rock() -> void:
	if not is_inside_tree():
		return
	var placed: Transform3D = global_transform
	var heights: Vector4 = Vector4(placed.origin.y + foot_offset, (placed * _box).end.y, 1.0,
			1.0 if on_the_ground else 0.0)
	for drawn: MeshInstance3D in _meshes:
		drawn.set_instance_shader_parameter(&"piece_heights", heights)


## Leafy cards over a landmark tree's painted canopy ([TreeCrowns]). They are
## worked out in the world (each card is lit from its clump's middle), then
## held by this node so they move with it.
func _crown(trunk: Mesh) -> void:
	var here: Array[Transform3D] = [global_transform]
	var crown: MultiMeshInstance3D = TreeCrowns.build(trunk, here, LEAF_CARDS)
	if crown == null:
		return
	crown.transform = global_transform.affine_inverse()
	Unsaved.keep(self, crown)


## Where a stand-in's meshes go so they fill [member model_box]: a rock is
## stretched to it; a plant is scaled to its height and stood on its origin.
func _stand_in_fit(info: IslandModelStore.Info) -> Transform3D:
	return stand_in_fit(info, stand_in, model_box)


## [method _stand_in_fit] for any stand-in and box: [TreePlanter] draws the
## same stand-ins.
static func stand_in_fit(info: IslandModelStore.Info, kind: String,
		box: AABB) -> Transform3D:
	if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
		return Transform3D.IDENTITY
	var own: AABB = info.box
	if own.size == Vector3.ZERO:
		for i: int in info.meshes.size():
			var bounds: AABB = info.meshes[i].get_aabb()
			own = bounds if i == 0 else own.merge(bounds)
	if own.size.x <= 0.0 or own.size.y <= 0.0 or own.size.z <= 0.0:
		return Transform3D.IDENTITY
	if kind == "standin_cliff" or kind == "standin_boulder":
		var stretch: Vector3 = box.size / own.size
		return Transform3D(Basis.from_scale(stretch), box.position - own.position * stretch)
	var size: float = box.size.y / own.size.y
	return Transform3D(Basis.from_scale(Vector3.ONE * size),
			Vector3(0.0, box.position.y - own.position.y * size, 0.0))
