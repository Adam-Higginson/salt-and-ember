extends Node3D
## Outcrops beneath the switchbacks. The stairs stand independently on the
## terrain so the route also works without the private rock models.

const STAIR: Shader = preload("res://shaders/keepers_stair.gdshader")
const CEDAR: Texture2D = preload("res://assets/placeholder/households/cedar.jpg")
const WOOD: Texture2D = preload("res://assets/placeholder/textures/weathered_wood.png")
const ROCK: Texture2D = preload("res://assets/placeholder/textures/terrain/rock_albedo.webp")
const SHINGLE: Texture2D = preload("res://assets/placeholder/textures/terrain/shingle_albedo.webp")
const POOL: Shader = preload("res://shaders/tide_pool.gdshader")
const SHELF: String = "res://assets/third_party/meshy/keeper_shelf/keeper_shelf.glb"
const FACE: String = "res://assets/third_party/meshy/cliff/model/model.glb"
const SPUR: String = "res://assets/third_party/meshy/cliff_corner/model/model.glb"

## Whether the rocks can be bumped into. Off where nobody walks: working out their
## outlines is slow.
@export var solid: bool = true

@onready var _stair: Node3D = $Stair
@onready var _bend: Node3D = $Bend
@onready var _ridge: Node3D = $Ridge
@onready var _gate: Node3D = $GateFlight
@onready var _prints: Node3D = $WetSteps
@onready var _shore: Node3D = $Shore
@onready var _pools: Node3D = $Pools


func _ready() -> void:
	var boards: ShaderMaterial = ShaderMaterial.new()
	boards.shader = STAIR
	boards.set_shader_parameter(&"timber", WOOD)
	boards.set_shader_parameter(&"stone", ROCK)
	boards.set_shader_parameter(&"cedar", CEDAR)
	PaintedCrop.paint(_stair, boards)
	PaintedCrop.paint(_bend, boards)
	PaintedCrop.paint(_ridge, boards)
	PaintedCrop.paint(_gate, boards)
	var damp: StandardMaterial3D = StandardMaterial3D.new()
	damp.vertex_color_use_as_albedo = true
	damp.cull_mode = BaseMaterial3D.CULL_DISABLED
	damp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	damp.albedo_color.a = 0.64
	damp.roughness = 0.31
	PaintedCrop.paint(_prints, damp)
	var source: StandardMaterial3D = StandardMaterial3D.new()
	source.albedo_texture = ROCK
	PaintedCrop.paint(_shore, IslandLeaves.rock_material_for(source))
	var surface: ShaderMaterial = ShaderMaterial.new()
	surface.shader = POOL
	surface.set_shader_parameter(&"shingle", SHINGLE)
	PaintedCrop.paint(_pools, surface)
	_fit_pool(surface)
	_place(FACE, Vector3(17.3, 10.75, -18.4), 12.4, -9)
	_place(FACE, Vector3(11, 9.15, -19.75), 9.5, 14)
	_place(SPUR, Vector3(6.4, -2.15, -1.55), 7.4, -12)
	_place(SPUR, Vector3(-7.6, -4.45, 2.75), 9.1, 33)
	_place(FACE, Vector3(11, -4.85, 1.25), 9.2, -24)


## The sculpted shelf caps the existing rock foundation. Its second mesh
## follows the measured waterline and takes the same reflection as the stand-in.
func _fit_pool(surface: ShaderMaterial) -> void:
	if not ResourceLoader.exists(SHELF):
		return
	var scene: PackedScene = load(SHELF) as PackedScene
	if scene == null:
		return
	var model: Node3D = scene.instantiate() as Node3D
	var stone: MeshInstance3D = model.get_node_or_null(^"Shelf") as MeshInstance3D
	var pool: MeshInstance3D = model.get_node_or_null(^"Surface") as MeshInstance3D
	if stone == null or pool == null:
		model.free()
		return
	var source: BaseMaterial3D = stone.mesh.surface_get_material(0) as BaseMaterial3D
	if source == null:
		model.free()
		return
	# Keep the moss painted on the high shoulder, clear of the tide-washed lip.
	var rock: ShaderMaterial = IslandLeaves.rock_material_for(source).duplicate() as ShaderMaterial
	rock.set_shader_parameter(&"grass_cap", Vector2(1.3, 1.5))
	rock.set_shader_parameter(&"keep", 0.38)
	rock.set_shader_parameter(&"moss_amount", 0.31)
	stone.material_override = rock
	pool.material_override = surface.duplicate() as ShaderMaterial
	surface.set_shader_parameter(&"west_only", true)
	add_child(model)


func _place(path: String, offset: Vector3, factor: float, degrees: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	var rock: Node3D = scene.instantiate() as Node3D
	rock.position = offset
	rock.rotate_y(deg_to_rad(degrees))
	rock.scale *= factor
	add_child(rock)
	for child: Node in rock.find_children("*", "MeshInstance3D", true, false):
		var piece: MeshInstance3D = child as MeshInstance3D
		for index: int in piece.mesh.get_surface_count():
			var paint: BaseMaterial3D = piece.mesh.surface_get_material(index) as BaseMaterial3D
			if paint != null:
				piece.set_surface_override_material(index, IslandLeaves.rock_material_for(paint))
		if solid:
			_make_solid(piece)


# Solid in its own outline, as the island's cliff pieces are (#723). Read from
# the mesh: without the art there is no rock here to bump into.
func _make_solid(piece: MeshInstance3D) -> void:
	BuildWatch.breathe()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = piece.mesh.create_convex_shape(true, true)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = IslandPiece.SOLID_LAYER
	body.collision_mask = 0
	body.add_child(shape)
	piece.add_child(body)
