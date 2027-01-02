class_name Shoal
extends MultiMeshInstance3D
## Herring in the shallows (#873), each going about by itself near the rest. Noise sends
## them off into the deep, and they drift back once it's quiet. Food in the water draws
## them in close. [NetFishing] scoops them up.

signal scattered

const LOOK: Shader = preload("res://shaders/fish.gdshader")
const CRUISE: float = 0.7
const DART: float = 4.2
## How fast they come home once they've calmed down, and how near counts as home, so
## nobody has to stand about waiting for them.
const HOMING: float = 2.4
const HOME_NEAR: float = 2.0
## How long a fright lasts, in seconds, and how far short of the open sea they go to be
## safe, in metres.
const FRIGHT: float = 6.0
const SAFE_SHORT: float = 10.0
## How long before another comes to take a caught one's place, in seconds.
const RESTOCK: float = 25.0
const LENGTH: float = 0.42
## Further than this from you, and too small to make out, they keep still, in metres.
const REST_FROM: float = 75.0
## How deep they swim, and the least water they'll come into, in metres.
const SWIM_DEPTH: float = 0.24
const LEAST: float = 0.34
## How close they crowd round food, in metres.
const CROWD: float = 0.55
## How far past a net's ring a fish may really be and still be taken, in metres. A low
## camera sees far fish against the ring, and the net doesn't reach that far.
const SEEN_REACH: float = 1.0

@export var cove: FishingCove
@export var player: Player3D
## Where they spend their time, across and out from the shoreline, and how far they roam.
@export var home: Vector2 = Vector2(-3.0, 10.0)
@export var roam: Vector2 = Vector2(5.0, 1.8)
@export var count: int = 16
@export var appetite: Appetite
@export var seed_value: int = 7
## How much light of their own they have, to be made out through the water.
@export_range(0.0, 1.0) var glow: float = 0.7

var _at: PackedVector3Array = []
var _going: PackedVector3Array = []
# Each fish's own place in the shoal, how long it's frightened for, and what of.
var _places: PackedVector3Array = []
var _fright: PackedFloat32Array = []
var _from: PackedVector3Array = []
# How long until each one caught is replaced. 0 for a fish that's there.
var _missing: PackedFloat32Array = []
# Caught by a net that is still coming down: they stay where they are until it lands.
var _held: Array[int] = []
var _time: float = 0.0
var _meal: Smell = null
var _meal_time: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group(Sneaker.EARS)
	custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 40, 400))
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"glow", glow)
	material_override = look
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = FishShoal.fish_mesh()
	many.use_custom_data = true
	many.instance_count = count
	multimesh = many
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	for i: int in count:
		_places.append(Vector3(random.randf_range(-1.3, 1.3), random.randf_range(-0.1, 0.05),
				random.randf_range(-1.0, 1.0)))
		_at.append(cove.keep_in(_centre() + _places[i], LEAST))
		_going.append(Vector3.RIGHT * CRUISE)
		_fright.append(0.0)
		_from.append(Vector3.ZERO)
		_missing.append(0.0)
	_draw()


func _physics_process(delta: float) -> void:
	_time += delta
	if _is_far_off():
		# Another still comes to take a caught one's place.
		for i: int in count:
			_missing[i] = maxf(_missing[i] - delta, 0.01) if _missing[i] > 0.0 else 0.0
		return
	_feed(delta)
	var centre: Vector3 = _centre()
	for i: int in count:
		if i in _held:
			continue
		if _missing[i] > 0.0:
			_missing[i] -= delta
			if _missing[i] <= 0.0:
				_at[i] = cove.to_global(Vector3(home.x, 0.0, cove.reach - SAFE_SHORT))
			continue
		_swim(i, centre, delta)
	_draw()


# Nobody is near enough to fish here, or to make out a herring under the water.
func _is_far_off() -> bool:
	if not _held.is_empty() or player == null:
		return false
	var where: Vector3 = cove.to_global(Vector3(home.x, 0.0, home.y))
	if player.global_position.distance_to(where) < REST_FROM:
		return false
	# Whether any of the water they roam is in the picture, and how big one fish is there.
	var across: float = 2.0 * (roam.length() + 2.0)
	return InSight.share(self, where, across) * LENGTH / across < InSight.TINY


## Anything loud enough to reach a fish sends it off.
func hear(where: Vector3, metres: float) -> void:
	var any: bool = false
	for i: int in count:
		if _missing[i] <= 0.0 and _flat(_at[i] - where).length() < metres:
			any = any or _fright[i] <= 0.0
			_fright[i] = FRIGHT
			_from[i] = where
	if any:
		scattered.emit()


## How many are there to be caught now.
func size() -> int:
	return Array(_missing).filter(func(left: float) -> bool: return left <= 0.0).size()


