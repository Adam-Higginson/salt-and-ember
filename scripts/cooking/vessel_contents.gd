class_name VesselContents
extends RefCounted
## The cooking logic of one vessel (a chopping board, a plate, a pan): what's in
## it, which elements are present, and the reactions in progress.
##
## A board or pan node owns one and feeds it items, elements and time. The
## reaction engine runs inside every change ([method add_item],
## [method add_element], [method tick] and so on), so callers never trigger it
## themselves. Nodes redraw from the signals and the [code]get_[/code] methods.
##
## Matching rules (see the GDD's Cooking section):
## - A reaction runs when everything it consumes and requires is present. The
##   vessel itself counts as present.
## - Items a reaction consumes are claimed by it; items it requires can be shared.
## - Reactions using more items win. A bigger reaction takes over items from a
##   smaller one already running, which is cancelled.
## - Immediate reactions finish straight away. Others progress while their
##   elements are present, and pause when a timed element goes away.
## - A finished reaction swaps its consumed items for its result, then matching
##   runs again so reactions can chain.

## Emitted after any change to what's in the vessel.
signal contents_changed()
signal reaction_started(active: ActiveReaction)
signal reaction_progressed(active: ActiveReaction)
## Emitted when a reaction stops early, because an item it needed was removed or
## a bigger reaction took its items.
signal reaction_cancelled(active: ActiveReaction)
signal reaction_finished(active: ActiveReaction, result: ItemInstance)
## Emitted when food reaches its golden moment (see [GoldenMoment]), when it's
## caught in time, and when the moment passes.
signal golden_opened(moment: GoldenMoment)
signal golden_caught(moment: GoldenMoment)
signal golden_missed(moment: GoldenMoment)

# Stops bad data (reactions that turn items back and forth) from looping forever.
const _MAX_CHAIN: int = 100
## How well food with a golden moment is made when the moment's missed: done,
## a star short of the best (see [member Reaction.golden_moment]).
const MISSED_QUALITY: int = 2

var _vessel: Item
var _capacity: int
# Reactions that can happen in this vessel, highest priority first.
var _reactions: Array[Reaction] = []
var _contents: Array[ItemInstance] = []
# Timed elements present right now.
var _elements: Array[Element] = []
var _active: Array[ActiveReaction] = []
var _contents_dirty: bool = false
# Food at its golden moment right now.
var _golden: Array[GoldenMoment] = []


## [param vessel] is the item this is the inside of (e.g. the chopping board).
## Only [param reactions] that require it can happen here. [param capacity] is
## how many items fit.
func _init(vessel: Item, reactions: Array[Reaction], capacity: int) -> void:
	_vessel = vessel
	_capacity = capacity
	var possible: Array[Reaction] = []
	for reaction: Reaction in reactions:
		if reaction.requires.has(vessel):
			possible.append(reaction)
	_reactions = _by_priority(possible)


## How many more items fit.
func room() -> int:
	return maxi(_capacity - _contents.size(), 0)


## Whether adding [param element] would do anything, without adding it: the
## same answer [method add_element] would give. Lets the HUD say whether the
## knife would cut.
func would_react_to(element: Element) -> bool:
	if element.kind == Element.Kind.TIMED:
		return not _elements.has(element)
	for active: ActiveReaction in _active:
		if active.reaction.driving_element() == element and _has_other_elements(active):
			return true
	return false


## Puts [param instance] in the vessel. Returns false, changing nothing, if the
## vessel is full or already holds it.
func add_item(instance: ItemInstance) -> bool:
	if _contents.size() >= _capacity or _contents.has(instance):
		return false
	_contents.append(instance)
	_contents_dirty = true
	_react()
	return true


## Takes [param instance] out, cancelling any reaction that needed it. Returns
## false if it wasn't here.
func remove_item(instance: ItemInstance) -> bool:
	if not _contents.has(instance):
		return false
	for moment: GoldenMoment in _golden.duplicate():
		if moment.result == instance:
			_catch(moment)
	_take_out(instance)
	_react()
	return true


