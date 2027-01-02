class_name WatchSignal
extends Node
## The Watch sees the white arch too. When the player picks it out through the glass on the hill,
## whoever has the post stays at it, and one other who's up and free goes to the signal lamp, or
## Wilf does it from the deck if the watch is his. The signal book's page for that
## pennant says to report at once and not to answer.
##
## It happens once. That they've seen it, and that they've reported it, are both story flags, so the
## rest of the garrison's talk and habits follow from those; if the voyage is put away between the
## two, somebody goes to the lamp again when it's loaded.

## They have seen the arch.
signal sighted
## The lamp has sent it.
signal sent

const SEEN: StringName = &"home_watch_seen"
const SENT: StringName = &"home_watch_sent"
## Long and short, for the lamp: what the book says to send.
const PATTERN: String = "--. .- .-. ..-."
const SENDING: StringName = &"Lamp_Signal"
## How long the lamp is worked, in seconds.
const SECONDS: float = 14.0
## Who goes, if they can. Wilf knows the book by heart; Bram only when there's nobody else.
const WHO_GOES: Array[StringName] = [&"Wilf", &"Sarr", &"Bram"]

var signaller: StringName = &""

var _village: VillageDay
var _relief: WatchRelief
var _clock: VoyageClock
var _house: Node3D
var _exchange: Exchange = Exchange.new()
var _left: float = 0.0
var _is_sending: bool = false


func setup(village: VillageDay, clock: VoyageClock, relief: WatchRelief, house: Node3D) -> void:
	_village = village
	_clock = clock
	_relief = relief
	_house = house
	village.taken.connect(func(who: StringName) -> void:
		if who == signaller:
			_let_go())
	village.settled.connect(_let_go)


## The Returners' flag has been seen from the island. Returns whether that was news.
func sight() -> bool:
	if Game.dialogue.is_set(SEEN):
		return false
	Game.dialogue.set_flag(SEEN)
	sighted.emit()
	return true


func is_due() -> bool:
	return Game.dialogue.is_set(SEEN) and not Game.dialogue.is_set(SENT)


## Whether somebody is at the lamp, working it.
func is_sending() -> bool:
	return _is_sending


## The last flash of it, for a test that hasn't all day.
func hurry() -> void:
	_left = minf(_left, 0.1)


func _physics_process(delta: float) -> void:
	if _village == null:
		return
	if signaller == &"":
		_exchange.go_on()
		if is_due() and not _relief.is_handing_over():
			_send_somebody()
		return
	if _is_sending:
		_work_the_lamp(delta)
	elif not _is_there_for_it(signaller) or not _village.belongs_at(signaller, _lamp()):
		# Their day moved on before they got there, perhaps: somebody is sent again.
		_let_go()
	elif _village.has_come(signaller) and _is_free(signaller):
		_begin()


func _send_somebody() -> void:
	var who: StringName = _choose()
	if who == &"":
		return
	var lamp: Node3D = _lamp()
	if lamp == null:
		return
	signaller = who
	_village.stand_at(who, lamp)


func _lamp() -> Node3D:
	return _house.get_node_or_null(^"Marks/SignalLamp") as Node3D


# Whoever is up and about, but not the one with the watch, unless that's Wilf.
func _choose() -> StringName:
	if _relief.holder == &"Wilf" and _relief.is_kept():
		return &"Wilf"
	for who: StringName in WHO_GOES:
		if who != _relief.holder and _is_there_for_it(who) and not _village.doing(who).post \
				and not _village.is_held(who):
			return who
	return &""


func _is_there_for_it(who: StringName) -> bool:
	return _village.is_about(who) and not _village.is_in_bed(who)


func _is_free(who: StringName) -> bool:
	var body: Crewmate = _village.residents[who].body
	var talk: Conversation = Conversation.find(self)
	return not body.directed and not body.head.is_busy() and not Onlooker.is_busy_reacting(body) \
			and not (talk != null and talk.is_active() and talk.partner == body)


func _begin() -> void:
	_is_sending = true
	_left = SECONDS
	_village.hold(signaller, self)
	_village.residents[signaller].routine.animator.direct(SENDING, &"loop")
	if _house.has_method(&"flash"):
		_house.call(&"flash", PATTERN)
	# They read the page out. With nobody else on the deck they read it to themselves.
	_exchange.begin(WatchRelief.FILE, &"arch", [_village.residents[signaller].body], _clock.total)


func _work_the_lamp(delta: float) -> void:
	_exchange.go_on()
	# Spoken to, they've only looked up from it.
	if not _village.is_about(signaller):
		_let_go()
		return
	_left -= delta
	if _left > 0.0:
		return
	_let_go()
	Game.dialogue.set_flag(SENT)
	sent.emit()


func _let_go() -> void:
	var who: StringName = signaller
	signaller = &""
	_is_sending = false
	_exchange.stop()
	if who == &"" or not _village.residents.has(who):
		return
	_village.release(who, self)
	var one: VillageDay.Resident = _village.residents[who]
	if not one.body.directed:
		one.routine.animator.release_pose()
	if _village.is_about(who) and who == _relief.holder:
		_village.stand_at(who, _relief.post_mark(), false)
	elif _village.is_about(who):
		_village.stand_at(who, null, false)
