@tool
class_name Breakable
extends StaticBody3D
## A pot, barrel or crate that a cut smashes (#1209). What's inside drops where it stood,
## a step to the side, where you can see it, and the pieces fly apart as loose bodies.
##
## Drag one from [code]scenes/props/breakables/[/code] into a scene and say what's in it
## under [b]Inside[/b]. An [member item] can be anything you can carry. [member tideglass]
## is found once ever, so it needs a [member found_flag] of its own.
##
## A broken one stays broken in the save ([Kept]). [method mend_all] puts them back after a
## night's sleep, empty: what was inside is never paid twice.

## Emitted as it breaks.
signal broke

enum Stuff { CLAY, WOOD }

const GROUP: StringName = &"breakables"
const Flash: GDScript = preload("res://scripts/combat/impact_burst.gd")
const COINS: PackedScene = preload("res://scenes/props/home/loose_coins.tscn")
## How far the crash carries to creatures' ears, in metres.
const NOISE: float = 14.0
## How far above or below your feet a cut still catches one.
const LEVEL: float = 1.25
## The shortest freeze as it breaks, in ticks: a cut that holds longer keeps its own.
const HOLD_TICKS: int = 4
## How long after the smash what was inside is thrown up, in seconds.
const POP_AFTER: float = 0.1
## How far from the middle what was inside comes down, in metres, and the ways it tries,
## in degrees from straight on: to the sides first, clear of whoever broke it.
const LANDS: float = 0.75
const TURNS: Array[float] = [55.0, -55.0, 100.0, -100.0, 0.0]
## How far the camera jolts for a cut that holds 4 ticks, in metres, and how much more for
## wood than clay.
const JOLT: float = 0.02
const WOOD_JOLT: float = 1.5

## What it's made of: how it sounds and what dust it throws up.
@export var stuff: Stuff = Stuff.CLAY
## The model, whole and in pieces, made by [code]tools/props/break_up.py[/code].
@export_file("*.glb") var model_path: String = "":
	set(value):
		model_path = value
		if is_node_ready():
			_dress()
## How wide it is from the middle, in metres: a cut that touches its side counts.
@export var radius: float = 0.24
@export_group("Inside")
## Something to carry away. Empty for nothing.
@export var item: Item
@export_range(1, 5) var how_many: int = 1
## Money, found once ever.
@export_range(0, 10) var tideglass: int = 0:
	set(value):
		tideglass = value
		update_configuration_warnings()
## The flag that says the Tideglass has been found, from data/story/registry.txt.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var found_flag: StringName = &"":
	set(value):
		found_flag = value
		update_configuration_warnings()

var is_broken: bool:
	get:
		return _broken

var _broken: bool = false
var _emptied: bool = false
var _model: Node3D = null
var _glass: LooseCoins = null
# Where the Tideglass came down, from the middle: saved, as it may be left lying.
var _glass_at: Vector3 = Vector3.ZERO

@onready var _stand_in: Node3D = $StandIn
@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	_dress()
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	BrokenPieces.prepare(model_path)
	Kept.join(self)


func _get_configuration_warnings() -> PackedStringArray:
	if tideglass > 0 and found_flag == &"":
		return ["Give the Tideglass a found flag, or it won't be put out."]
	return []


## Breaks every one that [param cut] from [param player] reaches. Returns how many.
static func swept(player: Player3D, cut: KnifeCut) -> int:
	var count: int = 0
	var from: Vector3 = player.global_position
	var jolt: float = 0.0
	var nearest: Breakable = null
	for node: Node in player.get_tree().get_nodes_in_group(GROUP):
		var prop: Breakable = node as Breakable
		if prop == null or prop.is_broken \
				or absf(prop.global_position.y - from.y) > LEVEL \
				or not Duellist.in_reach(from, player.facing, prop.global_position,
				cut.reach + prop.radius, cut.arc_degrees) or prop._is_walled_off(player):
			continue
		if prop.smash(from):
			count += 1
			if nearest == null or from.distance_to(prop.global_position) \
					< from.distance_to(nearest.global_position):
				nearest = prop
			jolt = maxf(jolt, JOLT * (WOOD_JOLT if prop.stuff == Stuff.WOOD else 1.0))
	if count > 0:
		var stop: HitStop = player.get_node_or_null(^"HitStop") as HitStop
		if stop != null:
			stop.freeze(maxi(HOLD_TICKS, cut.hitstop_ticks))
			nearest._flash(player, stop)
		player.camera_rig.shake(jolt * cut.hitstop_ticks / 4.0)
	return count


## Everything broken in [param place] is back in its place, empty: after a night's sleep.
static func mend_all(place: Node) -> void:
	for node: Node in place.get_tree().get_nodes_in_group(GROUP):
		if node is Breakable and place.is_ancestor_of(node):
			(node as Breakable).mend()


## Breaks it with a blow from [param from]. Returns false if it's already broken.
func smash(from: Vector3) -> bool:
	if _broken:
		return false
	var full: bool = not _emptied
	_broken = true
	_emptied = true
	_refresh()
	BrokenPieces.burst(self, model_path, stuff, from)
	Sneaker.noise(get_tree(), global_position, NOISE)
	Commotion.heard(get_tree(), self, NOISE)
	if full:
		_spill(from)
	broke.emit()
	return true


