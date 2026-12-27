@tool
class_name ReefStream
extends Path3D
## A current you can ride (#1143): it carries whoever is in it along its curve. Drag its points
## in the 3D view. Swimming hard across it always gets you out.

const GROUP: StringName = &"reef_streams"

## Metres a second, down its middle.
@export_range(0.0, 8.0, 0.1) var speed: float = 2.4
## How far from its middle it is still felt, in metres.
@export_range(0.5, 12.0, 0.1) var round: float = 3.0


func _ready() -> void:
	add_to_group(GROUP)


## Which way it pushes at [param spot], and how fast.
func push_at(spot: Vector3) -> Vector3:
	var here: Vector3 = to_local(spot)
	var along: float = curve.get_closest_offset(here)
	var length: float = curve.get_baked_length()
	var middle: Vector3 = curve.sample_baked(along)
	var out_by: float = middle.distance_to(here)
	if out_by >= round or length < 1.0:
		return Vector3.ZERO
	var way: Vector3 = curve.sample_baked(minf(along + 1.0, length)) \
			- curve.sample_baked(maxf(along - 1.0, 0.0))
	# It lets go gently at its end, and draws you in a little to its middle.
	var ease_off: float = smoothstep(0.0, 3.0, along) * smoothstep(0.0, 4.0, length - along)
	var strength: float = speed * (1.0 - smoothstep(round * 0.45, round, out_by)) * ease_off
	return global_basis * (way.normalized() + (middle - here) * 0.10 / round) * strength
