class_name TestBeach
extends DuelArena
## The test beach (#873): a crab on Jo's crate, gulls, a fire, a barrel of fish
## a line to ride and a cove to fish, with no instructions. Open
## [code]scenes/prototype/islands/test_beach.tscn[/code] and press F6.
##
## Nobody scripts what beats the crab. Food smells ([Smell]), and the animals
## make up their own minds.

const HERRING: Item = preload("res://data/items/herring.tres")
## How near a gull lets you come creeping, walking and running, in metres, and
## how far its alarm carries.
const GULL_CREEP: float = 1.5
const GULL_WALK: float = 5.0
const GULL_RUN: float = 8.0
const GULL_ALARM: float = 16.0

@export var fish_barrel: Interactable3D
@export var sneaker: Sneaker
@export var crab: HungryCrab
## Where the gulls sit: a marker each.
@export var perches: Array[Marker3D] = []

var gulls: Array[ThiefGull] = []


func _ready() -> void:
	super()
	_give_hook()
	crab.sneaker = sneaker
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
	var near: float = GULL_WALK
	if sneaker.is_sneaking():
		near = GULL_CREEP
	elif player.is_sprinting():
		near = GULL_RUN
	for gull: ThiefGull in gulls:
		gull.flee_range = near
		var startled: bool = gull.is_perched() \
				and gull.global_position.distance_to(player.global_position) < near
		gull.step(delta, player.global_position, WindModel.shared)
		if startled:
			Sneaker.noise(get_tree(), gull.global_position, GULL_ALARM)


# Then back to the knife, once the hook has been drawn in hand (see [Grapple]).
func _give_hook() -> void:
	await get_tree().process_frame
	# One at a time: a model put away in the frame it was made is never drawn, and
	# the engine logs an error for each of its materials.
	for tool: HandTool in [Grapple.TOOL, NetFishing.TOOL] as Array[HandTool]:
		player.toolbar.add_tool(tool)
		for i: int in 3:
			await get_tree().process_frame
	player.toolbar.select(0)
