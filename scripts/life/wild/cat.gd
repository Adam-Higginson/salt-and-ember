class_name Cat
extends WalkingAnimal
## A cat (#1240): it belongs to nobody. It goes about its own day, gets up and moves off when you
## come too near, and stays put only for something held out to it.
##
## Whoever keeps it says where it goes ([method go_and], usually from a [DailyRound]), how near it
## lets people come ([member shy]), and what it has made up its mind about: [method wait_for]
## somebody, or [method lead] them somewhere. With nobody keeping it, it sits where it was put and
## washes.

## It has started for food lying about, which nobody else can have now.
signal chose(what: ItemInstance)
## And has eaten it.
signal ate(what: ItemInstance)
## It has led somebody all the way, or has got there alone.
signal led

enum Mood { SETTLED, GOING, MOVING_OFF, HELD, GOING_TO_EAT, EATING, WAITING, LEADING }

## What it can be told to do when it gets somewhere.
const SITS: StringName = &"sit"
const BEGS: StringName = &"beg"
const WASHES: StringName = &"groom"
const SLEEPS: StringName = &"sleep"
## How long before it will get up for you again, in seconds.
const MOVES_AGAIN: float = 1.2
## How far it goes when you come too near, in metres.
const OFF: float = 3.0
## How often it tries the air for something to eat, in seconds.
const SNIFFS: float = 0.5
## Leading, how far behind you may fall before it stops, how near you must come before it goes
## on, and how long it gives you, in metres and seconds. Any nearer and you hide it from yourself.
const BEHIND: float = 9.0
const CAUGHT_UP: float = 5.0
const GIVES_YOU: float = 14.0
## Nearer than this it goes its fastest, which is how many times the pace its run is drawn at: a
## little more than you can jog.
const CLOSE: float = 2.8
const FLAT_OUT: float = 1.6
## How fast it picks up or eases off, in metres a second each second, and slower than this you
## aren't coming yet, in metres a second.
const PICKS_UP: float = 2.5
const DAWDLING: float = 0.5
## How near the way ahead of it you have to be to have gone in front, in metres.
const ON_THE_WAY: float = 4.0
## How far to one side of the way it goes, in metres, where there's room: straight ahead of you,
## your own back would hide it.
const TO_ONE_SIDE: float = 1.3
## How often it calls while it waits for you, and as it goes, in seconds.
const CALLS: float = 4.5
const CHATS: float = 8.0
## Waiting, how near you are when it knows you, how far you go before it will greet you again, and
## how near it calls out to you now and then, in metres.
const KNOWS_YOU: float = 12.0
const FORGETS: float = 16.0
const CALLS_TO: float = 20.0
## Nearer than this it has you, and needn't call, in metres.
const BESIDE_IT: float = 4.0
## When in its clip its food touches the ground, in seconds.
const LAYS_IT: float = 0.42
## Once it has eaten the sound of it dies away in this long, in seconds.
const SWALLOWS: float = 0.3
## Further from your legs than this it hurries to them, in metres.
const COMES_QUICKLY: float = 1.0
## Begging, how long it is before it asks again, in seconds.
const ASKS: float = 20.0
## A purr that is over dies away in this long, in seconds.
const PURRS_OUT: float = 0.5
## How wide it goes round your legs, how far of the whole way round, and how high a fish lies.
## It gives it up when you have gone this far, in metres.
const ROUND: float = 0.34
const EIGHTHS: int = 6
const LEFT_IT: float = 0.6
const LIES: float = 0.02
## The clips it is already sitting in, which it needn't sit down after.
const SEATED: Array[StringName] = [&"sit", &"sit_down", &"beg", &"groom", &"take", &"stroked",
		&"slow_blink", &"turn_away"]
## Showing you the way it has its tail straight up, where you can see it.
const TAIL_UP: Dictionary[StringName, StringName] = {&"walk": &"walk_proud", &"trot": &"trot_proud",
		&"run": &"run_proud"}
## Clear ground it wants in front of it when it goes off to eat, in metres.
const ELBOW_ROOM: float = 0.8
## Something long, held crosswise.
const ON_ITS_SIDE: Basis = Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))
const ACROSS: Basis = Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
## How much of what it carries is above its jaw, as a share of how deep that is.
const BITES: float = 0.5

