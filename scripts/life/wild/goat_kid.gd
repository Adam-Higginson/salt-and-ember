class_name GoatKid
extends Goat
## A goat's kid (#1239). It goes wherever its [member mother] does, by a longer way, and when she
## lies down it stands on her.

## How far from her it strays, in metres.
const STRAYS: float = 2.6
## How high her back is when she's down, and how far along it stands, in metres.
const ON_TOP: Vector3 = Vector3(0.0, 0.62, -0.12)
## How far into its look in the pail it knocks it, from 0 to 1.
const PEEKS: float = 0.34
const KING: Vector2 = Vector2(7.0, 16.0)

@export var mother: Goat = null

var is_on_top: bool = false

var _is_coming_down: bool = false
var _once_down: Callable


func _ready() -> void:
	super()
	if mother != null:
		mother.rising.connect(_hop_down)


## Goes along [param way], puts its head in [param what] and knocks it, doing [param then] as it
## does.
func visit(way: PackedVector3Array, what: Vector3, then: Callable) -> void:
	mood = Mood.HELD
	walk_via(way, what - way[-1], hurry_pace, func() -> void:
		get_tree().create_timer(long(&"peek") * PEEKS, false).timeout.connect(then)
		act(&"peek", 0.0, func() -> void:
			mood = Mood.GRAZING
			_bleat.call_out()
			_next_thing()))


func graze_at_once() -> void:
	_forget_the_climb()
	super()


func lie_at(place: Transform3D, for_the_night: bool = false) -> void:
	_forget_the_climb()
	super(place, for_the_night)


func startle(from: Vector3) -> void:
	if is_on_top:
		_hop_down()
		return
	super(from)


func _next_thing() -> void:
	if mood != Mood.GRAZING or is_on_top:
		return
	var pick: float = _random.randf()
	if mother == null:
		super()
	elif mother.is_lying() and mother.mood == Mood.LYING and pick < 0.55:
		_climb()
	elif global_position.distance_to(mother.global_position) > STRAYS * 1.6:
		_run_after()
	elif pick < 0.3:
		act(&"skip", long(&"skip") * _random.randi_range(1, 2), _next_thing)
	elif pick < 0.42:
		act(&"butt", 0.0, _next_thing)
	else:
		super()


func _somewhere() -> Vector3:
	if mother == null:
		return super()
	var to: Vector3 = mother.global_position + Vector3.BACK.rotated(Vector3.UP,
			_random.randf() * TAU) * _random.randf_range(1.0, STRAYS)
	to.y = Footing.under(self, to)
	return to


func _run_after() -> void:
	var to: Vector3 = _somewhere()
	if can_walk_to(to):
		walk_via(PackedVector3Array([to]), Vector3.ZERO, hurry_pace, _next_thing)
	else:
		act(&"stand", 1.0, _next_thing)


func _climb() -> void:
	var beside: Vector3 = mother.global_position + mother.basis.x * 0.95 \
			* (1.0 if mother.to_local(global_position).x > 0.0 else -1.0)
	beside.y = Footing.under(self, beside)
	walk_via(PackedVector3Array([beside]), Vector3.ZERO, hurry_pace, func() -> void:
		if mother.mood != Mood.LYING:
			_next_thing()
			return
		is_on_top = true
		hop_to(mother.to_global(ON_TOP), _stand_there))


func _stand_there() -> void:
	_bleat.call_out(0.3)
	act(&"bleat", 0.0, func() -> void:
		act(&"stand", _random.randf_range(KING.x, KING.y), _hop_down))


func _forget_the_climb() -> void:
	is_on_top = false
	_is_coming_down = false
	_once_down = Callable()


# Off her back first, if that is where it is.
func _go_and_lie(place: Transform3D, as_what: Mood) -> void:
	if is_on_top:
		_once_down = _go_and_lie.bind(place, as_what)
		_hop_down()
		return
	super(place, as_what)


func _hop_down() -> void:
	if not is_on_top or _is_coming_down:
		return
	_is_coming_down = true
	var down: Vector3 = global_position + basis.z.slide(Vector3.UP).normalized() * 1.1
	down.y = Footing.under(self, down)
	hop_to(down, func() -> void:
		var next: Callable = _once_down if _once_down.is_valid() else Callable(_next_thing)
		_forget_the_climb()
		next.call())
