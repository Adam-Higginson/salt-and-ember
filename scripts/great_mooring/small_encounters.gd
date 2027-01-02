extends Node3D
## Optional skirmishes. Spawn on the approach, retire on leaving the area.
## Each group gives one heart back: there is nowhere to cook down here.
## The flags belong only to the expedition, including in a preview.

signal recorded
signal grounded(foe: Node3D)

const Mill = preload("res://scripts/great_mooring/spaces/mill.gd")
const Vault = preload("res://scripts/great_mooring/roots/stone_vault.gd")
const PRACTICE: Array[String] = ["bristlebacks", "wickwings", "guttergob"]
## Further above them than this and you are hanging, not jumping.
const AFOOT: float = 1.4
## Once they are after you, how much further than they notice you from you have to get.
const SHAKEN_OFF: float = 2.0
## How near you can come to those in the vault before they stir, while its stone is a puzzle.
const ASLEEP: float = 2.6

var practice: String
var hero: Player3D
var mill: Node3D
var sluices: Node3D
var vault: Vault
var flags: Dictionary[String, bool]
var _packs: Dictionary[String, FoePack] = {}
var _room: String
# The groups that are after you, or will be again when you let go of the hook.
var _roused: Dictionary[String, bool] = {}
# Where you came into this room, to try again from.
var _entrance: Node3D = Node3D.new()
var _is_entering: bool = true


func _ready() -> void:
	add_child(_entrance)
	var fighter: Duellist = hero.get_node_or_null(^"Duellist") as Duellist
	if fighter != null:
		fighter.defeated.connect(start_again)


## Each group whole again, where it was. Whoever lost to one is back at the way in.
func start_again() -> void:
	for key: String in _packs:
		_packs[key].queue_free()
	_packs.clear()
	_roused.clear()
	_entrance.remove_from_group(Duellist.LANDING_GROUP)


# Where you came in, or here if that was on another floor.
func _hold_the_entrance() -> void:
	if absf(_entrance.global_position.y - hero.global_position.y) > 1.5:
		_entrance.global_position = hero.global_position
	_entrance.add_to_group(Duellist.LANDING_GROUP)


func step(room: String) -> void:
	_is_entering = _is_entering or room != _room
	_room = room
	# Not with anybody after you: a step through a doorway and back isn't a new way in.
	if _is_entering and _roused.is_empty() and hero.is_on_floor() and hero.controls_enabled:
		_is_entering = false
		_entrance.global_position = hero.global_position
	if _roused.is_empty() and _entrance.is_in_group(Duellist.LANDING_GROUP):
		_entrance.remove_from_group(Duellist.LANDING_GROUP)
	if practice in PRACTICE:
		var at: Vector3 = mill.to_global(Mill.on_walk(0.49))
		match practice:
			"bristlebacks":
				_offer("shells", [room], true, [at, mill.to_global(Mill.on_walk(0.61)),
						mill.to_global(Mill.on_walk(0.73))], 7.0)
			"wickwings":
				_offer("moth", [room], true, [mill.to_global(Mill.on_walk(0.49, 12.6)),
						mill.to_global(Mill.on_walk(0.6, 14.5))], 7.0)
			"guttergob":
				_offer("spitter", [room], true, [at], 7.0)
		return
	if room not in ["mill", "sluices", "crossing", "nest", "vault"] and _packs.is_empty():
		return
	var outbound: bool = not flags.has("chain") and not flags.has("clem_back")
	var above: bool = outbound and not flags.has("parted")
	# On the outside of the bend, leaving the inner rail clear.
	_offer("shells", ["mill"], above and not flags.has("sluices"), [
		mill.to_global(Mill.on_walk(0.5, 14.35)),
		mill.to_global(Mill.on_walk(0.68, 14.35))], 5.0)
	_offer("moth", ["sluices"], outbound and not flags.has("sluices"), [
		sluices.to_global(Vector3(2.6, 6, 5.35))], 3.8, 0.75)
	_offer("spitter", ["mill"], above and flags.has("sluices"), [
		mill.to_global(Mill.on_walk(-1.35, 14.2))], 6.0)
	# Out of the culvert with the clawshot just won, before the wheel needs watching, and on the
	# far side from its timber, so a first shot at that is never a moth.
	_offer("well_moths", ["crossing", "mill"], outbound and flags.has("culvert")
			and not flags.has("freed"), [Vector3(9.4, -1, 79.4), Vector3(8.2, -1, 78.2)], 6.0)
	# Back from the loft with the clawshot, off the line of the open stair.
	_offer("well_spitter", ["mill"], outbound and flags.has("loft")
			and flags.has("launcher") and not flags.has("stair"), [
		mill.to_global(Mill.on_walk(Mill.STAIR_WAY + 0.22, 14.0) + Vector3.UP * Mill.LOW)], 5.5)
	# Two kinds at once, now that each has been met alone. The last before the chain. In the far
	# corners, and asleep until the stone has shown what it does.
	var is_new: bool = vault.stone.at_stop == 0 and not vault.stone.is_moving()
	_offer("vault_band", ["nest", "vault"], outbound and flags.has("stair")
			and not flags.has("vault"), [
		vault.to_global(Vector3(-4.6, 0, -3.2)), vault.to_global(Vector3(-2.8, 0, -5.0)),
		vault.to_global(Vector3(4.6, 0, 5.0))], ASLEEP if is_new else 7.0, INF if room == "vault" else SHAKEN_OFF)


