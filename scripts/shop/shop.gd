@tool
class_name Shop
extends Resource
## A shop, as a file you edit in the Inspector: what it sells and for how much.
## Make one in [code]data/shops[/code] (right-click in the FileSystem > New
## Resource > Shop), name it [code]my_shop.tres[/code] and set [member id] to
## [code]my_shop[/code]. Then give a [ShopCounter] in any scene this file.
##
## Each thing it sells is a [ShopStock] row. What has been sold is kept in
## flags ([code]shop.<id>.<item>[/code], how many have gone), so it is saved
## with the voyage and any dialogue can ask about it. The [ShopSession] does
## the buying.

## The flag family a shop keeps its record in.
const FLAG_FAMILY: String = "shop"
## Where the shops live.
const FOLDER: String = "res://data/shops"

## The name of the shop's file without its ending ([code]general_store[/code]).
@export var id: StringName = &""
## What the panel is headed: "General Store".
@export var title: String = ""
## What the shopkeeper says on your first visit: a conversation in
## [code]data/dialogue[/code] ([code]home_shops[/code]). Empty says nothing.
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var greeting: StringName = &""
## What is for sale, top to bottom.
@export var stock: Array[ShopStock] = []


## The flag counting how many of [param item_id] shop [param shop_id] has sold.
static func sold_flag(shop_id: StringName, item_id: StringName) -> StringName:
	return StringName("%s.%s.%s" % [FLAG_FAMILY, shop_id, item_id])


## The flag that says shop [param shop_id] has greeted you.
static func met_flag(shop_id: StringName) -> StringName:
	return StringName("%s.%s.met" % [FLAG_FAMILY, shop_id])


## The shop in [code]data/shops/<shop_id>.tres[/code], or null.
static func load_shop(shop_id: StringName) -> Shop:
	var path: String = "%s/%s.tres" % [FOLDER, shop_id]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Shop


## Every shop in [code]data/shops[/code].
static func load_all() -> Array[Shop]:
	var found: Array[Shop] = []
	for file: String in DirAccess.get_files_at(FOLDER):
		var name: String = file.trim_suffix(".remap")
		if name.get_extension() != "tres":
			continue
		var shop: Shop = load("%s/%s" % [FOLDER, name]) as Shop
		if shop != null:
			found.append(shop)
	return found


## The row selling [param item_id], or null.
func row_for(item_id: StringName) -> ShopStock:
	for row: ShopStock in stock:
		if row != null and row.item == item_id:
			return row
	return null


## Everything wrong with this shop, one sentence each: an id that isn't the
## file's name, no stock, an item with no file, a price under 1, two rows for
## one item, a greeting with no file, a condition that can't be read or names a
## flag that isn't in [param registry], and anything wrong in an action.
func problems(registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if resource_path != "" and String(id) != resource_path.get_file().get_basename():
		found.append("id '%s' must be the file's name '%s'"
				% [id, resource_path.get_file().get_basename()])
	if id == &"" or not id.is_valid_identifier() or String(id) != String(id).to_lower():
		found.append("id '%s' must be lower case with underscores" % id)
	if stock.is_empty():
		found.append("it sells nothing: stock is empty")
	if greeting != &"" and not FileAccess.file_exists(
			"%s/%s%s" % [DialogueLibrary.FOLDER, greeting, DialogueLibrary.ENDING]):
		found.append("greeting: there's no file data/dialogue/%s.dlg" % greeting)
	var seen: Dictionary[StringName, bool] = {}
	for row: ShopStock in stock:
		if row == null:
			found.append("a stock slot is empty")
			continue
		_row_problems(row, seen, registry, found)
	return found


func _row_problems(row: ShopStock, seen: Dictionary[StringName, bool],
		registry: StoryRegistry, found: PackedStringArray) -> void:
	var place: String = "'%s'" % row.item
	if row.item == &"":
		found.append("a row has no item")
		place = "a row"
	elif not ResourceLoader.exists("res://data/items/%s.tres" % row.item):
		found.append("%s: there's no item file data/items/%s.tres" % [place, row.item])
	elif seen.has(row.item):
		found.append("%s: two rows sell this item" % place)
	seen[row.item] = true
	if row.price < 1:
		found.append("%s: the price must be at least 1 coin" % place)
	if row.stock_count == 0 or row.stock_count < -1:
		found.append("%s: stock_count must be -1 (no limit) or at least 1" % place)
	for field: String in ["requires", "prepaid_when"]:
		var condition: String = row.requires if field == "requires" else row.prepaid_when
		if condition.strip_edges().is_empty():
			continue
		var unreadable: String = DialogueCondition.error_in(condition)
		if not unreadable.is_empty():
			found.append("%s %s: %s" % [place, field, unreadable])
		else:
			for name: StringName in DialogueCondition.names_in(condition):
				if not registry.knows_name(name):
					found.append("%s %s: %s" % [place, field, registry.unknown_name(name)])
	for action: QuestAction in row.on_bought:
		if action == null:
			found.append("%s on_bought: an action slot is empty" % place)
			continue
		for why: String in action.problems(null, registry):
			found.append("%s on_bought: %s" % [place, why])
