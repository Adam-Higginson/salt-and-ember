@tool
class_name FlowerCluster
extends Node3D
## A clump of wild flowers all of one colour: heather purple, foxglove pink or
## daisy white. Real flowers grow in patches, so a village looks loved when a
## few clear colour clumps sit by a door or along a wall, not when every
## flower is a different colour scattered evenly. Place a few of these, give
## each a colour, and make some tall and loose, some low and thick.
##
## The whole clump is one draw call (a MultiMesh) with no textures: the flower
## shapes are cut in shaders/flower_cluster.gdshader, which also moves them in
## the island's shared wind and lights the petals from behind. The flowers
## stand on the ground wherever the clump is, once the terrain has loaded.

enum Kind { HEATHER, FOXGLOVE, DAISY }

## Which flower the clump is.
@export var kind: Kind = Kind.HEATHER:
	set(value):
		kind = value
		_rebuild()
## How many flowers.
@export_range(1, 300) var count: int = 50:
	set(value):
		count = value
		_rebuild()
## How wide the clump is, in metres: thick at the middle, ragged at the edge.
@export_range(0.1, 5.0, 0.05) var radius: float = 1.0:
	set(value):
		radius = value
		_rebuild()
## How tall the flowers are, in metres (a heather is low, a foxglove tall).
@export_range(0.1, 2.0, 0.01) var height: float = 0.5:
	set(value):
		height = value
		_rebuild()
## Makes this clump's flowers its own.
@export var seed_value: int = 1:
	set(value):
		seed_value = value
		_rebuild()
## Stand each flower on the ground (the island's Terrain3D) rather than on this
## node's own height.
@export var follow_ground: bool = true:
	set(value):
		follow_ground = value
		_rebuild()
## How much of the island's wind they take, 1 follows it.
@export_range(0.0, 2.5, 0.05) var wind_strength: float = 1.0:
	set(value):
		wind_strength = value
		_apply_look()
## Overrides the usual colour of the petals, if you want a different flower
## altogether (white by default for daisies; leave blank to use the kind's own).
@export var petal_colour: Color = Color(0, 0, 0, 0):
	set(value):
		petal_colour = value
		_apply_look()

const SHADER: Shader = preload("res://shaders/flower_cluster.gdshader")
## Each kind's petals, shadow side, and (for daisies) eye.
const PETALS: Array[Color] = [Color(0.56, 0.3, 0.66), Color(0.9, 0.42, 0.62),
		Color(0.97, 0.95, 0.9)]
const DEEPS: Array[Color] = [Color(0.34, 0.15, 0.45), Color(0.62, 0.18, 0.4),
		Color(0.8, 0.78, 0.74)]

## The flowers it draws: a child that is not saved with the scene (it is
## rebuilt from the settings above).
var drawn: MultiMeshInstance3D = null
var _material: ShaderMaterial = null
var _regrounding: bool = false


func _ready() -> void:
	# So the flowers can settle onto the new ground when the clump is moved.
	set_notify_transform(true)
	_rebuild()
	if follow_ground:
		# Deferred, so the terrain has loaded wherever it is in the tree.
		_rebuild.call_deferred()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var terrain: Terrain3D = null
	if follow_ground:
		terrain = get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) as Terrain3D
	var made: MultiMesh = MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	made.mesh = _flower_mesh()
	made.instance_count = count
	for i: int in count:
		# A clump is thick at its middle and ragged at its edge.
		var distance: float = radius * pow(rng.randf(), 0.7)
		var angle: float = rng.randf() * TAU
		var local: Vector3 = Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		if terrain != null:
			var world: Vector3 = global_transform * local
			var ground: float = GroundSnap.height_at(terrain, world.x, world.z)
			if not is_nan(ground):
				local.y = (global_transform.affine_inverse() * Vector3(world.x, ground, world.z)).y
		# Taller at the middle, shorter at the edge, each its own height.
		var tall: float = height * rng.randf_range(0.75, 1.2) * lerpf(1.0, 0.7, distance / radius)
		var orient: Basis = Basis(Vector3.UP, rng.randf() * TAU)
		orient = orient * Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), 0.0,
				rng.randf_range(-0.12, 0.12)))
		orient = orient.scaled(Vector3(tall, tall, tall))
		made.set_instance_transform(i, Transform3D(orient, local))
		made.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0.0, 0.0))
	_drawing().multimesh = made
	_apply_look()


