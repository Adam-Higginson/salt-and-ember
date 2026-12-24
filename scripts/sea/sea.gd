class_name Sea
extends MeshInstance3D
## The sea around the ship: a big, finely divided plane drawn by the water
## shader (shaders/water.gdshader), with waves from [member settings].
##
## Every frame it keeps the plane centred under the ship and hands the shader
## its uniforms. The ship's body never moves up and down (the deck must stay
## level for walking and cooking), so instead the sea moves around it: the
## plane is lowered by the wave height under the ship, so the swell rises and
## falls past the hull. The ship itself never tilts.

# Three separate wave fronts from the falling iron. Each stores x, z,
# seconds since impact and amplitude. Keep the profile in water.gdshaderinc.
const FRONTS: Array[StringName] = [&"break_far", &"break_mid", &"break_near"]

## How much of the waves is left in sheltered water, as in water.gdshaderinc.
const CALM_LEFT: float = 0.06
## How many sheltered places the water shader has room for.
const MOST_CALM: int = 2

## The waves. Shared with [Waves], so heights asked about match what's drawn.
@export var settings: WaveSettings
## The ship riding the sea. Optional: without one the sea stays put.
@export var ship: Ship
## Half the hull's width and length, in metres: where the water is cut out,
## and where hull foam forms.
@export var hull_half: Vector2 = Vector2(6.0, 15.0)
## How far the pointed bow reaches forward of that box at the waterline, in
## metres. The water is cut out and foams round it too.
@export var bow_reach: float = 3.6
## The plane moves in steps this long, so its vertices never slide across the
## waves (which would make them shimmer).
@export var grid_step: float = 4.0

## Rain intensity, 0 to 1, for the rain rings. Set by the weather.
var rain: float = 0.0:
	set(value):
		rain = clampf(value, 0.0, 1.0)

## How much of the Grave of the Lanterns shows far below the surface, 0 to
## 1: a few faint lights at different depths that stay put under the water
## as the camera moves. 0 (the open sea) unless a cutscene brings it up with
## [code]@grave on[/code] (see [SeaCues]).
var grave: float = 0.0:
	set(value):
		grave = clampf(value, 0.0, 1.0)

## Sheltered water, where the waves lie down: x and z of its middle, how far out it's
## calm, and how far out they're whole again. [method shelter] adds one.
var calm: PackedVector4Array = PackedVector4Array()

## How far the water has slid by a ship that stays put (see [PassingBy]), in metres, x
## and z: the waves are drawn that far along, so they're measured there too.
var gone_by: Vector2 = Vector2.ZERO

## Seconds of wave time. Shared with [Waves] calls so they agree with the shader.
var time: float:
	get:
		return _time

var _fronts: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]

var _time: float = 0.0
var _material: ShaderMaterial = null


func _ready() -> void:
	# So things aboard (a fishing float) can find the water's height.
	add_to_group(&"sea")
	_material = material_override as ShaderMaterial
	_follow_ship()
	_apply()


# On rendered frames, following where the ship is drawn, so the water and
# the hull never drift apart between physics ticks.
func _process(delta: float) -> void:
	_time += delta
	for i: int in _fronts.size():
		if _fronts[i].w > 0.0:
			_fronts[i].z += delta
			if _fronts[i].z >= 7.0:
				_fronts[i] = Vector4.ZERO
			set_instance_shader_parameter(FRONTS[i], _fronts[i])
	_follow_ship()
	_apply()


## How high the sea's surface is at world spot [param spot] (x and z) right
## now, above its still level, before the plane is lowered for the ship.
func height_at(spot: Vector2) -> float:
	if settings == null:
		return 0.0
	var there: Vector2 = spot - gone_by
	var level: float = Waves.height_at(settings, there, _time) \
			* lerpf(1.0, CALM_LEFT, calm_at(there))
	for front: Vector4 in _fronts:
		if front.w > 0.0:
			level += impact_height(spot, front)
	return level


