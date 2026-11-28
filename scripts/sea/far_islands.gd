class_name FarIslands
extends Node3D
## Far islands half-lost in the haze at the horizon (#275): a few faint
## silhouettes round home waters, so the island isn't alone on the sea and
## the story's drifting islands are out there in the fog.
##
## Each is one upright strip with a wandering skyline (a few low humps),
## built here in code from [member seed_value], facing the middle, its foot
## sunk under the sea so the edge of the water hides it. They're drawn
## unshaded in [member land_color], and the scene's own fog does the rest:
## at their distance it covers about half of them in the haze's colour,
## warmer towards the sun, so they sit in the same air as everything else.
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
## How far under the still sea each one's foot goes, so its bottom edge is
## always behind the water's far edge, never seen.
@export var foot_depth: float = 40.0
## The colour of the land before the haze covers it.
@export var land_color: Color = Color(0.08, 0.065, 0.16)
## A paler, hazier colour at the foot, where mist lies on the water.
@export var foot_color: Color = Color(0.36, 0.28, 0.42)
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
## highest, in metres.
func height_of(island: MeshInstance3D) -> float:
	return island.get_aabb().end.y


# One island: an upright strip [param wide] metres across, with a skyline of
# a peak and a shoulder or two up to [param tall] metres, falling to the sea
# at both ends. Three rows of points: the sunk foot, the waterline (pale, the
# mist on the water) and the skyline.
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
		var top_a: float = skyline(u_a, tall, humps, noise, wide)
		var top_b: float = skyline(u_b, tall, humps, noise, wide)
		# Waterline to skyline, then the sunk foot to the waterline.
		var rows: Array[Vector2] = [Vector2(maxf(top_a, 0.0), maxf(top_b, 0.0)), Vector2(0.0, 0.0),
				Vector2(-foot_depth, -foot_depth)]
		for row: int in 2:
			var upper: Vector2 = rows[row]
			var lower: Vector2 = rows[row + 1]
			var corners: Array[Vector3] = [
				Vector3(x_a, upper.x, 0.0), Vector3(x_b, upper.y, 0.0), Vector3(x_a, lower.x, 0.0),
				Vector3(x_b, upper.y, 0.0), Vector3(x_b, lower.y, 0.0), Vector3(x_a, lower.x, 0.0),
			]
			for corner: Vector3 in corners:
				points.append(corner)
				# Darker up the hill, paler where mist lies on the water.
				var up: float = clampf(corner.y / maxf(tall, 1.0), 0.0, 1.0)
				colours.append(foot_color.lerp(land_color, smoothstep(0.0, 0.5, up)))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colours
	var strip: ArrayMesh = ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return strip


## The skyline's height [param u] of the way along an island (0 to 1), in
## metres: the highest of its [param humps] (each where along, how wide, how
## tall), roughened by [param noise], falling into the sea at both ends.
static func skyline(u: float, tall: float, humps: Array[Vector3], noise: FastNoiseLite, wide: float) -> float:
	var profile: float = 0.0
	for index: int in humps.size():
		var hump: Vector3 = humps[index]
		var off: float = clampf(absf(u - hump.x) / hump.y, 0.0, 1.0)
		# The first is a peak, round at the top with hollow lower flanks; the
		# rest are flatter-topped ridges.
		var shape: float = pow(cos(off * PI * 0.5), 1.8) if index == 0 else pow(1.0 - off * off, 0.5)
		profile = maxf(profile, hump.z * shape)
	var rough: float = noise.get_noise_1d(u * wide) * 0.12
	# Where there's no land, the strip sinks under the sea.
	var sunk: float = 3.0 * (1.0 - smoothstep(0.0, 0.04, profile))
	return tall * maxf(profile * (1.0 + rough), 0.0) - sunk
