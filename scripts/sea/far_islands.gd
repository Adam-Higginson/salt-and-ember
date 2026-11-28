class_name FarIslands
extends Node3D
## Far islands half-lost in the haze at the horizon (#275): a few faint
## silhouettes round home waters, so the island isn't alone on the sea and
## the story's drifting islands are out there in the fog.
##
## Each is one upright strip with a wandering skyline (a few low humps),
## built here in code from [member seed_value], facing the middle. They're
## drawn unshaded in [member land_color], and the scene's own fog does the
## rest: at their distance it covers about half of them in the haze's
## colour, warmer towards the sun, so they sit in the same air as everything
## else. Every edge fades out rather than ending: a soft fringe over the
## skyline, both ends, and the foot, which fades into the far sea a few
## metres under the waterline (from high up, the sea plane ends short of the
## horizon, and an opaque foot showed past it as a pale box).
##
## They keep their distance: every frame this node moves to stand under the
## camera (across the water, not up and down), as the sky does. However far
## you row, they stay out on the horizon and can never be reached. Nothing
## here collides.

## Where each island stands: its compass bearing from the middle, in
## degrees (0 is north, -Z; 90 is east, +X), one per island.
@export var bearings: PackedFloat32Array = PackedFloat32Array([300.0, 18.0, 74.0, 212.0])
## How far away they stand, in metres: each one somewhere in this range.
@export var distance: Vector2 = Vector2(640.0, 900.0)
## How wide (x) and tall (y) each is, in metres: somewhere in these ranges.
@export var width_range: Vector2 = Vector2(150.0, 320.0)
@export var height_range: Vector2 = Vector2(22.0, 52.0)
## The colour of the land before the haze covers it.
@export var land_color: Color = Color(0.08, 0.065, 0.16)
## A paler, hazier colour at the foot, where mist lies on the water.
@export var foot_color: Color = Color(0.36, 0.28, 0.42)
## How far under the waterline the mist fades out into the far sea, in
## metres.
@export var mist_depth: float = 3.0
## How tall the soft fringe over the skyline is, in metres, and how much of
## each end (a share of its width) fades out into the haze.
@export var soft_edge: float = 4.0
@export var soft_ends: float = 0.08
## Which skylines and sizes you get.
@export var seed_value: int = 275
## Whether to stand under the camera every frame (off only for tests).
@export var follow_camera: bool = true

var _material: StandardMaterial3D = null


func _ready() -> void:
	build()


func _process(_delta: float) -> void:
	if not follow_camera:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var at: Vector3 = camera.global_position
		global_position = Vector3(at.x, global_position.y, at.z)


