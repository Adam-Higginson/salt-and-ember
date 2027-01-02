class_name Hen
extends WalkingAnimal
## An ember hen (#1239): a small stove with opinions. By day she potters about the places she is
## given. At night she wants the warmest thing in the room, and she will have it.
##
## Put markers under a node and give her that as her [member yard]; the marks named
## [code]Dust[/code] are where she bathes. A roost is a marker too, facing the way she is to
## sit. Who she goes in with, and when, is for whoever keeps her ([method potter],
## [method roost], [method sleep_at]), and a [Flock] can lead her.

## She has settled down and gone to sleep.
signal dropped_off
## She has been woken and is not pleased.
signal woken

enum Mood { POTTERING, LED, GOING_UP, ROOSTING }

## How long she sleeps before she stirs, in seconds.
const SLEEPS: Vector2 = Vector2(25.0, 60.0)
const SITS: Vector2 = Vector2(3.0, 11.0)
## She steps out of your way at a walk, and is back at it after this long, in seconds.
const GRUMBLES: float = 2.5
## Her breast and tail glow as she sleeps, brightest as she breathes out. How much, and how fast
## it comes up, a second.
const GLOW: Vector2 = Vector2(0.10, 0.40)
const KINDLES: float = 0.35
const BREATHS: float = 2.5
## How far into [method glare] she shoves, in seconds.
const SHOVES: float = 2.15
## A step higher than this she hops, in metres.
const UP: float = 0.06

## Where she spends the day: the markers under this. Without any, about where she was put.
@export var yard: Node3D = null
## How far from a mark she wanders, in metres.
@export var wanders: float = 0.9

var mood: Mood = Mood.POTTERING
## Keeps her awake a little longer than the rest, in seconds.
var wakeful: float = 0.0
## She sleeps with her cheek on whatever is to her left, and doesn't stir until it moves.
var leans: bool = false

## Where she is going, if she is the one in front: done again after a fright.
var leads: Callable = Callable()

var _home: Transform3D
var _cross: float = 0.0
var _roost: Transform3D
var _sleeping: bool = false
var _ember: StandardMaterial3D = null
var _heat: float = 0.0
var _breath: float = 0.0

@onready var _cluck: WildVoice = $Cluck
@onready var _croon: WildVoice = $Croon
@onready var _alarm: WildVoice = $Alarm
@onready var _scratching: WildVoice = $Scratching


func _ready() -> void:
	super()
	_home = global_transform
	_breath = _random.randf() * BREATHS
	var body: ThirdPartyModel = get_node_or_null(BODY) as ThirdPartyModel
	if body != null and body.model != null:
		_bank(body.model)
	_next_thing()


## Goes back to her day, from wherever she is.
func potter() -> void:
	if mood != Mood.POTTERING:
		mood = Mood.POTTERING
		_next_thing()


## Is out in her yard at once.
func potter_at_once() -> void:
	mood = Mood.POTTERING
	stand_at(Transform3D(Basis(Vector3.UP, _random.randf() * TAU), _somewhere()))
	_next_thing()


## Waits for a [Flock] to lead her. If she was asleep she gets up first, and down to
## [param down], and then does [param then].
func be_led(down: Vector3 = Vector3.INF, then: Callable = Callable()) -> void:
	var was: Mood = mood
	leads = Callable()
	mood = Mood.LED
	_sleeping = false
	if was != Mood.ROOSTING or not down.is_finite():
		halt()
		if then.is_valid():
			then.call()
		return
	act(&"rise", 0.0, func() -> void: hop_to(down, then))


## Goes by [param way] to [param seat], hops up if it is off the ground, and settles there for the
## night.
func roost(way: PackedVector3Array, seat: Transform3D, speed: float = 0.0) -> void:
	mood = Mood.GOING_UP
	_roost = seat
	walk_via(way, Vector3.ZERO, speed, _get_up)


## Gets down from where she is sleeping to [param down], walks to [param to], and settles at
## [param seat], which may be off the ground again.
func move_to(down: Vector3, to: Vector3, seat: Transform3D) -> void:
	mood = Mood.GOING_UP
	leans = false
	_roost = seat
	act(&"rise", 0.0, func() -> void:
		var on: Callable = func() -> void:
			walk_via(PackedVector3Array([to]), Vector3.ZERO, pace * 1.4, _get_up)
		if absf(down.y - global_position.y) > UP:
			hop_to(down, on)
		else:
			on.call())


## Is asleep at [param seat] at once.
func sleep_at(seat: Transform3D) -> void:
	mood = Mood.ROOSTING
	_roost = seat
	stand_at(seat, &"pillow" if leans else &"sleep")
	_heat = 1.0
	_sleep()


func is_asleep() -> bool:
	return mood == Mood.ROOSTING and _sleeping


## Wakes, glares at what is to her left, shoves it ([constant SHOVES] seconds in) and goes back
## to sleep.
func glare() -> void:
	_sleeping = false
	act(&"glare", 0.0, _sleep)
	_alarm.call_out(2.75, 0.8)
	woken.emit()


## Says what she thinks of that.
func complain() -> void:
	_alarm.call_out(0.0, 0.82)
	woken.emit()


## Lifts her head and looks at [param what].
func look_up(what: Vector3) -> void:
	_sleeping = false
	act(&"sit", 60.0, _nod_off)
	look_at_this(what)
	_cluck.call_out(0.4)


