extends Node
## The harbour cat by the clock (#1240): about the quay by day, and asleep in Tom's nets. Fed on
## three different days it has chosen the twins. From then on it waits under Nell's lamp of an
## evening, and once it has been stroked there it leads them home and sleeps by the hut.
##
## Where it is is never saved: the clock says, and whether it walked them home tonight
## ([constant WALKED]).

## It has been kind to long enough: it has chosen them.
signal chose_them

const Offering = preload("res://scripts/first_voyage/days/cat_offering.gd")
const MorningFind = preload("res://scripts/first_voyage/days/morning_find.gd")
const FED: StringName = &"home_cat_fed_day"
const TRUST: StringName = &"home_cat_trust"
## It has been stroked at least once, waiting there of an evening.
const MET: StringName = &"home_cat_met"
## It has led them, or gone, to the step once.
const SHOWN: StringName = &"home_cat_shown"
const WALKED: StringName = &"home_cat_walked_day"
## How many days it takes.
const NEEDED: int = 3
## How near it lets you come, in metres, after none, one and two of them. Then, as you like.
const SHY: PackedFloat32Array = [1.5, 1.0, 0.0, 0.0]
## When it goes up to wait, when it gives up once it has been met, and when it is off in the
## morning whether you're up or not, in hours.
const WAITS: float = 17.5
const GIVES_UP: float = 23.0
const OFF: float = 8.0
const DAWN: float = 5.0
## How far from the hut you have gone when you are up and out, in metres.
const OUT: float = 7.0
## How long it sits on the step when it has brought you there by day, in seconds.
const SITS_THERE: float = 40.0
## How near you must still be, when it has eaten, for it to go round your legs, and to be shown
## the step, in metres.
const STILL_HERE: float = 2.6
const IN_SIGHT: float = 10.0
## Where it is when it isn't on its round.
const AT_THE_STEP: StringName = &"step"
const AT_THE_HUT: StringName = &"hut"

var cat: Cat
var trust: Trust = Trust.new(FED, TRUST, NEEDED)
var offering: Offering
## Tom's bucket, and the pinch of bait in it each morning.
var bucket: MorningFind

var _village: VillageDay
var _player: Player3D
var _round: DailyRound
var _step: Node3D
var _hut: Node3D
var _hut_marks: Node3D
## Where it is or is going: a stop's name, or one of the two above.
var _where: StringName = &""
# It is showing them the step by day. The round waits.
var _is_showing: bool = false
var _has_told: bool = false
var _has_left: int = -1
# The day it was last told how hungry it is.
var _knows_day: int = -1


func setup(world: Node, village: VillageDay, player: Player3D) -> void:
	_village = village
	_player = player
	var home: Node = world.get_node(^"Wildlife/HarbourCat")
	cat = home.get_node(^"Cat") as Cat
	_round = home.get_node(^"Round") as DailyRound
	_step = home.get_node(^"UnderTheLamp") as Node3D
	_hut = home.get_node(^"ByTheHut") as Node3D
	_hut_marks = home.get_node(^"WayToTheHut") as Node3D
	offering = home.get_node(^"Offering") as Offering
	bucket = home.get_node(^"Bucket") as MorningFind
	offering.setup(player, self)
	cat.chose.connect(_on_chose)
	cat.ate.connect(func(_what: ItemInstance) -> void: thank())
	village.settled.connect(place)
	place()


## Which morning it is, as the flags count them: two at night is still the night before.
func today() -> int:
	return _village.clock.morning_day()


func is_fed() -> bool:
	return trust.was_kind_on(today())


## Whether it is sitting up for the twins, this evening, under the lamp.
func is_waiting() -> bool:
	return _where == AT_THE_STEP and cat.mood == Cat.Mood.WAITING


## A fish is its own, and so is the day.
func count() -> void:
	trust.be_kind(today())
	_know_them()


## What it does about a fish it has just finished, which says how far they have got.
func thank() -> void:
	match trust.count():
		1:
			cat.let_go()
		2:
			cat.show_held(&"slow_blink", cat.let_go)
		_:
			var away: float = _player.global_position.distance_to(cat.global_position)
			# If they have gone it keeps the step for another day, or they find it there by themselves.
			var then: Callable = _show_the_step if not is_shown() and away < IN_SIGHT \
					else cat.let_go
			if away < STILL_HERE:
				cat.go_round(_player.global_position, then)
			else:
				then.call()


## Whether it has shown them the step already, once and for all.
func is_shown() -> bool:
	return Game.dialogue.is_set(SHOWN)


## Whether it has chosen them and hasn't once been met on the step.
func is_longed_for() -> bool:
	return trust.is_won() and not Game.dialogue.is_set(MET)


## Whether it has had an evening there without them since.
func has_waited() -> bool:
	return Game.dialogue.value(FED) < today()


## Stroked. If it [param was_waiting] up for them, that is what it was waiting for.
func greeted(was_waiting: bool) -> void:
	if not was_waiting:
		cat.let_go()
		return
	Game.dialogue.set_flag(MET)
	Game.dialogue.set_flag(WALKED, today())
	_where = AT_THE_HUT
	cat.lead(_way_to(_hut), _ground(_hut), Cat.SLEEPS)