## Applies [param element]. An instant element (a cut) moves every reaction it
## drives forward one step and doesn't stay. A timed element (fire) stays until
## [method remove_element]. Returns whether it did anything: false for a cut
## with nothing to cut, or fire that was already here. [param grade] says how
## well an instant step was done (3 perfect, 2 good, 1 ragged; 0 ungraded):
## each reaction it moves on remembers it (see [method ActiveReaction.method_quality]).
func add_element(element: Element, grade: int = 0) -> bool:
	if element.kind == Element.Kind.TIMED:
		if _elements.has(element):
			return false
		_elements.append(element)
		return true
	var advanced: bool = false
	for active: ActiveReaction in _active:
		if active.reaction.driving_element() == element and _has_other_elements(active):
			active.progress = minf(active.progress + 1.0, active.reaction.amount)
			if grade >= 1:
				active.step_grades.append(clampi(grade, 1, 3))
			reaction_progressed.emit(active)
			advanced = true
	_react()
	return advanced


## Removes a timed [param element]. Reactions it drives pause, keeping their
## progress. Returns false if it wasn't here.
func remove_element(element: Element) -> bool:
	if not _elements.has(element):
		return false
	_elements.erase(element)
	# Off the heat inside the window: caught.
	for moment: GoldenMoment in _golden.duplicate():
		if moment.reaction.driving_element() == element:
			_catch(moment)
	return true


## Whether a timed [param element] is present.
func has_element(element: Element) -> bool:
	return _elements.has(element)


## Moves reactions driven by a present timed element forward by [param seconds],
## and golden moments on towards passing.
func tick(seconds: float) -> void:
	for moment: GoldenMoment in _golden.duplicate():
		if not _elements.has(moment.reaction.driving_element()):
			continue
		moment.seconds_left -= seconds
		if moment.seconds_left <= 0.0:
			_golden.erase(moment)
			golden_missed.emit(moment)
	for active: ActiveReaction in _active:
		var driver: Element = active.reaction.driving_element()
		if driver == null or driver.kind != Element.Kind.TIMED or not _elements.has(driver):
			continue
		if not _has_other_elements(active) or active.is_complete():
			continue
		active.progress = minf(active.progress + seconds, active.reaction.amount)
		reaction_progressed.emit(active)
	_react()


## What's in the vessel, in order. A copy: changing it doesn't change the vessel.
func get_contents() -> Array[ItemInstance]:
	return _contents.duplicate()


## The reactions in progress. A copy, like [method get_contents].
func get_active_reactions() -> Array[ActiveReaction]:
	return _active.duplicate()


## Food in here at its golden moment right now (see [GoldenMoment]).
func get_golden_moments() -> Array[GoldenMoment]:
	return _golden.duplicate()


## What's in it as plain data, for a save: the food, how far each reaction has
## got, the heat, and any golden moment. Reactions name their food by its place.
func to_dict() -> Dictionary:
	var food: Array[Dictionary] = []
	for instance: ItemInstance in _contents:
		food.append(instance.to_dict())
	var cooking: Array[Dictionary] = []
	for active: ActiveReaction in _active:
		cooking.append({
			"id": String(active.reaction.id),
			"consumed": _places(active.consumed),
			"required": _places(active.required),
			"progress": active.progress,
			"grades": active.step_grades.duplicate(),
		})
	var golden: Array[Dictionary] = []
	for moment: GoldenMoment in _golden:
		golden.append({
			"id": String(moment.reaction.id),
			"food": _contents.find(moment.result),
			"inputs": moment.input_qualities.duplicate(),
			"left": moment.seconds_left,
		})
	var heat: Array[String] = []
	for element: Element in _elements:
		heat.append(String(element.id))
	return {"food": food, "cooking": cooking, "golden": golden, "heat": heat}


## Puts back what [param data] holds (see [method to_dict]) in place of what's
## here. Nothing cooks or finishes on the way: it carries on from where it was.
func restore(data: Dictionary) -> void:
	for active: ActiveReaction in _active.duplicate():
		_cancel(active)
	_contents.clear()
	_golden.clear()
	_elements.clear()
	# Food that's gone from the game leaves its place empty, so the places the
	# reactions name still mean the same things.
	var food: Array[ItemInstance] = []
	for each: Dictionary in _dictionaries(data.get("food")):
		food.append(ItemInstance.from_dict(each) if _contents.size() < _capacity else null)
		if food[-1] != null:
			_contents.append(food[-1])
	for name: Variant in _list(data.get("heat")):
		var element: Element = Catalog.load_default().find_element(StringName(str(name)))
		if element != null and not _elements.has(element):
			_elements.append(element)
	for each: Dictionary in _dictionaries(data.get("cooking")):
		_restore_cooking(each, food)
	for each: Dictionary in _dictionaries(data.get("golden")):
		_restore_golden(each, food)
	_contents_dirty = true
	_react()


