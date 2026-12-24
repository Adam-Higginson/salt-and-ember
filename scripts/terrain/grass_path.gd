@tool
class_name GrassPath
extends Node3D
## A path the feet have made (#643): a ribbon of pressed grass along a line, set
## in the island scene so a builder can draw it. Inside the ribbon the near grass
## ([IslandGrass]) is shorter and sparser, a little paler and cooler, has fewer
## flowers in the middle and more along the edges, and now and then a tall
## tuft is left standing. Its edge is irregular and fades into full grass.
##
## It is not a built path or a ground texture: only the grass remembers. The
## blades do not lean along the path (the grass shader has no lean to give).
##
## Put it anywhere under the island (the grass finds it by group
## [constant GROUP]); [member points] are in this node's space, only x and z
## count.

const GROUP: StringName = &"grass_modifiers"

## The polyline, in this node's space.
@export var points: PackedVector3Array = PackedVector3Array():
	set(value):
		points = value
		_changed()
## How wide the pressed ribbon is, in metres (about 0.8 to 1.2).
@export_range(0.1, 6.0, 0.05, "or_greater") var width: float = 1.0:
	set(value):
		width = value
		_changed()
## How far beyond the ribbon the grass takes to grow back to full, in metres:
## small is a sharp edge.
@export_range(0.0, 3.0, 0.05, "or_greater") var edge_fade: float = 0.35:
	set(value):
		edge_fade = value
		_changed()
## How far the edge wanders, in metres, so it is never a clean line.
@export_range(0.0, 1.0, 0.01, "or_greater") var ragged: float = 0.25:
	set(value):
		ragged = value
		_changed()
## How tall the grass is in the middle, as a share of its usual height.
@export_range(0.05, 1.0, 0.01) var height_factor: float = 0.48:
	set(value):
		height_factor = value
		_changed()
## How much of the usual grass is left in the middle.
@export_range(0.05, 1.0, 0.01) var density_factor: float = 0.72:
	set(value):
		density_factor = value
		_changed()
## The chance a tuft in the ribbon is left tall.
@export_range(0.0, 1.0, 0.01) var tuft_chance: float = 0.04:
	set(value):
		tuft_chance = value
		_changed()
## How many flowers grow in the middle and along the edges, as multiples of the
## usual.
@export var flowers: Vector2 = Vector2(0.3, 2.5):
	set(value):
		flowers = value
		_changed()
## How far the blades are paler and cooler in the ribbon, 0 to 1.
@export_range(0.0, 1.0, 0.01) var pale: float = 0.5:
	set(value):
		pale = value
		_changed()

var _ribbon: Ribbon = null


