class_name ThrownFood
extends RigidBody3D
## Food that's been thrown or dropped (#873). The physics engine moves it: it
## flies, tumbles, bounces off rocks and shells, slides and comes to rest
## however it fell. Then it lies there and smells, for anyone to pick up. If it
## comes down on a fire, it cooks.

## A herring's weight, in kilograms.
const WEIGHT: float = 0.3
## Wet fish on sand: it hardly bounces, and soon stops sliding.
const BOUNCE: float = 0.15
const GRIP: float = 0.8
## How much a limp fish and soft sand soak up while they touch: how fast it
## stops sliding and turning.
const SOAK: float = 4.0
const SOAK_TURN: float = 9.0
## End over end, in radians a second.
const TUMBLE: float = 7.0
const MASK: int = 1 | IslandPiece.SOLID_LAYER | Coconut.LAYER
## How still it must be, for how long, to count as lying there.
const STILL_SPEED: float = 0.12
const STILL_TURN: float = 0.4
const STILL_SECONDS: float = 0.25
const LONGEST: float = 8.0
## How high over a fire it's caught by the flames, in metres.
const FLAMES: float = 0.7
## How far ahead [method path] looks, in seconds.
const LOOK_AHEAD: float = 4.0
## How far under the sea it's gone for good, in metres: in open water, and in sheltered.
const SUNK: float = 0.1
const SUNK_IN_SHALLOWS: float = 0.4
## How far the splash of landing in water can be heard, in metres.
const PLOP: float = 1.5
## Only food going at least this fast startles anybody, in metres a second.
const STARTLES: float = 2.5

var item: ItemInstance = null

var _age: float = 0.0
var _still: float = 0.0
var _model: Node3D = null
## How fast it was going last tick: a contact has already slowed it.
var _was_going: Vector3 = Vector3.ZERO


static func throw(parent: Node, from: Vector3, at_speed: Vector3, what: ItemInstance) -> ThrownFood:
	var food: ThrownFood = ThrownFood.new()
	food.item = what
	parent.add_child(food)
	food.global_position = from
	food.linear_velocity = at_speed
	var along: Vector3 = at_speed.slide(Vector3.UP)
	if along.length() > 0.1:
		food.look_at(from + along)
		food.angular_velocity = food.global_basis * Vector3(-TUMBLE, 0.6, 0.9)
	food.reset_physics_interpolation()
	return food


static func gravity() -> float:
	return ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


## The speed that carries something from [param from] to [param to], thrown up
## at [param angle] radians.
static func speed_to(from: Vector3, to: Vector3, angle: float) -> Vector3:
	var flat: Vector3 = (to - from).slide(Vector3.UP)
	var far: float = flat.length()
	var climb: float = maxf(0.01, far * tan(angle) - (to.y - from.y))
	var pace: float = far / cos(angle) * sqrt(gravity() / (2.0 * climb))
	return flat.normalized() * pace * cos(angle) + Vector3.UP * pace * sin(angle)


## Where something thrown will go, a point for each physics tick, until it
## first touches anything.
static func path(world: World3D, from: Vector3, at_speed: Vector3,
		ignore: Array[RID] = []) -> PackedVector3Array:
	var step: float = 1.0 / Engine.physics_ticks_per_second
	var points: PackedVector3Array = PackedVector3Array([from])
	var at: Vector3 = from
	var speed: Vector3 = at_speed
	for i: int in int(LOOK_AHEAD / step):
		speed += Vector3.DOWN * gravity() * step
		var next: Vector3 = at + speed * step
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				at, next, MASK, ignore)
		var hit: Dictionary = world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var touched: Vector3 = hit["position"]
			points.append(touched)
			break
		points.append(next)
		at = next
	return points


## Whether it has come to rest.
func is_lying() -> bool:
	return _model == null


