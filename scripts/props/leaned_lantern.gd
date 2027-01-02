class_name LeanedLantern
extends Node3D
## A lantern somebody has gone to sleep against (#1239). While [member leaned_on] it tips slowly
## towards them, along its +X, its flame squashing and flaring with their breath, until it
## has had enough ([signal slipped]). Shove it ([method shove]) and it rocks upright.

## It has tipped as far as it will go.
signal slipped

## How far it tips, in degrees, and how long that takes, in seconds.
@export var tips: float = 15.0
@export var takes: Vector2 = Vector2(22.0, 34.0)
## How long their breath is, in seconds.
@export var breath: float = 2.5

var leaned_on: bool = false

var _tip: float = 0.0
var _spin: float = 0.0
var _over: float = 28.0
var _time: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _foot: Node3D = $Foot
@onready var _light: Flicker = $Foot/Light


func _ready() -> void:
	Seeding.apply(_random, self, &"leaned_lantern")
	_over = _random.randf_range(takes.x, takes.y)


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, breath)
	if leaned_on:
		var was: float = _tip
		# Hardly at all, and then all at once.
		_spin = tips / _over * lerpf(0.5, 1.9, _tip / tips)
		_tip = minf(_tip + _spin * delta, tips)
		if _tip >= tips and was < tips:
			slipped.emit()
	else:
		# Back on its feet, past them, and still.
		_spin += (-_tip * 190.0 - _spin * 5.5) * delta
		_tip += _spin * delta
	# Tipped one way it stands on that edge, and the other way on the other.
	var edge: Node3D = $EdgeNear if _tip >= 0.0 else $EdgeFar
	var turned: Basis = Basis(Vector3.BACK, -deg_to_rad(_tip))
	_foot.transform = Transform3D(turned, edge.position - turned * edge.position)
	_light.level = 1.0 + (0.28 * sin(_time / breath * TAU) - 0.1 if leaned_on else 0.0)


## Is pushed upright.
func shove() -> void:
	leaned_on = false
	_over = _random.randf_range(takes.x, takes.y)
	_spin = -60.0


func tipped() -> float:
	return _tip
