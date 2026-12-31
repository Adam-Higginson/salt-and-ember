extends Node3D
## Jo's counter in First Voyage: her own shelf, prices and hours. The things on it are real, so
## what you sold her stands there till you buy it back, for what she gave you.

signal changed

const Days = preload("res://scripts/first_voyage/home_shelf/voyage_days.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const COUNTER: PackedScene = preload("res://scenes/prototype/first_voyage/jo_counter.tscn")
const SHOP: StringName = &"voyage_store"
## There's only one of each of these, so once it's bought back she's as if she never had it.
const ONE_OFFS: Array[StringName] = [&"amber_bee", &"glass_float"]
const REACH: float = 2.3

var counter: ShopCounter
var _days: Days
var _notes: Notes
var _player: Player3D
var _was_open: bool = false


func setup(world: ReefWaters, notes: Notes, days: Days) -> void:
	_days = days
	_notes = notes
	_player = world.walk.player
	var store: Node3D = world.get_node(^"GeneralStore") as Node3D
	# The campaign's goods and prices belong to its evening.
	for node: Node in store.find_children("*", "Node3D", true, false):
		if node is ShopGood:
			(node as Node3D).hide()
	var stall: Node3D = COUNTER.instantiate() as Node3D
	store.add_child(stall)
	counter = stall.get_node(^"Counter") as ShopCounter
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func is_open() -> bool:
	return counter.is_open()


func prompt() -> String:
	if _player.global_position.distance_to(counter.global_position) > REACH:
		return ""
	return "See what Jo has" if _days.jo_is_in() else "Knock for Jo"


func use() -> void:
	if not _days.jo_is_in():
		_notes.tell("Shut. Jo opens in the morning.")
		return
	counter.visit(_player)


func _process(_delta: float) -> void:
	var open: bool = is_open()
	if _was_open and not open:
		changed.emit()
	_was_open = open


func _on_flag_changed(flag: StringName, value: int) -> void:
	if value <= 0:
		return
	for item: StringName in ONE_OFFS:
		if flag == Shop.sold_flag(SHOP, item):
			# After the sale has finished with them.
			_forget.call_deferred(item)


func _forget(item: StringName) -> void:
	Game.dialogue.clear(Shop.sold_flag(SHOP, item))
	Game.dialogue.clear(Shop.bought_flag(SHOP, item))
