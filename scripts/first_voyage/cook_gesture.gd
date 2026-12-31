extends RefCounted
## One deliberate stroke per press. Distances are fractions of the view height.
## A held action with no mouse travel also works for keyboard-only cooking.

enum Tool { NONE, KNIFE, JUG, SALT, LADLE, FIRE }

var tool: Tool = Tool.NONE
var down: bool = false
var travel := Vector2.ZERO
var held: float = 0.0
var moved: bool = false
var tilt: float = 0.0
var angle: float = 0.0
var speed: float = 0.0
var aim: float = 0.0
var stroke: float = 0.0
var rubbed: float = 0.0
var committed: bool = false
var fed: bool = false
var target: StringName
var centre: Vector3
var _last := Vector2.ZERO
var _arc: float = 0.0


func start(which: Tool) -> void:
	tool = which
	down = false
	tilt = 0.0
	stroke = 0.0
	rubbed = 0.0
	aim = 0.0
	held = 0.0
	fed = false
	committed = false
	speed = 0.0
	_arc = 0.0
	travel = Vector2.ZERO


func press(point: Vector2) -> void:
	if down:
		return
	down = true
	_last = point
	moved = false
	fed = false
	committed = false
	held = 0.0
	travel = Vector2.ZERO


func move(offset: Vector2, point: Vector2) -> void:
	if tool == Tool.KNIFE and stroke < 0.45:
		aim = clampf(aim + offset.x * 2.0, -1, 1)
	if not down:
		return
	travel += offset
	moved = moved or travel.length() > 0.012
	match tool:
		Tool.KNIFE:
			committed = committed or travel.y >= 0.154
		Tool.FIRE:
			committed = committed or travel.x <= -0.2
		Tool.JUG:
			tilt = clampf(tilt - offset.x * 3.5 + offset.y * 1.8, 0, 1)
		Tool.SALT:
			rubbed = minf(1.0, rubbed + absf(offset.x) * 5.0)
		Tool.LADLE:
			if point.length() > 0.038 and _last.length() > 0.038:
				_arc += clampf(_last.angle_to(point), -0.65, 0.65)
			_last = point


func advance(delta: float, stick: Vector2, pressure: float) -> void:
	if down:
		held += delta
	if stick.length() > 0.22:
		if tool == Tool.LADLE and down:
			moved = true
		move(stick * delta * 0.56, stick)
	var assist: bool = down and not moved and held > 0.32
	match tool:
		Tool.KNIFE:
			var pull: float = maxf(0, travel.y * 6.5) if down else 0.0
			if assist:
				pull = (held - 0.32) * 1.65
			stroke = move_toward(stroke, 1.0 if committed else minf(pull, 1.0), delta * 5)
		Tool.JUG:
			if not down:
				tilt = 0.0
			elif pressure > 0.05 and not moved:
				tilt = pressure
			elif assist:
				tilt = move_toward(tilt, 0.64, delta * 1.45)
		Tool.SALT:
			if assist:
				rubbed = minf(1.0, rubbed + delta * 1.2)
		Tool.LADLE:
			var rate: float = clampf(_arc / maxf(0.001, delta), -11, 11)
			if assist:
				rate = 2.5
			speed = lerpf(speed, rate, 1.0 - exp(-delta * 12))
			angle += speed * delta
			_arc = 0.0


func words(primary: String, back: String) -> String:
	var action: String
	match tool:
		Tool.KNIFE: action = "Aim, then pull down"
		Tool.JUG: action = "Tilt left to pour · Release to stop"
		Tool.SALT: action = "Rub side to side"
		Tool.LADLE: action = "Stir in circles · Release to lift"
		Tool.FIRE: action = "Slide wood left · Hold still to blow"
	return "%s  Hold · %s     %s  Back" % [primary, action, back]