## Frightened: whatever she was doing, she does it somewhere else.
func startle(from: Vector3) -> void:
	_alarm.call_out()
	if mood == Mood.ROOSTING or mood == Mood.GOING_UP:
		# She won't give up the warm. She stands up in it and tells you.
		if mood == Mood.ROOSTING:
			_sleeping = false
			act(&"glare", 0.0, _sleep)
		woken.emit()
		return
	_cross = GRUMBLES
	var after: Callable = _next_thing if mood == Mood.POTTERING else _lead_on
	if not bolt(from, _random.randf_range(2.0, 3.4), after):
		act(&"stand", 1.0, after)


func _think(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	_cross = maxf(_cross - delta, 0.0)
	if mood == Mood.ROOSTING:
		if is_asleep() and _croon.is_due(delta):
			_croon.call_out()
	elif _cluck.is_due(delta):
		_cluck.call_out()


func _live(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	_glow(delta)
	if mood != Mood.POTTERING or _cross > 0.0 or is_hopping():
		return
	var away: float = at.distance_to(global_position)
	if speed > 3.0 and minds(away, speed, nerve):
		startle(at)
	elif away < 0.75 and speed > 0.2:
		# Round your feet, with a remark.
		_cross = GRUMBLES
		_cluck.call_out(0.0, 0.85)
		if not bolt(at, 0.9, _next_thing):
			return
		going = hurry_pace * 0.7


# Over her fright. The others wait for whoever is in front, so she has to remember the way.
func _lead_on() -> void:
	act(&"stand", 1.0, func() -> void:
		if mood == Mood.LED and leads.is_valid():
			leads.call())


# One thing after another, and mostly it's the ground that interests her.
func _next_thing() -> void:
	if mood != Mood.POTTERING:
		return
	look_at_this(Vector3.ZERO, false)
	var pick: float = _random.randf()
	if pick < 0.38:
		_wander()
	elif pick < 0.70:
		act(&"peck", 0.0, _next_thing)
	elif pick < 0.88:
		act(&"scratch", 0.0, _next_thing)
		_scratching.call_out(0.35)
	else:
		act(&"stand", _random.randf_range(1.5, 5.0), _next_thing)


func _wander() -> void:
	var to: Vector3 = _somewhere()
	for again: int in 4:
		if can_walk_to(to):
			walk_via(PackedVector3Array([to]), Vector3.ZERO, pace, _look_about.bind(to))
			return
		to = _somewhere()
	act(&"stand", 2.0, _next_thing)


func _look_about(where: Vector3) -> void:
	var dust: Node3D = _nearest_dust(where)
	if dust == null or _random.randf() > 0.5:
		_next_thing()
		return
	act(&"settle", 0.0, func() -> void:
		_scratching.call_out(0.1)
		act(&"dust", long(&"dust") * _random.randi_range(2, 4), func() -> void:
			act(&"rise", 0.0, _next_thing)))


func _somewhere() -> Vector3:
	var middle: Vector3 = _home.origin
	if yard != null and yard.get_child_count() > 0:
		middle = (yard.get_child(_random.randi() % yard.get_child_count()) as Node3D) \
				.global_position
	var to: Vector3 = middle + Vector3.BACK.rotated(Vector3.UP, _random.randf() * TAU) \
			* _random.randf() * wanders
	to.y = Footing.under(self, to)
	return to


func _nearest_dust(where: Vector3) -> Node3D:
	if yard == null:
		return null
	for mark: Node in yard.get_children():
		var spot: Node3D = mark as Node3D
		if mark.name.begins_with("Dust") and spot.global_position.distance_to(where) < wanders + 0.3:
			return spot
	return null


func _get_up() -> void:
	if _roost.origin.y - global_position.y > UP:
		hop_to(_roost.origin, _turn_round)
	else:
		_turn_round()


func _turn_round() -> void:
	walk_via(PackedVector3Array([_roost.origin]), _roost.basis.z, pace, _settle)


func _settle() -> void:
	global_position = _roost.origin
	mood = Mood.ROOSTING
	act(&"settle", 0.0, func() -> void:
		act(&"sit", _random.randf_range(SITS.x, SITS.y) + wakeful, _nod_off))


func _nod_off() -> void:
	look_at_this(Vector3.ZERO, false)
	act(&"drift", 0.0, func() -> void:
		_sleep()
		dropped_off.emit())


func _sleep() -> void:
	_sleeping = true
	act(&"pillow" if leans else &"sleep", _random.randf_range(SLEEPS.x, SLEEPS.y), func() -> void:
		if leans:
			_sleep()
			return
		_sleeping = false
		act(&"sit", _random.randf_range(2.0, 5.0), _nod_off))


# The orange in her feathers, lit from inside, over whatever style she is painted in.
func _bank(model: Node3D) -> void:
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = part as MeshInstance3D
		for surface: int in drawn.mesh.get_surface_count():
			var paint: BaseMaterial3D = drawn.mesh.surface_get_material(surface) as BaseMaterial3D
			if paint == null or paint.emission_texture == null:
				continue
			_ember = StandardMaterial3D.new()
			_ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_ember.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_ember.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_ember.albedo_texture = paint.emission_texture
			_ember.set_meta(&"worn_by", drawn)


func _glow(delta: float) -> void:
	if _ember == null:
		return
	_heat = move_toward(_heat, 1.0 if mood == Mood.ROOSTING else 0.0, KINDLES * delta)
	var drawn: MeshInstance3D = _ember.get_meta(&"worn_by")
	drawn.material_overlay = _ember if _heat > 0.0 else null
	if _heat <= 0.0:
		return
	_breath = fmod(_breath + delta, BREATHS)
	var bright: float = _heat * lerpf(GLOW.x, GLOW.y, 0.5 - 0.5 * cos(_breath / BREATHS * TAU))
	_ember.albedo_color = Color(bright, bright * 0.62, bright * 0.38)
