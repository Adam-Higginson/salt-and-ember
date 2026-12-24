class_name SenseDial
extends MeshInstance3D
## The brass glass over a creature's head (#873), saying what it's up to: a
## picture, in a ring of light that shows how much. It matches the
## [NoiseMeter], which reads every one of these.
##
## Any creature can have one: add it over its head, call [method tell] or
## [method hide] as its mind changes, keep [member chase] up to date, and give it
## [member hearing] if it has ears. It knows nothing about the creature.

enum Sign { UNSURE, ALERT, MEAL, LOSING, REFUSES }

const GROUP: StringName = &"sense_dials"
const LOOK: Shader = preload("res://shaders/sense_dial.gdshader")
const GLASS: Texture2D = preload("res://assets/placeholder/hud/sense_glass.svg")
const PICTURES: Dictionary[Sign, Texture2D] = {
	Sign.UNSURE: preload("res://assets/placeholder/hud/sense_unsure.svg"),
	Sign.ALERT: preload("res://assets/placeholder/hud/sense_alert.svg"),
	Sign.MEAL: preload("res://assets/placeholder/hud/sense_meal.svg"),
	Sign.LOSING: preload("res://assets/placeholder/hud/sense_losing.svg"),
	Sign.REFUSES: preload("res://assets/placeholder/hud/sense_refuses.svg"),
}
## Warm while there's time, hot when it's against you, and the sea glass of a
## parry when it's going your way.
const WARM: Color = Color("ffa52e")
const HOT: Color = Color("f0391c")
const SAFE: Color = Color("6fd3cf")
const ACROSS: float = 1.25
## How long it takes to pop up.
const POP_SECONDS: float = 0.18
## The furthest off you can read it, in metres. It shows through rocks, so without this it
## shows through the whole island too.
const SEEN_FROM: float = 25.0

## What its creature is called in a sentence: "the crab". Empty for one there's no use
## creeping past, such as bees.
var called: String = "it"
## How hard its creature is after you: 1 while it can see you, running down to 0
## as it loses you, and 0 when it isn't.
var chase: float = 0.0
## The picture for a meal, for a creature that doesn't eat fish.
var meal: Texture2D = PICTURES[Sign.MEAL]
## Whether its creature hears a noise at a place that carries so many metres:
## [code]func(at: Vector3, metres: float) -> bool[/code].
var hearing: Callable = Callable()

var _look: ShaderMaterial = ShaderMaterial.new()
var _sign: Sign = Sign.UNSURE
var _pop: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	var face: QuadMesh = QuadMesh.new()
	face.size = Vector2.ONE * ACROSS
	mesh = face
	# It turns to face you in the shader, and grows when far off.
	extra_cull_margin = 3.0
	visibility_range_end = SEEN_FROM
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shader = LOOK
	_look.render_priority = 3
	_look.set_shader_parameter(&"glass", GLASS)
	material_override = _look
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# Out of the way while somebody's talking or something is being held up. Not hidden: the
	# meter still counts the ones that are showing.
	var talk: Conversation = Conversation.find(self)
	layers = 0 if talk != null and talk.is_active() else 1
	_pop = minf(1.0, _pop + delta / POP_SECONDS)
	scale = Vector3.ONE * (1.0 if GameSettings.steady_hud else 1.0 + 0.35 * sin(_pop * PI))


func hears(at: Vector3, metres: float) -> bool:
	return hearing.is_valid() and hearing.call(at, metres)


## Shows [param what], with [param fill] of the ring lit. [param hurry] makes it
## burn red and blink: time's nearly up.
func tell(what: Sign, fill: float, hurry: bool = false) -> void:
	if not visible or what != _sign:
		_pop = 0.0
	_sign = what
	_look.set_shader_parameter(&"picture", meal if what == Sign.MEAL else PICTURES[what])
	_look.set_shader_parameter(&"fill", clampf(fill, 0.0, 1.0))
	_look.set_shader_parameter(&"tint", _tint(what, fill, hurry))
	show()


func _tint(what: Sign, fill: float, hurry: bool) -> Color:
	match what:
		Sign.ALERT:
			return HOT
		Sign.LOSING:
			return SAFE
		Sign.UNSURE:
			return WARM.lerp(HOT, fill * fill)
	return HOT if hurry and (GameSettings.steady_hud or fmod(_time, 0.4) < 0.26) else WARM
