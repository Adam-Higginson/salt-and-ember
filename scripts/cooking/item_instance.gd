class_name ItemInstance
extends RefCounted
## One physical thing in the world: this particular tomato. Points at its shared
## [Item] definition and holds what's different about this one, its quality.
##
## A vessel (a chopping board, a plate) also holds its own [member contents], so
## its food goes wherever it goes.

const MIN_QUALITY: int = 1
const MAX_QUALITY: int = 3

var item: Item
## From 1 (normal) to 3. See the GDD's Quality section.
var quality: int = MIN_QUALITY
## What's in it, for a vessel; null for anything else.
var contents: VesselContents = null


func _init(source: Item, start_quality: int = MIN_QUALITY) -> void:
	item = source
	quality = clampi(start_quality, MIN_QUALITY, MAX_QUALITY)
	if item.is_vessel():
		contents = VesselContents.new(item, Catalog.load_default().reactions, item.capacity)


## Whether food can go in it.
func is_vessel() -> bool:
	return contents != null


## This item as plain data, for a save: what it is, how good, and what's in it.
func to_dict() -> Dictionary:
	var data: Dictionary = {"id": String(item.id), "quality": quality}
	if is_vessel():
		data["contents"] = contents.to_dict()
	return data


## The item [param data] was made from (see [method to_dict]), or null if there
## is no such item any more.
static func from_dict(data: Dictionary) -> ItemInstance:
	var kind: Item = _kind(StringName(str(data.get("id", ""))))
	if kind == null:
		return null
	var made: ItemInstance = ItemInstance.new(kind, str(data.get("quality", 1)).to_int())
	if made.is_vessel() and data.get("contents") is Dictionary:
		var inside: Dictionary = data["contents"]
		made.contents.restore(inside)
	return made


static func _kind(id: StringName) -> Item:
	if id == &"" or not String(id).is_valid_filename():
		return null
	var listed: Item = Catalog.load_default().find_item(id)
	if listed != null:
		return listed
	# Not everything on the island is in the catalogue.
	var path: String = "res://data/items/%s.tres" % id
	return load(path) as Item if ResourceLoader.exists(path) else null