## How near you can come before it moves off, in metres. 0 is as near as you like.
@export var shy: float = 1.5
## What it eats.
@export var appetite: Appetite = null
## How far in front of its feet its mouth comes down, in metres.
@export var reach: float = 0.31
## Where its mouth is as it stands, from its feet, in metres.
@export var mouth: Vector3 = Vector3(0.0, 0.342, 0.352)
## Where the top of its head is as it stands, between its ears.
@export var crown: Vector3 = Vector3(0.0, 0.36, 0.12)

var mood: Mood = Mood.SETTLED
## Something it wants is in your bag, and it knows. It doesn't move off.
var is_hopeful: bool = false
## It has eaten, and only sniffs at more. Hungry again, it thinks again about what it left.
var is_full: bool = false:
	set(value):
		if is_full and not value:
			_turned_down.clear()
		is_full = value
## What it is doing here, one of the things it can be told.
var doing: StringName = SITS

var _place: Transform3D
var _moved: float = 0.0
var _sniffed: float = 0.0
var _meal: Smell = null
# It has chosen that one, and it is nobody else's now.
var _is_its_own: bool = false
var _turned_down: Array[int] = []
# Where it was last told to be, and so what it goes back to after a fright: on its way there
# (GOING or LEADING) or there already (SETTLED), the rest of the way, and what it does then.
var _errand: Mood = Mood.SETTLED
var _way: PackedVector3Array = []
var _then_there: Callable = Callable()
var _waited: float = 0.0
var _led_for: float = 0.0
var _is_waiting_up: bool = false
var _knows_you: bool = false
var _asked: float = ASKS
var _is_purring: bool = false
# It is on its way to somebody who has asked, and hasn't sat down yet.
var _is_called: bool = false
# Whose legs it is going round, where they stood, and what it does after.
var _lays_in: float = 0.0
var _is_rubbing: bool = false
var _legs: Vector3 = Vector3.ZERO
var _after_legs: Callable = Callable()
var _carried: Node3D = null
var _jaw: BoneAttachment3D = null
# Where a fright found it. A second one on top of it is the same fright.
var _is_frightened: bool = false
var _fled_from: Vector3 = Vector3.ZERO

@onready var _meow: WildVoice = $Meow
@onready var _hail: WildVoice = $Hail
@onready var _trill: WildVoice = $Trill
@onready var _purr: WildVoice = $Purr
@onready var _munch: WildVoice = $Munch
@onready var _sleepy: WildVoice = $Sleepy
@onready var _scrabble: WildVoice = $Scrabble


func _ready() -> void:
	super()
	_place = global_transform
	_then_there = _settle
	_settle()


## Goes by [param way], in the world, to [param place], and does [param what] there, or
## [param then] if it is given.
func go_and(what: StringName, place: Transform3D, way: PackedVector3Array = [],
		then: Callable = Callable()) -> void:
	doing = what
	_place = place
	_leave()
	_errand = Mood.GOING
	_then_there = then if then.is_valid() else _settle
	_way = way.duplicate()
	_way.append(place.origin)
	_up_and(_go_on)


## Is at [param place] at once, doing [param what].
func be_at(what: StringName, place: Transform3D) -> void:
	doing = what
	_place = place
	_leave()
	_errand = Mood.SETTLED
	_then_there = _settle
	stand_at(place, what)
	mood = Mood.SETTLED
	if what == SLEEPS:
		act(SLEEPS, INF)
	else:
		_next_thing()


## Sits at its place, facing along it, until somebody it knows comes.
func wait_for() -> void:
	_leave()
	_errand = Mood.SETTLED
	_then_there = wait_for
	mood = Mood.WAITING
	_knows_you = false
	_hail.hold_for(_hail.gaps.y)
	if _is_seated():
		act(&"sit", INF)
	else:
		act(&"sit_down", 0.0, func() -> void: act(&"sit", INF))


