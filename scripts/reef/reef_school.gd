class_name ReefSchool
extends MultiMeshInstance3D
## One shoal on the reef (#1143), simulated here and drawn as a single [MultiMesh].
##
## To stay cheap, only a slice of the fish is moved each frame; the shader coasts the rest
## along their heading, so they still glide. Each fish has a place in the shoal and looks only
## at the two fish with places either side of its own: that is enough to follow, line up and
## keep apart, and to turn as one body.

## The shoal has taken you as one of its own, and has let you go again.
signal joined
signal parted
## They have begun to show the way, and have got there.
signal beckoned
signal arrived
## Something sent them off.
signal scattered

const LOOK: Shader = preload("res://shaders/reef/reef_fish.gdshader")
## Past this from the camera they neither move nor show, in metres.
const SEEN: float = 60.0
## The most slices a shoal is moved in: the shader's array.
const MOST_SLICES: int = 24
## Roughly the most fish one shoal moves in a frame.
const A_FRAME: float = 34.0
## The most a fish is moved on at once, in seconds.
const LONGEST_STEP: float = 0.4
## The surface is this far above the highest a fish goes, in metres.
const UNDER_SURFACE: float = 0.18
## The swimmer is going hard above this speed, in metres a second.
const HARD: float = 2.4
## How long a fright lasts, in seconds.
const FRIGHT: float = 2.6
## How long still before they come to look, in seconds.
const CURIOUS_AFTER: float = 2.5
## Swimming among them this slow, this long, makes friends.
const FRIEND_SPEED: float = 2.3
const FRIEND_AFTER: float = 1.2
const FRIEND_FOR: float = 28.0
const FRIEND_REST: float = 12.0
## How long a calm follower takes to be trusted, and each stage of the way, in metres.
const TRUST_AFTER: float = 3.0
const STAGE: float = 6.0
const FOLLOWS_WITHIN: float = 7.0
## How long the line is that they draw themselves out into to show the way, in metres.
const LINE: float = 4.5
## A patient shoal stays this far in front of whoever follows, in metres.
const KEEPS_AHEAD: float = 4.0
## And this far below them, so they stay in view, dipping over the last two stages, in metres.
const LEADS_BELOW: float = 0.3
## How far they'll come to food on the water, in metres.
const SMELLS: float = 11.0

enum Errand { HOME, LEADING, THERE, BACK }

var plan: ReefSchoolPlan
var watcher: ReefWatcher
## Where food floats now.
var food: PackedVector3Array = PackedVector3Array()
## Whether it moves itself each frame. A test calls [method tick] instead.
var runs_itself: bool = true
## Whether they're swimming with you, and whether they're showing you the way.
var is_friends: bool = false
var errand: Errand = Errand.HOME
## The middle the shoal is making for.
var centre: Vector3 = Vector3.ZERO

var _at: PackedVector3Array = PackedVector3Array()
var _way: PackedVector3Array = PackedVector3Array()
var _pace: PackedFloat32Array = PackedFloat32Array()
var _places: PackedVector3Array = PackedVector3Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _fright: PackedFloat32Array = PackedFloat32Array()
var _from: PackedVector3Array = PackedVector3Array()
# When each slice was last moved, on this shoal's clock.
var _moved: PackedFloat32Array = PackedFloat32Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _slices: int = 1
var _slice: int = 0
var _clock: float = 0.0
var _look: ShaderMaterial
# The bed under where they can go, a metre apart, highest corner of each square.
var _floor: PackedFloat32Array = PackedFloat32Array()
var _floor_from: Vector2 = Vector2.ZERO
var _floor_side: int = 0
var _length: float = 0.25
var _along: int = 0
var _near_friend: float = 0.0
var _friend_time: float = 0.0
var _friend_rest: float = 0.0
var _swirl: float = 0.0
var _spin: float = 0.7
var _last_heading: Vector3 = Vector3.FORWARD
var _trust: float = 0.0
# What each fish adds to its own pace to keep up while they lead a quick swimmer.
var _hurry: float = 0.0
var _left_behind: float = 0.0
var _stage: Vector3 = Vector3.ZERO
var _onward: Vector3 = Vector3.FORWARD
var _meal: Vector3 = Vector3.INF
var _fed: float = 0.0


