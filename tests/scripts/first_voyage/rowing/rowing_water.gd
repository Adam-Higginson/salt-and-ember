extends Node3D
## Load the actual shoreline and authored clearance markers without ever
## constructing the campaign's title, night or conversation controllers.

const HOME: PackedScene = preload("res://scenes/prototype/intro/home_waters.tscn")
const LAUNCH: PackedScene = preload("res://scenes/prototype/first_voyage/rowing/day_rowing.tscn")

var rowing: DayRowing
var player: Player3D


func _ready() -> void:
	var source: SceneState = HOME.get_state()
	var stacks: SeaStacks = SeaStacks.new()
	stacks.name = "SeaStacks"
	for index: int in source.get_node_count():
		var path: NodePath = NodePath(str(source.get_node_path(index)).trim_prefix("./"))
		if path in [^"Island", ^"Player", ^"SeaSurface", ^"FishingCove"]:
			var node: Node = source.get_node_instance(index).instantiate()
			node.name = source.get_node_name(index)
			_place(source, index, node)
			if node is FishingCove:
				var cove: FishingCove = node as FishingCove
				cove.player = get_node("Player") as Player3D
				(cove.get_node("Shoal") as Shoal).player = cove.player
				(cove.get_node("Mackerel") as BigFish).player = cove.player
				cove.terrain = get_node("Island/Terrain") as Terrain3D
				cove.sea = get_node("SeaSurface") as Sea
			add_child(node)
		elif path.get_name_count() == 2 and path.get_name(0) == &"SeaStacks":
			var stack: SeaStack = SeaStack.new()
			_place(source, index, stack)
			stacks.add_child(stack)
	add_child(stacks)
	player = get_node("Player") as Player3D
	rowing = LAUNCH.instantiate() as DayRowing
	add_child(rowing)
	rowing.setup(self)


func _place(source: SceneState, index: int, node: Node) -> void:
	for prop: int in source.get_node_property_count(index):
		var key: StringName = source.get_node_property_name(index, prop)
		if key in [&"transform", &"width", &"height", &"radius", &"seed_value"]:
			node.set(key, source.get_node_property_value(index, prop))
