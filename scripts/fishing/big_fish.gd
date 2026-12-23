class_name BigFish
extends Node3D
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

const GROUP: StringName = &"big_fish"
const LOOK: Shader = preload("res://shaders/fish.gdshader")
const LENGTH: float = 1.2
const CRUISE: float = 1.1
const BOLT: float = 6.5
const BOLT_SECONDS: float = 7.0
const RETURNS_AFTER: float = 20.0
## The least water it will come into, and how deep it swims, in metres.
const LEAST: float = 0.65
const SWIM_DEPTH: float = 0.26

@export var cove: FishingCove
@export var player: Player3D
## What you get for landing it.
@export var item: Item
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


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(GROUP)
	add_to_group(Sneaker.EARS)
	_body = MeshInstance3D.new()
	_body.mesh = FishShoal.fish_mesh()
	_body.scale = Vector3.ONE * LENGTH
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"back_color", Color(0.05, 0.24, 0.24))
	look.set_shader_parameter(&"belly_color", Color(0.72, 0.86, 0.78))
	look.set_shader_parameter(&"glow", 0.5)
	look.set_shader_parameter(&"wag_speed", 6.0)
	_body.material_override = look
	add_child(_body)
	global_position = _place(_haunt())


func _physics_process(delta: float) -> void:
	_time += delta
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


func land() -> void:
	state = State.GONE
	_left = RETURNS_AFTER
	hide()


## Puts it at [param at], heading [param way], rolled over by [param roll] radians.
func lie(at: Vector3, way: Vector3, roll: float) -> void:
	var up: Vector3 = Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(way, up) * Basis(Vector3.BACK, roll), at)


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
		lie(global_position, _going, 0.0)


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