## The ribbon as it lies on the ground, copied out of the node. Never changed once
## made (a path that changes makes a new one), so the grass can ask it from
## a background thread.
class Ribbon extends RefCounted:
	## The line, in world x and z.
	var line: PackedVector2Array = PackedVector2Array()
	var width: float = 0.0
	var edge_fade: float = 0.0
	var ragged: float = 0.0
	var height_factor: float = 1.0
	var density_factor: float = 1.0
	var tuft_chance: float = 0.0
	var flowers: Vector2 = Vector2.ONE
	var pale: float = 0.0


	## See [method GrassPath.weight_at].
	func weight_at(at: Vector2) -> float:
		var distance: float = _distance_to(at)
		if distance == INF:
			return 0.0
		distance += (_wander(at) - 0.5) * 2.0 * ragged
		var half: float = width * 0.5
		return 1.0 - smoothstep(half, half + maxf(edge_fade, 0.001), distance)


	## See [method GrassPath.reaches].
	func reaches(rect: Rect2) -> bool:
		return not line.is_empty() and bounds().intersects(rect, true)


	## The rectangle outside which [method weight_at] is always 0. Empty with no line.
	func bounds() -> Rect2:
		if line.is_empty():
			return Rect2()
		var around: Rect2 = Rect2(line[0], Vector2.ZERO)
		for point: Vector2 in line:
			around = around.expand(point)
		return around.grow(width * 0.5 + maxf(edge_fade, 0.001) + ragged)


	## See [method GrassPath.change_at].
	func change_at(at: Vector2, luck: float) -> Vector4:
		var weight: float = weight_at(at)
		if weight <= 0.0:
			return Vector4(1.0, 1.0, 1.0, 0.0)
		var tall: bool = luck < tuft_chance
		var flower: float = lerpf(1.0, flowers.x, smoothstep(0.5, 0.9, weight)) \
				* lerpf(1.0, flowers.y, GrassPath.edge_band(weight))
		return Vector4(lerpf(1.0, density_factor, weight),
				1.0 if tall else lerpf(1.0, height_factor, weight), flower, weight * pale)


	func _distance_to(at: Vector2) -> float:
		var best: float = INF
		for i: int in range(line.size() - 1):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var along: Vector2 = b - a
			var length_squared: float = along.length_squared()
			var t: float = 0.0
			if length_squared > 0.0:
				t = clampf((at - a).dot(along) / length_squared, 0.0, 1.0)
			best = minf(best, at.distance_to(a + along * t))
		if line.size() == 1:
			best = at.distance_to(line[0])
		return best


	# A smooth wander from the place, so the same spot is always the same.
	func _wander(at: Vector2) -> float:
		return IslandGrass.noise_at(at * 2.3 + Vector2(7.0, 3.0))


func _ready() -> void:
	add_to_group(GROUP)
	set_notify_transform(true)
	_changed()


func _exit_tree() -> void:
	# Taken out: the grass forgets it and grows again.
	GrassPath.regrow(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_changed()


## How much of the ribbon is at ([param at].x, [param at].y): 1 in the middle,
## 0 beyond the edge and its fade. The edge wanders by [member ragged].
func weight_at(at: Vector2) -> float:
	return ribbon().weight_at(at)


## Whether the ribbon can change anything in [param rect] (world x, z): false
## only when every point in it is further from the line than the widest the
## ragged edge and its fade can reach, so [method change_at] there is
## unchanged grass (#669). Lets the grass ask only the paths near a square.
func reaches(rect: Rect2) -> bool:
	return ribbon().reaches(rect)


## How near the ribbon's edge band [param weight] is, 0 to 1 (1 along the edge,
## 0 in the middle and well outside): where the extra flowers grow.
static func edge_band(weight: float) -> float:
	return smoothstep(0.02, 0.3, weight) * (1.0 - smoothstep(0.5, 0.9, weight))


## How the grass is changed at [param at], as a [Vector4]: x the share of the
## usual density kept, y the share of the usual height, z the flower multiplier
## and w how pale. [param luck] (0 to 1, from the tuft's own draw) decides
## whether it is one of the tall tufts left standing.
func change_at(at: Vector2, luck: float) -> Vector4:
	return ribbon().change_at(at, luck)


## The ribbon as it lies now, copied out of the node.
func ribbon() -> Ribbon:
	if _ribbon == null:
		var made: Ribbon = Ribbon.new()
		var here: Transform3D = global_transform if is_inside_tree() else transform
		for point: Vector3 in points:
			var world: Vector3 = here * point
			made.line.append(Vector2(world.x, world.z))
		made.width = width
		made.edge_fade = edge_fade
		made.ragged = ragged
		made.height_factor = height_factor
		made.density_factor = density_factor
		made.tuft_chance = tuft_chance
		made.flowers = flowers
		made.pale = pale
		_ribbon = made
	return _ribbon


func _changed() -> void:
	_ribbon = null
	GrassPath.regrow(self)


## Tells the grass in [param node]'s tree to grow again, because a modifier
## changed.
static func regrow(node: Node) -> void:
	if node.is_inside_tree():
		node.get_tree().call_group(IslandGrass.GROUP, &"regrow")
