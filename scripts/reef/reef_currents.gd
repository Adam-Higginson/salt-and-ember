class_name ReefCurrents
extends Node
## What the water does to a swimmer (#1143): the streams they can ride, and the great slow
## currents out past the lip that turn them round. Nobody hits a wall out there; the sea just
## won't have them any further.

## The bed is off the shelf below this, in metres.
const SHELF: float = -34.0
## How far past the lip the turning current starts, and where nobody can swim against it.
const OUT_FROM: float = 20.0
const OUT_TO: float = 46.0
const OUT_PUSH: float = 6.4
## How deep the water starts to lift you, and where it lifts as hard as you can swim down.
const DOWN_FROM: float = 36.0
const DOWN_TO: float = 62.0
const DOWN_PUSH: float = 6.0

@export var swimmer: ReefSwimmer

var _eased: Vector3 = Vector3.ZERO


func _ready() -> void:
	process_physics_priority = 10


func _physics_process(delta: float) -> void:
	if swimmer == null or not swimmer.is_swimming():
		ReefKit.part_for(Vector3.UP * 1000.0, Vector3.ZERO)
		_eased = Vector3.ZERO
		return
	_eased = _eased.lerp(flow_at(swimmer.middle()), 1.0 - exp(-2.2 * delta))
	swimmer.current = _eased
	ReefKit.part_for(swimmer.middle(), swimmer.flow)


## How the water moves at [param spot].
func flow_at(spot: Vector3) -> Vector3:
	var push: Vector3 = boundary_at(spot)
	for node: Node in get_tree().get_nodes_in_group(ReefStream.GROUP):
		push += (node as ReefStream).push_at(spot)
	return push


## The part of it that keeps you by the island.
static func boundary_at(spot: Vector3) -> Vector3:
	var push: Vector3 = Vector3.UP * smoothstep(DOWN_FROM, DOWN_TO, -spot.y) * DOWN_PUSH
	var way: Vector2 = way_home(spot)
	return push + Vector3(way.x, 0.0, way.y) \
			* smoothstep(OUT_FROM, OUT_TO, past_the_lip(spot)) * OUT_PUSH


## The way back to the island from [param spot], x and z.
static func way_home(spot: Vector3) -> Vector2:
	var home: Vector2 = Vector2(clampf(spot.x, -20.0, 20.0), clampf(spot.z, -20.0, 40.0))
	return (home - Vector2(spot.x, spot.z)).normalized()


## How far out past the lip of the reef [param spot] is, in metres: 0 over the reef, and no more
## than [constant OUT_TO].
static func past_the_lip(spot: Vector3) -> float:
	var way: Vector2 = way_home(spot)
	var out_by: float = 0.0
	while out_by < OUT_TO:
		if ReefBed.at(Vector2(spot.x, spot.z) + way * out_by).x > SHELF:
			break
		out_by += 2.0
	return out_by
