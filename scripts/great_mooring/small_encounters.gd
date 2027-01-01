extends Node3D
## Optional skirmishes. Spawn on the approach, retire on leaving the area.
## The flags belong only to the expedition, including in a preview.

signal recorded
signal grounded(foe: Node3D)

const Mill = preload("res://scripts/great_mooring/spaces/mill.gd")
const PRACTICE: Array[String] = ["bristlebacks", "wickwings", "guttergob"]

var practice: String
var hero: Player3D
var mill: Node3D
var sluices: Node3D
var flags: Dictionary[String, bool]
var _packs: Dictionary[String, FoePack] = {}


func step(room: String) -> void:
	if practice in PRACTICE:
		var at: Vector3 = mill.to_global(Mill.on_walk(0.49))
		match practice:
			"bristlebacks":
				_offer("shells", true, [at, mill.to_global(Mill.on_walk(0.61)),
						mill.to_global(Mill.on_walk(0.73))], 7.0)
			"wickwings":
				_offer("moth", true, [mill.to_global(Mill.on_walk(0.49, 12.6)),
						mill.to_global(Mill.on_walk(0.6, 14.5))], 7.0)
			"guttergob":
				_offer("spitter", true, [at], 7.0)
		return
	if room != "mill" and room != "sluices" and _packs.is_empty():
		return
	var outbound: bool = not flags.has("chain") and not flags.has("clem_back")
	var above: bool = outbound and room == "mill" and not flags.has("parted")
	# On the outside of the bend, leaving the inner rail clear.
	_offer("shells", above and not flags.has("sluices"), [
		mill.to_global(Mill.on_walk(0.47, 14.35)),
		mill.to_global(Mill.on_walk(0.59, 14.35)),
		mill.to_global(Mill.on_walk(0.71, 14.35))], 5.0)
	_offer("moth", outbound and room == "sluices" and not flags.has("sluices"), [
		sluices.to_global(Vector3(2.6, 6, 5.35))], 3.8)
	_offer("spitter", above and flags.has("sluices"), [
		mill.to_global(Mill.on_walk(-1.35, 14.2))], 6.0)
	_offer("well_moths", outbound and room == "mill" and flags.has("freed")
			and not flags.has("loft"), [Vector3(6, -1, 89), Vector3(8, -1, 89)], 5.0)
	# Back from the loft with the clawshot, off the line of the open stair.
	_offer("well_spitter", outbound and room == "mill" and flags.has("loft")
			and flags.has("launcher") and not flags.has("stair"), [
		mill.to_global(Mill.on_walk(Mill.STAIR_WAY + 0.22, 14.0) + Vector3.UP * Mill.LOW)], 5.5)


func _offer(key: String, allowed: bool, spots: Array[Vector3], radius: float) -> void:
	if flags.has(key):
		return
	var offset: Vector3 = hero.global_position - spots[0]
	var near: bool = allowed and absf(offset.y) < 2.5
	if _packs.has(key):
		if not near:
			_packs[key].queue_free()
			_packs.erase(key)
		else:
			var group: FoePack = _packs[key]
			var engage: bool = offset.length() <= radius + (0.75 if group.engaged else 0.0)
			if engage != group.engaged:
				group.engage(engage)
		return
	if not near or offset.length() > 16.0 or not hero.controls_enabled:
		return
	var pack: FoePack = FoePack.new()
	add_child(pack)
	_packs[key] = pack
	pack.cleared.connect(_cleared.bind(key))
	for at: Vector3 in spots:
		var foe: MooringFoe
		match key:
			"shells":
				foe = Bristleback.new()
			"spitter", "well_spitter":
				foe = Guttergob.new()
			_:
				foe = Wickwing.new()
		pack.place(foe, hero, at)
		if not foe is Wickwing:
			grounded.emit(foe)
	pack.engage(false)


func _cleared(key: String) -> void:
	flags[key] = true
	var pack: FoePack = _packs[key]
	_packs.erase(key)
	get_tree().create_timer(3.5, false).timeout.connect(pack.queue_free)
	recorded.emit()
