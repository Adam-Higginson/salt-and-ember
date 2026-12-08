class_name FarIsle
extends MeshInstance3D
## One far island, half lost in the haze: a faint silhouette on the horizon
## (the opening shot's distant geography). Unlike [FarIslands], which
## scatters a few round the home waters and follows the camera, each of these
## stands exactly where you put it, so you can place, size and colour every
## one by hand.
##
## It is one upright strip with a wandering skyline (mountain peaks, from
## [member seed_value]), made in code. With [member arch] on, a natural sea
## arch is cut through its foot. Drawn unshaded, with its edges fading out, so
## the scene's own fog does the rest: the farther away it stands, the more
## of it the haze covers. It turns to face [member face_towards] and has no
## collision.

## How wide (across the horizon) and tall it is, in metres.
@export var width: float = 260.0:
	set(value):
		width = value
		_rebuild()
@export var height: float = 45.0:
	set(value):
		height = value
		_rebuild()
## How many peaks its skyline has.
@export_range(1, 8) var peaks: int = 4:
	set(value):
		peaks = value
		_rebuild()
## Which skyline you get.
@export var seed_value: int = 1:
	set(value):
		seed_value = value
		_rebuild()
## Whether a natural sea arch is cut through its foot.
@export var arch: bool = false:
	set(value):
		arch = value
		_rebuild()
## The arch's opening, as a share of the island's width and of its height.
@export var arch_size: Vector2 = Vector2(0.22, 0.45):
	set(value):
		arch_size = value
		_rebuild()
## Where along the island the arch is, 0 at the left end and 1 at the right.
@export_range(0.15, 0.85) var arch_at: float = 0.6:
	set(value):
		arch_at = value
		_rebuild()
## The colour of the land before the haze covers it.
@export var land_color: Color = Color(0.26, 0.17, 0.38):
	set(value):
		land_color = value
		_rebuild()
## A paler, hazier colour at the foot, where mist lies on the water.
@export var foot_color: Color = Color(0.62, 0.42, 0.52):
	set(value):
		foot_color = value
		_rebuild()
## How tall the soft fringe over the skyline is, in metres.
@export var soft_edge: float = 3.0:
	set(value):
		soft_edge = value
		_rebuild()
## How far under the waterline the mist fades out, in metres.
@export var mist_depth: float = 3.0:
	set(value):
		mist_depth = value
		_rebuild()
## The spot it turns to face (its front is its +Z), usually the middle of the
## home waters. Leave at the origin to face the home island.
@export var face_towards: Vector3 = Vector3.ZERO

## How many slices the skyline is cut into.
const COLUMNS: int = 72
## The corners of a quad, as two triangles.
const QUAD_ORDER: Array[int] = [0, 1, 2, 0, 2, 3]

var _material: StandardMaterial3D = null


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face()
	build()


## Where the skyline stands, in metres above the water, at [param share]
## (0 is the left end, 1 the right).
func skyline_at(share: float) -> float:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	var top: float = 0.0
	for index: int in peaks:
		var centre: float = random.randf_range(0.15, 0.85)
		var spread: float = random.randf_range(0.05, 0.16)
		var weight: float = random.randf_range(0.45, 1.0)
		top = maxf(top, weight * exp(-pow((share - centre) / spread, 2.0)))
	if arch:
		# The arch stands in a solid headland.
		top = maxf(top, 0.8 * exp(-pow((share - arch_at) / 0.2, 2.0)))
	# A little broken ground over the whole skyline, and it fades out to
	# the sea at both ends.
	top += 0.06 * sin(share * 61.0 + float(seed_value)) + 0.04 * sin(share * 23.0)
	var ends: float = smoothstep(0.0, 0.12, share) * smoothstep(1.0, 0.88, share)
	return maxf(0.0, top) * ends * height


## Where the arch's opening ends at [param share]: the height the water shows
## through up to, or 0 where there is no opening.
func opening_at(share: float) -> float:
	if not arch:
		return 0.0
	var half: float = arch_size.x * 0.5
	var across: float = (share - arch_at) / half
	if absf(across) >= 1.0:
		return 0.0
	return arch_size.y * height * sqrt(1.0 - across * across)


## Builds the strip afresh.
func build() -> void:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.vertex_color_use_as_albedo = true
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in COLUMNS:
		var share_a: float = float(index) / float(COLUMNS)
		var share_b: float = float(index + 1) / float(COLUMNS)
		var heights_a: Array[float] = _stop_heights(share_a)
		var heights_b: Array[float] = _stop_heights(share_b)
		var colors_a: Array[Color] = _stop_colors(share_a)
		var colors_b: Array[Color] = _stop_colors(share_b)
		var x_a: float = (share_a - 0.5) * width
		var x_b: float = (share_b - 0.5) * width
		# Foot, mist band, skyline, soft fringe: a strip between each pair.
		for stop: int in 3:
			_quad(tool,
					[Vector3(x_a, heights_a[stop], 0.0), Vector3(x_b, heights_b[stop], 0.0),
					Vector3(x_b, heights_b[stop + 1], 0.0), Vector3(x_a, heights_a[stop + 1], 0.0)],
					[colors_a[stop], colors_b[stop], colors_b[stop + 1], colors_a[stop + 1]])
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, _material)
	self.mesh = mesh


func _rebuild() -> void:
	if is_node_ready():
		build()


# Turns the strip so its front looks at [member face_towards].
func _face() -> void:
	var from: Vector3 = global_position
	var toward: Vector3 = Vector3(face_towards.x - from.x, 0.0, face_towards.z - from.z)
	if toward.length() < 1.0:
		return
	rotation = Vector3(0.0, atan2(toward.x, toward.z), 0.0)


# The heights, low to high, a column's strips change colour at: the foot (the
# arch's roof where there is an opening, else under the waterline), the top of
# the mist band, the skyline, and the top of its soft fringe.
func _stop_heights(share: float) -> Array[float]:
	var top: float = skyline_at(share)
	var opening: float = opening_at(share)
	var foot: float = minf(opening if opening > 0.0 else -mist_depth, top)
	var band: float = foot if opening > 0.0 else minf(foot + 0.35 * height, top)
	return [foot, band, top, top + soft_edge]


# The colours at those heights: the mist fades into the sea at the foot, and
# the fringe fades into the sky.
func _stop_colors(share: float) -> Array[Color]:
	if opening_at(share) > 0.0:
		return [land_color, land_color, land_color, Color(land_color, 0.0)]
	return [Color(foot_color, 0.0), foot_color.lerp(land_color, 0.4), land_color,
			Color(land_color, 0.0)]


func _quad(tool: SurfaceTool, points: Array[Vector3], colors: Array[Color]) -> void:
	for which: int in QUAD_ORDER:
		tool.set_color(colors[which])
		tool.add_vertex(points[which])
