class_name Pockets
extends RefCounted
## What you carry in your pockets: small keepsakes you've found (a shell from
## a rock pool), kept apart from the toolbar. Pockets survive the sea, hands
## don't: the capsize empties the toolbar and leaves these alone (see "What
## survives the sea" in the GDD). They're saved with the voyage.
##
## The game's is [code]Game.pockets[/code]. Tests make their own. The purse's
## coins are [code]Game.money[/code] and live elsewhere.

## Emitted when [param id] goes into the pockets.
signal kept(id: StringName)
var _ids: Dictionary[StringName, bool] = {}


## Puts keepsake [param id] in the pockets. Returns false if it was already
## there.
func keep(id: StringName) -> bool:
	if _ids.has(id):
		return false
	_ids[id] = true
	kept.emit(id)
	return true


## Whether keepsake [param id] is in the pockets.
func has(id: StringName) -> bool:
	return _ids.has(id)


## Every keepsake carried, in the order they were found.
func keepsakes() -> Array[StringName]:
	return _ids.keys()


## Empties the pockets (a new game).
func reset() -> void:
	_ids.clear()


## The keepsakes as plain data, for saving.
func to_array() -> Array:
	var data: Array = []
	for id: StringName in _ids:
		data.append(String(id))
	return data


## Puts saved keepsakes back, replacing the ones there now.
func restore(data: Array) -> void:
	_ids.clear()
	for entry: Variant in data:
		_ids[StringName(str(entry))] = true
