class_name FishingGull
extends ThiefGull
## A gull that fishes (#1238). It leaves its loop for a spot over the water, hangs there beating,
## shuts its wings and falls on it, and comes up a moment later. Another can chase it for what it
## caught. [FishingGulls] decides who does what, so that there is one fish to watch at a time.

## It has gone under, at [param at] on the water.
signal plunged(at: Vector3)
## It has broken the surface, at [param at].
signal surfaced(at: Vector3)
## It is out again, with whatever it was sent for.
signal came_up
## It has got to where it was making for with its fish.
signal arrived

enum Errand { NONE, GOING, HANGING, DIVING, UNDER, LEAPING, RISING, FLEEING, CHASING }

const DIVE: String = "res://assets/third_party/meshy/herring_gull/moves/dive.glb"
## How high over the water it hangs, in metres, and for how long, in seconds.
const HANGS_AT: float = 7.5
const HANGS: Vector2 = Vector2(0.9, 1.5)
## It falls on its fish, and doesn't fly to it.
const FALLS: float = 17.0
const FASTEST: float = 15.0
const UNDER: float = 0.65
const RISING: float = 1.3
## How long it takes to beat its way out of the water, in seconds, from how far under its back
## is to how far clear, in metres.
const LEAPS: float = 0.84
const LEAPS_FROM: float = -0.45
const LEAPS_TO: float = 1.0
## How fast it goes with another after it, and the other behind it.
const FLEES: float = 7.6
const CHASES: float = 8.2
## How far behind the chaser keeps, in metres.
const BEHIND: float = 1.5
## Small enough that it shows its face over the fish.
const HOLDS_AT: float = 0.8

var errand: Errand = Errand.NONE

var _spot: Vector3 = Vector3.ZERO
var _catch: ItemInstance = null
var _after: FishingGull = null
var _for: float = 0.0
var _hang: float = 1.0
var _loop: Vector3 = Vector3.ZERO
var _high: float = 0.0
var _minds_its_feet: bool = true


func _init() -> void:
	super()
	# It takes what it is shown, and never somebody's supper.
	appetite = null
	holds_at = HOLDS_AT
	if _art != null:
		_art.learn(DIVE)


func is_busy() -> bool:
	return errand != Errand.NONE or prize != null or _target != null


## Whether it is coming down for [param food].
func is_after(food: Smell) -> bool:
	return _target != null and _target == food


## Goes and dives at [param spot], on the water, to come up with [param fish], or null for nothing.
func fish_at(spot: Vector3, fish: ItemInstance) -> void:
	_remember_loop()
	_spot = spot
	_catch = fish
	_hang = _rng.randf_range(HANGS.x, HANGS.y)
	_begin(Errand.GOING)


## Makes for [param place] with its fish, dodging.
func flee_to(place: Vector3) -> void:
	_remember_loop()
	_spot = place
	_begin(Errand.FLEEING)


func chase(other: FishingGull) -> void:
	_remember_loop()
	_after = other
	_begin(Errand.CHASING)


## Goes after [param food] lying on the ground. [param taste] says how shy it is of you.
func go_for(food: Smell, taste: Appetite) -> void:
	_remember_loop()
	errand = Errand.NONE
	appetite = taste
	_target = food


## Back to its loop.
func give_over() -> void:
	errand = Errand.NONE
	_after = null
	state = State.CIRCLING
	_state_time = 0.0
	visible = true
	if _loop != Vector3.ZERO:
		circuit_centre = Vector2(_loop.x, _loop.z)
		circuit_radius = _loop.y
		circuit_height = _high


func startle(from: Vector3) -> void:
	super(from)
	if errand in [Errand.GOING, Errand.HANGING]:
		give_over()


func _begin(what: Errand) -> void:
	errand = what
	state = State.CIRCLING
	_for = 0.0


func _remember_loop() -> void:
	if _loop == Vector3.ZERO:
		_loop = Vector3(circuit_centre.x, circuit_radius, circuit_centre.y)
		_high = circuit_height


func _move(delta: float, boat: Vector3, wind: WindModel) -> void:
	_rest_its_feet()
	if errand == Errand.NONE:
		super(delta, boat, wind)
		# It only ever wants the one it was sent for.
		if not is_instance_valid(_target):
			appetite = null
		if state == State.CIRCLING and _state_time > 1.0 and circuit_height != _high \
				and _loop != Vector3.ZERO:
			give_over()
		return
	_age += delta
	_for += delta
	match errand:
		Errand.GOING:
			_make_for(_spot + Vector3.UP * HANGS_AT, FLY_SPEED, 2.6, delta)
			if position.distance_to(_spot + Vector3.UP * HANGS_AT) < 1.6:
				_begin(Errand.HANGING)
		Errand.HANGING:
			velocity = velocity.lerp(Vector3.UP * 0.25 * sin(_for * 5.0), 1.0 - exp(-3.5 * delta))
			position += velocity * delta
			if _for > _hang:
				_begin(Errand.DIVING)
		Errand.DIVING:
			_fall(delta)
		Errand.UNDER:
			if _for > UNDER:
				_surface()
		Errand.LEAPING:
			_leap(delta)
		Errand.RISING:
			_make_for(position + _heading() * 4.0 + Vector3.UP * 3.0, FLY_SPEED * 0.9, 2.2, delta)
			if _for > RISING:
				give_over()
				came_up.emit()
		Errand.FLEEING:
			_flee(delta)
		Errand.CHASING:
			if not is_instance_valid(_after) or _after.prize == null:
				give_over()
			else:
				_make_for(_after.position - _after.velocity.normalized() * BEHIND
						+ Vector3.UP * 0.35, CHASES, 3.6, delta)
	_pose(delta, wind)


