class_name ReefSea
extends Sea
## The home island's sea over the reef (#1143): the same waves, lying down as the water
## shoals, clear enough to see the bed through, and with surf coming in to the shore.
## [method height_at] is the surface the swimmer floats on, so it must agree with what
## reef_sea.gdshader draws.

## Where the sea's mesh is fine enough to draw a breaking wave: x, z, width and length.
const FINE: Rect2 = Rect2(-66.0, -34.0, 132.0, 66.0)
const FINE_STEP: float = 0.4
const COARSE_STEP: float = 1.2
const HALF: float = 240.0

## How tall the biggest wave of a set is out at sea, in metres. 0 is no surf.
var surf_height: float = 0.85

# The ground's paint, which darkens where the waves have run.
var _sand: Terrain3DMaterial


func _ready() -> void:
	mesh = _sheet()
	super._ready()


func _process(delta: float) -> void:
	super._process(delta)
	if _sand == null or not _sand.get_material_rid().is_valid():
		return
	# Straight to the paint: through the material, each change would have it read its shader again.
	var paint: RID = _sand.get_material_rid()
	RenderingServer.material_set_param(paint, &"bed_map", ReefBed.texture().get_rid())
	RenderingServer.material_set_param(paint, &"surf_map", ReefSurf.texture().get_rid())
	RenderingServer.material_set_param(paint, &"surf_time", time)
	RenderingServer.material_set_param(paint, &"surf_height", surf_height)


## Lets the ground painted with [param paint] be wet where the waves run up it.
func wet_the_sand(paint: Terrain3DMaterial) -> void:
	_sand = paint


func height_at(spot: Vector2) -> float:
	return super.height_at(spot) * ReefBed.waves_left(spot) + surf_at(spot).level


## The wave coming in at [param spot], x and z in the world.
func surf_at(spot: Vector2) -> ReefSurf:
	return ReefSurf.at(spot, time, surf_height)


func apply_waves_to(material: ShaderMaterial) -> void:
	super.apply_waves_to(material)
	material.set_shader_parameter(&"calm_pools", _calm_pools())
	material.set_shader_parameter(&"bed_map", ReefBed.texture())
	material.set_shader_parameter(&"surf_map", ReefSurf.texture())
	material.set_shader_parameter(&"surf_time", time)
	material.set_shader_parameter(&"surf_height", surf_height)


# The island's sheet of sea, with its lines drawn closer together along the shore.
func _sheet() -> ArrayMesh:
	var middle: Vector2 = Vector2(global_position.x, global_position.z)
	var across: PackedFloat32Array = _lines(FINE.position.x - middle.x, FINE.end.x - middle.x)
	var along: PackedFloat32Array = _lines(FINE.position.y - middle.y, FINE.end.y - middle.y)
	var points: PackedVector3Array = []
	var ups: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	for z: float in along:
		for x: float in across:
			points.append(Vector3(x, 0.0, z))
			ups.append(Vector3.UP)
			uvs.append(Vector2(x, z) / (HALF * 2.0) + Vector2(0.5, 0.5))
	var corners: PackedInt32Array = []
	var wide: int = across.size()
	for row: int in along.size() - 1:
		for column: int in wide - 1:
			var first: int = row * wide + column
			corners.append_array([first, first + 1, first + wide,
					first + 1, first + wide + 1, first + wide])
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = ups
	parts[Mesh.ARRAY_TEX_UV] = uvs
	parts[Mesh.ARRAY_INDEX] = corners
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


static func _lines(from: float, to: float) -> PackedFloat32Array:
	var got: PackedFloat32Array = []
	var at: float = -HALF
	while at < HALF - 0.01:
		got.append(at)
		at += FINE_STEP if at >= from and at < to else COARSE_STEP
	got.append(HALF)
	return got
