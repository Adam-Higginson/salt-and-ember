class_name Pockets
extends RefCounted
## What you keep in your pockets (#300): the purse, a count of Tideglass (the islands'
## money since #1208, still called coins in the code and the saves), and a few
## keepsakes (the rock pool's shell). Pockets survive the sea: they live on
## the [code]Game[/code] autoload ([code]Game.pockets[/code]) and in the save,
## while the toolbar belongs to the player node and is empty again when you
## come aboard. Hands don't survive; pockets do.
##
## The purse is not a toolbar item, and it isn't the old restaurant's
## [member GameState.money]. Only [method earn] and [method spend] change it.

## Emitted when the coin count changes, with the new count and by how much.
signal coins_changed(coins: int, change: int)
## Emitted when something new goes in a pocket to stay.
signal kept(id: StringName)

## A new game or a restored inventory replaces all remembered locks at once.
signal restored

const WOODLAND_KEY: StringName = &"old_woodland_key"

## The coins in the purse. Never negative.
var coins: int:
	get:
		return _coins
	set(_value):
		push_error("Pockets: coins is read-only, use earn() or spend()")

var _coins: int = 0
## Keepsakes by id: things kept for good, not carried in the hands.
var _keepsakes: Dictionary[StringName, bool] = {}
var _wood_unlocked: bool = false


## The lock stays open even after the player puts the key down.
func unlock_wood(held: ItemInstance) -> bool:
	if held == null or held.item.id != WOODLAND_KEY:
		return false
	return open_wood()


## Clem has the key and turns it for you. False if it was open already.
func open_wood() -> bool:
	if _wood_unlocked:
		return false
	_wood_unlocked = true
	return true


func wood_unlocked() -> bool:
	return _wood_unlocked


## How [param count] is written on a counter or a button: "1 Tideglass", "4 Tideglass".
static func in_words(count: int) -> String:
	return "%d Tideglass" % count


## Adds [param amount] coins ([param amount] must be positive).
func earn(amount: int) -> void:
	if amount <= 0:
		push_error("Pockets: amount must be positive, got %d" % amount)
		return
	_coins += amount
	coins_changed.emit(_coins, amount)


## Takes [param amount] coins. Without enough, changes nothing and returns
## false.
func spend(amount: int) -> bool:
	if amount <= 0:
		push_error("Pockets: amount must be positive, got %d" % amount)
		return false
	if amount > _coins:
		return false
	_coins -= amount
	coins_changed.emit(_coins, -amount)
	return true


## Puts keepsake [param id] in a pocket. Keeping one twice does nothing.
func keep(id: StringName) -> void:
	if _keepsakes.has(id):
		return
	_keepsakes[id] = true
	kept.emit(id)


## Whether keepsake [param id] is in a pocket.
func has(id: StringName) -> bool:
	return _keepsakes.has(id)


## The ids of the keepsakes, in the order they were kept.
func keepsakes() -> Array[StringName]:
	return _keepsakes.keys()


## Empties the pockets (a new voyage).
func reset() -> void:
	restore({})


## The pockets as plain data, for the save.
func to_dict() -> Dictionary:
	var ids: Array[String] = []
	for id: StringName in _keepsakes:
		ids.append(String(id))
	return {"coins": _coins, "keepsakes": ids, "wood_unlocked": _wood_unlocked}


## Puts back what [method to_dict] saved. A save without pockets (from before
## coins) leaves them empty.
func restore(data: Dictionary) -> void:
	var had: int = _coins
	_coins = 0
	_keepsakes.clear()
	_wood_unlocked = false
	if had != 0:
		coins_changed.emit(0, -had)
	var stored: int = data.get("coins", 0)
	var saved: int = maxi(0, stored)
	if saved > 0:
		_coins = saved
		coins_changed.emit(_coins, saved)
	var ids: Array = data.get("keepsakes", [])
	for id: Variant in ids:
		keep(StringName(str(id)))
	_wood_unlocked = data.get("wood_unlocked", false) == true
	restored.emit()
