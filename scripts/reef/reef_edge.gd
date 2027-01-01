class_name ReefEdge
extends Node3D
## Where the island's sea ends (#1143). [ReefCurrents] turns a swimmer back out there; this says
## why, and says it first: fog gathers over the water ahead and the swell gets up, and below, the
## blue goes cold and black that way. Behind them, home stays clear.
##
## Quiet on purpose: thick and slow, with nothing in it. The story's fog does its frightening later.

const FOG: Shader = preload("res://shaders/reef/reef_edge_fog.gdshader")
## How far past the lip it starts to show, and where it is all there, in metres: without diving
## gear, and with. The current starts after the first of these.
const EARLY: Vector2 = Vector2(0.0, 13.0)
const GEARED: Vector2 = Vector2(6.0, 32.0)
## How much nearer in the fog stands without the gear, in metres.
const NEARER: float = 24.0
## How long it takes to gather or to clear, about, in seconds.
const EASE: float = 1.4
## How much taller the waves run at the edge.
const SWELL: float = 0.5
## The rows of fog: how far past the lip, how wide and tall a piece is, and how far apart, in metres.
const ROWS: Array[Vector4] = [Vector4(40.0, 19.0, 4.5, 9.0), Vector4(50.0, 28.0, 10.0, 10.0),
	Vector4(64.0, 44.0, 22.0, 15.0), Vector4(80.0, 60.0, 34.0, 22.0)]
## The edge is found at this many places round the island, and looked for this far out.
const PLACES: int = 72
const FURTHEST: float = 260.0
## What the fog is mostly the colour of, by any light.
const PALE: Color = Color(0.80, 0.93, 1.10)
## The middle of the island, x and z.
const MIDDLE: Vector2 = Vector2(0.0, 10.0)

@export var reef: ReefWaters

## How near the edge the swimmer is: 0 over the reef, 1 where they can get no further.
var close: float = 0.0
## The way out to sea from the swimmer, x and z.
var way_out: Vector2 = Vector2.UP

var _cards: MultiMeshInstance3D
var _paint: ShaderMaterial = ShaderMaterial.new()
# Whether the fog was laid for somebody with diving gear.
var _geared: bool = false


func _ready() -> void:
	_paint.shader = FOG
	# After the sea, and before the splashes.
	_paint.render_priority = 3
	_paint.set_shader_parameter(&"billows", _billows())
	_cards = MultiMeshInstance3D.new()
	_cards.name = "Fog"
	_geared = reef.swimmer.feel.diving_gear
	_cards.multimesh = _lay()
	_cards.material_override = _paint
	_cards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cards.extra_cull_margin = 40.0
	_cards.visible = false
	add_child(_cards)


func _process(delta: float) -> void:
	var swimmer: ReefSwimmer = reef.swimmer
	var spot: Vector3 = swimmer.middle()
	if swimmer.feel.diving_gear != _geared:
		_geared = not _geared
		_cards.multimesh = _lay()
	var goal: float = closeness(spot, _geared) if swimmer.is_swimming() else 0.0
	var before: float = close
	close = lerpf(close, goal, 1.0 - exp(-delta * 2.0 / EASE))
	if goal == 0.0 and close < 0.002:
		close = 0.0
	if close > 0.0:
		way_out = -ReefCurrents.way_home(spot)
	if close != before:
		reef.show_swell()
	reef.optics.set_edge(way_out, close)
	_cards.visible = close > 0.0 and reef.optics.camera_depth < 0.0
	if _cards.visible:
		_paint.set_shader_parameter(&"amount", close)
		_paint.set_shader_parameter(&"colour", _colour())


## How near the edge [param spot] is, 0 to 1.
static func closeness(spot: Vector3, geared: bool) -> float:
	var shows: Vector2 = GEARED if geared else EARLY
	return smoothstep(shows.x, shows.y, ReefCurrents.past_the_lip(spot))


## How much taller than the hour's own the waves are now.
func roughness() -> float:
	return 1.0 + SWELL * close


# The hour's own light in it, but pale and cool, so that it stands out from a warm sky.
func _colour() -> Color:
	var look: ReefLook = reef.optics.look
	var air: Environment = reef.world.environment
	var mist: Color = air.fog_light_color * air.fog_light_energy
	var got: Color = mist.lerp(look.sky_glow * clampf(look.daylight, 0.12, 1.0), 0.5)
	got = got.lerp(PALE * clampf(got.get_luminance() * 1.35, 0.14, 0.9), 0.5)
	return Color(got.r, got.g, got.b, 1.0)


# Pieces of fog in rows along the edge, all the way round.
func _lay() -> MultiMesh:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1143
	var edge: PackedFloat32Array = _edge()
	var at: PackedVector3Array = []
	var sizes: PackedVector2Array = []
	var ways: PackedVector2Array = []
	for row: Vector4 in ROWS:
		var angle: float = 0.0
		while angle < TAU:
			var out: float = _between(edge, angle) + row.x - ROWS[0].x \
					+ random.randf_range(-4.0, 4.0)
			var way: Vector2 = Vector2.from_angle(angle)
			var there: Vector2 = MIDDLE + way * out
			at.append(Vector3(there.x, 0.0, there.y))
			sizes.append(Vector2(row.y, row.z) * random.randf_range(0.75, 1.3))
			ways.append(way)
			angle += row.w * random.randf_range(0.7, 1.3) / out
	var laid: MultiMesh = MultiMesh.new()
	laid.transform_format = MultiMesh.TRANSFORM_3D
	laid.use_custom_data = true
	laid.mesh = QuadMesh.new()
	laid.instance_count = at.size()
	for i: int in at.size():
		var tall: float = sizes[i].y
		laid.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sizes[i].x, tall, 1.0)),
				at[i] + Vector3.UP * tall * 0.36))
		laid.set_instance_custom_data(i, Color(random.randf(), ways[i].x, ways[i].y,
				random.randf_range(0.7, 1.0)))
	return laid


# How far from the middle of the island the first row of fog is, all the way round.
func _edge() -> PackedFloat32Array:
	var found: PackedFloat32Array = []
	var first: float = ROWS[0].x - (0.0 if _geared else NEARER)
	for i: int in PLACES:
		var way: Vector2 = Vector2.from_angle(TAU * i / PLACES)
		var near: float = 20.0
		var far: float = FURTHEST
		for step: int in 8:
			var half: float = (near + far) * 0.5
			var spot: Vector2 = MIDDLE + way * half
			if ReefCurrents.past_the_lip(Vector3(spot.x, 0.0, spot.y)) < first:
				near = half
			else:
				far = half
		found.append(near)
	return found


static func _between(edge: PackedFloat32Array, angle: float) -> float:
	var place: float = angle / TAU * PLACES
	var first: int = int(place) % PLACES
	return lerpf(edge[first], edge[(first + 1) % PLACES], place - floorf(place))


static func _billows() -> NoiseTexture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 1143
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var texture: NoiseTexture2D = NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	return texture
