class_name BigFish
extends TugCatch
## The one worth the chain (#873): a big mackerel out past where you can wade. A loud noise
## makes it bolt, and food in the water brings it in. Hooked, it's [FishTug]'s to move.

signal bolted

enum State {
	SWIMMING,
	BOLTING,
	HOOKED,
	## Caught, or got away: another comes in time.
	GONE,
}

const LOOK: Shader = preload("res://shaders/fish.gdshader")
const LENGTH: float = 1.5
const CRUISE: float = 1.1
const BOLT: float = 6.5
const BOLT_SECONDS: float = 7.0
const RETURNS_AFTER: float = 20.0
## The least water it will come into, and how deep it swims, in metres.
const LEAST: float = 0.65
const SWIM_DEPTH: float = 0.45
## How often it rolls at the top, so you can tell it's there, how long that takes, and how
## far its back comes out of the water. In seconds and metres.
const ROLL_EVERY: float = 5.0
const ROLL_SECONDS: float = 1.5
const ROLL_ABOVE: float = 0.16
## How fast it goes back under if something stops it partway, per second.
const ROLL_BREAK: float = 9.0

@export var cove: FishingCove
@export var player: Player3D
## Where it spends its time, across and out from the shoreline, and how far it roams.
@export var home: Vector2 = Vector2(3.0, 18.0)
@export var roam: Vector2 = Vector2(7.0, 2.0)
@export var appetite: Appetite

var state: State = State.SWIMMING

var _time: float = 0.0
var _left: float = 0.0
var _going: Vector3 = Vector3.RIGHT
var _from: Vector3 = Vector3.ZERO
var _meal: Smell = null
var _meal_time: float = 0.0
var _body: MeshInstance3D = null
# How long until it rolls, and how far through it is: below 0 while it isn't.
var _until_roll: float = 2.0
var _roll: float = -1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(GROUP)
	add_to_group(Sneaker.EARS)
	_body = MeshInstance3D.new()
	_body.mesh = FishShoal.fish_mesh()
	_body.scale = Vector3.ONE * LENGTH
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"back_color", Color(0.05, 0.12, 0.17))
	look.set_shader_parameter(&"belly_color", Color(0.62, 0.64, 0.74))
	look.set_shader_parameter(&"glow", 0.12)
	look.set_shader_parameter(&"wag_speed", 6.0)
	_body.material_override = look
	add_child(_body)
	global_position = _place(_haunt())


func _physics_process(delta: float) -> void:
	_time += delta
	_roll_over(delta)
	match state:
		State.SWIMMING:
			_feed(delta)
			var goal: Vector3 = _haunt()
			if is_instance_valid(_meal):
				var turn: float = _time * 1.1
				goal = _meal.global_position + Vector3(cos(turn), 0, sin(turn)) * 0.9
			_swim(goal, CRUISE, 2.0, delta)
		State.BOLTING:
			_left -= delta
			var away: Vector3 = Shoal._flat(global_position - _from).normalized() * 6.0
			var out: Vector3 = cove.to_local(global_position + away)
			out.z = cove.reach - 3.0
			_swim(cove.to_global(out), BOLT if _left > BOLT_SECONDS - 1.5 else CRUISE, 7.0, delta)
			if _left <= 0.0:
				state = State.SWIMMING
		State.GONE:
			_left -= delta
			if _left <= 0.0:
				_come_back()


func can_be_hooked() -> bool:
	return state in [State.SWIMMING, State.BOLTING]


## Where the hook takes it.
func mouth() -> Vector3:
	return global_position - global_basis.z * LENGTH * 0.45


func hear(where: Vector3, metres: float) -> void:
	if can_be_hooked() and Shoal._flat(global_position - where).length() < metres:
		if state != State.BOLTING:
			bolted.emit()
		state = State.BOLTING
		_left = BOLT_SECONDS
		_from = where
		_meal = null


func hook() -> void:
	state = State.HOOKED
	_meal = null


