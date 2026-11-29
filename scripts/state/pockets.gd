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
signal added(id: StringName)
## Emitted when anything is added or removed.
signal changed

var _ids: Dictionary[StringName, bool] = {}


## Puts keepsake [param id] in the pockets. Returns false if it was already
## there.
func add(id: StringName) -> bool:
	if _ids.has(id):
		return false
	_ids[id] = true
	added.emit(id)
	changed.emit()
	return true


## Takes [param id] out (when it's given away or used). Returns whether it
## was there.
func remove(id: StringName) -> bool:
	if not _ids.erase(id):
		return false
	changed.emit()
	return true


## Whether keepsake [param id] is in the pockets.
func has(id: StringName) -> bool:
	return _ids.has(id)


## Every keepsake carried, in the order they were found.
func ids() -> Array[StringName]:
	return _ids.keys()


## Empties the pockets (a new game).
func reset() -> void:
	if _ids.is_empty():
		return
	_ids.clear()
	changed.emit()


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
	changed.emit()
