extends Node
## The headland's goats by the clock (#1239): out with the sun, down for the night under the cliff,
## and once each morning the big one lies across the path to the hives, until you have met her.
##
## Where they are is never saved. That she has been met, fed or milked today is
## ([constant MET], [constant FED], [constant MILKED]).

const Milking = preload("res://scripts/first_voyage/days/goat_milking.gd")
const MorningFind = preload("res://scripts/first_voyage/days/morning_find.gd")
const MET: StringName = &"home_goat_met_day"
const FED: StringName = &"home_goat_fed_day"
const MILKED: StringName = &"home_goat_milked_day"
const UP: float = 6.0 * 60.0
const DOWN: float = 20.0 * 60.0 + 30.0
## She is in the way between these, in minutes.
const IN_THE_WAY: Vector2 = Vector2(7.0 * 60.0, 18.0 * 60.0)

var herd: Array[Goat] = []
## The one who gives milk, and lies in the way.
var nanny: Goat
var kid: GoatKid
## Whether something in the story is sending the player to the hives. Then she isn't in the way.
var is_wanted_there: Callable = func() -> bool: return false
## Kale has been put down for her and she is on her way to it. What is kept says she has had it,
## so nobody who stops here loses it.
var is_promised: bool = false

## The milking, and the kale it takes.
var milking: Milking
var patch: MorningFind

var _supper: Node = null
var _village: VillageDay
var _beds: Node3D
var _across: Marker3D
var _are_down: bool = false


func setup(world: Node, village: VillageDay) -> void:
	_village = village
	var home: Node = world.get_node(^"Wildlife/HeadlandGoats")
	_beds = home.get_node(^"Beds") as Node3D
	_across = home.get_node(^"AcrossThePath") as Marker3D
	for node: Node in home.get_children():
		if node is Goat:
			herd.append(node as Goat)
	nanny = home.get_node(^"Nanny") as Goat
	kid = home.get_node_or_null(^"Kid") as GoatKid
	milking = home.get_node(^"Milking") as Milking
	patch = home.get_node(^"SeaKale") as MorningFind
	nanny.fed.connect(_on_fed)
	nanny.rising.connect(_on_rising)
	nanny.longs_for = patch
	village.settled.connect(place)
	place()


## Which morning it is, as the flags count them.
func today() -> int:
	return _village.clock.morning_day()


func is_fed() -> bool:
	return Game.dialogue.value(FED) == today() and not is_promised


func promise_her_supper(supper: Node) -> void:
	is_promised = true
	_supper = supper
	Game.dialogue.set_flag(FED, today())


func is_milked() -> bool:
	return Game.dialogue.value(MILKED) == today()


## She's done being milked, for today or for now.
func let_her_go() -> void:
	nanny.graze()


## Puts them where the clock says at once.
func place() -> void:
	is_promised = false
	if is_instance_valid(_supper):
		_supper.get_parent().queue_free()
	_are_down = _is_night()
	nanny.is_obliging = is_fed() or is_milked()
	for i: int in herd.size():
		if _are_down:
			herd[i].lie_at(_ground(_beds.get_child(i) as Node3D), true)
		else:
			herd[i].graze_at_once()
	if _should_lie():
		nanny.lie_at(_ground(_across))
	elif _should_wait():
		nanny.wait_at_once(_ground(milking))


func _process(_delta: float) -> void:
	if _village == null:
		return
	# Something else had it before she got there. You still fed her.
	if is_promised and not is_instance_valid(_supper) and nanny.mood == Goat.Mood.GRAZING:
		_on_fed()
	if _is_night() != _are_down:
		_are_down = not _are_down
		nanny.is_obliging = is_fed() or is_milked()
		for i: int in herd.size():
			if _are_down:
				herd[i].go_to_bed(_ground(_beds.get_child(i) as Node3D))
			else:
				herd[i].graze()
	elif nanny.mood == Goat.Mood.LYING and is_wanted_there.call():
		nanny.graze()
	elif nanny.mood == Goat.Mood.GRAZING and _should_lie():
		nanny.lie_across(_ground(_across))
	elif nanny.mood == Goat.Mood.GRAZING and _should_wait():
		nanny.wait_at(_ground(milking))


func _is_night() -> bool:
	var now: float = _village.clock.now()
	return now < UP or now >= DOWN


func _should_lie() -> bool:
	var now: float = _village.clock.now()
	return Game.dialogue.value(MET) != today() and now > IN_THE_WAY.x and now < IN_THE_WAY.y \
			and not nanny.is_obliging and not is_wanted_there.call()


# Fed, and not milked yet: she knows what comes next.
func _should_wait() -> bool:
	return is_fed() and not is_milked() and not _is_night()


func _ground(mark: Node3D) -> Transform3D:
	var at: Transform3D = mark.global_transform
	at.origin.y = Footing.under(nanny, at.origin)
	return at


func _on_fed() -> void:
	is_promised = false
	Game.dialogue.set_flag(FED, today())


# Got up from the path, and that's her done for the day.
func _on_rising() -> void:
	if _village.clock.now() > IN_THE_WAY.x and not _is_night():
		Game.dialogue.set_flag(MET, today())
