class_name NoiseMeter
extends Control
## How much noise you're making (#873), as in Breath of the Wild: a wave that's
## flat when you're silent and jumps about when you're loud. It turns red while
## something can hear you. In a chase, a second ring round it runs down as the
## crab loses you.

const RADIUS: float = 44.0
const QUIET: Color = Color("bfe6ff")
const HEARD: Color = Color("ff6a4d")

@export var sneaker: Sneaker

var _time: float = 0.0
## How near the crab is to giving up, or 0 with no chase to show.
var _chase: float = 0.0
var _level: float = 0.0
var _heard: float = 0.0
## How far what the player is working at carries: the crate creaking.
var _nearby: float = 0.0


func _ready() -> void:
	add_to_group(Sneaker.EARS)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Part of [constant Sneaker.EARS], to know when a noise reaches somebody.
func hear(at: Vector3, metres: float) -> void:
	if at.distance_to(sneaker.player.global_position) < 2.0:
		_nearby = maxf(_nearby, metres)
	for node: Node in get_tree().get_nodes_in_group(HungryCrab.GROUP_NAME):
		var crab: HungryCrab = node as HungryCrab
		if crab != null and crab.can_hear(at, metres):
			_heard = 0.35


func _process(delta: float) -> void:
	_time += delta
	_heard = maxf(0.0, _heard - delta)
	_nearby = move_toward(_nearby, 0.0, 16.0 * delta)
	_level = lerpf(_level, clampf(maxf(sneaker.loudness, _nearby) / Sneaker.RUN, 0.0, 1.0),
			1.0 - exp(-10.0 * delta))
	_chase = 0.0
	for node: Node in get_tree().get_nodes_in_group(HungryCrab.GROUP_NAME):
		var crab: HungryCrab = node as HungryCrab
		if crab != null and crab.mood == HungryCrab.Mood.FIGHTING and not crab.is_dead():
			_chase = maxf(_chase, crab.chase_left())
	queue_redraw()


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	var ink: Color = HEARD if _heard > 0.0 else QUIET
	draw_circle(middle, RADIUS, Color(0.06, 0.08, 0.14, 0.6))
	draw_arc(middle, RADIUS, 0.0, TAU, 48, Color(ink, 0.9), 3.0, true)
	if _chase > 0.0:
		draw_arc(middle, RADIUS + 9.0, 0.0, TAU, 48, Color(0.0, 0.0, 0.0, 0.45), 8.0, true)
		draw_arc(middle, RADIUS + 9.0, -PI * 0.5, -PI * 0.5 + TAU * _chase, 48,
				HEARD if _chase >= 1.0 else HungryCrab.LOSING_TINT, 6.0, true)
	var wave: PackedVector2Array = PackedVector2Array()
	for i: int in 41:
		var x: float = i / 40.0 * 2.0 - 1.0
		var tall: float = (1.0 - x * x) * _level * RADIUS * 0.85
		var y: float = sin(x * 11.0 + _time * 14.0) * 0.7 + sin(x * 23.0 - _time * 9.0) * 0.3
		wave.append(middle + Vector2(x * RADIUS * 0.85, y * tall))
	draw_polyline(wave, ink, 3.0, true)
	var font: Font = get_theme_default_font()
	var word: String = "C  Stand up" if sneaker.is_sneaking() else "C  Sneak"
	draw_string(font, middle + Vector2(-60.0, RADIUS + 32.0), word,
			HORIZONTAL_ALIGNMENT_CENTER, 120.0, 16, Color(1, 1, 1, 0.9))
