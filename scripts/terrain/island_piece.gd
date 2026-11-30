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

## The group rock pieces (cliffs and boulders) are in, for whatever dresses
## the ground round them ([IslandGrime]'s moss).
const ROCK_GROUP: StringName = &"island_rock"
## The landmark trees' leafy crowns (#306).
const LEAF_CARDS: ShaderMaterial = preload("res://assets/placeholder/materials/leaf_card.tres")
# Marks the nodes this script made, so building again replaces them.
const _DRAWN: StringName = &"island_piece_drawn"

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
## Beyond this many metres from the camera it isn't drawn. Zero: always drawn.
@export var far_range: float = 0.0
## Whether it casts a shadow.
@export var casts_shadow: bool = true

@export_group("Rock")
## For a cliff piece or boulder: how far above this node's origin the ground
## at its foot is, in metres. The rock's shader grows grass and damp from
## there.
@export var foot_offset: float = 0.0
## Whether it stands on the ground (a ledge laid on a cliff's face doesn't).
@export var on_the_ground: bool = true

var _meshes: Array[MeshInstance3D] = []
var _box: AABB = AABB()
var _is_rock: bool = false


func _ready() -> void:
	build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _is_rock:
		_tell_the_rock()


## Draws the model (or the stand-in), replacing whatever was drawn before.
func build() -> void:
	for child: Node in get_children(true):
		if child.has_meta(_DRAWN):
			remove_child(child)
			child.queue_free()
	_meshes.clear()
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
		drawn.visibility_range_end = far_range
		if far_range > 0.0:
			drawn.visibility_range_end_margin = far_range * 0.13
			drawn.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_keep(drawn)
		_meshes.append(drawn)
	_box = info.box
	_is_rock = art and info.fit != Vector3.ZERO
	set_notify_transform(_is_rock)
	if _is_rock:
		_tell_the_rock()
	if art and model == IslandModels.LANDMARK and not info.meshes.is_empty():
		_crown(info.meshes[0])


## How many meshes are drawn.
func drawn_count() -> int:
	return _meshes.size()


## Adds a node this script made: never saved, and replaced by [method build].
func _keep(made: Node3D) -> void:
	made.set_meta(_DRAWN, true)
	add_child(made, false, INTERNAL_MODE_BACK)
	# The editor only lets you click what has an owner. Owned by this piece
	# (as an instanced scene's own nodes are), a click on it picks the piece,
	# and it still isn't saved with the scene the piece is in. Not when this
	# piece is itself the scene being edited: there it would be saved.
	if Engine.is_editor_hint() and get_tree().edited_scene_root != self:
		made.owner = self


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
	_keep(crown)


## Where a stand-in's meshes go so they fill [member model_box]: a rock is
## stretched to it; a plant is scaled to its height and stood on its origin.
func _stand_in_fit(info: IslandModelStore.Info) -> Transform3D:
	if model_box.size.x <= 0.0 or model_box.size.y <= 0.0 or model_box.size.z <= 0.0:
		return Transform3D.IDENTITY
	var own: AABB = info.box
	if own.size == Vector3.ZERO:
		for i: int in info.meshes.size():
			var bounds: AABB = info.meshes[i].get_aabb()
			own = bounds if i == 0 else own.merge(bounds)
	if own.size.x <= 0.0 or own.size.y <= 0.0 or own.size.z <= 0.0:
		return Transform3D.IDENTITY
	if stand_in == "standin_cliff" or stand_in == "standin_boulder":
		var stretch: Vector3 = model_box.size / own.size
		return Transform3D(Basis.from_scale(stretch), model_box.position - own.position * stretch)
	var size: float = model_box.size.y / own.size.y
	return Transform3D(Basis.from_scale(Vector3.ONE * size),
			Vector3(0.0, model_box.position.y - own.position.y * size, 0.0))
