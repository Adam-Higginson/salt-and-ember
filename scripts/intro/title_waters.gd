class_name TitleWaters
extends Node3D
## The title's own small world (#974): the boat, the lantern, the sea and the island as
## a shape on the horizon, so the title needn't wait for the whole island.
##
## It's made from home waters itself, by keeping only the parts the title's camera
## sees ([constant KEPT] and [constant KEPT_ON_THE_ISLAND]). So there's one island to
## look after: move a tree there and it moves here too. From the title the island is
## four hundred metres off, and its paths, people and rooms can't be made out.

## What's kept of home waters.
const KEPT: PackedStringArray = [
	"WorldEnvironment", "SkySun", "Sun", "Fill", "SeaSurface", "Rowboat", "SeaSpray", "Camera",
	"HomeCentre", "Island", "SoundBed", "Chain", "Buoy", "Screen", "PaintedLook", "FarIslands",
	"FarWorld", "SeaStacks", "LookChoice", "ShrineWood", "KitePosts", "Title", "EveningLight",
]
## What's kept of the island.
const KEPT_ON_THE_ISLAND: PackedStringArray = [
	"Terrain", "Objects", "Jetty", "Lamps", "JettyCottage", "Cottage2", "Cottage3", "Cottage4",
	"Cottage5", "Cottage6", "BarleyMill",
]
## What's kept of the words on screen.
const KEPT_ON_SCREEN: PackedStringArray = ["Lettering", "OpeningTitle"]

## The title itself. Set it up before this is added to the tree.
var title: HomeTitle


## The title's world, cut down from [param home], the home waters scene.
static func made_from(home: PackedScene) -> TitleWaters:
	var whole: Node = home.instantiate()
	_keep_only(whole, KEPT)
	_keep_only(whole.get_node(^"Island"), KEPT_ON_THE_ISLAND)
	_keep_only(whole.get_node(^"Screen"), KEPT_ON_SCREEN)
	var waters: TitleWaters = TitleWaters.new()
	waters.name = "TitleWaters"
	for part: Node in whole.get_children():
		_disown(part, whole)
		whole.remove_child(part)
		waters.add_child(part)
	whole.free()
	_forget_what_went(waters)
	waters.title = waters.get_node(^"Title") as HomeTitle
	waters.title.enabled = true
	return waters


func _enter_tree() -> void:
	# As in home waters: at full swell the bow leaves the close-up.
	var sea: Sea = get_node(^"SeaSurface") as Sea
	if sea == null or sea.settings == null:
		return
	var waves: WaveSettings = sea.settings
	sea.settings = waves.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as WaveSettings
	HomeWaters.set_swell(sea.settings, waves, HomeWaters.TITLE_SWELL)


func _ready() -> void:
	# Nobody is aboard yet: the walk, which isn't here, sees to it on the island.
	(title.boat.get_node(^"Rower") as Node3D).visible = false
	add_child(HomeWaters.horizon_banks())
	RowingGreybox.clear_hull_cutout(get_node(^"SeaSurface") as Sea)
	(get_node(^"EveningLight") as EveningLight).snap_to(EveningLight.LAST_LIGHT)
	title.frame_island((get_node(^"HomeCentre") as Node3D).global_position)


func _process(_delta: float) -> void:
	RowingGreybox.centre_sea_under(get_node(^"SeaSurface") as Sea, title.boat)


static func _keep_only(place: Node, names: PackedStringArray) -> void:
	for part: Node in place.get_children():
		if not names.has(str(part.name)):
			_free_what_it_made(part)
			place.remove_child(part)
			part.free()


# Some scripts make nodes of their own as they're made, and add them only once they're in
# the tree. These never will be, so nothing else would free them.
static func _free_what_it_made(part: Node) -> void:
	if part.get_script() != null:
		for property: Dictionary in part.get_property_list():
			# Only what holds a thing: others may work themselves out from the tree.
			if property["type"] != TYPE_OBJECT:
				continue
			var usage: int = property["usage"]
			# What the scene set is a part of the scene, even one with no parent: its root.
			if not usage & PROPERTY_USAGE_SCRIPT_VARIABLE or usage & PROPERTY_USAGE_STORAGE:
				continue
			var name: StringName = property["name"]
			var value: Variant = part.get(name)
			if is_instance_valid(value) and value is Node:
				var made: Node = value
				if made.get_parent() == null:
					_free_what_it_made(made)
					made.free()
	for inner: Node in part.get_children():
		_free_what_it_made(inner)


# What the scene owned has no owner once it's moved, or Godot warns of each.
static func _disown(part: Node, was: Node) -> void:
	if part.owner == was:
		part.owner = null
	for inner: Node in part.get_children():
		_disown(inner, was)


# What's kept may point at what wasn't: a light at the walk it follows, say. That reads
# as nothing there, which those parts allow for, and not as something freed.
static func _forget_what_went(part: Node) -> void:
	if part.get_script() != null:
		for property: Dictionary in part.get_property_list():
			var usage: int = property["usage"]
			if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE):
				continue
			var name: StringName = property["name"]
			var value: Variant = part.get(name)
			if typeof(value) == TYPE_OBJECT and not is_instance_valid(value):
				part.set(name, null)
			elif value is Array:
				var things: Array = value
				var there: Array = things.filter(func(thing: Variant) -> bool:
					return typeof(thing) != TYPE_OBJECT or is_instance_valid(thing))
				if there.size() < things.size():
					part.set(name, there)
	for inner: Node in part.get_children():
		_forget_what_went(inner)