func _ready() -> void:
	if plan == null:
		plan = ReefSchoolPlan.new()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(Sneaker.EARS)
	var mesh: Mesh = mesh_of(plan.species)
	_length = maxf(mesh.get_aabb().size.z, 0.05) * plan.size
	_look = ShaderMaterial.new()
	_look.shader = LOOK
	_look.set_shader_parameter(&"body_length", _length / plan.size)
	_look.set_shader_parameter(&"model_scale", plan.size)
	_look.set_shader_parameter(&"wag", plan.wag)
	_look.set_shader_parameter(&"waves", plan.waves)
	_look.set_shader_parameter(&"beat_rest", plan.beat.x)
	_look.set_shader_parameter(&"beat_speed", plan.beat.y)
	_look.set_shader_parameter(&"glow", plan.glow)
	material_override = _look
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = plan.count
	multimesh = many
	_lay_floor()
	_stock()


func _process(delta: float) -> void:
	if runs_itself:
		var camera: Camera3D = get_viewport().get_camera_3d()
		tick(delta, camera.global_position if camera != null else plan.home)


## The mesh in the model at [param path].
static func mesh_of(path: String) -> Mesh:
	var scene: PackedScene = load(path) as PackedScene
	var root: Node = scene.instantiate()
	var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh
	root.free()
	return mesh


## Where each fish is.
func places() -> PackedVector3Array:
	return _at


## The middle of the fish as they are.
func middle() -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for spot: Vector3 in _at:
		sum += spot
	return sum / maxf(_at.size(), 1.0)


## The bed under [param spot] as the shoal knows it: never lower than the real one.
func bed_under(spot: Vector3) -> float:
	var x: int = floori(spot.x - _floor_from.x)
	var z: int = floori(spot.z - _floor_from.y)
	if x < 0 or z < 0 or x >= _floor_side or z >= _floor_side:
		return _bed_cell(floorf(spot.x), floorf(spot.z))
	return _floor[x + z * _floor_side]


## Something loud enough to reach them sends them off (see [Sneaker]).
func hear(where: Vector3, metres: float) -> void:
	startle(where, metres)


## Sends off every fish within [param metres] of [param where].
func startle(where: Vector3, metres: float) -> void:
	var reach: float = metres * lerpf(1.25, 0.55, plan.boldness)
	var any: bool = false
	for i: int in _at.size():
		var far: float = _at[i].distance_to(where)
		if far < reach:
			any = any or _fright[i] <= 0.0
			_fright[i] = FRIGHT * (1.0 - 0.4 * far / reach)
			_from[i] = where
	if any:
		_part()
		scattered.emit()


## Moves the shoal on by [param delta] seconds, seen from [param eye].
func tick(delta: float, eye: Vector3) -> void:
	var far: float = eye.distance_to(centre)
	var near: bool = far < SEEN
	visible = near
	if not near:
		return
	_clock += delta
	var wanted: int = clampi(ceili(plan.count / A_FRAME), 1, MOST_SLICES)
	# Further off, less often.
	wanted = mini(wanted * (1 if far < 14.0 else (2 if far < 30.0 else 4)), MOST_SLICES)
	if plan.count < 8:
		wanted = 1 if far < 20.0 else 3
	if wanted != _slices and _slice == 0:
		_reslice(wanted)
	_decide(delta)
	var step: float = minf(_clock - _moved[_slice], LONGEST_STEP)
	_moved[_slice] = _clock
	if step > 0.0:
		_move_slice(_slice, step)
	_slice = (_slice + 1) % _slices
	for k: int in MOST_SLICES:
		_ages[k] = _clock - _moved[k] if k < _slices else 0.0
	_look.set_shader_parameter(&"ages", _ages)
	_look.set_shader_parameter(&"slices", _slices)


