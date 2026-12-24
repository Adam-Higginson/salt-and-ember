class_name DuelArena
extends Node3D
## The greybox duel arena: a patch of island with a landing, two crabs
## and nothing else, for trying duels until an island can be sailed to
## (#67). Open [code]scenes/prototype/islands/duel_arena.tscn[/code] and
## press F6.
##
## It hands the player what they'd have brought ashore: a frying pan to parry
## with, some food, a flask of hot chocolate (it fills every heart) and a
## jar of two-star crab (it gives two back).

const NightFlask = preload("res://scripts/night/night_flask.gd")
const JAR: Item = preload("res://data/items/jar.tres")
const CRAB: Item = preload("res://data/items/pan_seared_crab.tres")

## The player duelling here. Set in the scene.
@export var player: Player3D
## What the player carries at the start, besides their tools.
@export var start_items: Array[Item] = []


func _ready() -> void:
	for item: Item in start_items:
		player.toolbar.add(ItemInstance.new(item))
	player.toolbar.add(NightFlask.full())
	var jar: ItemInstance = ItemInstance.new(JAR)
	jar.contents.add_item(ItemInstance.new(CRAB, 2))
	player.toolbar.add(jar)
	# Picking things up selects them: go back to the knife in the first slot.
	player.toolbar.select(0)
