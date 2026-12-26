@tool
class_name RopeLine
extends MeshInstance3D
## A twisted rope from one point to another (#873), hanging and moving in the
## world's wind ([WindModel]). Say where it runs with [method lay], and ask
## [method point] where it is, sway and all.

const SHADER: Shader = preload("res://shaders/rope.gdshader")
const CHAIN: Shader = preload("res://shaders/chain.gdshader")
## A chain's links: how far apart, and enough of them for the longest shot.
const PITCH: float = 0.07
const LINKS: int = 360
const AROUND: int = 8
const ALONG: int = 72
## How far a metre of slack leans in an ordinary breeze, in metres, and how far
## the rope swings back and forth about that.
const LEAN: float = 0.16
const SWING: float = 0.13

static var _tube: ArrayMesh = null
static var _links: ArrayMesh = null
static var _fibre: NoiseTexture2D = null

## How fat it is, in metres.
var radius: float = 0.035
## Makes each rope swing in its own time.
var seed_value: float = 0.0
## How far a shiver throws it, in metres, and how fast that dies away.
var shiver: float = 0.0
var shiver_fade: float = 5.0
var shiver_rate: float = 55.0
## The weight on it: how far it pulls the rope down, and where.
var dip: float = 0.0
var dip_at: float = 0.5

var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.RIGHT
var _sag: float = 0.0
var _slack: float = 0.0
var _look: ShaderMaterial = ShaderMaterial.new()


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _shared_tube()
	_look.shader = SHADER
	_look.set_shader_parameter(&"fibre", _shared_fibre())
	material_override = _look


## Its colours, on the lit side and between the strands.
func paint(light: Color, dark: Color) -> void:
	_look.set_shader_parameter(&"light_fibre", light)
	_look.set_shader_parameter(&"dark_fibre", dark)


## The same line as a chain of iron links.
static func chain() -> RopeLine:
	var made: RopeLine = RopeLine.new()
	made.mesh = _shared_links()
	made._look.shader = CHAIN
	made._look.set_shader_parameter(&"pitch", PITCH)
	made._look.set_shader_parameter(&"worn", Color("ffcb75"))
	made._look.set_shader_parameter(&"iron", Color("97623e"))
	return made


func _process(delta: float) -> void:
	shiver *= exp(-shiver_fade * delta)
	draw()


## Runs it from [param from] to [param to], its middle hanging [param sag] metres
## low. [param slack] is how much the wind has to play with, in metres.
func lay(from: Vector3, to: Vector3, sag: float, slack: float) -> void:
	_from = from
	_to = to
	_sag = sag
	_slack = slack


## Where the rope is, [param at] of the way along, as it hangs now.
func point(at: float) -> Vector3:
	var weight: float = at / maxf(dip_at, 0.001) if at < dip_at \
			else (1.0 - at) / maxf(1.0 - dip_at, 0.001)
	return _from.lerp(_to, at) + _bow() * 4.0 * at * (1.0 - at) + Vector3.DOWN * dip * weight


func draw() -> void:
	if not is_inside_tree():
		return
	global_transform = Transform3D.IDENTITY
	var run: Vector3 = _to - _from
	var bow: Vector3 = _bow()
	var side: Vector3 = run.cross(Vector3.UP).normalized() if run.slide(Vector3.UP).length() > 0.01 \
			else Vector3.RIGHT
	# The culling box must hold the bent rope, not the flat grid it's made from.
	var box: AABB = AABB(_from, Vector3.ZERO).expand(_to)
	custom_aabb = box.expand(_from.lerp(_to, 0.5) + bow + Vector3.DOWN * dip) \
			.grow(radius + shiver + 0.1)
	_look.set_shader_parameter(&"from_point", _from)
	_look.set_shader_parameter(&"to_point", _to)
	_look.set_shader_parameter(&"bow", bow)
	_look.set_shader_parameter(&"shiver", (side + Vector3.UP).normalized() * shiver)
	_look.set_shader_parameter(&"waves", clampf(run.length() * 0.35, 1.0, 5.0))
	_look.set_shader_parameter(&"phase", -_now() * shiver_rate)
	_look.set_shader_parameter(&"dip", Vector3.DOWN * dip)
	_look.set_shader_parameter(&"dip_at", dip_at)
	_look.set_shader_parameter(&"radius", radius)
	_look.set_shader_parameter(&"metres", run.length())