func _restore_cooking(data: Dictionary, food: Array[ItemInstance]) -> void:
	var reaction: Reaction = _reaction(str(data.get("id", "")))
	var consumed: Array[ItemInstance] = _at_places(data.get("consumed"), food)
	var required: Array[ItemInstance] = _at_places(data.get("required"), food)
	# The recipe may have changed since: then it starts again.
	if reaction == null or consumed.size() != reaction.consumes.size() \
			or consumed.has(null) or required.has(null):
		return
	var active: ActiveReaction = ActiveReaction.new(reaction, consumed, required)
	active.progress = str(data.get("progress", 0.0)).to_float()
	for grade: Variant in _list(data.get("grades")):
		active.step_grades.append(clampi(str(grade).to_int(), 1, 3))
	_active.append(active)
	reaction_started.emit(active)


func _restore_golden(data: Dictionary, food: Array[ItemInstance]) -> void:
	var reaction: Reaction = _reaction(str(data.get("id", "")))
	var made: Array[ItemInstance] = _at_places([data.get("food", -1)], food)
	if reaction == null or made.has(null):
		return
	var inputs: Array[int] = []
	for quality: Variant in _list(data.get("inputs")):
		inputs.append(str(quality).to_int())
	var moment: GoldenMoment = GoldenMoment.new(made[0], reaction, inputs, _vessel.golden_window)
	moment.seconds_left = str(data.get("left", 0.0)).to_float()
	_golden.append(moment)
	golden_opened.emit(moment)


func _reaction(id: String) -> Reaction:
	for reaction: Reaction in _reactions:
		if String(reaction.id) == id:
			return reaction
	return null


func _places(instances: Array[ItemInstance]) -> Array[int]:
	var places: Array[int] = []
	for instance: ItemInstance in instances:
		places.append(_contents.find(instance))
	return places


# The food at each of [param places], null where there's none.
static func _at_places(places: Variant, food: Array[ItemInstance]) -> Array[ItemInstance]:
	var found: Array[ItemInstance] = []
	for each: Variant in _list(places):
		var place: int = str(each).to_int()
		found.append(food[place] if place >= 0 and place < food.size() else null)
	return found


static func _list(value: Variant) -> Array:
	return value if value is Array else []


static func _dictionaries(value: Variant) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for each: Variant in _list(value):
		if each is Dictionary:
			found.append(each)
	return found


# --- The engine ---------------------------------------------------------------

# Finishes what's complete and starts what's newly possible, until nothing
# changes. Every public change ends here.
func _react() -> void:
	var settled: bool = false
	for _step: int in _MAX_CHAIN:
		_start_reactions()
		if not _finish_completed():
			settled = true
			break
	if not settled:
		push_error(
			"VesselContents: reactions in %s kept chaining; check the data for a loop" % _vessel.id
		)
	if _contents_dirty:
		_contents_dirty = false
		contents_changed.emit()


func _start_reactions() -> void:
	for priority: int in _reactions.size():
		var reaction: Reaction = _reactions[priority]
		if reaction.consumes.is_empty():
			continue  # Would match forever; the catalog tests forbid it.
		var candidate: ActiveReaction = _match(reaction, priority)
		while candidate != null:
			for instance: ItemInstance in candidate.consumed:
				var owner: ActiveReaction = _claimant(instance)
				if owner != null:
					_cancel(owner)
			_active.append(candidate)
			reaction_started.emit(candidate)
			candidate = _match(reaction, priority)


# An ActiveReaction for [param reaction] using items present now, or null.
# Consumed items must be unclaimed, or claimed by a lower-priority reaction.
func _match(reaction: Reaction, priority: int) -> ActiveReaction:
	var consumed: Array[ItemInstance] = []
	for wanted: Item in reaction.consumes:
		var found: ItemInstance = _find_consumable(wanted, priority, consumed)
		if found == null:
			return null
		consumed.append(found)
	var required: Array[ItemInstance] = []
	var vessel_counted: bool = false
	for wanted: Item in reaction.requires:
		if wanted == _vessel and not vessel_counted:
			vessel_counted = true
			continue
		var found: ItemInstance = _find(wanted, consumed + required)
		if found == null:
			return null
		required.append(found)
	return ActiveReaction.new(reaction, consumed, required)


