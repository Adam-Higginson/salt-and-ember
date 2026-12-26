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
## What the shop is called: "General Store".
@export var title: String = ""
## What the shopkeeper says on your first visit: a conversation in
## [code]data/dialogue[/code] ([code]home_shops[/code]). Empty says nothing.
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var greeting: StringName = &""
## What the shopkeeper has to say before you browse, whenever any of
## [member errand_when] holds: handing over what somebody has sent you for. The
## counter only opens after it with [member errand_opens].
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var errand: StringName = &""
## Whether the counter opens once the errand has been said, or leaves you to come back.
@export var errand_opens: bool = false
## When [member errand] plays: conditions like a dialogue's
## ([code]home_family_supper and not home_lamp[/code]). Any one is enough.
@export var errand_when: PackedStringArray = PackedStringArray()
## What is for sale, top to bottom.
@export var stock: Array[ShopStock] = []
## What it buys from you, if you are carrying it. Empty buys nothing.
@export var wants: Array[ShopWant] = []


## The flag counting how many of [param item_id] shop [param shop_id] has sold.
static func sold_flag(shop_id: StringName, item_id: StringName) -> StringName:
	return StringName("%s.%s.%s" % [FLAG_FAMILY, shop_id, item_id])


## The flag counting how many of [param item_id] shop [param shop_id] has
## bought from you.
static func bought_flag(shop_id: StringName, item_id: StringName) -> StringName:
	return StringName("%s.%s.bought.%s" % [FLAG_FAMILY, shop_id, item_id])


## The flag remembering which of shop [param shop_id]'s places for
## [param item_id] stand empty, one bit each. Tom's had its own name before every
## shop kept gaps (#843), and saves still use it.
static func gaps_flag(shop_id: StringName, item_id: StringName) -> StringName:
	if shop_id == &"fishmonger" and item_id == &"herring":
		return &"home_herring_gaps"
	return StringName("%s.%s.gaps.%s" % [FLAG_FAMILY, shop_id, item_id])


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


## Whether the shopkeeper has something to hand over first: see [member errand].
func has_errand(state: DialogueState) -> bool:
	if errand == &"":
		return false
	for condition: String in errand_when:
		if DialogueCondition.holds(condition, state):
			return true
	return false


## The row selling [param item_id], or null.
func row_for(item_id: StringName) -> ShopStock:
	for row: ShopStock in stock:
		if row != null and row.item == item_id:
			return row
	return null


## The row buying [param item_id] from you, or null.
func want_for(item_id: StringName) -> ShopWant:
	for want: ShopWant in wants:
		if want != null and want.item == item_id:
			return want
	return null


## Everything wrong with this shop, one sentence each: an id that isn't the
## file's name, no stock, an item with no file, a price under 1, two rows for
## one item, an item with no 3D model, a greeting with no file, a condition that can't be read or names a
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
	if errand != &"" and not FileAccess.file_exists(
			"%s/%s%s" % [DialogueLibrary.FOLDER, errand, DialogueLibrary.ENDING]):
		found.append("errand: there's no file data/dialogue/%s.dlg" % errand)
	if errand != &"" and errand_when.is_empty():
		found.append("errand: it never plays: errand_when is empty")
	for condition: String in errand_when:
		if condition.strip_edges().is_empty():
			found.append("errand_when: a condition is empty, so the errand would never end")
		_condition_problems("errand_when", condition, registry, found)
	var seen: Dictionary[StringName, bool] = {}
	for row: ShopStock in stock:
		if row == null:
			found.append("a stock slot is empty")
			continue
		_row_problems(row, seen, registry, found)
	var wanted: Dictionary[StringName, bool] = {}
	for want: ShopWant in wants:
		if want == null:
			found.append("a wants slot is empty")
			continue
		var place: String = "wants '%s'" % want.item
		if not ResourceLoader.exists("res://data/items/%s.tres" % want.item):
			found.append("%s: there's no item file data/items/%s.tres" % [place, want.item])
		elif wanted.has(want.item):
			found.append("%s: two rows buy this item" % place)
		wanted[want.item] = true
		if want.pays < 1:
			found.append("%s: it must pay at least 1 coin" % place)
		var sold_for: ShopStock = row_for(want.item)
		if sold_for != null and sold_for.price < want.pays:
			found.append("%s: it pays more than it sells them for" % place)
		_model_problems(place, want.item, found)
		_condition_problems("%s requires" % place, want.requires, registry, found)
		_condition_problems("%s keep_while" % place, want.keep_while, registry, found)
	return found


# Shops show the real thing, never a list or a cube (#843).
func _model_problems(place: String, item_id: StringName, found: PackedStringArray) -> void:
	var path: String = "res://data/items/%s.tres" % item_id
	if not ResourceLoader.exists(path):
		return
	var item: Item = load(path) as Item
	if item != null and item.model_path.is_empty():
		found.append("%s: it has no 3D model: set Model Path in data/items/%s.tres"
				% [place, item_id])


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
	_model_problems(place, row.item, found)
	if row.price < 1:
		found.append("%s: the price must be at least 1 coin" % place)
	if row.stock_count == 0 or row.stock_count < -1:
		found.append("%s: stock_count must be -1 (no limit) or at least 1" % place)
	if row.worn and row.on_bought.is_empty():
		found.append("%s: it is worn, so on_bought must set the flag that puts it on" % place)
	_condition_problems("%s requires" % place, row.requires, registry, found)
	_condition_problems("%s prepaid_when" % place, row.prepaid_when, registry, found)
	_condition_problems("%s put_by_while" % place, row.put_by_while, registry, found)
	_condition_problems("%s short_while" % place, row.short_while, registry, found)
	if row.put_by_while.is_empty() != row.put_by_words.is_empty():
		found.append("%s: put_by_while and put_by_words go together" % place)
	for action: QuestAction in row.on_bought:
		if action == null:
			found.append("%s on_bought: an action slot is empty" % place)
			continue
		for why: String in action.problems(null, registry):
			found.append("%s on_bought: %s" % [place, why])


func _condition_problems(place: String, condition: String, registry: StoryRegistry,
		found: PackedStringArray) -> void:
	if condition.strip_edges().is_empty():
		return
	var unreadable: String = DialogueCondition.error_in(condition)
	if not unreadable.is_empty():
		found.append("%s: %s" % [place, unreadable])
		return
	for name: StringName in DialogueCondition.names_in(condition):
		if not registry.knows_name(name):
			found.append("%s: %s" % [place, registry.unknown_name(name)])
