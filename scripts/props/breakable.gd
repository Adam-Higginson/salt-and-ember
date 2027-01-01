@tool
class_name Breakable
extends StaticBody3D
## A pot, barrel or crate that a cut smashes (#1209). What's inside drops where it stood,
## so you can always reach it, and the pieces fly apart as loose bodies.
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
const COINS: PackedScene = preload("res://scenes/props/home/loose_coins.tscn")
## How far the crash carries to creatures' ears, in metres.
const NOISE: float = 14.0
## How far above or below your feet a cut still catches one.
const LEVEL: float = 1.25
## The shortest freeze as it breaks, in ticks: a cut that holds longer keeps its own.
const HOLD_TICKS: int = 4
## How long after the smash the contents pop up, in seconds.
const POP_AFTER: float = 0.16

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
	for node: Node in player.get_tree().get_nodes_in_group(GROUP):
		var prop: Breakable = node as Breakable
		if prop == null or prop.is_broken \
				or absf(prop.global_position.y - from.y) > LEVEL \
				or not Duellist.in_reach(from, player.facing, prop.global_position,
				cut.reach + prop.radius, cut.arc_degrees):
			continue
		count += 1 if prop.smash(from) else 0
	if count > 0:
		var stop: HitStop = player.get_node_or_null(^"HitStop") as HitStop
		if stop != null:
			stop.freeze(maxi(HOLD_TICKS, cut.hitstop_ticks))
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
		_spill()
	broke.emit()
	return true


## Back in its place, empty.
func mend() -> void:
	_broken = false
	_refresh()


## For a save (see [Kept]).
func to_dict() -> Dictionary:
	return {"broken": _broken, "emptied": _emptied} if _emptied else {}


func restore(data: Dictionary) -> void:
	_broken = data.get("broken", false) == true
	_emptied = data.get("emptied", false) == true
	_refresh()
	if _emptied:
		_put_out_glass()


# A loose item is saved as soon as it's lying there, so it's put out at once: a save in
# between would lose it. The pop is only how it looks.
func _spill() -> void:
	var inside: bool = false
	if item != null:
		for index: int in how_many:
			_pop(Pickup3D.spawn(get_parent(), global_position + _place(index),
					ItemInstance.new(item)))
		inside = true
	if _put_out_glass():
		_pop(_glass)
		inside = true
	if inside:
		BreakSounds.reveal(get_tree(), global_position)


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
	_glass.global_position = global_position
	return true


func _place(index: int) -> Vector3:
	if how_many == 1 and tideglass == 0:
		return Vector3.ZERO
	return Vector3.RIGHT.rotated(Vector3.UP, TAU * index / how_many + 0.6) * 0.3


func _pop(thing: Node3D) -> void:
	thing.scale = Vector3.ONE * 0.05
	var grow: Tween = thing.create_tween()
	grow.tween_interval(POP_AFTER)
	grow.tween_property(thing, ^"scale", Vector3.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