## Leads the player along [param way], in the world, to [param place], stopping for them when they
## drop behind, and does [param what] there. Left too long, it finishes alone.
func lead(way: PackedVector3Array, place: Transform3D, what: StringName) -> void:
	doing = what
	_place = place
	_leave()
	_errand = Mood.LEADING
	_then_there = _settle
	_way = _beside(way)
	_way.append(place.origin)
	_waited = 0.0
	_trill.call_out()
	_up_and(_go_on)


## Keeps still, facing [param you], doing [param clip] round and round, until [method let_go].
func be_held(clip: StringName, you: Vector3) -> void:
	_leave()
	mood = Mood.HELD
	_turn_to(you, func() -> void: act(clip, INF))


## Plays [param clip] once while it is held, and then [param then].
func show_held(clip: StringName, then: Callable = Callable()) -> void:
	mood = Mood.HELD
	look_at_this(Vector3.ZERO, false)
	act(clip, 0.0, then)


## Trots to [param place], sits down there facing along it, and does [param then].
func come_to(place: Transform3D, then: Callable) -> void:
	_leave()
	_is_called = true
	_up_and(func() -> void:
		mood = Mood.HELD
		walk_via(PackedVector3Array([place.origin]), place.basis.z, hurry_pace, func() -> void:
			act(&"sit_down", 0.0, func() -> void:
				_is_called = false
				then.call())))


## Walks off a little way from [param from] with what it has, and then does [param then] there
## with its back turned.
func take_it_away(from: Vector3, then: Callable) -> void:
	var away: Vector3 = (global_position - from).slide(Vector3.UP).normalized()
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var way: Vector3 = away.rotated(Vector3.UP, turn)
		if can_walk_to(global_position + way * (OFF + ELBOW_ROOM)):
			act(&"get_up", 0.0, func() -> void:
				walk_via(PackedVector3Array([global_position + way * OFF]), way, hurry_pace, then))
			return
	then.call()


## Back to what it was doing, where it is, unless that was sleeping: it has a bed for that.
func let_go() -> void:
	if mood in [Mood.HELD, Mood.EATING] or _is_called:
		_is_called = false
		if doing == SLEEPS and global_position.distance_to(_place.origin) > ELBOW_ROOM:
			_stop_purring()
			_go_back()
		else:
			_settle()


## Has [param what] crosswise in its mouth, until [method put_down].
func carry(what: Node3D) -> void:
	_carried = what
	var rigs: Array[Node] = find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		what.reparent(self, false)
		what.transform = _held(what)
		return
	var rig: Skeleton3D = rigs[0] as Skeleton3D
	_jaw = BoneAttachment3D.new()
	_jaw.bone_name = "Head"
	rig.add_child(_jaw)
	what.reparent(_jaw, false)
	what.transform = _head_at_rest(rig).affine_inverse() * _held(what)


## The top of its head, in the world, whatever its head is doing.
func top_of_its_head() -> Vector3:
	var rigs: Array[Node] = find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return to_global(crown)
	var rig: Skeleton3D = rigs[0] as Skeleton3D
	return (rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Head"))
			* _head_at_rest(rig).affine_inverse() * crown)


## Lays what it has on the ground under its nose and eats it, and then does [param then].
func eat_up(then: Callable) -> void:
	mood = Mood.HELD
	_munch.call_out(LAYS_IT)
	_lays_in = LAYS_IT
	show_held(&"eat", func() -> void:
		_munch.die_away(SWALLOWS)
		if is_instance_valid(_carried):
			_carried.queue_free()
		_carried = null
		then.call())


# Its head goes down with the food still in its mouth, and only then is that on the ground.
func _lay_it_down() -> void:
	if is_instance_valid(_carried):
		_carried.reparent(get_parent(), false)
		var spot: Vector3 = global_position + basis.z.slide(Vector3.UP).normalized() * reach
		spot.y = Footing.under(self, spot) + LIES
		_carried.global_transform = Transform3D(global_basis * ACROSS * ON_ITS_SIDE, spot)
	_let_go_of_jaw()