func _now() -> float:
	return WindModel.shared.time


# How far the middle is out of line: down with its own weight, and over with the wind,
# swinging in and out of a lean the way a hanging rope does.
func _bow() -> Vector3:
	if _slack <= 0.0:
		return Vector3.DOWN * _sag
	var wind: WindModel = WindModel.shared
	var time: float = _now() + seed_value * 7.3
	# A longer drop swings slower, like a pendulum.
	var rate: float = sqrt(9.8 / maxf(_slack, 0.25)) * 0.62
	var swing: float = sin(time * rate) * 0.65 + sin(time * rate * 0.57 + 1.3) * 0.35
	var over: float = _slack * wind.push() * (LEAN + SWING * swing * (0.6 + 0.8 * wind.gust()))
	# Swinging out lifts it a little.
	return Vector3.DOWN * (_sag - over * over / maxf(2.0 * _slack, 0.1)) + wind.direction3() * over


static func _shared_tube() -> ArrayMesh:
	if _tube != null:
		return _tube
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in ALONG + 1:
		for j: int in AROUND + 1:
			tool.set_uv(Vector2(float(i) / ALONG, float(j) / AROUND))
			tool.set_normal(Vector3.UP)
			tool.set_tangent(Plane(1, 0, 0, 1))
			tool.add_vertex(Vector3(float(i) / ALONG, 0, float(j) / AROUND))
	for i: int in ALONG:
		for j: int in AROUND:
			var a: int = i * (AROUND + 1) + j
			var b: int = a + AROUND + 1
			for corner: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(corner)
	_tube = tool.commit()
	return _tube


# Long links, each a quarter turn on from the last, all at the origin: the shader
# lays them out.
static func _shared_links() -> ArrayMesh:
	if _links != null:
		return _links
	const ROUND: int = 10
	const THICK: int = 5
	const WIRE: float = 0.012
	const HALF: float = 0.026
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in LINKS:
		var turn: Basis = Basis(Vector3.RIGHT, PI / 2.0 * (i % 2) + 0.35)
		var first: int = i * ROUND * THICK
		for j: int in ROUND:
			var around: float = TAU * (j + 0.5) / ROUND
			var out: Vector3 = Vector3(cos(around), sin(around), 0)
			var middle: Vector3 = out * HALF + Vector3(signf(out.x) * (PITCH * 0.5 - HALF * 0.55), 0, 0)
			for k: int in THICK:
				var about: float = TAU * k / THICK
				var normal: Vector3 = out * cos(about) + Vector3(0, 0, sin(about))
				tool.set_uv2(Vector2(i, 0))
				tool.set_normal(turn * normal)
				tool.add_vertex(turn * (middle + normal * WIRE))
				var a: int = first + j * THICK + k
				var b: int = first + j * THICK + (k + 1) % THICK
				var c: int = first + ((j + 1) % ROUND) * THICK + k
				var d: int = first + ((j + 1) % ROUND) * THICK + (k + 1) % THICK
				for corner: int in [a, c, b, b, c, d]:
					tool.add_index(corner)
	_links = tool.commit()
	return _links


static func _shared_fibre() -> NoiseTexture2D:
	if _fibre == null:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.frequency = 0.03
		noise.fractal_octaves = 4
		_fibre = NoiseTexture2D.new()
		_fibre.width = 256
		_fibre.height = 256
		_fibre.seamless = true
		_fibre.noise = noise
	return _fibre
