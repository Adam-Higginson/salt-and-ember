class_name ItemInstance
extends RefCounted
## One physical thing in the world: this particular tomato. Points at its shared
## [Item] definition and holds what's different about this one, its quality.
##
## A vessel (a chopping board, a plate) also holds its own [member contents], so
## its food goes wherever it goes.

const PREPARATIONS := {&"stock": "Clear fish stock", &"soup": "Rustic fish soup", &"stew": "Hearty fish stew"}
const MIN_QUALITY: int = 1
const MAX_QUALITY: int = 3

var item: Item
## From 1 (normal) to 3. See the GDD's Quality section.
var quality: int = MIN_QUALITY
## How many helpings have been taken from it (see [member Item.helping]).
var helped: int = 0
## Optional preparation of an individual cooked portion, even after decanting.
var preparation: StringName = &""
var strength: int = 0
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


## How many helpings are left in it. 0 for anything that hasn't any.
func helpings_left() -> int:
	return maxi(0, item.helpings - helped) if item.helping != null else 0


## Whether this and [param other] can share a toolbar slot: the same thing, as
## good, with nothing that could differ between them. Never a vessel, or a thing
## eaten by the helping.
func stacks_with(other: ItemInstance) -> bool:
	return other != null and item == other.item and item.stacks and not is_vessel() \
			and item.helping == null and quality == other.quality \
			and preparation == &"" and other.preparation == &"" \
			and helped == 0 and other.helped == 0


## This item as plain data, for a save: what it is, how good, and what's in it.
func to_dict() -> Dictionary:
	var data: Dictionary = {"id": String(item.id), "quality": quality}
	if preparation != &"":
		data["preparation"] = String(preparation)
		data["strength"] = strength
	if helped > 0:
		data["helped"] = helped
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
	made.helped = str(data.get("helped", 0)).to_int()
	if made.is_vessel() and data.get("contents") is Dictionary:
		var inside: Dictionary = data["contents"]
		made.contents.restore(inside)
	if kind.id == &"fish_stock" and PREPARATIONS.has(StringName(str(data.get("preparation", "")))):
		made.preparation = StringName(str(data["preparation"]))
		made.strength = clampi(str(data.get("strength", 2)).to_int(), 2, 4)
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
