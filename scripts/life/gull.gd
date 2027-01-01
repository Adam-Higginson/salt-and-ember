class_name Gull
extends Node3D
## A seagull (#258) with a painted rig and a procedural fallback.
## It either circles for good, or sits on a
## [GullPerch], flies off when the boat comes within a few metres, circles for
## a while and lands again once the boat has gone.
##
## All its behaviour is in [method step], which takes the time, the boat's
## position and the wind as arguments, so a test can run it without a scene.
## Positions are in world space ([SmallLife] keeps its gulls at the origin).

signal took_off
signal settled

enum State { PERCHED, TAKING_OFF, CIRCLING, LANDING }

const PaintedGull = preload("res://scripts/life/painted_gull.gd")

## How close the boat can come to a perched gull before it flies, in metres:
## a few metres, with a little of each gull's own nerve added.
const FLEE_RANGE: float = 5.0
## A gull only lands again when the boat is this many times the flee range
## from its perch.
const SETTLE_RANGE_FACTOR: float = 2.0
## From wingtip to wingtip, in metres.
const SPAN: float = 1.45
## How long a gull out of sight goes between moves, in seconds.
const STRIDE: float = 0.2
const TAKE_OFF_SECONDS: float = 2.0
const FLY_SPEED: float = 7.0
## How far the usual breeze pushes a circling gull's loop downwind, in
## metres, and the most that ever is, so a gale can't blow it off the island.
const DRIFT: float = 2.5
const MAX_DRIFT: float = 3.75
## How high a loop must stay above the ground under every point of it, in
## metres, and how high above its perch a flushed gull's loop is, so it never
## sweeps close to the boat or the camera.
const GROUND_MARGIN: float = 9.0
const FLUSHED_HEIGHT: Vector2 = Vector2(13.0, 17.0)

## Changes how this gull behaves (its nerve, which way it circles, how long it
## stays away). The same seed always gives the same gull.
@export var seed_value: int = 0

var state: State = State.PERCHED
## The spot it sits on, or null for a gull that only circles.
var perch: GullPerch = null
var flee_range: float = FLEE_RANGE
## The loop it flies: its middle (x, z), radius, height (y) and which way round
## (1 or -1).
var circuit_centre: Vector2 = Vector2.ZERO
var circuit_radius: float = 12.0
var circuit_height: float = 10.0
var turn_direction: float = 1.0
## How long a gull that took off circles before it tries to land, in seconds.
var away_seconds: float = 30.0
var velocity: Vector3 = Vector3.ZERO

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _age: float = 0.0
var _state_time: float = 0.0
var _flap_phase: float = 0.0
var _restless_in: float = 100.0
var _away: Vector3 = Vector3.ZERO
var _art: PaintedGull
var _treads: Treads
# Since its art was last posed, in seconds ([method live]).
var _unposed: float = 0.0
var _unmoved: float = 0.0
var _wing_left: Node3D = null
var _wing_right: Node3D = null


func _init() -> void:
	_art = PaintedGull.new()
	if _art.dress():
		add_child(_art)
	else:
		_art.free()
		_art = null
		_build()
	_treads = Traces.give(self, GroundPrints.Shape.WEB, 0.14, 0.35)


## Sets it up as a gull that sits on [param on]. If the boat is already within
## range it starts in the air, as one that has just been flushed.
func sit_on(on: GullPerch, boat: Vector3) -> void:
	perch = on
	_rng.seed = seed_value
	flee_range = FLEE_RANGE + _rng.randf_range(0.0, 1.5)
	_restless_in = _rng.randf_range(70.0, 160.0)
	position = on.point()
	if _art != null:
		_art.prepare(on)
	if position.distance_to(boat) < flee_range:
		_take_off(boat)
	else:
		state = State.PERCHED


## Sets it up as a gull that only circles, round [param centre] (x, z) at
## [param radius] and [param height], starting at [param angle] on the loop.
func circle(centre: Vector2, radius: float, height: float, angle: float) -> void:
	perch = null
	_rng.seed = seed_value
	circuit_centre = centre
	circuit_radius = radius
	circuit_height = loop_height(centre, radius, height, _ground())
	turn_direction = 1.0 if _rng.randf() < 0.5 else -1.0
	state = State.CIRCLING
	position = Vector3(centre.x + cos(angle) * radius, circuit_height,
			centre.y + sin(angle) * radius)
	var tangent: Vector2 = Vector2(-sin(angle), cos(angle)) * turn_direction
	velocity = Vector3(tangent.x, 0.0, tangent.y) * FLY_SPEED


## As [method step], for a flock to call every frame. A gull nobody can see goes about its
## business in long strides and isn't posed, and a far one beats its wings fewer times a second
## ([InSight]).
func live(delta: float, boat: Vector3, wind: WindModel) -> void:
	_unposed += delta
	_unmoved += delta
	var seen: float = InSight.share(self, global_position, SPAN) if is_visible_in_tree() else 0.0
	# One on its way to something would overshoot it in strides.
	var is_settled: bool = state == State.CIRCLING or state == State.PERCHED
	if seen <= 0.0 and is_settled and _unmoved < STRIDE:
		return
	var since: float = minf(_unmoved, STRIDE)
	_unmoved = 0.0
	_move(since, boat, wind)
	if seen <= 0.0:
		return
	# A flare or a launch is over in a moment, and is fitted to the perch: those are never skipped.
	if _art != null and (_unposed >= InSight.gap(seen) or not is_settled):
		_show_pose()