## Back in its place, empty.
func mend() -> void:
	_broken = false
	_refresh()


## For a save (see [Kept]).
func to_dict() -> Dictionary:
	if not _emptied:
		return {}
	return {"broken": _broken, "emptied": _emptied,
			"glass_at": [_glass_at.x, _glass_at.y, _glass_at.z]}


func restore(data: Dictionary) -> void:
	_broken = data.get("broken", false) == true
	_emptied = data.get("emptied", false) == true
	_refresh()
	var at: Array = data["glass_at"] if data.get("glass_at") is Array else []
	if at.size() == 3:
		_glass_at = Vector3(float(str(at[0])), float(str(at[1])), float(str(at[2])))
	if _emptied:
		_put_out_glass()


# A loose item is saved as soon as it's lying there, so it's put out at once, where it
# will land: a save in between would lose it. The throw is only how it looks.
func _spill(from: Vector3) -> void:
	var wait: float = POP_AFTER + BreakSounds.pop_delay()
	var items: int = how_many if item != null else 0
	var spots: Array[Vector3] = _landings(from, items + (1 if tideglass > 0 else 0))
	var up: Vector3 = global_position + Vector3.UP * 0.25
	var inside: bool = false
	for index: int in items:
		var lying: Pickup3D = Pickup3D.spawn(get_parent(), global_position + spots[index],
				ItemInstance.new(item))
		lying.toss(up, wait + 0.06 * index)
		inside = true
	if tideglass > 0:
		_glass_at = spots.back()
	if _put_out_glass():
		_glass.toss(up, wait)
		inside = true
	if inside:
		BreakSounds.reveal(get_tree(), global_position, wait)


# The money, unless it has all been found. Left lying, it's still here after a load.
func _put_out_glass() -> bool:
	if _glass != null or tideglass <= 0 or found_flag == &"" \
			or Game.dialogue.is_set(found_flag):
		return false
	_glass = COINS.instantiate() as LooseCoins
	_glass.name = "%sGlass" % name
	_glass.coins = tideglass
	_glass.found_flag = found_flag
	_glass.on_ground = false
	get_parent().add_child(_glass)
	_glass.global_position = global_position + _glass_at
	return true


# Where [param count] things come down, from the middle: on the same floor, with nothing in
# the way, and apart from each other. Where there's no room, it's where this stood.
func _landings(from: Vector3, count: int) -> Array[Vector3]:
	var away: Vector3 = Duellist.flat_direction(from, global_position)
	var clear: Array[Vector3] = []
	for turn: float in TURNS:
		var spot: Vector3 = away.rotated(Vector3.UP, deg_to_rad(turn)) * LANDS
		if _has_room(spot):
			clear.append(spot)
	var found: Array[Vector3] = []
	for index: int in count:
		if index < clear.size():
			found.append(clear[index])
		else:
			var ring: float = 0.0 if count == 1 else 0.3
			found.append(Vector3.RIGHT.rotated(Vector3.UP, TAU * index / count) * ring)
	return found


func _has_room(spot: Vector3) -> bool:
	var middle: Vector3 = global_position + Vector3.UP * 0.35
	if not _look_along(middle, middle + spot * 1.4).is_empty():
		return false
	var floor_: Dictionary = _look_along(middle + spot, middle + spot + Vector3.DOWN * 0.6)
	if floor_.is_empty():
		return false
	var at: Vector3 = floor_["position"]
	return absf(at.y - global_position.y) < 0.12


# The stroke of light a blow leaves, where the blade met its side.
func _flash(player: Player3D, stop: HitStop) -> void:
	if get_viewport().get_camera_3d() == null:
		return
	var travel: Vector3 = Duellist.flat_direction(player.global_position, global_position)
	var mark: Flash = Flash.new()
	player.add_child(mark)
	mark.start(stop, global_position - travel * (radius + 0.1) + Vector3.UP * 0.35, travel, 0.5,
			false, false)


# Whether something solid stands between [param player] and this: a wall, not its
# neighbours, which are looked past because a wall may stand behind them.
func _is_walled_off(player: Player3D) -> bool:
	var past: Array[RID] = [player.get_rid()]
	while true:
		var hit: Dictionary = _look_along(player.global_position + Vector3.UP * 0.7,
				global_position + Vector3.UP * 0.35, past)
		if hit.is_empty():
			return false
		if hit["collider"] is StaticBody3D and not hit["collider"] is Breakable:
			return true
		var body: RID = hit["rid"]
		past.append(body)
	return false


func _look_along(from: Vector3, to: Vector3, but: Array[RID] = []) -> Dictionary:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, to, 1 | IslandPiece.SOLID_LAYER, but + ([get_rid()] as Array[RID]))
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _refresh() -> void:
	visible = not _broken
	_shape.set_deferred(&"disabled", _broken)


func _dress() -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	_stand_in.visible = true
	var scene: PackedScene = null
	if model_path != "" and ResourceLoader.exists(model_path):
		scene = load(model_path) as PackedScene
	if scene == null:
		return
	var all: Node = scene.instantiate()
	_model = all.find_child("Whole", true, false) as Node3D
	if _model != null:
		_model.owner = null
		_model.get_parent().remove_child(_model)
		add_child(_model)
		_stand_in.visible = false
	all.free()
