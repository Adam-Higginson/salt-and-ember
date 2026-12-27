extends Node3D
## Jo's clockwork crab on sentry duty: along the shelf, a stop at the end, round, and back.

const HutShelf = preload("res://scripts/first_voyage/home_shelf/hut_shelf.gd")
const MODEL: PackedScene = preload("res://scenes/prototype/props/goods/clockwork_crab.tscn")
const ENDS: float = 0.55
const PACE: float = 0.22
const TURN: float = 0.9

var _crab: Node3D
var _legs: Array[Node3D] = []
var _time: float = 0.0


func setup(_hut: HutShelf, _place: StringName) -> void:
	_crab = MODEL.instantiate() as Node3D
	add_child(_crab)
	for node: Node in _crab.find_children("Legs*", "Node3D", true, false):
		_legs.append(node as Node3D)


func _process(delta: float) -> void:
	_time += delta
	var length: float = ENDS * 2.0 / PACE
	var leg: float = fposmod(_time, (length + TURN) * 2.0)
	var back: bool = leg >= length + TURN
	leg -= (length + TURN) if back else 0.0
	var gone: float = minf(leg / length, 1.0)
	var turned: float = smoothstep(0.0, 1.0, (leg - length) / TURN)
	var side: float = -1.0 if back else 1.0
	_crab.position.x = side * lerpf(-ENDS, ENDS, gone)
	_crab.rotation.y = side * PI / 2.0 + turned * PI
	_crab.position.y = absf(sin(_time * 11.0)) * 0.008
	for index: int in _legs.size():
		_legs[index].rotation.z = sin(_time * 17.0 + index * PI) * 0.18
