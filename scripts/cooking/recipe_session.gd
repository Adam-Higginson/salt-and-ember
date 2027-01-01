extends "res://scripts/cooking/cooking_session.gd"
## Each tray position retains its own cut reaction, even when the physical
## board is freed. Only the occupying item can receive a knife stroke.
var prep: Dictionary[Item, VesselContents] = {}
var used: Array[Item] = []
var rules: Array[Reaction] = []


func _init(settings: Setup, gear: Toolbar) -> void:
	setup = settings
	inventory = gear
	solids = setup.ingredients
	liquid = setup.liquid
	rules = setup.rules()
	pan = VesselContents.new(setup.pan, rules, setup.pan.capacity)
	pan.reaction_finished.connect(_completed)


func _completed(active: ActiveReaction, _result: ItemInstance) -> void:
	var key := String(active.reaction.id)
	if setup.shortcut_tips.has(key):
		shortcut = true
		tip = setup.shortcut_tips[key]


func _commit(item: Item) -> bool:
	if prep.has(item):
		return true
	var slot: int = source_slot(item)
	if slot < 0:
		return false
	var place_for_item := VesselContents.new(setup.board, rules, 1)
	place_for_item.add_item(inventory.take_item(slot))
	prep[item] = place_for_item
	return true


func available(item: Item) -> bool:
	if item == liquid:
		return water < 1
	if item == SALT:
		return salt_on == &""
	return item in solids and not used.has(item) and (prep.has(item) or source_slot(item) >= 0)


func stage(item: Item) -> Item:
	return prep[item].get_contents()[0].item if prep.has(item) else item


func strokes(item: Item) -> int:
	if not prep.has(item):
		return 0
	var active: Array[ActiveReaction] = prep[item].get_active_reactions()
	return 0 if active.is_empty() else int(active[0].progress)


func _cut_rule(item: Item) -> Reaction:
	for rule: Reaction in rules:
		if setup.board in rule.requires and item in rule.consumes and rule.driving_element() == setup.cut:
			return rule
	return null


func remaining(item: Item) -> int:
	var rule: Reaction = _cut_rule(stage(item))
	var left: int = -strokes(item)
	for i: int in rules.size():
		if rule == null:
			break
		left += int(rule.amount)
		rule = _cut_rule(rule.result)
	return maxi(0, left)


func label(item: Item) -> String:
	var text: String = stage(item).display_name
	if on_board == item and remaining(item) > 0:
		text += " · %d cuts left" % remaining(item)
	return text


func can_slice(item: Item) -> bool:
	return item != null and item == on_board and prep.has(item) and prep[item].would_react_to(setup.cut)


func slice(item: Item) -> void:
	if can_slice(item):
		prep[item].add_element(setup.cut, 3)


# Check the vessel's partial contents against the same rules it will run.
# A transformation of an existing dish requires that dish to be present.
func _fits(candidate: Item) -> bool:
	if pan.room() <= 0:
		return false
	for rule: Reaction in rules:
		if not rule.requires.has(setup.pan) or not rule.consumes.has(candidate):
			continue
		var missing: Array[Item] = rule.consumes.duplicate()
		missing.erase(candidate)
		var fits: bool = true
		for entry: ItemInstance in pan.get_contents():
			if not missing.has(entry.item):
				fits = false
				break
			missing.erase(entry.item)
		for need: Item in missing:
			if setup.for_item(need) != null:
				fits = false
		if fits:
			return true
	return false


func accepts(item: Item, destination: StringName) -> bool:
	if not available(item):
		return false
	match destination:
		&"board":
			return on_board == null and item in solids and _cut_rule(stage(item)) != null
		&"tray":
			return on_board == item
		&"pot":
			return item == SALT or (strokes(item) == 0 and _fits(stage(item)))
	for solid: Item in solids:
		if item == SALT and solid.id == destination:
			return available(solid)
	return false


func guidance(item: Item) -> String:
	if not item in solids or accepts(item, &"pot"):
		return ""
	if remaining(item) > 0 and (strokes(item) > 0 or _fits(_last_stage(item))):
		return "%d cuts left" % remaining(item)
	for rule: Reaction in rules:
		if not rule.consumes.has(stage(item)):
			continue
		for need: Item in rule.consumes:
			var dish: Recipe = setup.for_item(need)
			if dish != null:
				return "Add after %s" % dish.title
	return "Finish preparing it on the board"