## Builds the islands afresh, one child [MeshInstance3D] each.
func build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.vertex_color_use_as_albedo = true
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Its edges fade out (the vertex colours' alpha).
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	for index: int in bearings.size():
		var far: float = random.randf_range(distance.x, distance.y)
		var wide: float = random.randf_range(width_range.x, width_range.y)
		var tall: float = random.randf_range(height_range.x, height_range.y)
		var island: MeshInstance3D = MeshInstance3D.new()
		island.name = "FarIsland%d" % (index + 1)
		island.mesh = _strip(wide, tall, random.randi())
		island.material_override = _material
		island.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(island)
		var toward: Vector3 = direction_of(bearings[index])
		island.position = toward * far
		# Face the middle: the strip lies along its own x.
		island.basis = Basis(Vector3.UP, atan2(toward.x, toward.z))


## The flat direction of compass bearing [param degrees] (0 north, -Z).
static func direction_of(degrees: float) -> Vector3:
	var turn: float = deg_to_rad(degrees)
	return Vector3(sin(turn), 0.0, -cos(turn))


## The islands' meshes, one per bearing.
func islands() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child: Node in get_children():
		if child is MeshInstance3D:
			found.append(child as MeshInstance3D)
	return found


## How tall island [param island]'s skyline is above the still sea at its
## highest, in metres (under its soft fringe).
func height_of(island: MeshInstance3D) -> float:
	return island.get_aabb().end.y - soft_edge


# One island: an upright strip [param wide] metres across, with a skyline of
# a peak and a shoulder or two up to [param tall] metres, falling to the sea
# at both ends. Four rows of points: the top of the soft fringe (clear), the
# skyline, the waterline (pale, the mist on the water) and the bottom of the
# mist (clear). Each end fades out too.
func _strip(wide: float, tall: float, shape_seed: int) -> ArrayMesh:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = shape_seed
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = shape_seed
	noise.frequency = 6.0 / wide
	noise.fractal_octaves = 3
	# Each hump: where along (0 to 1), how wide (a share of the island), how
	# tall. A peak to one side of the middle, and a long low ridge or two
	# running off the other way, so no two read the same.
	var side: float = 1.0 if random.randf() < 0.5 else -1.0
	var peak: float = 0.5 + side * random.randf_range(0.05, 0.18)
	var humps: Array[Vector3] = [Vector3(peak, random.randf_range(0.2, 0.3), 1.0)]
	for ridge: int in random.randi_range(1, 2):
		var along: float = peak - side * random.randf_range(0.18, 0.36) * (1.0 + ridge * 0.5)
		humps.append(Vector3(clampf(along, 0.15, 0.85), random.randf_range(0.22, 0.38),
				random.randf_range(0.3, 0.6)))
	var columns: int = 40
	var points: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	for column: int in columns:
		var u_a: float = float(column) / columns
		var u_b: float = float(column + 1) / columns
		var x_a: float = (u_a - 0.5) * wide
		var x_b: float = (u_b - 0.5) * wide
		var top_a: float = maxf(skyline(u_a, tall, humps, noise, wide), 0.0)
		var top_b: float = maxf(skyline(u_b, tall, humps, noise, wide), 0.0)
		var end_a: float = end_fade(u_a, soft_ends)
		var end_b: float = end_fade(u_b, soft_ends)
		# Each row: its height at either side of the column, and how opaque.
		var rows: Array[Vector3] = [Vector3(top_a + soft_edge, top_b + soft_edge, 0.0),
				Vector3(top_a, top_b, 1.0), Vector3(0.0, 0.0, 1.0), Vector3(-mist_depth, -mist_depth, 0.0)]
		for row: int in rows.size() - 1:
			var upper: Vector3 = rows[row]
			var lower: Vector3 = rows[row + 1]
			# Each corner: x, height, and how opaque (in z).
			var corners: Array[Vector3] = [
				Vector3(x_a, upper.x, upper.z * end_a), Vector3(x_b, upper.y, upper.z * end_b),
				Vector3(x_a, lower.x, lower.z * end_a), Vector3(x_b, upper.y, upper.z * end_b),
				Vector3(x_b, lower.y, lower.z * end_b), Vector3(x_a, lower.x, lower.z * end_a),
			]
			for corner: Vector3 in corners:
				points.append(Vector3(corner.x, corner.y, 0.0))
				var colour: Color = colour_at(corner.y, tall)
				colour.a = corner.z
				colours.append(colour)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colours
	var strip: ArrayMesh = ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return strip


## The colour an island [param tall] metres high is drawn in at
## [param height] above the still sea: darker up the hill, paler where mist
## lies on the water.
func colour_at(height: float, tall: float) -> Color:
	var up: float = clampf(height / maxf(tall, 1.0), 0.0, 1.0)
	return foot_color.lerp(land_color, smoothstep(0.0, 0.5, up))


## How opaque an island is [param u] of the way along it (0 to 1): fading
## out over the last [param ends] of its width at either end.
static func end_fade(u: float, ends: float) -> float:
	return smoothstep(0.0, ends, u) * smoothstep(1.0, 1.0 - ends, u)


## The skyline's height [param u] of the way along an island (0 to 1), in
## metres: the highest of its [param humps] (each where along, how wide, how
## tall), roughened by [param noise], falling into the sea at both ends.
static func skyline(u: float, tall: float, humps: Array[Vector3], noise: FastNoiseLite, wide: float) -> float:
	var profile: float = 0.0
	for index: int in humps.size():
		var hump: Vector3 = humps[index]
		var off: float = clampf(absf(u - hump.x) / hump.y, 0.0, 1.0)
		# The first is a peak, round at the top with hollow lower flanks; the
		# rest are broader, lower ridges. Both ease out into the sea at their
		# ends, so no skyline ends in a sheer edge.
		var shape: float = pow(cos(off * PI * 0.5), 1.8) if index == 0 else pow(1.0 - off * off, 1.6)
		profile = maxf(profile, hump.z * shape)
	var rough: float = noise.get_noise_1d(u * wide) * 0.12
	# Where there's no land, the strip sinks under the sea.
	var sunk: float = 3.0 * (1.0 - smoothstep(0.0, 0.04, profile))
	return tall * maxf(profile * (1.0 + rough), 0.0) - sunk