## Goes round somebody's legs at [param you], rubbing against them as it goes, and then does
## [param then]. If they walk off, it leaves it at that.
func go_round(you: Vector3, then: Callable) -> void:
	mood = Mood.HELD
	var from: Vector3 = (global_position - you).slide(Vector3.UP)
	from = from.normalized() * ROUND if from.length() > 0.05 else Vector3.BACK * ROUND
	# They are on its left all the way, which is the side it leans on.
	var way: PackedVector3Array = _ring(you, from)
	if way.is_empty() or not can_walk_to(you + from):
		then.call()
		return
	var away: float = global_position.distance_to(you + from)
	_trill.call_out()
	purr()
	_legs = you
	_after_legs = then
	_is_rubbing = true
	var quickly: float = hurry_pace if away > COMES_QUICKLY else pace * 1.3
	walk_via(PackedVector3Array([you + from]), Vector3.ZERO, quickly,
			walk_via.bind(way, Vector3.ZERO, pace * 1.3, _leave_their_legs))


func meow() -> void:
	_meow.call_out()


func trill() -> void:
	_trill.call_out()


func purr() -> void:
	_is_purring = true


func is_down() -> bool:
	return mood in [Mood.SETTLED, Mood.WAITING, Mood.HELD]


## Whether there is food it has chosen, or it is looking at some.
func is_at_food() -> bool:
	return _is_its_own or mood in [Mood.EATING, Mood.GOING_TO_EAT]


## Whether it has stopped somewhere on the way and is looking back for you.
func is_waiting_up() -> bool:
	return mood == Mood.LEADING and _is_waiting_up


## Noises only turn its head, and so does what is thrown, which is always food. It takes a blade,
## or somebody flying past or landing beside it.
func alarmed(kind: Commotion.Kind, at: Vector3, metres: float) -> void:
	if kind in [Commotion.Kind.HEARD, Commotion.Kind.NEAR_MISS, Commotion.Kind.STRUCK]:
		if at.distance_to(global_position) <= metres and doing != SLEEPS:
			look_at_this(at)
		return
	super(kind, at, metres)


func startle(from: Vector3) -> void:
	if mood == Mood.HELD or is_hopping():
		return
	if not _is_frightened:
		_fled_from = global_position
		if mood in [Mood.GOING, Mood.LEADING] and is_walking():
			_way = _route.slice(_leg)
	var meal: Smell = _meal if _is_its_own else null
	_is_its_own = false
	_leave()
	_meal = meal
	_is_its_own = meal != null
	_is_frightened = true
	mood = Mood.MOVING_OFF
	_scrabble.call_out(0.1)
	act(&"startle", 0.0, func() -> void:
		if not bolt(from, OFF * 1.6, _after_fright):
			_after_fright())


# It goes on with what it had in mind, rather than forgetting it for the day.
func _after_fright() -> void:
	_is_frightened = false
	if _is_its_own and _is_still_there():
		_go_to_eat()
		return
	_is_its_own = false
	if _errand == Mood.SETTLED:
		_go_back()
		return
	if _way.is_empty():
		_way.append(_place.origin)
	# By the way it knows, which it ran off.
	_way.insert(0, _fled_from)
	_go_on()


