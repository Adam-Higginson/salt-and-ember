class_name GullPerch
extends RefCounted
## One fixed spot a gull can sit on: the top of a jetty post, the buoy's rail,
## a cottage's ridge or a lamp post. It's a point on something that doesn't
## move (the buoy bobs a little), so it's kept as an anchor node and an offset
## in the anchor's own space; with no anchor the offset is a world position.

enum Kind { JETTY, BUOY, ROOF, LAMP }

var kind: Kind = Kind.JETTY
## The node the spot is on, or null for a plain world position.
var anchor: Node3D = null
## Where the spot is, in the anchor's space (or the world's, with no anchor).
var offset: Vector3 = Vector3.ZERO


## Makes a perch of [param of_kind] at [param at] on [param on].
static func make(of_kind: Kind, on: Node3D, at: Vector3) -> GullPerch:
	var perch: GullPerch = GullPerch.new()
	perch.kind = of_kind
	perch.anchor = on
	perch.offset = at
	return perch


## The spot in world space.
func point() -> Vector3:
	if anchor == null or not anchor.is_inside_tree():
		return offset
	return anchor.global_transform * offset
