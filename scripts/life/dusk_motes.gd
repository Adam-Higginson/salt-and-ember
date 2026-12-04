class_name DuskMotes
extends MultiMeshInstance3D
## A few warm motes, like fireflies, hanging in small drifts low over the
## island's grass at dusk (#258). Sparse: a handful of drifts of three or so.
## Each one wanders in a slow loop and blinks softly; they vanish as
## [member dusk] falls to nothing, so by day there are none.
##
## Where they go is picked from the island's terrain (the node in group
## [code]ground[/code]; sea level where there is none), so they sit just above
## the ground and always on gentle grass, not rock, beach or cliff.

## How many drifts there are, and how many motes in each.
@export var drifts: int = 4
@export var per_drift: int = 3
## The middle of the island (x, z) the drifts are spread round.
@export var centre: Vector2 = Vector2(0.0, 70.0)
## 1 at dusk, 0 in daylight: how visible they are.
@export_range(0.0, 1.0) var dusk: float = 1.0:
	set(value):
		dusk = value
		visible = dusk > 0.02
## The same seed picks the same spots.
@export var seed_value: int = 258
## How high above the ground they hang, in metres.
@export var height_range: Vector2 = Vector2(0.5, 1.7)
## Spots this close (in x, z) to any of [member avoid] are skipped.
@export var avoid_radius: float = 5.5

## Where the buildings are (x, z): no mote is put inside one.
var avoid: PackedVector2Array = PackedVector2Array()
## Where each mote hangs when it's at rest, in the world.
var anchors: PackedVector3Array = PackedVector3Array()

var _phases: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0


func _ready() -> void:
	# The motes are placed afresh every drawn frame, so there's nothing for
	# Godot to smooth between physics ticks (and it warns if asked to).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _glow_quad()
	scatter()


func _process(delta: float) -> void:
	_time += delta
	_place()


## Picks the spots: [member drifts] clusters on gentle grass above the beach,
## each with [member per_drift] motes within a couple of metres.
func scatter() -> void:
	var terrain: Terrain3D = GroundSnap.terrain_in(get_tree())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	anchors = PackedVector3Array()
	_phases = PackedFloat32Array()
	var tries: int = 0
	var found: int = 0
	while found < drifts and tries < 400:
		tries += 1
		var spot: Vector2 = centre + Vector2.from_angle(rng.randf() * TAU) \
				* rng.randf_range(7.0, 32.0)
		if not _is_gentle_grass(terrain, spot) or _near_building(spot):
			continue
		found += 1
		for i: int in per_drift:
			var at: Vector2 = spot + Vector2.from_angle(rng.randf() * TAU) \
					* rng.randf_range(0.0, 2.2)
			var ground: float = GroundSnap.height_or_sea(terrain, at.x, at.y)
			anchors.append(Vector3(at.x, ground + rng.randf_range(height_range.x, height_range.y),
					at.y))
			_phases.append(rng.randf() * TAU)
	if multimesh != null:
		multimesh.instance_count = anchors.size()
	_place()


## Where mote [param index] is at [param time] seconds: a slow loop round its
## anchor, never more than a metre or so from it.
func position_at(index: int, time: float) -> Vector3:
	var phase: float = _phases[index]
	return anchors[index] + Vector3(
			0.7 * sin(time * 0.31 + phase), 0.25 * sin(time * 0.43 + phase * 2.0),
			0.7 * cos(time * 0.27 + phase))


## How bright mote [param index] is at [param time], 0 to 1: a slow blink,
## scaled by [member dusk].
func glow_at(index: int, time: float) -> float:
	var blink: float = 0.5 + 0.5 * sin(time * 0.9 + _phases[index] * 3.0)
	return dusk * (0.25 + 0.75 * blink * blink)


func _place() -> void:
	if multimesh == null:
		return
	for i: int in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, position_at(i, _time)))
		multimesh.set_instance_color(i, Color(1.0, 0.82, 0.45, glow_at(i, _time)))


func _is_gentle_grass(terrain: Terrain3D, at: Vector2) -> bool:
	var h: float = GroundSnap.height_or_sea(terrain, at.x, at.y)
	if h < 2.5:
		return false
	# Flat enough to be grass: not a bank or a cliff.
	var rise: float = maxf(absf(GroundSnap.height_or_sea(terrain, at.x + 1.5, at.y) - h),
			absf(GroundSnap.height_or_sea(terrain, at.x, at.y + 1.5) - h))
	if rise > 1.0:
		return false
	# And not on the path's flagstones.
	return not is_inside_tree() or IslandPaths.nearest(get_tree(), at.x, at.y).x > 2.0


func _near_building(at: Vector2) -> bool:
	for building: Vector2 in avoid:
		if building.distance_to(at) < avoid_radius:
			return true
	return false


## A small round soft glow that always faces the camera, added to what's behind
## it (so it can't darken anything), tinted by each mote's own colour.
func _glow_quad() -> QuadMesh:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	# Black at the rim: an added picture adds nothing there, so the quad's
	# corners never show as a square (#306).
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.disable_receive_shadows = true
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	quad.material = material
	return quad