# On the wing and dry, there is no ground to mark and no water to look for.
func _rest_its_feet() -> void:
	var soaking: Soaking = get_node_or_null(^"Soaking") as Soaking
	var needs: bool = state != State.CIRCLING or is_busy() or (soaking != null
			and (soaking.soaked > 0.0 or soaking.dipped > 0.0 or soaking.streaming > 0.0))
	if needs == _minds_its_feet or soaking == null:
		return
	_minds_its_feet = needs
	soaking.set_process(needs)
	_treads.set_physics_process(needs)


func _make_for(goal: Vector3, speed: float, grip: float, delta: float) -> void:
	var to: Vector3 = goal - position
	var pace: float = minf(speed, maxf(to.length() * 1.6, 1.0))
	velocity = velocity.lerp(to.normalized() * pace, 1.0 - exp(-grip * delta))
	position += velocity * delta


func _fall(delta: float) -> void:
	var flat: Vector3 = (_spot - position) * Vector3(1, 0, 1)
	var down: float = minf(-velocity.y + FALLS * delta, FASTEST)
	# It lands on the spot however far off it began.
	var left: float = maxf((position.y - _spot.y) / maxf(down, 1.0), delta)
	velocity = (flat / left).limit_length(4.0) + Vector3.DOWN * down
	position += velocity * delta
	if position.y > _spot.y:
		return
	position.y = _spot.y
	plunged.emit(position)
	visible = false
	_begin(Errand.UNDER)


func _surface() -> void:
	var on: Vector3 = _heading()
	position = _spot + Vector3.UP * LEAPS_FROM
	velocity = on * 0.6 + Vector3.UP * 1.5
	basis = Basis.looking_at((on + Vector3.UP).normalized(), Vector3.UP)
	visible = true
	if _catch != null:
		hold(_catch)
		_catch = null
	_begin(Errand.LEAPING)
	surfaced.emit(_spot)


# Out with a heave at each of two strokes, and hanging a little between them.
func _leap(delta: float) -> void:
	var along: float = minf(_for / LEAPS, 1.0)
	var was: float = position.y
	position.y = _spot.y + lerpf(LEAPS_FROM, LEAPS_TO, along - 0.07 * sin(TAU * 2.0 * along))
	var on: Vector3 = _heading() * lerpf(0.5, 2.6, along)
	position += on * delta
	velocity = on + Vector3.UP * (position.y - was) / maxf(delta, 0.001)
	if along >= 1.0:
		_begin(Errand.RISING)


# Side to side and up and down, each on its own beat, so the one behind never quite has it.
func _flee(delta: float) -> void:
	var to: Vector3 = _spot - position
	if Vector2(to.x, to.z).length() < 1.2:
		arrived.emit()
		return
	var side: Vector3 = to.normalized().cross(Vector3.UP).normalized()
	var near: float = clampf(to.length() / 8.0, 0.0, 1.0)
	var dodge: Vector3 = side * sin(_for * 3.1) * 3.4 + Vector3.UP * sin(_for * 2.3 + 1.0) * 1.3
	_make_for(_spot + dodge * near, FLEES, 3.0, delta)


func _heading() -> Vector3:
	var on: Vector3 = (-global_basis.z if is_inside_tree() else -basis.z) * Vector3(1, 0, 1)
	return on.normalized() if on.length() > 0.05 else Vector3.FORWARD


func _pose(delta: float, wind: WindModel) -> void:
	var face: Basis
	var quick: float = 7.0
	match errand:
		Errand.NONE:
			super(delta, wind)
			return
		Errand.HANGING:
			# Head to the wind, sat back on its tail, looking down.
			face = Basis.looking_at(-wind.direction3(), Vector3.UP) * Basis(Vector3.RIGHT, 0.32)
			quick = 4.0
		Errand.DIVING:
			face = Basis.looking_at((velocity + _heading() * 1.5).normalized(), Vector3.UP)
			quick = 9.0
		Errand.LEAPING:
			# Nose up, and levelling as it gets hold of the air.
			var nose: float = lerpf(0.8, 0.3, smoothstep(0.3, 1.0, _for / LEAPS))
			face = Basis.looking_at(_heading(), Vector3.UP) * Basis(Vector3.RIGHT, nose)
		_:
			if velocity.length() < 0.1:
				return
			var on: Vector3 = Vector3(velocity.x, velocity.y * 0.6, velocity.z)
			if Vector2(on.x, on.z).length() < 0.05:
				return
			# It leans into a turn by how hard it is turning.
			var turn: float = _heading().signed_angle_to(on * Vector3(1, 0, 1), Vector3.UP)
			face = Basis.looking_at(on.normalized(), Vector3.UP) \
					* Basis(Vector3.BACK, clampf(turn * 1.6, -0.8, 0.8))
	basis = Basis(basis.get_rotation_quaternion().slerp(
			face.get_rotation_quaternion(), 1.0 - exp(-quick * delta)))


func _show_pose() -> void:
	if errand == Errand.DIVING:
		_art.perform(&"Stoop", &"Glide", _unposed, seed_value)
		_unposed = 0.0
	elif errand == Errand.LEAPING:
		_art.perform(&"Emerge", &"Beat", _unposed, seed_value)
		_unposed = 0.0
	else:
		super()


func _is_flapping() -> bool:
	return errand not in [Errand.NONE, Errand.DIVING] or super()
