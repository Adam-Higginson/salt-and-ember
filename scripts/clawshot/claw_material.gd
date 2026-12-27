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
	"Trunks_": &"wood", "Great": &"wood", "Tree": &"wood", "Bunting": &"wood",
	"Fence": &"wood", "Hideout": &"wood", "WoodGate": &"none", "Lamp": &"iron",
	"Cliff": &"rough_rock", "Formation": &"rough_rock", "Boulders": &"rough_rock",
	"SeaStack": &"rough_rock", "BellTower": &"wood", "LanternBend": &"rough_rock",
	"BackLanding": &"rough_rock", "Rocks": &"rough_rock", "PotRock": &"rough_rock",
	"BarleyMill": &"wood", "WallLamp": &"iron",
}
## Buildings: plastered stone below, with timber at the eaves and in the roof.
const BUILDINGS: Array[String] = ["Cottage", "JettyCottage", "Bakehouse", "FishHouse",
		"GeneralStore", "Mill"]
## How far under the top of a building's walls its eaves begin, in metres.
const EAVES: float = 2.6


## What [param body] is made of where a claw hits it at [param point].
static func at(body: Object, point: Vector3) -> StringName:
	var node: Node = body as Node
	while node != null:
		if node.has_meta(HookAim.NOT_FOR_HOOKS):
			return &"none"
		if node.has_meta(&"step_surface"):
			return StringName(str(node.get_meta(&"step_surface")))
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