## How sheltered the water is at [param spot]: 0 for the open sea, 1 for still.
func calm_at(spot: Vector2) -> float:
	var still: float = 0.0
	for pool: Vector4 in calm:
		still = maxf(still, 1.0 - smoothstep(pool.z, pool.w,
				spot.distance_to(Vector2(pool.x, pool.y))))
	return still


## Makes the water still [param radius] metres round [param middle], and rough again by
## [param edge]. There's room for [constant MOST_CALM] such places.
func shelter(middle: Vector3, radius: float, edge: float) -> void:
	if calm.size() >= MOST_CALM:
		push_error("The sea has no room for another sheltered place.")
		return
	calm.append(Vector4(middle.x, middle.z, radius, edge))


## Start one expanding surge per section of the span.
func strike_water(spot: Vector2, section: int, amplitude: float) -> void:
	if _fronts[section].w == 0.0:
		_fronts[section] = Vector4(spot.x, spot.y, 0.0, amplitude)


static func impact_height(spot: Vector2, front: Vector4) -> float:
	var age: float = front.z
	var radius: float = spot.distance_to(Vector2(front.x, front.y))
	var d: float = radius - age * 10.0
	var crest: float = exp(-d * d / 16.0) - 0.5 * exp(-pow(d + 5.5, 2.0) / 22.0)
	var trough: float = exp(-radius * radius / 35.0) * (1.0 - smoothstep(0.0, 0.6, age))
	var fade: float = smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(3.0, 7.0, age))
	return front.w * fade * (crest * smoothstep(0.1, 0.45, age) - trough) / (1.0 + age)


## Hands [param material] the waves as they are now: the uniforms
## [code]wave_count[/code], [code]wave_a[/code], [code]wave_b[/code] and
## [code]wave_time[/code], as the water shader has them. Anything else drawn
## from the same waves (the spray, [SeaSpray]) is given them this way.
func apply_waves_to(material: ShaderMaterial) -> void:
	if settings == null:
		return
	var a: PackedVector4Array = PackedVector4Array()
	var b: PackedVector4Array = PackedVector4Array()
	for layer: WaveLayer in settings.used_layers():
		var dir: Vector2 = layer.direction()
		a.append(Vector4(dir.x, dir.y, layer.wave_number(), layer.speed()))
		b.append(Vector4(layer.amplitude, layer.sideways(), 0.0, 0.0))
	while a.size() < WaveSettings.MAX_LAYERS:
		a.append(Vector4.ZERO)
		b.append(Vector4.ZERO)
	material.set_shader_parameter("wave_count", settings.used_layers().size())
	material.set_shader_parameter("wave_a", a)
	material.set_shader_parameter("wave_b", b)
	material.set_shader_parameter("wave_time", _time * settings.time_scale)


# Centres the plane under the ship (in grid steps) and lowers it by the wave
# height there, so the waterline stays put on the hull while the sea moves.
func _follow_ship() -> void:
	if not is_instance_valid(ship):
		return
	var at: Transform3D = ship.get_global_transform_interpolated()
	var spot: Vector2 = Vector2(at.origin.x, at.origin.z)
	global_position = Vector3(
		snappedf(spot.x, grid_step),
		at.origin.y - height_at(spot),
		snappedf(spot.y, grid_step),
	)


# Hands the shader the waves, the time, the hull and the weather.
func _apply() -> void:
	if _material == null or settings == null:
		return
	apply_waves_to(_material)
	_material.set_shader_parameter("calm_pools", _calm_pools())
	_material.set_shader_parameter("rain", rain)
	_material.set_shader_parameter("grave", grave)
	_material.set_shader_parameter("hull_half", hull_half)
	_material.set_shader_parameter("bow_reach", bow_reach)
	if is_instance_valid(ship):
		var hull: Transform3D = ship.get_global_transform_interpolated()
		_material.set_shader_parameter("hull_inverse", Projection(hull.affine_inverse()))
		_material.set_shader_parameter("wake", ship.way)


# As many as the shader has room for, the spare ones empty.
func _calm_pools() -> PackedVector4Array:
	var pools: PackedVector4Array = calm.duplicate()
	pools.resize(MOST_CALM)
	return pools