func _last_stage(item: Item) -> Item:
	var result: Item = stage(item)
	for i: int in rules.size():
		var rule: Reaction = _cut_rule(result)
		if rule == null:
			break
		result = rule.result
	return result


func place(item: Item, destination: StringName) -> bool:
	if not accepts(item, destination) or item == liquid:
		return false
	if item == SALT:
		salt_on = destination
		return true
	if not _commit(item):
		return false
	if destination == &"board":
		on_board = item
		return true
	if on_board == item:
		on_board = null
	if destination == &"tray":
		return true
	if ready():
		lift()
		caught_gold = false
	var addition: ItemInstance = prep[item].get_contents()[0]
	prep.erase(item)
	used.append(item)
	_add(addition)
	return true


func _add(addition: ItemInstance) -> void:
	pan.add_item(addition)
	off_heat = false
	pan.add_element(setup.heat)
	heating = not pan.get_active_reactions().is_empty()


func pour(amount: float, gentle: bool = false) -> void:
	if amount <= 0 or not accepts(liquid, &"pot"):
		return
	if gentle:
		slow_water += minf(amount, 1.0 - water)
	water = minf(1.0, water + amount)
	if water >= 1.0:
		_add(ItemInstance.new(liquid))


func result_recipe() -> Recipe:
	if portion != null:
		return setup.for_item(portion.item)
	var content: Array[ItemInstance] = pan.get_contents()
	if content.size() == 1 and pan.get_active_reactions().is_empty():
		return setup.for_item(content[0].item)
	return null


func ready() -> bool:
	return portion == null and result_recipe() != null


func preparation() -> StringName:
	var recipe: Recipe = result_recipe()
	return recipe.id if recipe != null else &""


func has_pieces() -> bool:
	return not used.is_empty()


func colour() -> Color:
	var recipe: Recipe = result_recipe()
	if recipe != null:
		return recipe.dish.color
	var active: Array[ActiveReaction] = pan.get_active_reactions()
	return active[0].reaction.result.color if not active.is_empty() else Color("92c7ca")


func dish_name() -> String:
	var recipe: Recipe = result_recipe()
	if recipe != null:
		return recipe.title
	var active: Array[ActiveReaction] = pan.get_active_reactions()
	if not active.is_empty():
		return active[0].reaction.result.display_name
	if pan.get_contents().size() == 1:
		return pan.get_contents()[0].item.display_name
	return "Pot"


func follow_up() -> String:
	if ready():
		for item: Item in solids:
			if available(item) and (accepts(item, &"pot") or _fits(_last_stage(item))):
				return item.display_name
	return ""


func lift() -> void:
	if ready() and not off_heat:
		caught_gold = golden()
		pan.remove_element(setup.heat)
		off_heat = true


func salted() -> bool:
	for item: Item in used:
		if item.id == salt_on:
			return true
	return super.salted()


func serve() -> int:
	if not ready():
		return 0
	lift()
	portion = pan.get_contents()[0]
	pan.remove_item(portion)
	heating = false
	if salted() or careful():
		portion.quality = mini(ItemInstance.MAX_QUALITY, portion.quality + 1)
	stars = portion.quality
	return stars


func snapshot() -> Dictionary:
	var data: Dictionary = super.snapshot()
	var places: Dictionary = {}
	for item: Item in prep:
		places[String(item.id)] = prep[item].to_dict()
	var spent: Array[String] = []
	for item: Item in used:
		spent.append(String(item.id))
	data.merge({"places": places, "used": spent, "setup": String(setup.id)})
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	var spent: Array = data.get("used", [])
	var places: Dictionary = data.get("places", {})
	used.clear()
	prep.clear()
	for item: Item in solids:
		if spent.has(String(item.id)):
			used.append(item)
		elif places.has(String(item.id)):
			var container := VesselContents.new(setup.board, rules, 1)
			var stored: Dictionary = places[String(item.id)]
			container.restore(stored)
			prep[item] = container