# Prefers an unclaimed instance, so a bigger reaction only takes over a running
# one when it has to.
func _find_consumable(wanted: Item, priority: int, exclude: Array[ItemInstance]) -> ItemInstance:
	var fallback: ItemInstance = null
	for instance: ItemInstance in _contents:
		if instance.item != wanted or exclude.has(instance):
			continue
		var owner: ActiveReaction = _claimant(instance)
		if owner == null:
			return instance
		if fallback == null and _reactions.find(owner.reaction) > priority:
			fallback = instance
	return fallback


func _find(wanted: Item, exclude: Array[ItemInstance]) -> ItemInstance:
	for instance: ItemInstance in _contents:
		if instance.item == wanted and not exclude.has(instance):
			return instance
	return null


func _claimant(instance: ItemInstance) -> ActiveReaction:
	for active: ActiveReaction in _active:
		if active.consumed.has(instance):
			return active
	return null


# Returns whether anything finished.
func _finish_completed() -> bool:
	var finished: bool = false
	for active: ActiveReaction in _active.duplicate():
		if _active.has(active) and active.is_complete():
			_finish(active)
			finished = true
	return finished


func _finish(active: ActiveReaction) -> void:
	_active.erase(active)
	var qualities: Array[int] = []
	for instance: ItemInstance in active.consumed + active.required:
		if active.reaction.quality_from.is_empty() \
				or active.reaction.quality_from.has(instance.item):
			qualities.append(instance.quality)
	var golden: bool = active.reaction.golden_moment
	# Food with a golden moment starts out merely done, and gets its best if
	# it's caught (see _catch).
	var made: int = mini(MISSED_QUALITY, active.method_quality()) if golden \
			else active.method_quality()
	var result: ItemInstance = ItemInstance.new(
		active.reaction.result, active.reaction.result_quality(qualities, made)
	)
	# The result takes the place of the first item it consumed.
	var slot: int = _contents.find(active.consumed[0])
	for instance: ItemInstance in active.consumed:
		_take_out(instance)
	_contents.insert(mini(slot, _contents.size()), result)
	reaction_finished.emit(active, result)
	if golden:
		var moment: GoldenMoment = GoldenMoment.new(result, active.reaction, qualities,
				_vessel.golden_window)
		_golden.append(moment)
		golden_opened.emit(moment)


# Food taken off the heat at its golden moment: made at its best.
func _catch(moment: GoldenMoment) -> void:
	_golden.erase(moment)
	moment.result.quality = moment.reaction.result_quality(moment.input_qualities,
			moment.reaction.quality)
	golden_caught.emit(moment)
	contents_changed.emit()


# Removes an item and cancels every other reaction that used it.
func _take_out(instance: ItemInstance) -> void:
	_contents.erase(instance)
	_contents_dirty = true
	for active: ActiveReaction in _active.duplicate():
		if active.uses(instance):
			_cancel(active)


func _cancel(active: ActiveReaction) -> void:
	_active.erase(active)
	reaction_cancelled.emit(active)


# Whether every element the reaction needs, other than the one driving it, is present.
func _has_other_elements(active: ActiveReaction) -> bool:
	var driver: Element = active.reaction.driving_element()
	for element: Element in active.reaction.elements:
		if element != driver and not _elements.has(element):
			return false
	return true


# Most items (consumed + required) first; ties keep their original order.
static func _by_priority(reactions: Array[Reaction]) -> Array[Reaction]:
	# sort_custom isn't stable, so ties are broken by original position.
	var order: Array[int] = []
	for i: int in reactions.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var size_a: int = _size(reactions[a])
		var size_b: int = _size(reactions[b])
		return size_a > size_b if size_a != size_b else a < b
	)
	var sorted: Array[Reaction] = []
	for i: int in order:
		sorted.append(reactions[i])
	return sorted


static func _size(reaction: Reaction) -> int:
	return reaction.consumes.size() + reaction.requires.size()
