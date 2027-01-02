class_name ThrownFood
extends RigidBody3D
## Food that's been thrown or dropped (#873). The physics engine moves it: it
## flies, tumbles, bounces off rocks and shells, slides and comes to rest
## however it fell. Then it lies there and smells, for anyone to pick up. If it
## comes down on a fire, it cooks.

## What each weight and landing does (#1142).
const FEEL: ThrowFeel = preload("res://data/throwing.tres")
## The longest side of its solid shape, in metres, so a big thing let go beside a wall
## doesn't start inside it, and the widest its arc is swept.
const MOST_SIDE: float = 0.7
const MOST_RADIUS: float = 0.2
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
		food.angular_velocity = food.global_basis \
				* (Vector3(-FEEL.tumble, 0.6, 0.9) * FEEL.heft(what.item).spin)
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
## first touches anything. [param drag] is what the air does to it, and [param radius]
## how big it is (see [method radius_of]).
static func path(world: World3D, from: Vector3, at_speed: Vector3,
		ignore: Array[RID] = [], drag: float = 0.0, radius: float = 0.0) -> PackedVector3Array:
	var step: float = 1.0 / Engine.physics_ticks_per_second
	var points: PackedVector3Array = PackedVector3Array([from])
	var at: Vector3 = from
	var speed: Vector3 = at_speed
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = maxf(radius, 0.01)
	var sweep: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	sweep.shape = ball
	sweep.collision_mask = MASK
	sweep.exclude = ignore
	for i: int in int(LOOK_AHEAD / step):
		speed += Vector3.DOWN * gravity() * step
		speed *= maxf(0.0, 1.0 - drag * step)
		var next: Vector3 = at + speed * step
		var part: float = 1.0
		if radius > 0.0:
			sweep.transform = Transform3D(Basis.IDENTITY, at)
			sweep.motion = next - at
			var cast: PackedFloat32Array = world.direct_space_state.cast_motion(sweep)
			if not cast.is_empty():
				part = cast[1]
		else:
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					at, next, MASK, ignore)
			var hit: Dictionary = world.direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				var touched: Vector3 = hit["position"]
				part = at.distance_to(touched) / maxf(at.distance_to(next), 0.0001)
		if part < 1.0:
			points.append(at.lerp(next, part))
			break
		points.append(next)
		at = next
	return points


## How far along the flat something thrown at [param pace] and [param angle] has gone by
## the time it has come down [param drop] metres, in open air.
static func reach_of(pace: float, angle: float, drop: float, drag: float) -> float:
	var step: float = 1.0 / Engine.physics_ticks_per_second
	var along: float = 0.0
	var high: float = 0.0
	var speed: Vector2 = Vector2(cos(angle), sin(angle)) * pace
	for i: int in int(LOOK_AHEAD / step):
		speed.y -= gravity() * step
		speed *= maxf(0.0, 1.0 - drag * step)
		along += speed.x * step
		high += speed.y * step
		if speed.y < 0.0 and high <= -drop:
			break
	return along


## The radius [param what] is swept at, in metres. [param parent] has to be in the tree: it
## keeps a hidden model of each kind of thing to measure, since the renderer complains
## about one that's freed as soon as it's made.
static func radius_of(parent: Node3D, what: ItemInstance) -> float:
	var named: String = "Measured_%s" % what.item.id
	var model: Node3D = parent.get_node_or_null(named) as Node3D
	if model == null:
		model = Smell.show_food(what)
		model.name = named
		parent.add_child(model)
	model.show()
	var size: Vector3 = _solid_size(bounds(model))
	model.hide()
	return minf((size.x + size.y + size.z) / 6.0, MOST_RADIUS)


static func _solid_size(box: AABB) -> Vector3:
	return box.size.clamp(Vector3.ONE * 0.06, Vector3.ONE * MOST_SIDE)


## Whether it has come to rest.
func is_lying() -> bool:
	return _model == null


func _ready() -> void:
	var how: ThrowLanding = FEEL.landing(item.item)
	mass = FEEL.heft(item.item).mass
	collision_layer = Coconut.LAYER
	collision_mask = MASK
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	# Nothing slows it but the air and what it hits.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = FEEL.drag(item.item)
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	var skin: PhysicsMaterial = PhysicsMaterial.new()
	skin.bounce = how.bounce
	skin.friction = how.grip
	physics_material_override = skin
	_model = Smell.show_food(item)
	add_child(_model)
	var box: AABB = bounds(_model)
	_model.position = -box.get_center()
	var shape: CollisionShape3D = CollisionShape3D.new()
	if how.rolls:
		var ball: SphereShape3D = SphereShape3D.new()
		var size: Vector3 = _solid_size(box)
		ball.radius = (size.x + size.y + size.z) / 6.0
		shape.shape = ball
	else:
		var solid: BoxShape3D = BoxShape3D.new()
		solid.size = _solid_size(box)
		shape.shape = solid
	add_child(shape)
	var player: PhysicsBody3D = get_tree().get_first_node_in_group(Player3D.GROUP) \
			as PhysicsBody3D
	if player != null:
		add_collision_exception_with(player)


func _physics_process(delta: float) -> void:
	var touching: bool = get_contact_count() > 0
	var how: ThrowLanding = FEEL.landing(item.item)
	linear_damp = how.soak if touching else FEEL.drag(item.item)
	angular_damp = how.soak_turn if touching else 0.0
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


## The box round everything seen in [param root], in its parent's space.
static func bounds(root: Node3D) -> AABB:
	var box: AABB = AABB()
	var home: Transform3D = root.get_parent_node_3d().global_transform.affine_inverse()
	for node: Node in root.find_children("*", "VisualInstance3D", true, false):
		var seen: VisualInstance3D = node as VisualInstance3D
		if not seen.is_visible_in_tree():
			continue
		var part: AABB = home * seen.global_transform * seen.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box