## The hook slipped, or whoever had it let go.
func get_away() -> void:
	if state != State.HOOKED:
		return
	state = State.BOLTING
	_left = BOLT_SECONDS
	_from = player.global_position
	# It swims on from how the chain had it: only its body still has to roll level and sink.
	var held: Transform3D = _body.global_transform
	_going = Shoal._flat(-global_basis.z).normalized() * CRUISE
	lie(_place(global_position), _going if _going.length() > 0.05 else way_out(), 0.0)
	_body.global_transform = held


func land() -> void:
	state = State.GONE
	_left = RETURNS_AFTER
	hide()


## Puts it at [param at], heading [param way], rolled over by [param roll] radians.
func lie(at: Vector3, way: Vector3, roll: float) -> void:
	var up: Vector3 = Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(way, up) * Basis(Vector3.BACK, roll), at)


# Only the body moves, so whoever hooks it or feeds it never notices.
func _roll_over(delta: float) -> void:
	if state != State.SWIMMING:
		_roll = -1.0
		_until_roll = ROLL_EVERY
	elif _roll < 0.0:
		_until_roll -= delta
		if _until_roll <= 0.0:
			_until_roll = ROLL_EVERY
			_roll = 0.0
	else:
		var before: float = _roll
		_roll += delta / ROLL_SECONDS
		for mark: float in [0.3, 0.72]:
			if before < mark and _roll >= mark:
				WaterSplash.make(get_parent(), cove.surface(mouth()), 0.8, false)
		if _roll >= 1.0:
			_roll = -1.0
	if state != State.SWIMMING:
		var under: float = 1.0 - exp(-ROLL_BREAK * delta)
		_body.position = _body.position.lerp(Vector3.ZERO, under)
		_body.rotation = _body.rotation.lerp(Vector3.ZERO, under)
		return
	# Level as it starts up, its nose rising and then falling the way its back is going, and
	# level again by the time it's down.
	var along: float = maxf(_roll, 0.0)
	var up: float = sin(along * PI) * sin(along * PI)
	_body.position.y = up * (SWIM_DEPTH + ROLL_ABOVE)
	_body.rotation = Vector3(sin(along * TAU) * 0.45, 0.0, up * 0.9)


func way_out() -> Vector3:
	return Shoal._flat(cove.global_basis.z).normalized()


func keep_in(at: Vector3) -> Vector3:
	return cove.keep_in(at, 0.4)


func surface_at(at: Vector3) -> float:
	return cove.surface(at).y


func _come_back() -> void:
	state = State.SWIMMING
	_time = 0.0
	global_position = _place(cove.to_global(Vector3(home.x, 0, cove.reach - 3.0)))
	show()


func _haunt() -> Vector3:
	return cove.to_global(Vector3(home.x + sin(_time * 0.17) * roam.x, 0,
			home.y + sin(_time * 0.34) * roam.y))


func _place(at: Vector3) -> Vector3:
	var next: Vector3 = cove.keep_in(at, LEAST)
	next.y = cove.surface(next).y - SWIM_DEPTH
	return next


func _swim(goal: Vector3, pace: float, turns: float, delta: float) -> void:
	var wanted: Vector3 = Shoal._flat(goal - global_position).limit_length(1.0) * pace
	_going = _going.lerp(wanted, 1.0 - exp(-turns * delta))
	global_position = _place(global_position + _going * delta)
	if _going.length() > 0.05:
		lie(global_position, turned(_going, delta), 0.0)


func _feed(delta: float) -> void:
	if appetite == null:
		return
	if not is_instance_valid(_meal) or not _meal.is_in_group(Smell.GROUP):
		_meal_time = 0.0
		_meal = appetite.best(get_tree(), global_position, player.global_position,
				func(smell: Smell) -> bool:
					return smell.lying and cove.depth(smell.global_position) > LEAST)
		return
	if Shoal._flat(_meal.global_position - global_position).length() > 1.6:
		return
	_meal_time += delta
	if _meal_time > appetite.seconds_for(_meal.item.item):
		_meal.take()
