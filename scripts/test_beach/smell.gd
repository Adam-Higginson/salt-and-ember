class_name Smell
extends Node3D
## What a piece of food smells of, to anything with a nose (#873). It only says
## how far it carries: each animal decides for itself what to do about it.
##
## A child of the food, wherever that is (on the sand, over a fire, sliding
## down a line), so it goes where the food goes.

## Emitted when something eats or steals it. Whatever holds the food lets go.
signal taken

const GROUP: StringName = &"smell"
## How far food carries, in metres. Cooking makes it carry much further.
const RAW: float = 9.0
const COOKED: float = 24.0
const GRILLED: StringName = &"grilled_herring"

## Food is drawn this much bigger here, to be seen across a beach.
const SHOWN: float = 2.0

## How far it carries, in metres.
var strength: float = RAW
var item: ItemInstance = null
## How long it has been out, in seconds.
var age: float = 0.0
## Lying on the ground, where a gull can get at it.
var lying: bool = false
## Something's already eating it.
var claimed: bool = false

var _ring: MeshInstance3D = null


## A model of [param what], big enough to see from a way off.
static func show_food(what: ItemInstance) -> Node3D:
	var model: Node3D = ItemModel.build(what)
	model.scale = Vector3.ONE * SHOWN
	return model


## Gives [param food], showing [param what], its smell.
static func on(food: Node3D, what: ItemInstance) -> Smell:
	var smell: Smell = Smell.new()
	smell.item = what
	smell.strength = COOKED if what.item.id == GRILLED else RAW
	food.add_child(smell)
	return smell


## Lays [param what] on the ground, smelling, for anyone to pick up.
static func lay(parent: Node, at: Vector3, what: ItemInstance) -> Smell:
	var pickup: Pickup3D = Pickup3D.spawn(parent, at, what)
	pickup.scale = Vector3.ONE * SHOWN
	var smell: Smell = on(pickup, what)
	smell.lying = true
	smell.taken.connect(pickup.queue_free)
	return smell


## The food a nose at [param from] notices most: the strongest for how near it
## is, or null. [param nose] is how keen: 2 smells it from twice as far.
static func best_for(tree: SceneTree, from: Vector3, nose: float = 1.0,
		wants: Callable = Callable()) -> Smell:
	var best: Smell = null
	var most: float = 0.0
	for node: Node in tree.get_nodes_in_group(GROUP):
		var smell: Smell = node as Smell
		if smell == null or smell.is_queued_for_deletion() \
				or (wants.is_valid() and not wants.call(smell)):
			continue
		var left: float = smell.strength * nose - smell.flat_distance(from)
		if left > most:
			most = left
			best = smell
	return best


## A smell drifts down as well as along, so height doesn't count.
func flat_distance(from: Vector3) -> float:
	return (global_position - from).slide(Vector3.UP).length()


## Eats or steals it, and says what it was.
func take() -> ItemInstance:
	remove_from_group(GROUP)
	taken.emit()
	return item


func _ready() -> void:
	add_to_group(GROUP)
	_ring = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.985
	ring.outer_radius = 1.0
	ring.rings = 48
	ring.ring_segments = 4
	_ring.mesh = ring
	_ring.top_level = true
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(1.0, 0.85, 0.5, 0.0)
	_ring.material_override = look
	add_child(_ring)


# A faint ring drifts out as far as it carries, so you can see that cooking it
# made a difference.
func _process(delta: float) -> void:
	age += delta
	var out: float = fposmod(age, 2.5) / 2.5
	_ring.global_position = Vector3(global_position.x, 0.06, global_position.z)
	_ring.scale = Vector3.ONE * maxf(0.05, out * strength)
	(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - out)
