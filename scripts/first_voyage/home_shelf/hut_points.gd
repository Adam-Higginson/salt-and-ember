class_name HutPoints
extends Node3D
## The named places in and around the twins' hut that a discovery can change.
##
## This is the contract with whoever builds the hut. Put one node with this script in the hut,
## add a Marker3D for each name in [constant NAMES], and everything here moves with it: nothing
## else knows where the hut is. +Z points out of a marker, into the room. A name with no marker
## falls back to today's place, and says so in the editor.
##
## RESERVED names are for the next pass (garden, stove, seats), so they can be built now.

const GROUP: StringName = &"hut_points"
const NAMES: Array[StringName] = [
	&"Window", ## Where the low evening sun comes in. The amber hangs in it.
	&"Beam", ## A roof beam to hang a light from.
	&"Shelf", ## The middle of a shelf about 1.5 m long, running along its X.
	&"Tin", ## The twins' keepsake tin, with room beside it.
	&"Drawings", ## Bare wall for Clem's drawings.
	&"RoofDrip", ## Under the leak in the roof.
	&"Bucket", ## On the floor under it.
	&"Bed", ## Where you lie down.
	&"Mug", ## Where Clem's mug usually stands.
	&"ClemStands", ## Where Clem waits, clear of the way in.
	&"Mooring", ## Beside the boat, with at least 2 m of water towards its -Z.
]
const RESERVED: Array[StringName] = [
	&"Shelf2", &"Shelf3", &"Wall", &"Draught", &"Stove", &"Seat", &"WaterButt", &"Plot",
	&"Veranda", &"JettyEnd",
]
## The floor of the hut, in this node's own space: where window light may fall.
@export var floor_area: AABB = AABB(Vector3(-0.7, 0.05, -0.3), Vector3(0.75, 0.0, 0.7))


func _enter_tree() -> void:
	add_to_group(GROUP)


func point(place: StringName) -> Marker3D:
	return get_node_or_null(NodePath(place)) as Marker3D


## The names here with no marker.
func missing() -> Array[StringName]:
	return NAMES.filter(func(place: StringName) -> bool: return point(place) == null)


## The hut's own points if it has them, with today's hut filling in for any it lacks.
static func of(world: Node3D, hideout: Node3D) -> HutPoints:
	var points: HutPoints = null
	for node: Node in world.get_tree().get_nodes_in_group(GROUP):
		if world.is_ancestor_of(node):
			points = node as HutPoints
	if points == null:
		points = HutPoints.new()
		points.name = "HutPoints"
		var den: Node3D = world.get_parent().find_child("TwinsDen", true, false) as Node3D
		if den != null:
			den.add_child(points)
			points._from_den(den, world.get_parent().find_child("float_hook", true, false) as Node3D)
			return points
		hideout.add_child(points)
	points._fill_in(hideout)
	return points


# The den on 1154-woodland-bay marks its own places. The rest sit around what it has.
func _from_den(den: Node3D, float_hook: Node3D) -> void:
	set_meta(&"has_shelf", true)
	# Or Clem's feet look for the hillside under the deck.
	for body: Node in den.find_children("*", "StaticBody3D", true, false):
		body.add_to_group(GroundWalker.WALKABLE)
	floor_area = AABB(Vector3(0.1, 0.02, -0.1), Vector3(1.2, 0.0, 0.8))
	var spots: Dictionary[StringName, String] = {
		&"Window": "window", &"Shelf": "shelf_2", &"Tin": "TreasureTin",
		&"RoofDrip": "roof_drip", &"Bed": "bed", &"Draught": "draught", &"Seat": "seat",
		&"Stove": "stove", &"Plot": "plot", &"WaterButt": "water_butt",
	}
	for place: StringName in spots:
		var spot: Node3D = den.get_node_or_null(NodePath(spots[place])) as Node3D
		if spot != null:
			_mark(place, den.global_transform.translated_local(spot.position))
	var around: Dictionary[StringName, Vector3] = {
		&"Beam": Vector3(0.45, 2.55, 0.35),
		&"Drawings": Vector3(-1.16, 1.75, -1.5),
		&"Bucket": Vector3(1.18, 0.02, -0.62),
		&"Mug": Vector3(1.18, 0.4, -0.98),
		&"ClemStands": Vector3(1.5, 0.02, 0.75),
	}
	for place: StringName in around:
		_mark(place, den.global_transform.translated_local(around[place]))
	if float_hook != null:
		# Landward of the hook: anywhere nearer, the boat gets the button. Its fish need a better spot.
		_mark(&"Mooring", Transform3D(Basis.IDENTITY,
				float_hook.global_position + Vector3(3.6, 0.0, -0.1)))


# Temporary marks for the hideout as it stands, from its own origin.
func _fill_in(hideout: Node3D) -> void:
	var marks: Dictionary[StringName, Transform3D] = {
		&"Window": Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-1.96, 1.18, -0.25)),
		&"Beam": Transform3D(Basis.IDENTITY, Vector3(0.35, 1.98, -0.1)),
		&"Shelf": Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(1.86, 0.92, -0.35)),
		&"Tin": Transform3D(Basis.IDENTITY, Vector3(-1.1, 0.13, -0.35)),
		&"Drawings": Transform3D(Basis.IDENTITY, Vector3(-1.4, 1.35, -1.6)),
		&"RoofDrip": Transform3D(Basis.IDENTITY, Vector3(0.25, 1.95, 1.05)),
		&"Bucket": Transform3D(Basis.IDENTITY, Vector3(0.25, 0.05, 1.05)),
		&"Bed": Transform3D(Basis.IDENTITY, Vector3(-1.5, 0.1, -1.05)),
		&"Mug": Transform3D(Basis.IDENTITY, Vector3(-0.45, 0.42, 0.95)),
		&"ClemStands": Transform3D(Basis.IDENTITY, Vector3(0.95, 0.06, 0.45)),
	}
	for place: StringName in marks:
		if point(place) == null:
			_mark(place, hideout.global_transform * marks[place])
	if point(&"Mooring") == null:
		_mark(&"Mooring", Transform3D(Basis.IDENTITY, Vector3(-13.0, 0.0, 4.4)))


func _mark(place: StringName, at: Transform3D) -> void:
	var marker: Marker3D = Marker3D.new()
	marker.name = place
	add_child(marker)
	marker.global_transform = at