# They are there from any of [param rooms] they can be seen from, so nobody sees them arrive.
func _offer(key: String, rooms: Array[String], wanted: bool, spots: Array[Vector3], radius: float,
		shaken_off: float = SHAKEN_OFF) -> void:
	var allowed: bool = wanted and _room in rooms
	if flags.has(key):
		return
	var offset: Vector3 = hero.global_position - spots[0]
	var near: bool = absf(offset.y) < 2.5
	if _packs.has(key):
		# No longer wanted, but still in sight: it settles, rather than going out like a lamp.
		if _room not in rooms or (offset.length() > 16.0 and not (near and allowed)):
			_packs[key].queue_free()
			_packs.erase(key)
			_roused.erase(key)
		else:
			var group: FoePack = _packs[key]
			var reach: float = radius + (shaken_off if _roused.has(key) else 0.0)
			# Nothing comes at anybody still climbing out of the water.
			var can_come: bool = _roused.has(key) or offset.y > -0.3
			if allowed and near and can_come and _nearest(group) <= reach:
				if not _roused.has(key):
					_roused[key] = true
					_hold_the_entrance()
			else:
				_roused.erase(key)
			# And a truce with anybody who is hanging from a hook.
			var engage: bool = _roused.has(key) and offset.y < AFOOT
			if engage != group.engaged:
				group.engage(engage)
		return
	if not allowed or not near or offset.length() > 16.0:
		return
	var pack: FoePack = FoePack.new()
	add_child(pack)
	_packs[key] = pack
	pack.cleared.connect(_cleared.bind(key))
	for i: int in spots.size():
		var foe: MooringFoe
		match key:
			"vault_band" when i == 2:
				foe = Guttergob.new()
			"shells", "vault_band":
				foe = Bristleback.new()
			"spitter", "well_spitter":
				foe = Guttergob.new()
			_:
				foe = Wickwing.new()
		pack.place(foe, hero, spots[i])
		if not foe is Wickwing:
			grounded.emit(foe)
	pack.engage(false)


# To the nearest of their own places, so that each group keeps to its part of the room.
func _nearest(group: FoePack) -> float:
	var nearest: float = INF
	for child: Node in group.get_children():
		var foe: MooringFoe = child as MooringFoe
		if foe != null and not foe.dead:
			nearest = minf(nearest, foe.home.slide(Vector3.UP).distance_to(
					hero.global_position.slide(Vector3.UP)))
	return nearest


func _cleared(key: String) -> void:
	flags[key] = true
	var fighter: Duellist = hero.get_node_or_null(^"Duellist") as Duellist
	if fighter != null:
		fighter.hearts.heal(Hearts.HALVES_PER_HEART)
	_roused.erase(key)
	var pack: FoePack = _packs[key]
	_packs.erase(key)
	get_tree().create_timer(3.5, false).timeout.connect(pack.queue_free)
	recorded.emit()
