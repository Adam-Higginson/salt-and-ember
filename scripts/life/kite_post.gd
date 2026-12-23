class_name KitePost
extends Node3D
## A post with a cleat, somewhere the wind gets at, to tie the kite to (#908). It stays up,
## to be seen from all over the island, until the twins are in bed. The flag
## [code]home_kite_post[/code] remembers which post has it.
##
## Children: [code]Reach[/code], the [Interactable3D], and [code]Tie[/code], where the
## string is made fast.

const TIED: StringName = &"home_kite_post"
const ASLEEP: StringName = &"home_twins_asleep"
const KITE: Item = preload("res://data/items/kite.tres")

## How high the kite flies from here, and how far downwind, in metres.
const HIGH: float = 9.0
const ALONG: float = 8.0

## Which post it is, from 1. No two the same.
@export_range(1, 20) var number: int = 1

var _kite: Kite = null

@onready var _reach: Interactable3D = $Reach
@onready var _tie: Marker3D = $Tie


func _ready() -> void:
	_reach.describe_use = func(who: Player3D) -> String:
		return "Tie the kite here" if can_tie(who) else ""
	_reach.describe_interact = func(who: Player3D) -> String:
		if not has_kite():
			return ""
		return "Your toolbar is full" if who.toolbar.is_full() else "Take the kite down"
	_reach.used.connect(func(who: Player3D) -> void: tie(who))
	_reach.interacted.connect(func(who: Player3D) -> void: take_down(who))
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_refresh)
	_refresh.call_deferred()


## Whether the kite is flying from here.
func has_kite() -> bool:
	return Game.dialogue.value(TIED) == number and not Game.dialogue.is_set(ASLEEP)


func can_tie(who: Player3D) -> bool:
	var held: ItemInstance = who.toolbar.top()
	return held != null and held.item.id == KITE.id and not Game.dialogue.is_set(TIED)


func tie(who: Player3D) -> bool:
	if not can_tie(who):
		return false
	who.toolbar.take_top()
	Game.dialogue.set_flag(TIED, number)
	return true


func take_down(who: Player3D) -> bool:
	if not has_kite() or not who.toolbar.add(ItemInstance.new(KITE)):
		return false
	Game.dialogue.clear(TIED)
	_refresh()
	return true


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag in [TIED, ASLEEP]:
		_refresh()


func _refresh() -> void:
	if has_kite() and _kite == null:
		_kite = Kite.new()
		_kite.anchor = _tie.global_position
		_kite.high = HIGH
		_kite.along = ALONG
		_kite.size = 2.2
		add_child(_kite)
		_kite.settle()
	elif not has_kite() and _kite != null:
		_kite.queue_free()
		_kite = null