func _apply_look() -> void:
	if drawn == null or drawn.multimesh == null:
		return
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	_material.set_shader_parameter("kind", int(kind))
	var petals: Color = PETALS[kind] if petal_colour.a < 0.01 else petal_colour
	_material.set_shader_parameter("head_colour", petals)
	_material.set_shader_parameter("head_deep", DEEPS[kind])
	_material.set_shader_parameter("wind_scale", wind_strength)
	drawn.material_override = _material


## One flower, one metre tall (each instance is scaled to its own height).
func _flower_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		Kind.HEATHER:
			# Three spikes fanning out from one tuft.
			for lean: float in [-0.22, 0.0, 0.24]:
				var top: Vector3 = Vector3(lean, 1.0, lean * 0.4)
				_card(st, Vector3.ZERO, top * 0.45, 0.025, 0.012, false)
				for turn: float in [0.0, PI * 0.5]:
					var along: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
					_card(st, top * 0.4, top - top * 0.4, 0.12, 0.12, true, along)
		Kind.FOXGLOVE:
			_card(st, Vector3.ZERO, Vector3(0.0, 0.5, 0.0), 0.03, 0.02, false)
			for turn: float in [0.0, PI * 0.5]:
				var along: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
				_card(st, Vector3(0.0, 0.42, 0.0), Vector3(0.0, 0.58, 0.0), 0.16, 0.16, true,
						along)
		Kind.DAISY:
			_card(st, Vector3.ZERO, Vector3(0.0, 0.85, 0.0), 0.03, 0.015, false)
			# The flat face, tilted a little to the light, and a second the
			# other way so one is always seen.
			for tilt: float in [0.35, -0.3]:
				_disc(st, Vector3(0.0, 0.9, 0.0), 0.12, tilt)
	return st.commit()


## A flat strip from [param base] along [param rise] (its length and way up),
## [param base_half] wide at the foot and [param top_half] at the top. As a
## head, its UV is the whole 0 to 1 card; as a stem it's all one colour.
func _card(st: SurfaceTool, base: Vector3, rise: Vector3, base_half: float, top_half: float,
		is_head: bool, across: Vector3 = Vector3.RIGHT) -> void:
	var tip: Vector3 = base + rise
	var flat: Color = Color(1.0 if is_head else 0.0, 0.0, 0.0, 1.0)
	var corners: Array[Vector3] = [base - across * base_half, base + across * base_half,
			tip + across * top_half, tip - across * top_half]
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for index: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(flat)
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[index])
		st.add_vertex(corners[index])


## A flat disc card of half-width [param half] at [param centre], tipped by
## [param tilt] radians.
func _disc(st: SurfaceTool, centre: Vector3, half: float, tilt: float) -> void:
	var across: Vector3 = Vector3(cos(tilt * 3.0), 0.0, sin(tilt * 3.0))
	var forward: Vector3 = Vector3(-across.z, 0.0, across.x)
	var lifted: Vector3 = Vector3(0.0, sin(tilt), 0.0)
	var corners: Array[Vector3] = [centre - across * half - forward * half - lifted,
			centre + across * half - forward * half - lifted,
			centre + across * half + forward * half + lifted,
			centre - across * half + forward * half + lifted]
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for index: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(1.0, 0.0, 0.0, 1.0))
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[index])
		st.add_vertex(corners[index])


func _drawing() -> MultiMeshInstance3D:
	if drawn == null:
		drawn = MultiMeshInstance3D.new()
		drawn.name = "Drawn"
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# No owner: it is drawn fresh each time and never saved.
		add_child(drawn)
	return drawn


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and follow_ground and not _regrounding:
		# One rebuild after a drag or a move, not one for every step of it.
		_regrounding = true
		_reground.call_deferred()


func _reground() -> void:
	_regrounding = false
	_rebuild()
