class_name TestBeach
extends DuelArena
## The test beach (#873): a crab on Jo's crate, gulls, a fire, a barrel of fish
## and a line to ride, with no instructions. Open
## [code]scenes/prototype/islands/test_beach.tscn[/code] and press F6.
##
## Nobody scripts what beats the crab. Food smells ([Smell]), and the animals
## make up their own minds.

const HERRING: Item = preload("res://data/items/herring.tres")

@export var fish_barrel: Interactable3D
## Where the gulls sit: a marker each.
@export var perches: Array[Marker3D] = []

var gulls: Array[ThiefGull] = []


func _ready() -> void:
	super()
	fish_barrel.describe_interact = func(who: Player3D) -> String:
		return "" if who.toolbar.is_full() else "Take a Herring"
	fish_barrel.interacted.connect(func(who: Player3D) -> void:
		who.toolbar.add(ItemInstance.new(HERRING)))
	for i: int in perches.size():
		var gull: ThiefGull = ThiefGull.new()
		gull.seed_value = 40 + i
		add_child(gull)
		gull.sit_on(GullPerch.make(GullPerch.Kind.JETTY, null, perches[i].global_position),
				player.global_position)
		gulls.append(gull)


func _physics_process(delta: float) -> void:
	for gull: ThiefGull in gulls:
		gull.step(delta, player.global_position, WindModel.shared)
