class_name ClawMaterial
extends RefCounted
## What things are made of, as far as a claw is concerned. A body says so itself with
## the same [code]step_surface[/code] tag that footsteps use; otherwise it goes by what
## the thing is, so a tree is wood wherever somebody plants one.

enum Hold {
	## The claw skids off.
	NONE,
	## It bites and holds your weight.
	FIRM,
	## It finds a crack: good for climbing, on a steep face.
	CRACK,
}

const FIRM: Array[StringName] = [&"wood", &"rope", &"iron", &"thatch"]
const CRACKED: Array[StringName] = [&"rough_rock"]
## What a thing is made of by the name of its scene's node, first match wins.
const BY_NAME: Dictionary[String, StringName] = {
	"StepSupport": &"none", "Landings": &"none", "MillBridge": &"wood",
	"MillCrag": &"rough_rock",
	"Trunks_": &"wood", "Great": &"wood", "Tree": &"wood", "Bunting": &"wood",
	"Fence": &"wood", "Hideout": &"wood", "WoodGate": &"none", "Lamp": &"iron",
	"Cliff": &"rough_rock", "Formation": &"rough_rock", "Boulders": &"rough_rock",
	"SeaStack": &"rough_rock", "BellTower": &"wood", "LanternBend": &"rough_rock",
	"BackLanding": &"rough_rock", "Rocks": &"rough_rock", "PotRock": &"rough_rock",
	"BarleyMill": &"wood", "WallLamp": &"iron",
}
## Buildings: plastered stone below, with timber at the eaves and in the roof.
const BUILDINGS: Array[String] = ["Cottage", "JettyCottage", "Bakehouse", "FishHouse"]
## How far under the top of a building's walls its eaves begin, in metres, when it isn't
## one of [constant TIMBER].
const EAVES: float = 2.6
## Where the timber is on each house, by its scene and in its own space. A house is one
## model, so its doors, shutters and beams can't be told apart any other way.
const TIMBER: Dictionary[String, Array] = {
	# The door, the window with its flower box, and the roof from its lowest beam up.
	"cottage.tscn": [
		AABB(Vector3(-1.85, -1.45, 1.5), Vector3(1.75, 2.6, 2.0)),
		AABB(Vector3(0.55, -0.65, 1.5), Vector3(1.55, 1.8, 2.0)),
		AABB(Vector3(-5.0, 2.0, -5.0), Vector3(10.0, 10.0, 10.0)),
	],
	# The door, the shuttered window, the little side window and the roof.
	"jetty_cottage.tscn": [
		AABB(Vector3(0.25, 0.55, 1.5), Vector3(1.3, 2.05, 2.5)),
		AABB(Vector3(-3.2, 0.95, 1.5), Vector3(2.9, 1.6, 2.5)),
		AABB(Vector3(-5.0, 1.55, -1.15), Vector3(2.5, 1.1, 1.25)),
		AABB(Vector3(-6.0, 2.45, -5.0), Vector3(12.0, 10.0, 10.0)),
	],
	# The counter, the two corner posts and the beam along the top of the stone wall.
	"home_shops.tscn": [
		AABB(Vector3(-1.8, 0.0, -1.0), Vector3(3.6, 1.2, 1.4)),
		AABB(Vector3(-2.75, 0.0, -2.0), Vector3(0.5, 4.0, 0.6)),
		AABB(Vector3(2.25, 0.0, -2.0), Vector3(0.5, 4.0, 0.6)),
		AABB(Vector3(-3.0, 2.8, -2.0), Vector3(6.0, 1.5, 4.0)),
	],
}


## What [param body] is made of where a claw hits it at [param point].
static func at(body: Object, point: Vector3) -> StringName:
	var node: Node = body as Node
	while node != null:
		if node.has_meta(HookAim.NOT_FOR_HOOKS) or node is Crewmate:
			return &"none"
		if node.has_meta(&"step_surface"):
			return StringName(str(node.get_meta(&"step_surface")))
		var house: String = node.scene_file_path.get_file()
		if TIMBER.has(house):
			return _in_house(node as Node3D, TIMBER[house], body as Node, point)
		for word: String in BUILDINGS:
			if String(node.name).begins_with(word):
				return &"wood" if point.y > _top_of(body) - EAVES else &"plaster"
		for word: String in BY_NAME:
			if String(node.name).begins_with(word):
				return BY_NAME[word]
		node = node.get_parent()
	return &"earth"


static func hold(body: Object, point: Vector3) -> Hold:
	var made_of: StringName = at(body, point)
	if made_of in FIRM:
		return Hold.FIRM
	return Hold.CRACK if made_of in CRACKED else Hold.NONE


# A rack or a shelter somebody has put up against a house is wood all over.
static func _in_house(house: Node3D, timber: Array, body: Node, point: Vector3) -> StringName:
	if body.name == &"Frame":
		return &"wood"
	var spot: Vector3 = house.global_transform.affine_inverse() * point
	for part: AABB in timber:
		if part.has_point(spot):
			return &"wood"
	return &"plaster"


# How high the solid part of [param body] reaches, remembered on the body itself.
static func _top_of(body: Object) -> float:
	var solid: CollisionObject3D = body as CollisionObject3D
	if solid == null:
		return INF
	if solid.has_meta(&"claw_top"):
		var known: float = solid.get_meta(&"claw_top")
		return known
	var top: float = -INF
	for node: Node in solid.find_children("*", "CollisionShape3D", true, false):
		var shape: CollisionShape3D = node as CollisionShape3D
		if shape.shape != null:
			var box: AABB = shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
			top = maxf(top, box.end.y)
	solid.set_meta(&"claw_top", top)
	return top