func _ready() -> void:
	mass = WEIGHT
	collision_layer = Coconut.LAYER
	collision_mask = MASK
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	# Nothing slows it but what it hits.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	var skin: PhysicsMaterial = PhysicsMaterial.new()
	skin.bounce = BOUNCE
	skin.friction = GRIP
	physics_material_override = skin
	_model = Smell.show_food(item)
	add_child(_model)
	var box: AABB = _bounds(_model)
	_model.position = -box.get_center()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = box.size.max(Vector3.ONE * 0.06)
	shape.shape = solid
	add_child(shape)
	var player: PhysicsBody3D = get_tree().get_first_node_in_group(Player3D.GROUP) \
			as PhysicsBody3D
	if player != null:
		add_collision_exception_with(player)


func _physics_process(delta: float) -> void:
	var touching: bool = get_contact_count() > 0
	linear_damp = SOAK if touching else 0.0
	angular_damp = SOAK_TURN if touching else 0.0
	if is_lying():
		return
	_age += delta
	_startle()
	var fire: CookFire = CookFire.near(get_tree(), global_position)
	if fire != null and global_position.y < fire.global_position.y + FLAMES \
			and fire.lay(item):
		queue_free()
		return
	var cove: FishingCove = FishingCove.at(get_tree(), global_position)
	if cove != null and cove.is_under(global_position):
		_float(cove)
		return
	var sea: Sea = get_tree().get_first_node_in_group(&"sea") as Sea
	if sea != null and _is_taken_by(sea):
		# The sea takes it.
		WaterSplash.make(get_parent(), Vector3(global_position.x, 0.0, global_position.z), 0.6)
		queue_free()
		return
	if global_position.y < -5.0:
		# Off the edge of the beach: washed back up.
		Smell.lay(get_parent(), Vector3(global_position.x, 0.0, global_position.z), item)
		queue_free()
		return
	var moving: bool = linear_velocity.length() > STILL_SPEED \
			or angular_velocity.length() > STILL_TURN
	_still = 0.0 if moving and not sleeping else _still + delta
	if _still >= STILL_SECONDS or _age > LONGEST:
		_lie()


# People duck it as it comes, and start if it hits them (#949).
func _startle() -> void:
	if _was_going.length() >= STARTLES:
		for body: Node3D in get_colliding_bodies():
			if body is Crewmate:
				Commotion.struck(body as Crewmate, self)
	_was_going = linear_velocity
	if _was_going.length() >= STARTLES:
		Commotion.thrown(get_tree(), global_position, _was_going, self)


# Where the water's sheltered it can lie in the shallows and still be found.
func _is_taken_by(sea: Sea) -> bool:
	var still: float = sea.calm_at(Vector2(global_position.x, global_position.z))
	var under: float = FloatOnSea.surface_height(sea, global_position) - global_position.y
	return under > lerpf(SUNK, SUNK_IN_SHALLOWS, still)


# In the water it floats where it landed, for the fish, and the gulls.
func _float(cove: FishingCove) -> void:
	freeze = true
	global_position = cove.surface(global_position)
	_model.rotation = Vector3(0, _model.rotation.y, 0)
	Sneaker.noise(get_tree(), global_position, PLOP)
	WaterSplash.make(get_parent(), global_position, 0.5)
	_lie()


# It stays just as it fell, and can be picked up. It's still a solid thing: take
# away what it's resting on and it falls.
func _lie() -> void:
	var smell: Smell = Smell.lay(self, global_position, item)
	var pickup: Pickup3D = smell.get_parent() as Pickup3D
	pickup.transform = _model.transform
	# Reached for from above, whichever way up it is.
	var reach: Node3D = pickup.get_node("Interactable") as Node3D
	reach.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * Smell.SHOWN),
			global_position)
	_model.queue_free()
	_model = null
	pickup.tree_exiting.connect(queue_free)
	# Nobody kicks it about on the way to eating it or picking it up.
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP):
		if node is PhysicsBody3D:
			add_collision_exception_with(node)


func _bounds(root: Node3D) -> AABB:
	var box: AABB = AABB()
	var home: Transform3D = root.get_parent_node_3d().global_transform.affine_inverse()
	for node: Node in root.find_children("*", "VisualInstance3D", true, false):
		var seen: VisualInstance3D = node as VisualInstance3D
		if not seen.is_visible_in_tree():
			continue
		var part: AABB = home * seen.global_transform * seen.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box