## Moves it on [param delta] seconds. [param boat] is where the boat is.
func step(delta: float, boat: Vector3, wind: WindModel) -> void:
	_unposed = delta
	_unmoved = 0.0
	_move(delta, boat, wind)
	if _art != null:
		_show_pose()


func _show_pose() -> void:
	_art.pose(self, _unposed, _state_time, _is_flapping())
	_unposed = 0.0


## What it does with [param delta] seconds, and how it holds itself. A kind of gull with plans of
## its own changes this, so it has them whether it's watched or not.
func _move(delta: float, boat: Vector3, wind: WindModel) -> void:
	_age += delta
	_state_time += delta
	match state:
		State.PERCHED:
			_step_perched(boat)
		State.TAKING_OFF:
			_step_taking_off(delta)
		State.CIRCLING:
			_step_circling(delta, boat, wind)
		State.LANDING:
			_step_landing(delta, boat)
	_pose(delta, wind)


## The height a loop round [param centre] at [param radius] should be flown at:
## [param wanted], or higher if the ground under any of it needs the margin.
static func loop_height(centre: Vector2, radius: float, wanted: float,
		terrain: Terrain3D = null) -> float:
	var highest: float = -INF
	for i: int in 96:
		var at: Vector2 = centre + Vector2.from_angle(TAU * float(i) / 96.0) * radius
		highest = maxf(highest, GroundSnap.height_or_sea(terrain, at.x, at.y))
	return maxf(wanted, highest + GROUND_MARGIN)


## Whether it's sitting on its perch.
func is_perched() -> bool:
	return state == State.PERCHED


## Puts it up off its perch, away from [param from]: a sudden noise.
func startle(from: Vector3) -> void:
	if is_perched():
		_take_off(from)


func _step_perched(boat: Vector3) -> void:
	position = perch.point()
	if position.distance_to(boat) < flee_range:
		_take_off(boat)
	elif _state_time > _restless_in:
		# Now and then one hops off for a turn round the sky by itself.
		_take_off(boat, _rng.randf_range(15.0, 25.0))


func _take_off(boat: Vector3, away_for: float = -1.0) -> void:
	state = State.TAKING_OFF
	_state_time = 0.0
	away_seconds = away_for if away_for > 0.0 else _rng.randf_range(25.0, 45.0)
	var from: Vector3 = position - boat
	var flat: Vector2 = Vector2(from.x, from.z)
	if flat.length() < 0.1:
		flat = Vector2.from_angle(_rng.randf() * TAU)
	flat = flat.normalized()
	_away = Vector3(flat.x, 0.0, flat.y)
	velocity = _away * 1.5 + Vector3.UP * 2.0
	# The loop is centred away from the boat, high above the perch.
	circuit_centre = Vector2(position.x, position.z) + flat * 10.0
	circuit_radius = _rng.randf_range(10.0, 14.0)
	circuit_height = loop_height(circuit_centre, circuit_radius,
			position.y + _rng.randf_range(FLUSHED_HEIGHT.x, FLUSHED_HEIGHT.y), _ground())
	turn_direction = 1.0 if _rng.randf() < 0.5 else -1.0
	took_off.emit()


func _step_taking_off(delta: float) -> void:
	var desired: Vector3 = (_away * 0.6 + Vector3.UP * 0.7).normalized() * FLY_SPEED
	velocity = velocity.lerp(desired, 1.0 - exp(-2.5 * delta))
	position += velocity * delta
	if _state_time > TAKE_OFF_SECONDS:
		state = State.CIRCLING
		_state_time = 0.0


func _step_circling(delta: float, boat: Vector3, wind: WindModel) -> void:
	var centre: Vector2 = _loop_centre(wind)
	# Chase a point on the loop a little ahead of where it is round it, which
	# settles it onto the loop and keeps it going round.
	var at: float = (Vector2(position.x, position.z) - centre).angle()
	var ahead: float = at + turn_direction * 0.7
	var bob: float = 1.2 * sin(_age * 0.4 + float(seed_value))
	var target: Vector3 = Vector3(
			centre.x + cos(ahead) * circuit_radius, circuit_height + bob,
			centre.y + sin(ahead) * circuit_radius)
	var desired: Vector3 = (target - position).normalized() * FLY_SPEED
	velocity = velocity.lerp(desired, 1.0 - exp(-3.0 * delta))
	position += velocity * delta
	if perch != null and _state_time > away_seconds \
			and perch.point().distance_to(boat) > flee_range * SETTLE_RANGE_FACTOR:
		state = State.LANDING
		_state_time = 0.0