## Let go of without being stroked. It goes on waiting, if it [param was_waiting].
func sit_up_again(was_waiting: bool) -> void:
	if was_waiting:
		cat.go_and(Cat.SITS, _ground(_step), [], cat.wait_for)
	else:
		cat.let_go()


## Puts it where the clock says at once.
func place() -> void:
	_is_showing = false
	_has_told = false
	_has_left = -1
	_know_them()
	_where = _wanted()
	match _where:
		AT_THE_STEP:
			cat.be_at(Cat.SITS, _ground(_step))
			cat.wait_for()
		AT_THE_HUT:
			cat.be_at(Cat.SLEEPS, _ground(_hut))
		_:
			var stop: RoundStop = _round.at(_hour())
			cat.be_at(stop.doing, _settled(_round.place(stop, today())))


func _process(_delta: float) -> void:
	if _village == null or cat.mood == Cat.Mood.HELD:
		return
	# A new morning, and it is hungry again.
	if _knows_day != today():
		_know_them()
	# Once it has eaten and made up its mind, or as soon as a voyage left in between is taken up.
	if not _has_told and trust.is_won() and not cat.is_at_food():
		_has_told = true
		chose_them.emit()
	if _is_showing:
		return
	if _where == AT_THE_HUT and _hour() < OFF and cat.mood == Cat.Mood.SETTLED \
			and _player.global_position.distance_to(_hut.global_position) > OUT \
			and Game.dialogue.value(WALKED) != today():
		_has_left = today()
	var wanted: StringName = _wanted()
	if wanted == _where or cat.is_at_food():
		return
	var from: StringName = _where
	_where = wanted
	match wanted:
		AT_THE_STEP:
			cat.go_and(Cat.SITS, _ground(_step), _way_to(_step, from), cat.wait_for)
		AT_THE_HUT:
			cat.go_and(Cat.SLEEPS, _ground(_hut), _way_to(_hut, from))
		_:
			var stop: RoundStop = _round.at(_hour())
			var spot: Transform3D = _settled(_round.place(stop, today()))
			cat.go_and(stop.doing, spot, _way(cat.global_position, spot.origin, from))


# Where the clock, and what is remembered, would have it.
func _wanted() -> StringName:
	var hour: float = _hour()
	var walked: int = Game.dialogue.value(WALKED)
	if walked == today():
		return AT_THE_HUT
	if walked > 0 and walked == today() - 1 and hour < OFF and _has_left != today():
		return AT_THE_HUT
	if trust.is_won():
		var is_met: bool = Game.dialogue.is_set(MET)
		if hour >= WAITS and (not is_met or hour < GIVES_UP) or hour < DAWN and not is_met:
			return AT_THE_STEP
	return _round.at(hour).name


func _hour() -> float:
	return _village.clock.now() / 60.0


func _know_them() -> void:
	_knows_day = today()
	cat.shy = SHY[mini(trust.count(), SHY.size() - 1)]
	cat.is_full = is_fed()


func _on_chose(_what: ItemInstance) -> void:
	count()
	offering.worth_keeping.emit()


# It has made up its mind, and there is somewhere it wants them to see.
func _show_the_step() -> void:
	Game.dialogue.set_flag(SHOWN)
	_is_showing = true
	_where = AT_THE_STEP
	if not cat.led.is_connected(_on_shown):
		cat.led.connect(_on_shown, CONNECT_ONE_SHOT)
	cat.lead(_way_to(_step), _ground(_step), Cat.SITS)


func _on_shown() -> void:
	if not _is_showing:
		return
	if _wanted() == AT_THE_STEP:
		_is_showing = false
		cat.wait_for()
		return
	await get_tree().create_timer(SITS_THERE, false).timeout
	_is_showing = false


func _way_to(mark: Node3D, from: StringName = &"") -> PackedVector3Array:
	return _way(cat.global_position, mark.global_position, from, mark == _hut)


# By the village's own paths. They stop short of the hut, and the marks are the rest of the way.
func _way(from: Vector3, to: Vector3, left: StringName = &"",
		to_hut: bool = false) -> PackedVector3Array:
	var marks: PackedVector3Array = []
	for mark: Node in _hut_marks.get_children():
		marks.append((mark as Node3D).global_position)
	var way: PackedVector3Array = []
	if left == AT_THE_HUT and not marks.is_empty():
		marks.reverse()
		way.append_array(marks)
		from = marks[marks.size() - 1]
		way.append_array(_village.paths.route_in_world(from, to))
	elif to_hut and not marks.is_empty():
		way.append_array(_village.paths.route_in_world(from, marks[0]))
		way.append_array(marks)
	else:
		way.append_array(_village.paths.route_in_world(from, to))
	return way


func _ground(mark: Node3D) -> Transform3D:
	return _settled(mark.global_transform)


func _settled(at: Transform3D) -> Transform3D:
	at.origin.y = Footing.under(cat, at.origin)
	return at
