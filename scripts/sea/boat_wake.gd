class_name BoatWake
extends Node3D
## The rowboat's wake and bow wave (#259): a ribbon of foam along the path its
## stern has just taken, opening into a V behind the stern and fading as it
## ages, and two little curls of foam either side of the stem that grow with
## the boat's speed.
##
## Place it under the [Rowboat]. Every frame it lays a new spot of wake behind
## the stern once the boat has moved on [member spacing] metres, forgets spots
## older than [member seconds], and rebuilds the ribbon from what's left, so a
## faster boat leaves a longer trail. Both are drawn by
## shaders/wake_foam.gdshader, which puts their vertices on the waves.

## The boat leaving the wake. Empty: the parent.
@export var boat: Rowboat
## The foam's material (shaders/wake_foam.gdshader). It's handed the sea's
## waves every frame.
@export var material: ShaderMaterial

@export_group("Wake")
## How long a spot of wake lasts, in seconds.
@export var seconds: float = 3.5
## How far the stern moves before a new spot is laid, in metres.
@export var spacing: float = 0.35
## How far behind the boat's middle its stern is, in metres.
@export var stern_distance: float = 1.45
## Half the wake's width at the stern, in metres.
@export var half_width: float = 0.4
## How fast the wake opens into a V behind the stern: metres of half-width
## for every metre behind it (0.33 is about the angle of a real boat's wake).
@export var spread: float = 0.33
## How much wider it has spread by the time it's gone, besides the V, as a
## share of [member half_width].
@export var age_spread: float = 1.0
## Slower than this (metres a second) the boat lays no wake; at
## [member full_speed] and over the foam is as strong as it gets.
@export var still_speed: float = 0.25
@export var full_speed: float = 2.4

@export_group("Bow wave")
## How far ahead of the boat's middle its stem is, in metres.
@export var bow_distance: float = 1.5
## From this speed ahead (metres a second) the bow wave starts; it's full at
## [member full_speed].
@export var bow_from: float = 0.35

var _spots: PackedVector2Array = PackedVector2Array()
var _born: PackedFloat32Array = PackedFloat32Array()
var _power: PackedFloat32Array = PackedFloat32Array()
var _clock: float = 0.0
var _bow: float = 0.0
var _sea: Sea = null
var _ribbon_mesh: ImmediateMesh = null
var _ribbon: MeshInstance3D = null
var _bow_wave: MeshInstance3D = null


func _ready() -> void:
	if boat == null:
		boat = get_parent() as Rowboat
	_ribbon_mesh = ImmediateMesh.new()
	_ribbon = _drawn("Ribbon", _ribbon_mesh)
	_bow_wave = _drawn("BowWave", bow_mesh())
	_bow_wave.hide()


func _process(delta: float) -> void:
	if boat == null:
		return
	var at: Transform3D = boat.get_global_transform_interpolated()
	var forward: Vector2 = Rowboat.forward_of(boat.heading)
	var middle: Vector2 = Vector2(at.origin.x, at.origin.z)
	var stern: Vector2 = middle - forward * stern_distance
	lay(stern, boat.velocity.length(), delta)
	_bow = bow_strength(boat.velocity.dot(forward), bow_from, full_speed)
	if not is_instance_valid(_sea):
		_sea = get_tree().get_first_node_in_group(&"sea") as Sea
	if _sea != null and material != null:
		_sea.apply_waves_to(material)
		material.set_shader_parameter(&"sea_level", _sea.global_position.y)
	_build_ribbon(stern, power_of(boat.velocity.length(), still_speed, full_speed))
	var stem: Vector2 = middle + forward * bow_distance
	var level: float = _sea.global_position.y if _sea != null else at.origin.y
	var grow: Vector3 = Vector3(0.6 + 0.5 * _bow, 0.3 + _bow, 0.5 + 0.7 * _bow)
	_bow_wave.global_transform = Transform3D(
			Basis(Vector3.UP, boat.heading).scaled_local(grow), Vector3(stem.x, level, stem.y))
	_bow_wave.visible = _bow > 0.01
	_bow_wave.set_instance_shader_parameter(&"strength", _bow)


## One frame of wake: [param stern] (world x and z) is where the stern is now,
## [param speed] how fast the boat is going (metres a second). Forgets spots
## older than [member seconds], and lays a new one if the stern has moved
## [member spacing] on from the last and the boat is going faster than
## [member still_speed].
func lay(stern: Vector2, speed: float, delta: float) -> void:
	_clock += delta
	while not _born.is_empty() and _clock - _born[0] >= seconds:
		_spots.remove_at(0)
		_born.remove_at(0)
		_power.remove_at(0)
	if speed < still_speed:
		return
	if not _spots.is_empty() and stern.distance_to(_spots[_spots.size() - 1]) < spacing:
		return
	_spots.append(stern)
	_born.append(_clock)
	_power.append(power_of(speed, still_speed, full_speed))


## A mooring or save restore can move the boat across the island in one frame.
func clear_trail() -> void:
	_spots.clear()
	_born.clear()
	_power.clear()
	_clock = 0.0
	_bow = 0.0
	if _ribbon_mesh != null:
		_ribbon_mesh.clear_surfaces()
		_bow_wave.hide()


## How many spots of wake there are now.
func spot_count() -> int:
	return _spots.size()


