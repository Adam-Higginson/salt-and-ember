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
## How far out the ring is drawn, raw and cooked, and how strongly. Far short of how far it
## carries: a hint, not a hoop across the bay.
const RING_RAW: float = 2.4
const RING_COOKED: float = 4.0
const RING_STRENGTH: float = 0.35
## How far above the water the ring stops, in metres: clear of the foam.
const SHY: float = 0.03
const RING_LOOK: Shader = preload("res://shaders/ground_ring.gdshader")
## Raw fish smells of the sea, and cooked fish of the fire.
const RAW_TINT: Color = Color("127684")
const COOKED_TINT: Color = Color("ff5a10")

## How far it carries, in metres.
var strength: float = RAW
var item: ItemInstance = null
## How long it has been out, in seconds.
var age: float = 0.0
## Lying on the ground, where a gull can get at it.
var lying: bool = false
## Whether the ring is drawn. Off for something meant to be found by looking.
var shows: bool = true
## Something's already eating it.
var claimed: bool = false

## Something that draws them on but is never eaten: they only follow it. [member left] is
## how much longer it will last, from 1 to 0.
var to_follow: bool = false
var left: float = 1.0

var _ring: MeshInstance3D = null
var _ring_look: ShaderMaterial = null
var _cove: FishingCove = null


## A model of [param what], big enough to see from a way off.
static func show_food(what: ItemInstance) -> Node3D:
	var model: Node3D = ItemModel.build(what)
	model.scale = Vector3.ONE * SHOWN
	return model


## Makes [param ring] a flat square with a brushed ring drawn on it, reaching
## [param half_size] metres each way, and returns its look to set up.
static func lay_ring(ring: MeshInstance3D, half_size: float) -> ShaderMaterial:
	var flat: PlaneMesh = PlaneMesh.new()
	flat.size = Vector2.ONE * half_size * 2.0
	ring.mesh = flat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = RING_LOOK
	look.set_shader_parameter(&"half_size", half_size)
	ring.material_override = look
	return look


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
	# In your hands, it is nobody else's from that moment.
	pickup.picked_up.connect(func(_item: ItemInstance) -> void:
		smell.remove_from_group(GROUP))
	return smell


## The food a nose at [param from] notices most: the strongest for how near it
## is, or null. [param nose] is how keen: 2 smells it from twice as far.
## [param pull] says how much each food draws it, 0 for not at all:
## [code]func(smell: Smell) -> float[/code]. See [Appetite].
static func best_for(tree: SceneTree, from: Vector3, nose: float = 1.0,
		pull: Callable = Callable()) -> Smell:
	var best: Smell = null
	var most: float = 0.0
	for node: Node in tree.get_nodes_in_group(GROUP):
		var smell: Smell = node as Smell
		if smell == null or smell.is_queued_for_deletion():
			continue
		var draw: float = 1.0
		if pull.is_valid():
			draw = pull.call(smell)
		var reaches: float = smell.strength * nose * draw - smell.flat_distance(from)
		if reaches > most:
			most = reaches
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
	_ring.top_level = true
	_ring_look = lay_ring(_ring, RING_COOKED + 1.5)
	_ring_look.set_shader_parameter(&"drape", true)
	_cove = get_tree().get_first_node_in_group(FishingCove.GROUP) as FishingCove
	_ring_look.set_shader_parameter(&"trail", 2.2)
	_ring_look.set_shader_parameter(&"ragged", 0.9)
	add_child(_ring)


# A faint ring drifts out, further when it's cooked, so you can see that cooking it made a
# difference.
func _process(delta: float) -> void:
	age += delta
	_ring.visible = shows
	if not shows:
		return
	var out: float = fposmod(age, 2.5) / 2.5
	# Over the food, so the ground never hides it: it's drawn where the ground is.
	_ring.global_position = global_position + Vector3.UP * 0.15
	if is_instance_valid(_cove):
		_ring_look.set_shader_parameter(&"dry_above", _cove.waterline(global_position) + SHY)
	var warmth: float = inverse_lerp(RAW, COOKED, strength)
	_ring_look.set_shader_parameter(&"radius", out * lerpf(RING_RAW, RING_COOKED, warmth))
	_ring_look.set_shader_parameter(&"width", lerpf(0.22, 0.42, out))
	_ring_look.set_shader_parameter(&"tint", RAW_TINT.lerp(COOKED_TINT, warmth))
	_ring_look.set_shader_parameter(&"strength", RING_STRENGTH * (1.0 - out) * minf(1.0, out * 6.0))