func _think(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	_moved = maxf(_moved - delta, 0.0)
	if _lays_in > 0.0:
		_lays_in -= delta
		if _lays_in <= 0.0:
			_lay_it_down()
	if _is_rubbing and at.distance_to(_legs) > LEFT_IT:
		_leave_their_legs()
	_asked += delta
	if _is_purring and not _purr.playing:
		_purr.call_out()
	if mood == Mood.SETTLED and doing == SLEEPS and _sleepy.is_due(delta):
		_sleepy.call_out()
	_sniffed -= delta
	if _sniffed <= 0.0:
		_sniffed = SNIFFS
		_try_the_air(at)
	match mood:
		Mood.LEADING:
			_mind_who_follows(delta, at, speed)
		Mood.WAITING:
			_watch_for(delta, at)


func _live(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	var away: float = at.distance_to(global_position)
	if mood in [Mood.SETTLED, Mood.WAITING] and doing != SLEEPS and doing != WASHES:
		look_at_this(at + Vector3.UP * 1.1, away < 5.0)
	if mood == Mood.SETTLED and not is_hopeful and away < shy and _moved <= 0.0:
		_move_off(at)


# Too near. It doesn't run. It simply isn't there any more, and has its back to you.
func _move_off(at: Vector3) -> void:
	_moved = MOVES_AGAIN
	var away: Vector3 = (global_position - at).slide(Vector3.UP).normalized()
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var way: Vector3 = away.rotated(Vector3.UP, turn)
		var to: Vector3 = global_position + way * OFF
		if can_walk_to(to):
			look_at_this(Vector3.ZERO, false)
			var from_rest: bool = doing == SLEEPS
			doing = SITS if from_rest else doing
			_up_and(func() -> void:
				mood = Mood.MOVING_OFF
				walk_via(PackedVector3Array([to]), way, pace * 1.5, _settle))
			return


# Gets up, if it's down, and then does [param then].
func _up_and(then: Callable) -> void:
	if is_down() and not is_resting():
		mood = Mood.MOVING_OFF
		act(&"get_up", 0.0, then)
	else:
		then.call()


func _settle() -> void:
	mood = Mood.SETTLED
	_stop_purring()
	_moved = MOVES_AGAIN
	if doing == SLEEPS:
		look_at_this(Vector3.ZERO, false)
		_sleepy.call_out()
		act(&"curl_up", 0.0, func() -> void: act(&"sleep", INF))
	elif _is_seated():
		_next_thing()
	else:
		act(&"sit_down", 0.0, _next_thing)


# What a cat does all day.
func _next_thing() -> void:
	if mood != Mood.SETTLED or doing == SLEEPS:
		return
	var clip: StringName = doing
	if _random.randf() < 0.35:
		clip = SITS if doing != SITS else WASHES
	if clip == BEGS and _asked > ASKS:
		_asked = 0.0
		_meow.call_out(0.3)
	act(clip, long(clip, 4.0) * _random.randi_range(1, 2), _next_thing)


func _stop_purring() -> void:
	if _is_purring:
		_is_purring = false
		_purr.die_away(PURRS_OUT)


func _leave() -> void:
	look_at_this(Vector3.ZERO, false)
	if is_instance_valid(_carried):
		_carried.queue_free()
	_carried = null
	_let_go_of_jaw()
	_lays_in = 0.0
	# Nobody else can have what it has chosen, so it is never left lying there.
	if _is_its_own and _is_still_there():
		_meal.take()
	_meal = null
	_is_its_own = false
	_is_waiting_up = false
	_is_frightened = false
	_is_called = false
	_is_rubbing = false
	_stop_purring()


func _is_seated() -> bool:
	return _clips != null and not is_walking() and _clips.current_animation in SEATED


func _leave_their_legs() -> void:
	_is_rubbing = false
	_stop_short()
	_after_legs.call()


func _play(clip: StringName, blend: float = 0.16, rate: float = 1.0) -> void:
	if _is_rubbing and clip == strolls:
		clip = &"rub"
	elif mood == Mood.LEADING and not _is_waiting_up:
		clip = TAIL_UP.get(clip, clip)
	super(clip, blend, rate)


# Nobody is in the way whose legs it has come for.
func _room_from_others(at: Vector3) -> Vector3:
	return Vector3.ZERO if _is_rubbing else super(at)


# As much of the way round as it can get before something is in it.
func _ring(you: Vector3, from: Vector3) -> PackedVector3Array:
	var way: PackedVector3Array = []
	var last: Vector3 = you + from
	last.y = global_position.y
	for i: int in range(1, EIGHTHS + 1):
		var spot: Vector3 = you + from.rotated(Vector3.UP, TAU * i / 8.0)
		spot.y = last.y
		if not can_walk_between(last, spot):
			break
		way.append(spot)
		last = spot
	return way


# Where its head is when it only stands there, in its own space.
func _head_at_rest(rig: Skeleton3D) -> Transform3D:
	return (global_transform.affine_inverse() * rig.global_transform
			* rig.get_bone_global_rest(rig.find_bone("Head")))


# Crosswise, and by the middle, for an item stands on its own origin: clear of the eyes.
func _held(what: Node3D) -> Transform3D:
	what.transform = Transform3D.IDENTITY
	var deep: AABB = ThrownFood.bounds(what)
	return Transform3D(ACROSS, mouth + Vector3.DOWN * (deep.end.y - deep.size.y * BITES))


func _let_go_of_jaw() -> void:
	if _jaw != null:
		_jaw.queue_free()
		_jaw = null


# To the place it was told, and on with what it does there.
func _go_back() -> void:
	_errand = Mood.GOING
	_way = PackedVector3Array([_place.origin])
	if _is_seated():
		act(&"get_up", 0.0, _go_on)
	else:
		_go_on()


func _go_on() -> void:
	if _errand == Mood.LEADING:
		_lead_on()
		return
	mood = Mood.GOING
	walk_via(_way, _place.basis.z, hurry_pace, func() -> void:
		_errand = Mood.SETTLED
		_then_there.call())


func _turn_to(what: Vector3, then: Callable) -> void:
	var way: Vector3 = (what - global_position).slide(Vector3.UP)
	if absf(wrapf(atan2(way.x, way.z) - rotation.y, -PI, PI)) < 0.5:
		then.call()
		return
	walk_via(PackedVector3Array([global_position + way.normalized() * 0.1]), way, pace, then)


# It greets you each time you come, and calls while you are anywhere about.
func _watch_for(delta: float, at: Vector3) -> void:
	var away: float = at.distance_to(global_position)
	if _hail.is_due(delta) and away < CALLS_TO and away > BESIDE_IT:
		_hail.call_out()
	if away > FORGETS:
		_knows_you = false
	if _knows_you or away > KNOWS_YOU or is_resting():
		return
	_knows_you = true
	_hail.call_out()
	_turn_to(at, func() -> void:
		_trill.call_out()
		act(&"greet", long(&"greet", 2.4) * 2.0, func() -> void: act(&"sit_down", 0.0,
				func() -> void: act(&"sit", INF))))


func _lead_on() -> void:
	mood = Mood.LEADING
	_is_waiting_up = false
	look_at_this(Vector3.ZERO, false)
	walk_via(_way, _place.basis.z, hurry_pace, func() -> void:
		_errand = Mood.SETTLED
		_settle()
		led.emit())


# [param way] kept to one side of, the one that has more room, wherever its whole width fits.
func _beside(way: PackedVector3Array) -> PackedVector3Array:
	var best: PackedVector3Array = way
	var most: int = 0
	for side: float in [1.0, -1.0]:
		var shifted: PackedVector3Array = way.duplicate()
		for i: int in way.size():
			var along: Vector3 = way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]
			var out: Vector3 = along.slide(Vector3.UP).normalized().cross(Vector3.UP) * side
			for far: float in [TO_ONE_SIDE, TO_ONE_SIDE * 0.65]:
				if _fits_between(way[i], way[i] + out * far):
					shifted[i] = way[i] + out * far
					shifted[i].y = Footing.under(self, shifted[i])
					break
		_put_back_what_does_not_fit(shifted, way)
		var fitted: int = 0
		for i: int in way.size():
			fitted += int(shifted[i] != way[i])
		if fitted > most:
			most = fitted
			best = shifted
	return best.duplicate()


# Each stretch has to be clear too, not only its ends, and so does the step back onto the way.
func _put_back_what_does_not_fit(shifted: PackedVector3Array, way: PackedVector3Array) -> void:
	var is_settled: bool = false
	while not is_settled:
		is_settled = true
		for i: int in way.size():
			var from: Vector3 = shifted[i - 1] if i > 0 else global_position
			var is_moved: bool = shifted[i] != way[i] or (i > 0 and from != way[i - 1])
			if is_moved and not _fits_between(from, shifted[i]):
				shifted[i] = way[i]
				if i > 0:
					shifted[i - 1] = way[i - 1]
				is_settled = false


func _fits_between(from: Vector3, to: Vector3) -> bool:
	var half: Vector3 = (to - from).slide(Vector3.UP).normalized().cross(Vector3.UP) * room
	return can_walk_between(from, to) and can_walk_between(from + half, to + half) \
			and can_walk_between(from - half, to - half)


# Ahead of you, at your pace. It stops and looks back when you drop behind, and hurries after
# you if you have gone in front.
func _mind_who_follows(delta: float, at: Vector3, speed: float) -> void:
	var away: float = at.distance_to(global_position)
	var is_in_front: bool = _is_past_it(at)
	if _is_waiting_up:
		if fmod(_waited, CALLS) + delta >= CALLS:
			_meow.call_out()
		_waited += delta
		look_at_this(at + Vector3.UP * 1.1)
		if away < CAUGHT_UP or is_in_front or _waited > GIVES_YOU:
			_waited = GIVES_YOU if away >= CAUGHT_UP and not is_in_front else 0.0
			_is_waiting_up = false
			act(&"get_up", 0.0, _lead_on)
	elif is_walking():
		_led_for += delta
		if _led_for > CHATS:
			_led_for = 0.0
			_trill.call_out()
		_way = _route.slice(_leg)
		var wanted: float = lerpf(bolt_pace * FLAT_OUT, hurry_pace,
				clampf((away - CLOSE) / CLOSE, 0.0, 1.0))
		if is_in_front:
			wanted = bolt_pace * FLAT_OUT
		elif speed < DAWDLING:
			wanted = hurry_pace
		going = move_toward(going, wanted, PICKS_UP * delta)
		# It has waited once already and you didn't come: it goes on alone till you do.
		if away < CAUGHT_UP or is_in_front:
			_waited = 0.0
		elif away > BEHIND and _waited < GIVES_YOU and _way.size() > 0:
			_is_waiting_up = true
			_waited = 0.0
			act(&"sit_down", 0.0, func() -> void: act(&"sit", INF))
			_meow.call_out(0.6)


# Whether you are nearer some of the way still to come than you are to it. A bank above you that
# the way goes round to isn't near.
func _is_past_it(at: Vector3) -> bool:
	var away: float = at.distance_to(global_position)
	for point: Vector3 in _way:
		var near: float = at.distance_to(point)
		if near < minf(away, ON_THE_WAY) and absf(point.y - at.y) < 1.0 \
				and point.distance_to(global_position) > near:
			return true
	return false


# Food lying where it can smell it. It has manners: full, it looks, and leaves it to you.
func _try_the_air(you: Vector3) -> void:
	if appetite == null or mood != Mood.SETTLED or doing == SLEEPS:
		return
	var found: Smell = appetite.best(get_tree(), global_position, you, func(smell: Smell) -> bool:
		return smell.lying and not smell.get_instance_id() in _turned_down \
				and can_walk_to(smell.global_position))
	if found == null:
		return
	_meal = found
	_up_and(_go_to_eat)


func _go_to_eat() -> void:
	if not _is_still_there():
		_is_its_own = false
		_settle()
		return
	mood = Mood.GOING_TO_EAT
	var food: Vector3 = _meal.global_position
	var from: Vector3 = (global_position - food).slide(Vector3.UP)
	from = from.normalized() if from.length() > 0.05 else -basis.z
	# Counting it may make it full at once, but this one it has chosen.
	if not is_full and not _is_its_own:
		_is_its_own = true
		_meal.claimed = true
		var lying: Pickup3D = _meal.get_parent() as Pickup3D
		if lying != null:
			lying.give_away()
		chose.emit(_meal.item)
	walk_via(PackedVector3Array([food + from * reach]), -from, hurry_pace, _eat)


func _eat() -> void:
	if not _is_still_there():
		_is_its_own = false
		_settle()
		return
	mood = Mood.EATING
	if not _is_its_own:
		_turned_down.append(_meal.get_instance_id())
		act(&"sniff", 0.0, _settle)
		return
	_munch.call_out(LAYS_IT)
	act(&"eat", long(&"eat", 2.8), func() -> void:
		if _is_still_there():
			var what: ItemInstance = _meal.take()
			_meal = null
			_is_its_own = false
			ate.emit(what)
		_meal = null
		_is_its_own = false
		if mood == Mood.EATING:
			_settle())


func _is_still_there() -> bool:
	return is_instance_valid(_meal) and _meal.is_inside_tree() and _meal.is_in_group(Smell.GROUP)
