class_name LooseThing
extends RigidBody3D
## A heavy thing nothing holds down: haul it about by claw, let it roll off down the hill,
## float it in the sea. People get out of its way.

## A full barrel is more than you, and you can still drag it.
const WEIGHT: float = 30.0
## How hard a yank jerks it, and how fast hauling drags it along, in metres a second.
const YANK: float = 5.0
const HAULED: float = 7.0
const HAUL: float = 28.0
## A yank also lifts it, to get it over what it's standing against.
const LIFT: float = 2.0
## Going slower than this it startles nobody, in metres a second.
const STARTLES: float = 3.0
## How deep it floats, and how hard the water holds it up and slows it.
const DRAUGHT: float = 0.45
const BUOYANCY: float = 34.0
const WATER_DRAG: float = 2.5

var pull: ClawPull = null

var _was_going: Vector3 = Vector3.ZERO
var _afloat: bool = false


## Turns [param prop], a solid prop standing about, into a loose one in the same place.
static func from(prop: StaticBody3D, how_big: float) -> LooseThing:
	var loose: LooseThing = LooseThing.new()
	loose.name = String(prop.name) + "Loose"
	loose.collision_layer = prop.collision_layer
	loose.collision_mask = 1 | IslandPiece.SOLID_LAYER
	prop.add_sibling(loose)
	loose.global_transform = prop.global_transform.orthonormalized()
	var middle: Vector3 = Vector3.ZERO
	for child: Node in prop.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape != null:
			middle = shape.position
		child.reparent(loose)
	loose.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	loose.center_of_mass = middle
	loose.pull = ClawPull.on(loose, how_big)
	loose.pull.position = middle
	loose.pull.yanked.connect(loose._on_yanked)
	loose.pull.hauled.connect(loose._on_hauled)
	prop.queue_free()
	return loose


func _ready() -> void:
	add_to_group(Commotion.HEAVY)
	mass = WEIGHT
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	var skin: PhysicsMaterial = PhysicsMaterial.new()
	skin.friction = 0.7
	skin.bounce = 0.1
	physics_material_override = skin
	angular_damp = 0.6


func _physics_process(delta: float) -> void:
	_float(delta)
	if _was_going.length() >= STARTLES:
		for body: Node3D in get_colliding_bodies():
			if body is Crewmate:
				Commotion.struck(body as Crewmate, self)
	_was_going = linear_velocity
	if _was_going.length() >= STARTLES:
		Commotion.thrown(get_tree(), global_position, _was_going, self)


func _on_yanked(hand: Vector3) -> void:
	var way: Vector3 = pull.bitten().direction_to(hand)
	apply_impulse((way * YANK + Vector3.UP * LIFT) * mass, pull.bitten() - global_position)


func _on_hauled(hand: Vector3, _delta: float) -> void:
	var way: Vector3 = pull.bitten().direction_to(hand)
	if linear_velocity.dot(way) < HAULED:
		apply_force(way * HAUL * mass, pull.bitten() - global_position)


func _float(delta: float) -> void:
	var sea: Sea = get_tree().get_first_node_in_group(&"sea") as Sea
	if sea == null or global_position.y > 2.0:
		_afloat = false
		return
	var middle: Vector3 = to_global(center_of_mass)
	var under: float = FloatOnSea.surface_height(sea, middle) + DRAUGHT - middle.y
	if under <= 0.0:
		return
	if not _afloat:
		_afloat = true
		WaterSplash.make(get_parent(), middle, clampf(linear_velocity.length() * 0.2, 0.3, 1.2))
	apply_central_force(Vector3.UP * minf(under / DRAUGHT, 1.5) * BUOYANCY * 0.5 * mass)
	var slowed: float = exp(-WATER_DRAG * delta)
	linear_velocity *= slowed
	angular_velocity *= slowed