## How many are within [param radius] of [param where].
func near(where: Vector3, radius: float) -> int:
	return _within(where, radius).size()


## The fish that show inside the ring of [param radius] at [param ring] to someone
## looking from [param eye]. They swim below the ring, so it is where each one is
## seen against it that counts, not where it is under it.
func seen_in(eye: Vector3, ring: Vector3, radius: float) -> Array[int]:
	var found: Array[int] = []
	for i: int in count:
		if _missing[i] > 0.0 or _flat(_at[i] - ring).length() > radius + SEEN_REACH:
			continue
		var seen: Vector3 = _at[i]
		if eye.y > ring.y and eye.y > _at[i].y:
			seen = eye.lerp(_at[i], (eye.y - ring.y) / (eye.y - _at[i].y))
		if _flat(seen - ring).length() <= radius:
			found.append(i)
	return found


## Lights up [param fish], and no others.
func light(fish: Array[int]) -> void:
	for i: int in count:
		multimesh.set_instance_custom_data(i, Color(1.0 if i in fish else 0.0, 0.0, 0.0))


## Stops [param fish] where they are, to be taken by [method land].
func hold(fish: Array[int]) -> void:
	_held = fish.duplicate()
	light(_held)


## Takes the fish held by [method hold] and says how many.
func land() -> int:
	var got: int = _held.size()
	for i: int in _held:
		_missing[i] = RESTOCK
	_held.clear()
	light(_held)
	_draw()
	return got


## Whether they're at some food.
func is_feeding() -> bool:
	return is_instance_valid(_meal)


## The middle of the ones that are there.
func middle() -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for i: int in count:
		if _missing[i] <= 0.0:
			sum += _at[i]
	return sum / maxf(1.0, size())


func _within(where: Vector3, radius: float) -> Array[int]:
	var found: Array[int] = []
	for i: int in count:
		if _missing[i] <= 0.0 and _flat(_at[i] - where).length() <= radius:
			found.append(i)
	return found


func _feed(delta: float) -> void:
	if appetite == null:
		return
	if not is_instance_valid(_meal) or not _meal.is_in_group(Smell.GROUP):
		_meal_time = 0.0
		_meal = appetite.best(get_tree(), middle(), player.global_position,
				func(smell: Smell) -> bool:
					return smell.lying and cove.depth(smell.global_position) > LEAST)
		return
	if near(_meal.global_position, CROWD * 2.0) == 0:
		return
	_meal_time += delta
	if _meal_time > appetite.seconds_for(_meal.item.item):
		_meal.take()


# Where the shoal means to be: wandering a slow figure of eight, or round some food.
func _centre() -> Vector3:
	return cove.to_global(Vector3(home.x + sin(_time * 0.14) * roam.x, 0.0,
			home.y + sin(_time * 0.28) * roam.y))


func _swim(i: int, centre: Vector3, delta: float) -> void:
	var goal: Vector3 = centre + _places[i]
	var pace: float = CRUISE
	if _fright[i] > 0.0:
		_fright[i] -= delta
		pace = DART if _fright[i] > FRIGHT - 1.6 else CRUISE
		var away: Vector3 = _flat(_at[i] - _from[i]).normalized()
		goal = cove.to_local(_at[i] + away * 5.0)
		goal.z = maxf(goal.z, cove.reach - SAFE_SHORT + _places[i].z)
		goal = cove.to_global(goal)
	elif is_feeding():
		var turn: float = _time * (0.9 + 0.2 * _places[i].z) + TAU * i / count
		goal = _meal.global_position \
				+ Vector3(cos(turn), 0.0, sin(turn)) * CROWD * (0.6 + absf(_places[i].x) * 0.5)
		pace = CRUISE * 1.8
	var to: Vector3 = _flat(goal - _at[i])
	if _fright[i] <= 0.0 and to.length() > HOME_NEAR:
		pace = HOMING
	var wanted: Vector3 = to.limit_length(1.0) * pace
	_going[i] = _going[i].lerp(wanted, 1.0 - exp(-(9.0 if pace == DART else 2.5) * delta))
	var next: Vector3 = cove.keep_in(_at[i] + _going[i] * delta, LEAST)
	next.y = cove.surface(next).y - minf(SWIM_DEPTH - _places[i].y, cove.depth(next) - 0.08)
	_at[i] = next


func _draw() -> void:
	for i: int in count:
		if _missing[i] > 0.0:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001),
					_at[i]))
			continue
		var way: Vector3 = _flat(_going[i])
		if way.length() < 0.02:
			way = Vector3.RIGHT
		multimesh.set_instance_transform(i,
				Transform3D(Basis.looking_at(way).scaled(Vector3.ONE * LENGTH), _at[i]))


static func _flat(way: Vector3) -> Vector3:
	return way.slide(Vector3.UP)
