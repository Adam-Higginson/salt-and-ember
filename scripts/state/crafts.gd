class_name Crafts
extends RefCounted
## The player's crafts and how far along each is (#743): XP for Cleaning,
## Combat and Cooking, and the level each has reached ([Craft] holds the
## table). It lives on the [code]Game[/code] autoload
## ([code]Game.crafts[/code]) and in the save.
##
## The work that earns XP calls [method grant] at the moment it's done, never
## on a story flag, so a load (which sets flags) pays nothing and replays no
## level-up. The HUD listens to the signals.

## Emitted when work pays [param amount] XP into [param craft], done at
## [param where] in the world ([constant NOWHERE] if it has no place).
signal xp_gained(craft: StringName, amount: int, where: Vector3)
## Emitted once for each level [param craft] reaches, as it reaches it.
signal levelled_up(craft: StringName, level: int)
## Emitted when a save or a new game puts every craft back at once. Nothing
## is gained then, so nothing else is emitted.
signal restored

const CLEANING: StringName = &"cleaning"
const COMBAT: StringName = &"combat"
const COOKING: StringName = &"cooking"
## Where work with no place in the world was done.
const NOWHERE: Vector3 = Vector3.INF
## The crafts the game has, in the order they're shown.
const DATA: Array[String] = [
	"res://data/crafts/cleaning.tres",
	"res://data/crafts/combat.tres",
	"res://data/crafts/cooking.tres",
]

var _crafts: Dictionary[StringName, Craft] = {}
var _xp: Dictionary[StringName, int] = {}
## How many times each source has paid, by "craft/source".
var _times: Dictionary[String, int] = {}


## The game's crafts, or [param crafts] instead (tests make their own).
func _init(crafts: Array[Craft] = []) -> void:
	var chosen: Array[Craft] = crafts
	if chosen.is_empty():
		for path: String in DATA:
			chosen.append(load(path) as Craft)
	for craft: Craft in chosen:
		_crafts[craft.id] = craft
		_xp[craft.id] = 0


## How good food of [param stars] is, 0 for the fewest stars and 1 for the
## most: better dishes pay more Cooking XP.
static func share_of_stars(stars: int) -> float:
	var span: int = ItemInstance.MAX_QUALITY - ItemInstance.MIN_QUALITY
	return clampf(float(stars - ItemInstance.MIN_QUALITY) / span, 0.0, 1.0)


## The ids of the crafts, in the order they're shown.
func ids() -> Array[StringName]:
	return _crafts.keys()


## The craft called [param id], or null.
func craft(id: StringName) -> Craft:
	return _crafts[id] if _crafts.has(id) else null


## The XP [param id] has earned in all.
func xp(id: StringName) -> int:
	return _xp.get(id, 0)


## The level [param id] has reached: 1 to begin with.
func level(id: StringName) -> int:
	var known: Craft = craft(id)
	return known.level_for(xp(id)) if known != null else 1


## How far [param id] is from its level to the next, 0 to 1. A craft at its
## top level is full.
func progress(id: StringName) -> float:
	return progress_at(id, xp(id))


## How far [param id] would be from its level to the next with
## [param total] XP, 0 to 1.
func progress_at(id: StringName, total: int) -> float:
	var known: Craft = craft(id)
	if known == null:
		return 0.0
	var now: int = known.level_for(total)
	if now >= known.top_level():
		return 1.0
	var start: int = known.xp_at(now)
	var span: int = known.xp_at(now + 1) - start
	return clampf(float(total - start) / float(span), 0.0, 1.0) if span > 0 else 1.0


## How many times [param source] has paid into [param id].
func times_paid(id: StringName, source: StringName) -> int:
	return _times.get(_key(id, source), 0)


## Pays [param id] for [param source], done [param quality] well (0 the
## poorest, 1 the best) at [param where]. Each repeat of a source pays less.
## Returns the XP it paid, which may be none.
func grant(id: StringName, source: StringName, quality: float = 1.0,
		where: Vector3 = NOWHERE) -> int:
	var known: Craft = craft(id)
	if known == null or not known.sources.has(source):
		push_error("Crafts: no source %s for craft %s" % [source, id])
		return 0
	var key: String = _key(id, source)
	var before_times: int = times_paid(id, source)
	var amount: int = known.pay(source, quality, before_times)
	_times[key] = before_times + 1
	if amount <= 0:
		return 0
	var before: int = level(id)
	_xp[id] = xp(id) + amount
	xp_gained.emit(id, amount, where)
	for reached: int in range(before + 1, level(id) + 1):
		levelled_up.emit(id, reached)
	return amount


## Every craft back at level 1 (a new voyage).
func reset() -> void:
	restore({})


## The crafts as plain data, for the save.
func to_dict() -> Dictionary:
	var earned: Dictionary = {}
	for id: StringName in _xp:
		earned[String(id)] = _xp[id]
	return {"xp": earned, "times": _times.duplicate()}


## Puts back what [method to_dict] saved. A save from before crafts starts
## every craft at level 1. Emits only [signal restored].
func restore(data: Dictionary) -> void:
	for id: StringName in _xp:
		_xp[id] = 0
	_times.clear()
	var earned: Dictionary = data.get("xp", {})
	for id: Variant in earned:
		var known: StringName = StringName(str(id))
		var amount: int = earned[id]
		if _xp.has(known):
			_xp[known] = maxi(0, amount)
	var times: Dictionary = data.get("times", {})
	for key: Variant in times:
		var count: int = times[key]
		_times[str(key)] = maxi(0, count)
	restored.emit()


func _key(id: StringName, source: StringName) -> String:
	return "%s/%s" % [id, source]