func _step_landing(delta: float, boat: Vector3) -> void:
	var spot: Vector3 = perch.point()
	if spot.distance_to(boat) < flee_range:
		# The boat's back: round again.
		state = State.CIRCLING
		_state_time = 0.0
		away_seconds = 12.0
		return
	var to: Vector3 = spot - position
	var distance: float = to.length()
	if distance < 0.15 or velocity.length() * delta >= distance:
		position = spot
		velocity = Vector3.ZERO
		state = State.PERCHED
		_state_time = 0.0
		_restless_in = _rng.randf_range(70.0, 160.0)
		if is_inside_tree():
			_treads.stand(-global_basis.z)
		settled.emit()
		return
	var speed: float = clampf(distance * 0.8, 1.2, FLY_SPEED)
	velocity = velocity.lerp(to / distance * speed, 1.0 - exp(-4.0 * delta))
	position += velocity * delta


## Where the middle of the loop is now: it drifts a little downwind (only so
## far as [constant MAX_DRIFT]).
func _ground() -> Terrain3D:
	return GroundSnap.terrain_in(get_tree() if is_inside_tree() else null)


func _loop_centre(wind: WindModel) -> Vector2:
	return circuit_centre + wind.direction() * minf(wind.push() * DRIFT, MAX_DRIFT)


## Turns and flaps it to suit what it's doing.
func _pose(delta: float, wind: WindModel) -> void:
	var flapping: bool = false
	var flap: float = 1.25
	var spread: float = 0.45
	if state == State.PERCHED:
		# Wings folded, facing into the wind.
		var into: Quaternion = Basis.looking_at(-wind.direction3(), Vector3.UP).get_rotation_quaternion()
		basis = Basis(basis.get_rotation_quaternion().slerp(into, 1.0 - exp(-4.0 * delta)))
	else:
		spread = 1.0
		if velocity.length() > 0.1:
			var level: Vector3 = Vector3(velocity.x, velocity.y * 0.5, velocity.z)
			var face: Basis = Basis.looking_at(level.normalized(), Vector3.UP)
			if state == State.CIRCLING:
				# Lean into the turn.
				face = face * Basis(Vector3.BACK, -0.35 * turn_direction)
			basis = Basis(basis.get_rotation_quaternion().slerp(
					face.get_rotation_quaternion(), 1.0 - exp(-6.0 * delta)))
		flapping = _is_flapping()
		if flapping and _art == null:
			_flap_phase += delta * TAU * (5.0 if state == State.TAKING_OFF else 3.2)
			flap = sin(_flap_phase) * 0.6 + 0.1
		else:
			flap = 0.12
	if _art != null:
		return
	_wing_right.rotation.z = flap
	_wing_left.rotation.z = -flap
	_wing_right.scale.x = spread
	_wing_left.scale.x = spread


# Circling gulls glide, flapping in bursts; the rest beat steadily.
func _is_flapping() -> bool:
	return state != State.PERCHED and (state != State.CIRCLING
			or sin(_age * 0.5 + float(seed_value)) > 0.55)


func _build() -> void:
	var white: StandardMaterial3D = _material(Color(0.93, 0.92, 0.88))
	var grey: StandardMaterial3D = _material(Color(0.74, 0.76, 0.78))
	grey.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beak: StandardMaterial3D = _material(Color(0.88, 0.62, 0.22))
	var back: StandardMaterial3D = _material(Color(0.6, 0.64, 0.68))
	var tip: StandardMaterial3D = _material(Color(0.22, 0.24, 0.28))
	tip.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(_sphere(), Vector3(0.0, 0.17, 0.0), Vector3(0.28, 0.26, 0.64), white)
	_add(_sphere(), Vector3(0.0, 0.23, 0.06), Vector3(0.26, 0.15, 0.5), back)
	_add(_sphere(), Vector3(0.0, 0.27, -0.33), Vector3(0.17, 0.17, 0.19), white)
	_add(_box(Vector3(0.03, 0.03, 0.13)), Vector3(0.0, 0.26, -0.46), Vector3.ONE, beak)
	_add(_box(Vector3(0.16, 0.025, 0.22)), Vector3(0.0, 0.15, 0.36), Vector3.ONE, grey)
	_wing_right = _wing(1.0, grey, tip)
	_wing_left = _wing(-1.0, grey, tip)


func _wing(side: float, material: Material, tip: Material) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = Vector3(0.1 * side, 0.22, 0.0)
	add_child(pivot)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.52, 0.34)
	quad.orientation = PlaneMesh.FACE_Y
	var inner: MeshInstance3D = MeshInstance3D.new()
	inner.mesh = quad
	inner.position = Vector3(0.26 * side, 0.0, 0.0)
	inner.material_override = material
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(inner)
	# Dark wingtips, a little narrower and swept back.
	var end: QuadMesh = QuadMesh.new()
	end.size = Vector2(0.26, 0.26)
	end.orientation = PlaneMesh.FACE_Y
	var outer: MeshInstance3D = MeshInstance3D.new()
	outer.mesh = end
	outer.position = Vector3(0.65 * side, 0.0, 0.04)
	outer.material_override = tip
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(outer)
	return pivot


func _add(mesh: Mesh, at: Vector3, scaled: Vector3, material: Material) -> void:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.scale = scaled
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _sphere() -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return mesh


func _material(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 1.0
	return material