## How old spot [param index] is (0 the oldest), as a share of
## [member seconds]: 0 just laid, 1 gone.
func age_of(index: int) -> float:
	return clampf((_clock - _born[index]) / seconds, 0.0, 1.0)


## How strong spot [param index] is, 0 to 1, from the boat's speed when it
## was laid.
func power_at(index: int) -> float:
	return _power[index]


## How long the wake is now, along the path, in metres.
func trail_length() -> float:
	var length: float = 0.0
	for i: int in range(1, _spots.size()):
		length += _spots[i].distance_to(_spots[i - 1])
	return length


## How big the bow wave is now, 0 to 1.
func bow_wave() -> float:
	return _bow


## How strong the foam laid at [param speed] is: 0 at [param still] or
## slower, 1 at [param full] or faster.
static func power_of(speed: float, still: float, full: float) -> float:
	return clampf(inverse_lerp(still, full, speed), 0.0, 1.0)


## Half the wake's width [param behind] metres (along its path) behind the
## stern, for foam [param age] old (0 to 1) laid at [param power]: it opens
## into a V with distance and spreads a little more as it ages.
func half_width_at(behind: float, age: float, power: float) -> float:
	return half_width * (0.6 + 0.4 * power) + behind * spread + half_width * age_spread * age


## How big the bow wave is going [param speed] ahead (negative is backing
## water): nothing below [param from], growing smoothly to 1 at [param full].
static func bow_strength(speed: float, from: float, full: float) -> float:
	return smoothstep(from, full, speed)


## The bow wave's mesh: two strips spreading back (+Z) from the stem either
## side, each with a low ridge of water a little way out from the hull. Its
## UV.x runs from the hull (0.5) out to the strip's edge (1); COLOR.r grows
## along the strip, so the foam breaks up towards its tail.
static func bow_mesh(steps: int = 8) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var first: int = 0 if side < 0.0 else (steps + 1) * 3
		for step: int in steps + 1:
			var t: float = float(step) / float(steps)
			var hull: Vector3 = Vector3(side * 0.6 * sqrt(t), 0.0, 1.6 * t)
			var out: Vector3 = Vector3(side * (0.3 + 0.9 * t), 0.0, 0.3 * t)
			var ridge: float = 0.2 * sin(PI * minf(t * 1.4, 1.0)) * (1.0 - 0.4 * t)
			var across: Array[Vector3] = [hull, hull + out * 0.55 + Vector3.UP * ridge, hull + out]
			var uvs: Array[float] = [0.5, 0.8, 1.0]
			for i: int in 3:
				tool.set_color(Color(t * 0.75, 1.0, 0.0, 1.0))
				tool.set_uv(Vector2(uvs[i], t))
				tool.set_normal(Vector3.UP)
				tool.add_vertex(across[i])
		for step: int in steps:
			for i: int in 2:
				var a: int = first + step * 3 + i
				var b: int = a + 3
				tool.add_index(a)
				tool.add_index(b)
				tool.add_index(a + 1)
				tool.add_index(a + 1)
				tool.add_index(b)
				tool.add_index(b + 1)
	return tool.commit()


# Rebuilds the ribbon: a strip through the spots, oldest first, ending at the
# stern as it is now.
func _build_ribbon(stern: Vector2, power_now: float) -> void:
	_ribbon_mesh.clear_surfaces()
	var spots: PackedVector2Array = _spots.duplicate()
	var ages: PackedFloat32Array = PackedFloat32Array()
	var powers: PackedFloat32Array = _power.duplicate()
	for i: int in _spots.size():
		ages.append(age_of(i))
	if not spots.is_empty() and stern.distance_to(spots[spots.size() - 1]) > 0.05:
		spots.append(stern)
		ages.append(0.0)
		powers.append(power_now)
	if spots.size() < 2:
		return
	# How far each spot is behind the stern, along the path.
	var behind: PackedFloat32Array = PackedFloat32Array()
	behind.resize(spots.size())
	for i: int in range(spots.size() - 2, -1, -1):
		behind[i] = behind[i + 1] + spots[i].distance_to(spots[i + 1])
	_ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in spots.size():
		var before: Vector2 = spots[maxi(i - 1, 0)]
		var after: Vector2 = spots[mini(i + 1, spots.size() - 1)]
		var along: Vector2 = (after - before).normalized()
		var across: Vector2 = Vector2(-along.y, along.x)
		var width: float = half_width_at(behind[i], ages[i], powers[i])
		var colour: Color = Color(ages[i], powers[i], 0.0, 1.0)
		for edge: int in 2:
			var offset: Vector2 = across * width * (1.0 if edge == 0 else -1.0)
			_ribbon_mesh.surface_set_color(colour)
			_ribbon_mesh.surface_set_uv(Vector2(float(edge), 0.0))
			_ribbon_mesh.surface_set_normal(Vector3.UP)
			_ribbon_mesh.surface_add_vertex(Vector3(spots[i].x + offset.x, 0.0, spots[i].y + offset.y))
	_ribbon_mesh.surface_end()


func _drawn(node_name: String, mesh: Mesh) -> MeshInstance3D:
	var drawn: MeshInstance3D = MeshInstance3D.new()
	drawn.name = node_name
	drawn.mesh = mesh
	drawn.material_override = material
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.top_level = true
	drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# The shader lifts and drops the vertices with the waves.
	drawn.extra_cull_margin = 3.0
	add_child(drawn)
	return drawn
