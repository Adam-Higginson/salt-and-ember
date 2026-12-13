extends Node3D
## The work each household finished for the landing. These props never block a path.
## Instance in home_islanders at its origin, so the ties line up with the village.

# The stone wall sits behind the stand-in facade. Offsets match Cottage6's lower sash.
const STONE_SASH: float = 1.736
const PLAIN_SASH: float = 2.508

var dialogue: DialogueState
## The strand carried from the garden to the shop.
var bundle: MultiMeshInstance3D = MultiMeshInstance3D.new()

var _chair_home: Vector3
var _table_shape: CollisionShape3D
var _table_shape_home: Vector3
var _strokes: Array[MeshInstance3D] = []

@onready var _setting: Node3D = get_node_or_null(
		^"../../Island/Cottage4/SupperSetting") as Node3D
@onready var _porch: Node3D = $Porch
@onready var _table: Node3D = $Porch/Table
@onready var _garland: Bunting = $Fern/Garland
@onready var _counter: Node3D = $Bakery

@onready var _changes: Dictionary[StringName, Node3D] = {
	&"home_help_kit": $Kit,
	&"home_help_fern": $Fern,
	&"home_help_tess": $Tess,
	&"home_help_may": $May,
	&"home_help_mara": $Mara,
}
@onready var _sash: Node3D = $Mara/Shutters
@onready var _cottage: ThirdPartyModel = get_node_or_null(
		^"../../Island/Cottage6/Model") as ThirdPartyModel


func _ready() -> void:
	if _setting != null:
		_separate_table()
	_flowers()
	_flour()
	if dialogue == null:
		dialogue = Game.dialogue
	if _cottage != null:
		_cottage.dressed.connect(_fit_shutters)
		_fit_shutters(_cottage.model != null)
	dialogue.flag_changed.connect(_on_flag_changed)
	dialogue.restored.connect(_refresh)
	_refresh()


func _fit_shutters(painted: bool) -> void:
	_sash.position.z = STONE_SASH if painted else PLAIN_SASH


func _on_flag_changed(flag: StringName, value: int) -> void:
	if _changes.has(flag):
		_changes[flag].visible = value != 0


func _refresh() -> void:
	for flag: StringName in _changes:
		_changes[flag].visible = dialogue.is_set(flag)


## The small loop in the twin's hands uses the same flowers as the shop.
func carry(player: Player3D) -> void:
	bundle.global_position = player.global_position + Vector3.UP * 0.88 + player.facing * 0.41
	bundle.global_rotation.y = atan2(player.facing.x, player.facing.z)


## The second S is Tess copying the player's first, on the same worktop.
func draw_letters(amount: float) -> void:
	for i: int in _strokes.size():
		_strokes[i].visible = i < roundi(amount * _strokes.size() * 0.5)


func _flour() -> void:
	var mark: SphereMesh = SphereMesh.new()
	mark.radius = 0.024
	mark.height = 0.018
	mark.radial_segments = 8
	mark.rings = 3
	mark.material = preload("res://assets/placeholder/materials/weathered_wood.tres")
	for letter: int in 2:
		for i: int in 32:
			var t: float = float(i) / 31.0
			var point: MeshInstance3D = MeshInstance3D.new()
			point.mesh = mark
			var u: float = 2.0 * minf(t, 1.0 - t)
			var curl: Vector2 = Vector2(-0.1, 0.15).bezier_interpolate(
					Vector2(0.12, 0.31), Vector2(0.21, 0.03), Vector2.ZERO, u)
			if t >= 0.5:
				curl = -curl
			point.position = Vector3(0.19 - 0.38 * letter + curl.x, 0.844, curl.y)
			point.hide()
			_counter.add_child(point)
			_strokes.append(point)


# The existing supper setting is one painted mesh. The clear gap between
# chair and table is at local x = -0.32. Keep the original vertex colours,
# normals and materials, splitting only the triangles on this instance.
func _separate_table() -> void:
	_chair_home = _setting.global_position
	var chair: MeshInstance3D = _setting.get_child(0) as MeshInstance3D
	var source: Array = chair.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var seat: PackedInt32Array = []
	var top: PackedInt32Array = []
	for i: int in range(0, indices.size(), 3):
		var target: PackedInt32Array = top if points[indices[i]].x < -0.32 else seat
		target.append_array(indices.slice(i, i + 3))
	var moving: MeshInstance3D = MeshInstance3D.new()
	moving.material_override = chair.material_override
	moving.mesh = _part(source, top)
	chair.mesh = _part(source, seat)
	_table.add_child(moving)
	_table_shape = _setting.get_node(^"Frame/Table") as CollisionShape3D
	_table_shape_home = _table_shape.position
	moving.position = Vector3(-_table_shape_home.x, 0, -_table_shape_home.z)


func _part(source: Array, indices: PackedInt32Array) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	source[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source)
	return mesh


## Move the table's solid shape with it, leaving the matching chair by the sea.
func place_table(offset: Vector3, destination: Vector3, lifted: bool) -> void:
	if _setting == null:
		return
	var active: bool = dialogue.is_set(&"home_notice") or dialogue.is_set(&"home_help_may")
	var centre: Vector3 = Vector3(_table_shape_home.x, 0, _table_shape_home.z)
	_setting.global_position = _porch.to_global(destination) - centre if active else _chair_home
	_table.global_position = _porch.to_global(offset) if active else _chair_home + centre
	_table_shape.position = _table_shape_home + (offset - destination if active else Vector3.ZERO)
	_table_shape.set_deferred(&"disabled", lifted)


func _flowers() -> void:
	var petal: SphereMesh = SphereMesh.new()
	petal.radius = 0.5
	petal.height = 1.0
	petal.radial_segments = 7
	petal.rings = 3
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	petal.material = material
	var petals: MultiMesh = MultiMesh.new()
	petals.transform_format = MultiMesh.TRANSFORM_3D
	petals.use_colors = true
	petals.mesh = petal
	petals.instance_count = 35 * 4
	for i: int in 35:
		var centre: Vector3 = _garland.point_at((i + 0.5) / 35.0) - _garland.point_at(0.5)
		for leaf: int in 4:
			var offset: Vector3 = Vector3(0, -0.08, 0.04)
			var size: Vector3 = Vector3(0.19, 0.1, 0.11)
			var colour: Color = Color("65803e") if i % 2 else Color("396040")
			if leaf > 0:
				offset += Vector3.UP.rotated(Vector3.BACK, leaf * TAU / 3.0 + i) * 0.042
				offset.z += 0.065
				size = Vector3.ONE * 0.084
				colour = Color("ffc568") if i % 3 else Color("fff3d4")
			var pose: Transform3D = Transform3D(Basis.from_scale(size), centre + offset)
			petals.set_instance_transform(i * 4 + leaf, pose)
			petals.set_instance_color(i * 4 + leaf, colour)
	var strand: MultiMeshInstance3D = MultiMeshInstance3D.new()
	strand.multimesh = petals
	strand.position = _garland.point_at(0.5)
	_garland.add_child(strand)
	bundle.multimesh = petals
	bundle.scale = Vector3(0.15, 0.45, 0.45)
	bundle.hide()
	add_child(bundle)
