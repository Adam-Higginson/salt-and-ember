@tool
class_name SightTarget
extends Node3D
## Something that must (or must not) be seen from certain places: the shrine
## stone in the shrine wood (#632). It is a marker: put it at the thing, give it
## a box round the thing, and the sightline check ([SightlineCheck]) looks at
## the box from every [SightViewpoint].
##
## Set [member own_bodies] to the thing's own collider (its StaticBody3D, or the
## node holding it), so the thing never counts as hiding itself.

## How far in from the box's faces the outer points are, so points on the ground
## or on a face are not lost to what they touch.
const INSET: float = 0.9

## The group every target is in.
const GROUP: StringName = &"sight_targets"

## The middle of the box, relative to this node, in metres.
@export var centre: Vector3 = Vector3(0.0, 0.8, 0.0)
## Half the box's size (x, y, z), in metres. It is turned with this node.
@export var half_extents: Vector3 = Vector3(0.6, 0.8, 0.6)
## The node whose collision bodies are the target's own, so rays don't count
## them as in the way. Empty: this node's own children.
@export var own_bodies: NodePath = NodePath()
## Below this share of the box in view, the target counts as hidden.
@export_range(0.0, 1.0, 0.01) var hidden_below: float = 0.1
## From this share up, the target counts as visible. Between the two it is only
## partly in view.
@export_range(0.0, 1.0, 0.01) var visible_from: float = 0.5
## How many points across the box are looked at each way (3 gives 27).
@export_range(2, 6) var samples: int = 3


func _enter_tree() -> void:
	add_to_group(GROUP)


## The points looked at, in the world: a grid through the box, its faces
## included.
func sample_points() -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(samples, 2)
	for ix: int in n:
		for iy: int in n:
			for iz: int in n:
				var unit: Vector3 = (Vector3(float(ix), float(iy), float(iz)) / float(n - 1) \
						* 2.0 - Vector3.ONE) * INSET
				points.append(global_transform * (centre + unit * half_extents))
	return points


## The middle of the box, in the world.
func centre_point() -> Vector3:
	return global_transform * centre


## The node whose bodies are the target's own.
func owner_node() -> Node:
	if not own_bodies.is_empty() and has_node(own_bodies):
		return get_node(own_bodies)
	return self
