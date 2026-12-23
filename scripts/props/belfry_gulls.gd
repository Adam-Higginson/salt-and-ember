class_name BelfryGulls
extends Node3D
## Gulls on the bell tower's roof (#899): they sit out the evening there, and a
## strike of the bell puts every other one up. The bolder ones between them sit
## that out and go on the next. They circle the hill, then come back to their
## places. Each [Marker3D] child is a place for one.

## The tower whose bells scare them.
@export var tower: BellTower = null
## The same seed makes the same flock.
@export var seed_value: int = 899
## The longest any of them takes to notice a strike, in seconds.
@export var slowest: float = 0.35

## How many seconds a strike keeps the bolder ones on edge: another within that
## puts them up too.
@export var on_edge: float = 6.0

var gulls: Array[Gull] = []

var _since_strike: float = INF
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = seed_value
	# Whatever puts the tower on the ground runs in its _ready: sit after that.
	_settle.call_deferred()
	if tower != null:
		tower.sounded.connect(_on_sounded)


func _process(delta: float) -> void:
	_since_strike += delta
	for gull: Gull in gulls:
		gull.step(delta, _far_off(), WindModel.shared)


## How many are sitting on the roof now.
func perched_count() -> int:
	var count: int = 0
	for gull: Gull in gulls:
		if gull.is_perched():
			count += 1
	return count


func _settle() -> void:
	for child: Node in get_children():
		var spot: Marker3D = child as Marker3D
		if spot == null:
			continue
		var gull: Gull = Gull.new()
		gull.seed_value = seed_value + gulls.size()
		# They fly in the world, whatever way the tower is turned.
		gull.top_level = true
		add_child(gull)
		gull.sit_on(GullPerch.make(GullPerch.Kind.ROOF, spot, Vector3.ZERO), _far_off())
		gulls.append(gull)


func _on_sounded(_which: int) -> void:
	var again: bool = _since_strike < on_edge
	_since_strike = 0.0
	for i: int in gulls.size():
		var gull: Gull = gulls[i]
		if gull.is_perched() and (again or i % 2 == 1):
			get_tree().create_timer(_rng.randf_range(0.0, slowest), false).timeout.connect(
					gull.startle.bind(tower.global_position))


# No boat comes up here.
func _far_off() -> Vector3:
	return Vector3(1.0e6, 0.0, 1.0e6)