func _reslice(wanted: int) -> void:
	for i: int in _at.size():
		var on: Vector3 = _way[i] * _pace[i] * minf(_clock - _moved[i % _slices], LONGEST_STEP)
		_at[i] = _keep_clear(_at[i] + on, _at[i])
		_draw_fish(i, 0.0, 0.0)
	_slices = wanted
	for k: int in MOST_SLICES:
		_moved[k] = _clock


func _stock() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = plan.seed_value
	var cast: Array[Vector3] = []
	for i: int in plan.count:
		var spot: Vector3 = Vector3.ZERO
		while true:
			spot = Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1),
					random.randf_range(-1, 1))
			if spot.length_squared() <= 1.0:
				break
		cast.append(spot)
	# Neighbours in the list are neighbours in the water.
	cast.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _order(a) < _order(b))
	centre = plan.home if plan.route.is_empty() else plan.route[0]
	var heading: Vector3 = Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, random.randf() * TAU)
	for i: int in plan.count:
		var place: Vector3 = cast[i] * Vector3(1.0, 0.55, 1.0)
		_places.append(place)
		var at: Vector3 = _keep_clear(centre + place * plan.spread, centre)
		_at.append(at)
		_way.append(heading)
		_pace.append(plan.cruise)
		_phase.append(random.randf() * TAU)
		_fright.append(0.0)
		_from.append(Vector3.ZERO)
		_draw_fish(i, 0.0, 0.0)
	_moved.resize(MOST_SLICES)
	_ages.resize(MOST_SLICES)
	var reach: float = plan.roam + plan.spread + 20.0
	var box: AABB = AABB(plan.home - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
	for spot: Vector3 in plan.route:
		box = box.expand(spot)
	if plan.leads:
		box = box.expand(plan.leads_to)
	custom_aabb = box.grow(3.0)


static func _order(spot: Vector3) -> float:
	# Bands along the shoal, snaking within each.
	var band: int = floori((spot.x + 1.0) * 2.5)
	return band * 10.0 + (spot.z if band % 2 == 0 else -spot.z)


func _lay_floor() -> void:
	var reach: float = plan.roam + plan.spread + 6.0
	var low: Vector2 = Vector2(plan.home.x, plan.home.z) - Vector2.ONE * reach
	var high: Vector2 = Vector2(plan.home.x, plan.home.z) + Vector2.ONE * reach
	var others: PackedVector3Array = plan.route.duplicate()
	if plan.leads:
		others.append(plan.leads_to)
	for spot: Vector3 in others:
		low = low.min(Vector2(spot.x, spot.z) - Vector2.ONE * 8.0)
		high = high.max(Vector2(spot.x, spot.z) + Vector2.ONE * 8.0)
	_floor_from = low.floor()
	_floor_side = ceili(maxf(high.x - _floor_from.x, high.y - _floor_from.y)) + 1
	_floor.resize(_floor_side * _floor_side)
	for z: int in _floor_side:
		for x: int in _floor_side:
			_floor[x + z * _floor_side] = _bed_cell(_floor_from.x + x, _floor_from.y + z)


static func _bed_cell(x: float, z: float) -> float:
	return maxf(maxf(ReefBed.at(Vector2(x, z)).x, ReefBed.at(Vector2(x + 1.0, z)).x),
			maxf(ReefBed.at(Vector2(x, z + 1.0)).x, ReefBed.at(Vector2(x + 1.0, z + 1.0)).x))


# Out of the bed, the surface and the rocks. [param from] is somewhere known to be water.
func _keep_clear(spot: Vector3, from: Vector3) -> Vector3:
	var margin: float = _length * 0.4 + 0.05
	for ball: Vector4 in plan.obstacles:
		var middle_of: Vector3 = Vector3(ball.x, ball.y, ball.z)
		var out: Vector3 = spot - middle_of
		var clear: float = ball.w + margin
		if out.length_squared() < clear * clear:
			# Out over the top or round the side, never down into the bed.
			out.y = maxf(out.y, 0.0)
			out = out.normalized() if out.length_squared() > 0.0001 else Vector3.UP
			spot = middle_of + out * clear
	spot.y = minf(spot.y, -UNDER_SURFACE)
	var bed: float = bed_under(spot) + margin
	if spot.y < bed:
		if bed > -UNDER_SURFACE:
			# Too shallow to be in at all: stay out where there's water.
			spot.x = from.x
			spot.z = from.z
			bed = bed_under(spot) + margin
		spot.y = maxf(spot.y, bed)
	return spot


# --- What the shoal is about ----------------------------------------------------------

func _decide(delta: float) -> void:
	_friend_rest = maxf(_friend_rest - delta, 0.0)
	if is_friends:
		_keep_friends(delta)
		return
	_look_for_a_friend(delta)
	_look_for_food(delta)
	var goal: Vector3 = _wandering()
	var pace: float = plan.cruise * 0.8
	_hurry = 0.0
	if plan.leads:
		var led: bool = _lead(delta)
		if led:
			goal = _stage
			pace = plan.cruise * 2.2
			if errand == Errand.LEADING:
				pace = _leading_pace()
				if centre.distance_to(goal) > 0.2:
					_onward = _onward.lerp(centre.direction_to(goal),
							1.0 - exp(-2.0 * delta)).normalized()
			if plan.patient and errand == Errand.LEADING and _follower_gap() < KEEPS_AHEAD:
				# A quick swimmer never overtakes them, or loses them behind.
				var quick: float = minf(watcher.velocity.length() * 1.2, maxf(plan.dart, plan.calm))
				if quick > pace:
					# The fish go at the shoal's own pace too, or they string out behind it.
					pace = quick
					_hurry = pace - plan.cruise * 0.55
	if _meal.is_finite():
		goal = _meal + Vector3.DOWN * 0.35
		pace = plan.cruise * 1.8
	elif _sheltering():
		goal = _nearest_shelter(centre)
		pace = plan.cruise * 2.4
	centre = centre.move_toward(goal, pace * delta)


func _wandering() -> Vector3:
	if not plan.route.is_empty():
		var next: Vector3 = plan.route[_along % plan.route.size()]
		if centre.distance_to(next) < 0.6:
			_along = (_along + 1) % plan.route.size()
		return plan.route[_along % plan.route.size()]
	var t: float = _clock * plan.cruise / maxf(plan.roam, 1.0) * 0.55 + plan.seed_value
	var spot: Vector3 = plan.home + Vector3(sin(t) * plan.roam, sin(t * 0.73) * plan.roam * 0.3,
			sin(t * 1.71 + 1.3) * plan.roam * 0.7)
	spot.y = clampf(spot.y, plan.band.x, plan.band.y)
	spot.y = maxf(spot.y, minf(bed_under(spot) + plan.spread * 0.5 + 0.2, -0.5))
	return spot


func _sheltering() -> bool:
	if watcher == null or plan.shelters.is_empty() or not watcher.in_water:
		return false
	return watcher.velocity.length() > 1.4 and watcher.position.distance_to(centre) < 6.0


func _nearest_shelter(spot: Vector3) -> Vector3:
	var best: Vector3 = plan.shelters[0]
	for place: Vector3 in plan.shelters:
		if place.distance_squared_to(spot) < best.distance_squared_to(spot):
			best = place
	return best


func _look_for_food(delta: float) -> void:
	_meal = Vector3.INF
	for spot: Vector3 in food:
		if spot.distance_to(plan.home) < SMELLS + plan.roam and spot.distance_to(centre) < SMELLS:
			_meal = spot
	_fed = _fed + delta if _meal.is_finite() else 0.0


func _look_for_a_friend(delta: float) -> void:
	if not plan.befriends or watcher == null or not watcher.in_water or _friend_rest > 0.0:
		_near_friend = 0.0
		return
	var speed: float = watcher.velocity.length()
	var among: bool = watcher.position.distance_to(centre) < plan.spread + 0.9
	if among and speed < FRIEND_SPEED and speed > ReefWatcher.STILL_SPEED:
		_near_friend += delta
	else:
		_near_friend = maxf(_near_friend - delta * 2.0, 0.0)
	if _near_friend >= FRIEND_AFTER:
		is_friends = true
		_friend_time = 0.0
		_near_friend = 0.0
		_last_heading = watcher.velocity.normalized()
		joined.emit()


func _keep_friends(delta: float) -> void:
	_friend_time += delta
	var away: float = watcher.position.distance_to(plan.home)
	if not watcher.in_water or watcher.velocity.length() > HARD + 0.6 \
			or _friend_time > FRIEND_FOR or away > plan.roam * 3.0 + 10.0:
		_part()
		return
	centre = watcher.position
	var heading: Vector3 = _last_heading
	if watcher.velocity.length() > ReefWatcher.STILL_SPEED:
		heading = watcher.velocity.normalized()
	# Turn or roll and they spiral.
	var turning: float = _last_heading.angle_to(heading) / maxf(delta, 0.001)
	_spin = lerpf(_spin, 0.7 + minf(turning * 1.6, 3.2), 1.0 - exp(-3.0 * delta))
	_swirl += _spin * delta
	_last_heading = _last_heading.lerp(heading, 1.0 - exp(-4.0 * delta)).normalized()


func _part() -> void:
	if not is_friends:
		return
	is_friends = false
	_friend_rest = FRIEND_REST
	parted.emit()


# A calm follower is shown the way, a stage at a time. True while the shoal is about that.
func _lead(delta: float) -> bool:
	var with: bool = watcher != null and watcher.in_water \
			and watcher.position.distance_to(centre) < FOLLOWS_WITHIN
	var calm: bool = with and watcher.velocity.length() < plan.calm
	match errand:
		Errand.HOME:
			# Drifting among them counts as much as swimming with them.
			_trust = _trust + delta if calm else maxf(_trust - delta, 0.0)
			if _trust >= TRUST_AFTER:
				errand = Errand.LEADING
				_onward = centre.direction_to(plan.leads_to)
				beckoned.emit()
				_stage = centre.move_toward(plan.leads_to, STAGE)
				_left_behind = 0.0
		Errand.LEADING:
			_left_behind = 0.0 if with else _left_behind + delta
			if _left_behind > 14.0:
				errand = Errand.BACK
			elif centre.distance_to(_stage) < 0.5 and with:
				if _stage.distance_to(plan.leads_to) < 0.1:
					errand = Errand.THERE
					_left_behind = 0.0
					arrived.emit()
				_stage = _stage.move_toward(plan.leads_to, STAGE)
			if plan.patient and with:
				_stage.y = _leading_height()
		Errand.THERE:
			_stage = plan.leads_to
			_left_behind = 0.0 if with and plan.patient else _left_behind + delta
			if _left_behind > 20.0:
				errand = Errand.BACK
		Errand.BACK:
			_stage = plan.home
			_trust = 0.0
			if centre.distance_to(plan.home) < 1.0:
				errand = Errand.HOME
	return errand != Errand.HOME


# As fast as whoever follows, and no faster: always just ahead, never out of sight.
func _leading_pace() -> float:
	var gap: float = watcher.position.distance_to(centre)
	var pace: float = maxf(watcher.velocity.length() * 1.15, plan.cruise * 2.2)
	return minf(pace, plan.dart * 0.7) * (1.0 - smoothstep(5.0, FOLLOWS_WITHIN, gap))


# Beside whoever follows, then down to where they're going.
func _leading_height() -> float:
	var left: float = Vector2(_stage.x, _stage.z).distance_to(
			Vector2(plan.leads_to.x, plan.leads_to.z))
	var beside: float = clampf(watcher.position.y - LEADS_BELOW,
			minf(plan.leads_to.y, plan.home.y), -UNDER_SURFACE - plan.spread * 0.5)
	return lerpf(plan.leads_to.y, beside, clampf(left / (STAGE * 2.0), 0.0, 1.0))


func _follower_gap() -> float:
	if watcher == null or not watcher.in_water:
		return INF
	return watcher.position.distance_to(centre)


# --- The fish -----------------------------------------------------------------------------

func _move_slice(first: int, delta: float) -> void:
	var count: int = _at.size()
	var swimmer: Vector3 = Vector3.ZERO
	var moving: Vector3 = Vector3.ZERO
	var there: bool = watcher != null and watcher.in_water
	if there:
		swimmer = watcher.position
		moving = watcher.velocity
	var speed: float = moving.length()
	var hard: bool = speed > plan.calm
	var curious: bool = there and watcher.still_for > CURIOUS_AFTER \
			and swimmer.distance_to(centre) < 7.0 and not _meal.is_finite()
	var keep: float = maxf(_length * 1.5, 0.12)
	var startle_at: float = lerpf(3.4, 1.7, plan.boldness)
	var turn_axis: Vector3 = _last_heading
	var side: Vector3 = turn_axis.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
	var rise: Vector3 = side.cross(turn_axis)
	var breathing: float = 1.0 + 0.12 * sin(_clock * 0.6 + plan.seed_value)
	var spooked: bool = false
	var leading: bool = errand == Errand.LEADING and there
	var beside: Vector3 = _onward.cross(Vector3.UP).normalized()
	var fetching: bool = leading and swimmer.distance_to(centre) > 4.5
	var i: int = first
	while i < count:
		var at: Vector3 = _at[i] + _way[i] * _pace[i] * delta
		var was: Vector3 = _way[i]
		var place: Vector3 = _places[i]
		var goal: Vector3 = centre + place * plan.spread * breathing
		var pace: float = plan.cruise
		var quickness: float = 2.2
		var fright: float = _fright[i]
		var nibbler: bool = curious and i % maxi(count / 7, 1) == 0
		if is_friends:
			# A ring turning about them, strung out fore and aft.
			var angle: float = _swirl + place.x * PI * 3.0
			var out: float = 0.75 + absf(place.z) * 0.75
			goal = swimmer + (side * cos(angle) + rise * sin(angle)) * out \
					+ turn_axis * place.y * 2.2
			quickness = 5.0
		elif leading:
			# Drawn out in a line that points the way, and a few come back for a straggler.
			goal = centre + _onward * (float(i) / count - 0.35) * LINE \
					+ beside * place.x * 0.45 + Vector3.UP * place.y * 0.4
			if fetching and i % 9 == 0:
				goal = swimmer + _onward * (1.3 + 0.8 * sin(_clock * 1.6 + i)) \
						+ beside * place.x * 1.1
			pace = maxf(pace, minf(speed * 1.2, plan.dart * 0.7))
			quickness = 3.6
		elif nibbler:
			var round_at: float = _clock * (0.7 + place.y * 0.3) + i * 2.4
			var reach: float = 0.55 + 0.22 * sin(_clock * 2.3 + i)
			goal = swimmer + Vector3(cos(round_at) * reach, place.y * 0.5 - 0.05,
					sin(round_at) * reach)
			quickness = 2.8
		elif _meal.is_finite():
			var ring: float = _clock * (1.1 + place.z * 0.4) + TAU * i / count
			goal = _meal + Vector3(cos(ring), -0.25 - absf(place.y), sin(ring)) \
					* Vector3(0.45, 1.0, 0.45) * (0.7 + absf(place.x))
		var to: Vector3 = goal - at
		var gap: float = to.length()
		var wish: Vector3 = to / maxf(gap, 0.001) * minf(gap, 1.0)
		# Following and lining up with the fish either side.
		var one: int = i - 1 if i > 0 else count - 1
		var two: int = i + 1 if i < count - 1 else 0
		if count > 2:
			wish += (_way[one] + _way[two]) * 0.45
			var apart: Vector3 = at - _at[one]
			var close: float = apart.length_squared()
			if close < keep * keep and close > 0.000001:
				wish += apart / sqrt(close) * (1.0 - sqrt(close) / keep) * 1.6
			apart = at - _at[two]
			close = apart.length_squared()
			if close < keep * keep and close > 0.000001:
				wish += apart / sqrt(close) * (1.0 - sqrt(close) / keep) * 1.6
		# A little of its own mind.
		wish += Vector3(sin(_clock * 0.9 + i * 1.3), sin(_clock * 0.7 + i * 2.1) * 0.4,
				cos(_clock * 0.8 + i * 1.7)) * 0.16
		pace = pace * clampf(0.55 + gap * 0.5, 0.55, 2.4) + _hurry
		if is_friends:
			pace = minf(speed + gap * 1.8, plan.dart)
		if there:
			var off: Vector3 = at - swimmer
			var distance: float = off.length()
			if hard and distance < startle_at and not is_friends:
				spooked = spooked or fright <= 0.0
				fright = maxf(fright, FRIGHT * 0.7)
				_from[i] = swimmer
			elif not nibbler and distance < 1.4 and distance > 0.001:
				# They part round you.
				var push: float = 1.0 - distance / 1.4
				var round_you: Vector3 = off / distance
				wish += round_you * push * (1.2 if is_friends else 3.4)
				pace = maxf(pace, plan.cruise + speed * push * 1.4)
				quickness = maxf(quickness, 5.0)
		if fright > 0.0:
			fright -= delta
			var bolt: float = clampf((fright - FRIGHT * 0.45) / (FRIGHT * 0.55), 0.0, 1.0)
			var away: Vector3 = at - _from[i]
			away.y *= 0.4
			wish = wish.lerp(away.normalized() + place * 0.6, 0.35 + 0.65 * bolt)
			pace = lerpf(maxf(pace, plan.cruise * 1.6), plan.dart, bolt)
			quickness = lerpf(3.0, 11.0, bolt)
		_fright[i] = fright
		# Keep off the bottom before getting there.
		var ahead: Vector3 = at + was * 0.7
		if ahead.y < bed_under(ahead) + 0.35:
			wish.y += 1.4
		var way: Vector3 = was
		if wish.length_squared() > 0.0001:
			way = was.lerp(wish.normalized(), 1.0 - exp(-quickness * delta))
		way.y = clampf(way.y, -0.5, 0.5)
		if way.length_squared() < 0.0001:
			way = was.rotated(Vector3.UP, 0.4)
		way = way.normalized()
		var bend: float = clampf(was.cross(way).y / maxf(delta, 0.01) * 0.35, -1.0, 1.0)
		var kept: Vector3 = _keep_clear(at, _at[i])
		if kept.x == _at[i].x and kept.z == _at[i].z and at.x != kept.x:
			way = Vector3(-way.x, way.y, -way.z)
		_at[i] = kept
		_way[i] = way
		_pace[i] = lerpf(_pace[i], pace, 1.0 - exp(-4.0 * delta))
		_phase[i] = fposmod(_phase[i]
				+ delta * TAU * (plan.beat.x + plan.beat.y * _pace[i] / maxf(_length * 4.0, 0.4)), TAU)
		var flash: float = clampf(absf(bend) * 1.3 - 0.15 + maxf(fright - 1.6, 0.0), 0.0, 1.0)
		if leading:
			# Light runs down the line from tail to nose, over and over: this way.
			flash = pow(maxf(cos(TAU * (float(i) / count - _clock * 0.7)), 0.0), 6.0)
		_draw_fish(i, bend, flash)
		i += _slices
	if spooked:
		scattered.emit()


func _draw_fish(i: int, bend: float, flash: float) -> void:
	var way: Vector3 = _way[i]
	var right: Vector3 = way.cross(Vector3.UP).normalized()
	var up: Vector3 = right.cross(way)
	# Nose along -Z, rolled a little into the turn.
	var turned: Basis = Basis(right, up, -way).rotated(way, -bend * 0.5)
	multimesh.set_instance_transform(i, Transform3D(turned * plan.size, _at[i]))
	multimesh.set_instance_custom_data(i, Color(_phase[i], _pace[i], -bend, flash))
