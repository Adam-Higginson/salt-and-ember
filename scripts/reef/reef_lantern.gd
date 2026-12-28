class_name ReefLantern
extends ReefPiece
## A drowned stone lantern (#1143) that remembers how to shine. An ember in it can be seen a long way
## off; come close and it wakes, and stays awake. Nobody says who set them there.

signal woke(at: Vector3)

const GROUP_LIT: StringName = &"reef_lanterns"
const COLOUR: Color = Color(1.0, 0.66, 0.30)

@export var wakes_at: float = 6.0
@export var chamber: float = 0.86
@export var power: float = 5.0
## How bright it is asleep, as a part of its light.
@export var ember: float = 0.16

## 0 dark, 1 shining.
var lit: float = 0.0
var awake: bool = false
## Somebody hanging still beside it, 0 to 1: it burns up towards waking.
var coaxed: float = 0.0

var _out: bool = false
var _flame: MeshInstance3D
var _glass: StandardMaterial3D


func _ready() -> void:
	super._ready()
	add_to_group(GROUP_LIT)
	_glass = StandardMaterial3D.new()
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.albedo_color = Color.BLACK
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.13
	ball.height = 0.30
	ball.radial_segments = 12
	ball.rings = 8
	_flame = MeshInstance3D.new()
	_flame.mesh = ball
	_flame.material_override = _glass
	_flame.position.y = chamber
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.visible = false
	add_child(_flame)


## Where its light is, in the world.
func light_at() -> Vector3:
	return to_global(Vector3.UP * chamber)


## Wakes it, however far off anybody is.
func wake_up() -> void:
	_out = false
	if not awake:
		awake = true
		woke.emit(light_at())


## Puts it out, ember and all, until [method kindle].
func go_out() -> void:
	_out = true


func kindle() -> void:
	_out = false


func tick(delta: float, swimmer_at: Vector3) -> void:
	if not awake and swimmer_at.distance_to(light_at()) < wakes_at:
		wake_up()
	# It catches, sinks back, and then holds.
	var goal: float = 1.0 if awake else lerpf(ember, maxf(ember, 0.8), coaxed)
	lit = move_toward(lit, 0.0 if _out else goal, delta * (1.6 if _out else 0.55))
	var shown: float = lit * (1.0 + 0.35 * sin(lit * PI * 3.0) * (1.0 - lit))
	shown *= 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.0031 + position.x * 7.0)
	_flame.visible = shown > 0.01
	# Water eats warm light: from far off the ember has to be a hotter one to be seen at all.
	var far: float = clampf((swimmer_at.distance_to(light_at()) - 7.0) / 20.0, 0.0, 1.0)
	var bright: Color = COLOUR * (0.4 + shown * 4.0) * (1.0 + 7.0 * far)
	bright.a = 1.0
	_glass.albedo_color = bright
	_flame.scale = Vector3.ONE * (0.4 + 0.6 * shown + 0.7 * far)
