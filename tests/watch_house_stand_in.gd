class_name WatchHouseStandIn
extends Node3D
## The watch house in outline, for tests: its marks, ways and floors by the names
## docs/imperial-watch/design.md gives them, and nothing to look at. [method install] puts it on the
## home island only if the real house isn't there.

## Where docs/imperial-watch/site.md puts it, and its turn in degrees.
const AT: Vector3 = Vector3(0.7, 11.35, 24.6)
const TURN: float = 14.0
const MATTRESS: float = 0.55
## Each mark: where it is in the house, and which way it faces in degrees.
const MARKS: Dictionary[String, Array] = {
	"Telescope": [Vector3(-1.6, 0, -3.2), 0.0], "Rail": [Vector3(0.6, 0, -3.3), 0.0],
	"RailNorth": [Vector3(-2.6, 0, -1.4), 90.0], "SignalLamp": [Vector3(2.2, 0, -3.0), 0.0],
	"Handover": [Vector3(0.9, 0, -1.2), 90.0], "Post": [Vector3(-0.4, 0, -1.2), -90.0],
	"Desk": [Vector3(-1.8, 0, 1.0), 0.0], "DeskStand": [Vector3(-1.1, 0, 1.3), 0.0],
	"Shelf": [Vector3(2.3, 0, 3.6), -90.0], "Hooks": [Vector3(2.3, 0, 1.0), -90.0],
	"Stove": [Vector3(0.0, 0, 4.2), 180.0],
	"Table1": [Vector3(0.9, 0, 2.4), 90.0], "Table2": [Vector3(-0.9, 0, 2.4), -90.0],
	"Table3": [Vector3(0.0, 0, 3.1), 0.0],
	"BunkSarr": [Vector3(-1.9, 0, 2.4), -90.0], "BunkBram": [Vector3(-1.9, 0, 3.4), -90.0],
	"BunkWilf": [Vector3(-1.9, 0, 4.4), -90.0],
	"LieSarr": [Vector3(-2.6, MATTRESS, 2.4), 0.0], "LieBram": [Vector3(-2.6, MATTRESS, 3.4), 0.0],
	"LieWilf": [Vector3(-2.6, MATTRESS, 4.4), 0.0],
	"Bench": [Vector3(4.2, -0.3, 0.2), -90.0], "Garden": [Vector3(5.0, -0.8, 3.0), 0.0],
	"Washing": [Vector3(6.0, -1.1, 3.0), 0.0], "Terrace1": [Vector3(5.2, -0.9, -0.6), -90.0],
	"Terrace2": [Vector3(7.6, -1.2, -0.6), 90.0], "Doorstep": [Vector3(3.9, -0.1, 2.0), -90.0],
	"Inside": [Vector3(2.2, 0, 2.0), 90.0],
}
## The ways between them, each with those it leads to.
const WAYS: Dictionary[String, Array] = {
	"Middle": [Vector3(1.6, 0, 1.6), []], "Back": [Vector3(1.4, 0, 3.6), ["Middle"]],
	"Aisle": [Vector3(-1.3, 0, 3.6), ["Back"]], "Deck": [Vector3(0.6, 0, -0.4), ["Middle"]],
	"DeckFront": [Vector3(0.4, 0, -2.4), ["Deck"]], "Door": [Vector3(3.2, 0, 2.0), ["Middle"]],
	"Step": [Vector3(4.4, -0.4, 1.8), ["Door"]], "Terrace": [Vector3(6.0, -1.0, 1.2), ["Step"]],
	"Spur1": [Vector3(8.6, -1.3, 1.4), ["Terrace"]], "Spur2": [Vector3(11.0, -1.2, 1.4), ["Spur1"]],
	"Spur3": [Vector3(13.6, -1.4, 1.9), ["Spur2"]],
	"Spur4": [Vector3(16.5, -1.6, 3.5), ["Spur3"]],
}


## Stands it on the home island that [param tree] is about to open, in time for the day's paths to
## take it in. Call it before the voyage is added.
static func install(tree: SceneTree) -> void:
	var stand: Callable = func(node: Node) -> void:
		if node is not VillageDay or node.get_parent() == null:
			return
		var island: Node = node.get_tree().root.find_child("WestBay", true, false)
		var world: Node = island.get_parent() if island != null else null
		if world == null or world.has_node(^"Island/WatchHouse"):
			return
		var house: WatchHouseStandIn = WatchHouseStandIn.new()
		house.name = "WatchHouse"
		world.get_node(^"Island").add_child(house)
		house.global_position = AT
		house.rotation_degrees.y = TURN
	tree.node_added.connect(stand, CONNECT_REFERENCE_COUNTED)
	tree.set_meta(&"watch_house_stand_in", stand)


## Stops doing so.
static func uninstall(tree: SceneTree) -> void:
	if tree.has_meta(&"watch_house_stand_in"):
		var stand: Callable = tree.get_meta(&"watch_house_stand_in")
		tree.node_added.disconnect(stand)
		tree.remove_meta(&"watch_house_stand_in")


func _init() -> void:
	var marks: Node3D = Node3D.new()
	marks.name = "Marks"
	add_child(marks)
	for title: String in MARKS:
		var mark: Marker3D = Marker3D.new()
		mark.name = title
		var at: Vector3 = MARKS[title][0]
		var turn: float = MARKS[title][1]
		mark.position = at
		mark.rotation_degrees.y = turn
		marks.add_child(mark)
	var ways: Walkways = Walkways.new()
	ways.name = "Ways"
	ways.group = Walkways.FOOTPATHS
	for title: String in WAYS:
		var way: Waypoint = Waypoint.new()
		way.name = title
		var at: Vector3 = WAYS[title][0]
		way.position = at
		for other: String in WAYS[title][1]:
			way.links.append(StringName(other))
		ways.add_child(way)
	add_child(ways)
	var floors: Node3D = Node3D.new()
	floors.name = "Floors"
	add_child(floors)
	for part: Array in [[Vector3(0, 0, 2.5), Vector3(6.4, 2.5, 5.0)],
			[Vector3(0, 0, -2.0), Vector3(6.4, 2.5, 4.0)]]:
		var room: RoomFloor = RoomFloor.new()
		room.position = part[0]
		room.size = part[1]
		floors.add_child(room)
