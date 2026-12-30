extends RefCounted
## Three distinct salvage slots. Loose and fitted are mutually exclusive.

signal changed

const PARTS: Array[StringName] = [&"timber", &"wax", &"rowlock"]
const LABELS: Array[String] = ["sound plank", "beeswax", "brass rowlock"]
const FAULTS: Array[String] = ["split plank", "leaking seam", "broken rowlock"]
const CLUES: Array[String] = [
	"Sound timber by the wreck. That crab loves fish.",
	"Wax seals seams. Follow the bees in the meadow.",
	"Brass rowlock in the sunken chest. Try Gran’s stock first."]

var loose: int = 0
var fitted: int = 0
var seen: int = 0


func gather(part: StringName) -> bool:
	var slot: int = PARTS.find(part)
	if slot < 0 or (loose | fitted) & (1 << slot):
		return false
	loose |= 1 << slot
	return true


func inspect(slot: int) -> bool:
	if slot < 0 or slot >= PARTS.size() or seen & (1 << slot):
		return false
	seen |= 1 << slot
	return true


func fit(slot: int) -> bool:
	if slot < 0 or slot >= PARTS.size():
		return false
	var bit: int = 1 << slot
	if not (seen & loose & bit):
		return false
	fitted |= bit
	loose &= ~bit
	changed.emit()
	return true


func ready() -> bool:
	return fitted == 7


func snapshot() -> Dictionary:
	return {"loose": loose, "fitted": fitted, "seen": seen}


func restore(data: Dictionary) -> void:
	var done: int = data.get("fitted", 0)
	var bag: int = data.get("loose", 0)
	var looked: int = data.get("seen", 0)
	fitted = done & 7
	loose = bag & 7 & ~fitted
	seen = (looked & 7) | fitted
	changed.emit()
