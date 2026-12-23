@tool
class_name FogHold
extends Node
## What keeps the fog off: any number of lights, each with how far it holds, in
## metres. The nearest few are given to the fog to draw, and anyone can ask
## whether a spot is held. The only thing that tells a [StormWall] where its
## clear air is.
##
## Only the lanterns' own light holds it. An ordinary fire warms you, no more.

## How many pockets of clear air the fog can show at once.
const MOST: int = 3

## A light that holds the fog off.
class Light:
	var node: Node3D
	## Gives how far it reaches now, in metres.
	var reach: Callable
	## Where the middle of the clear air is, from [member node], in the world.
	var lift: Vector3
	## The reach the fog shows, which follows after the light's.
	var shown: float = 0.0
	var at: Vector3

@export var storm: StormWall
## How fast the fog gives way, and how fast it closes in again, in metres a second.
@export var gives_way: float = 14.0
@export var closes_in: float = 3.2

var _lights: Array[Light] = []


## [param node]'s light holds the fog off as far as [param reach] says. Called
## each frame, so it can follow a flame.
func add(node: Node3D, reach: Callable, lift: Vector3 = Vector3.ZERO) -> void:
	forget(node)
	var light: Light = Light.new()
	light.node = node
	light.reach = reach
	light.lift = lift
	light.at = node.global_position + lift if node.is_inside_tree() else lift
	light.shown = _reach_of(light)
	_lights.append(light)


func forget(node: Node3D) -> void:
	_lights = _lights.filter(func(light: Light) -> bool: return light.node != node)


func _process(delta: float) -> void:
	_lights = _lights.filter(func(light: Light) -> bool: return is_instance_valid(light.node))
	for light: Light in _lights:
		var wanted: float = _reach_of(light)
		light.shown = move_toward(light.shown, wanted,
				(gives_way if wanted > light.shown else closes_in) * delta)
		# The clear air drags a little behind whoever carries it.
		var to: Vector3 = light.node.global_position + light.lift
		light.at = to if light.at.distance_to(to) > 8.0 else light.at.lerp(to, 1.0 - exp(-5.0 * delta))
	if storm != null:
		storm.sanctuaries = pockets()


## The fog is at once where the lights hold it, with nothing left of where it was:
## for behind a cut.
func settle() -> void:
	for light: Light in _lights:
		light.shown = _reach_of(light)


## The clear air as the fog draws it: where, and how many metres. The widest first.
func pockets() -> PackedVector4Array:
	var held: PackedVector4Array = PackedVector4Array()
	var widest: Array[Light] = _lights.duplicate()
	widest.sort_custom(func(a: Light, b: Light) -> bool: return a.shown > b.shown)
	for light: Light in widest.slice(0, MOST):
		if light.shown > 0.0:
			held.append(Vector4(light.at.x, light.at.y, light.at.z, light.shown))
	return held


## How far inside the clear air [param point] is, in metres. Below nothing is out
## in the fog.
func depth_at(point: Vector3) -> float:
	var deepest: float = -INF
	for light: Light in _lights:
		if is_instance_valid(light.node) and light.shown > 0.0:
			deepest = maxf(deepest, light.shown - light.at.distance_to(point))
	return deepest


func holds(point: Vector3) -> bool:
	return depth_at(point) >= 0.0


func _reach_of(light: Light) -> float:
	var metres: float = light.reach.call()
	return maxf(metres, 0.0)
