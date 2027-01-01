class_name WatchRelief
extends Node
## Who has the watch. The harbour's post is kept day and night by three people in turn, and never
## left empty: whoever has it stays until somebody has come, heard how things are and taken it.
##
## Two things that are usually the same: who is [b]on duty[/b] comes from the clock
## ([method on_duty]), and who [b]holds the post[/b] is a fact of its own ([member holder]). While a
## relief is late they differ, and the old guard waits for as long as it takes.
##
## The [VillageDay] walks people about. This only tells it who may not leave, and brings the two
## together at the house's [code]Post[/code] and [code]Handover[/code] marks. Somebody is keeping
## the post on a [DayBlock] with [member DayBlock.post] on.

## [param to] has the post from now on. [param from] is empty if nobody had it.
signal relieved(from: StringName, to: StringName)
## The log is passed across, at the moment their hands meet.
signal handed_over(from: StringName, to: StringName)

enum Part {
	## One of them has the post and nobody has come.
	KEEPING,
	## The relief is nearly there, and the guard comes to meet them.
	CALLED,
	## They're telling each other how things are.
	TALKING,
	## The log goes across.
	HANDING,
	## The new guard has gone to it, and the old one is about to leave.
	PARTING,
}

## When each one's watch begins, in minutes since midnight.
const WATCHES: Dictionary[StringName, int] = {&"Bram": 4 * 60, &"Sarr": 12 * 60, &"Wilf": 20 * 60}
## The file of what they say.
const FILE: StringName = &"watch_talk"
## The guard comes to meet the relief when they're this near, in metres.
const COMES_WITHIN: float = 7.0
## How long after the hour a relief is late enough to mention, in minutes by the clock.
const LATE: float = 10.0
## How long before the hour a relief may take over, in minutes: the watch is theirs from then.
const EARLY: float = 30.0
## Seconds to hand the log over by somebody with no clip for it.
const PLAINLY: float = 1.4
## Seconds the old guard stays once the new one has gone to it, and a breath after being
## interrupted.
const LINGER: float = 2.5
const BREATH: float = 2.0
## Interrupted after this many seconds of it, they've said enough to hand over.
const ENOUGH_SAID: float = 5.0

var holder: StringName = &""
var part: Part = Part.KEEPING
var exchange: Exchange = Exchange.new()

var _village: VillageDay
var _clock: VoyageClock
var _post: Node3D
var _relief: StringName = &""
var _left: float = 0.0
## Who has just been relieved, until their day moves on. A relief can come before the hour, when by
## the clock the old guard would still do for the next one.
var _gone_off: StringName = &""
## They've said it already, and were interrupted before the log went across.
var _told: bool = false
## They've saluted: nobody does it twice.
var _greeted: bool = false
var _talked_for: float = 0.0
## Whether the guard has mentioned this relief being late.
var _said_late: bool = false


## [param post] is where the guard stands for the handover, and between one thing and the next.
func setup(village: VillageDay, clock: VoyageClock, post: Node3D) -> void:
	_village = village
	_clock = clock
	_post = post
	village.moved_on.connect(_on_moved_on)
	village.taken.connect(_on_taken)
	village.settled.connect(begin_again)
	begin_again()


## Where the guard stands between one thing and the next.
func post_mark() -> Node3D:
	return _post


## Who ought to have the watch, by the clock.
func on_duty() -> StringName:
	return on_duty_at(_clock.now())


static func on_duty_at(minute: float) -> StringName:
	var who: StringName = &""
	var latest: int = -1
	var last_of_all: StringName = &""
	var last: int = -1
	for name: StringName in WATCHES:
		if WATCHES[name] <= minute and WATCHES[name] > latest:
			latest = WATCHES[name]
			who = name
		if WATCHES[name] > last:
			last = WATCHES[name]
			last_of_all = name
	return who if who != &"" else last_of_all


## Whether somebody is really there: the holder, and not away with a story.
func is_kept() -> bool:
	return holder != &"" and _can_stand(holder)


## How many minutes ago the one on duty should have taken over, or 0 if they have.
func minutes_late() -> float:
	if _village == null or holder == on_duty() or holder == &"":
		return 0.0
	# They took over in good time, and it isn't the hour yet.
	if holder == on_duty_at(fposmod(_clock.now() + EARLY, float(VoyageClock.DAY))):
		return 0.0
	return fposmod(_clock.now() - float(WATCHES[on_duty()]), float(VoyageClock.DAY))


## Whether a handover is under way.
func is_handing_over() -> bool:
	return part in [Part.TALKING, Part.HANDING, Part.PARTING]


## The clock's own answer, all at once: whoever is on duty has the post, and nobody is halfway through
## anything. For a loaded voyage, a sleep, or a jump.
func begin_again() -> void:
	exchange.stop()
	part = Part.KEEPING
	_relief = &""
	_left = 0.0
	_gone_off = &""
	_told = false
	_greeted = false
	_said_late = false
	holder = on_duty()
	for who: StringName in WATCHES:
		_village.release(who, self)
		_village.post(who, who == holder)
	if _can_stand(holder):
		_village.put_at(holder, _post)
	else:
		holder = &""
	for who: StringName in WATCHES:
		if who != holder and _can_stand(who):
			_village.stand_at(who, null)


func _physics_process(delta: float) -> void:
	if _village == null:
		return
	_left -= delta
	match part:
		Part.KEEPING:
			_keep()
		Part.CALLED:
			_meet()
		Part.TALKING:
			_talked_for += delta
			if _is_interrupted():
				_break_off()
			elif not exchange.go_on():
				_told = true
				_hand_over()
		Part.HANDING:
			if _is_interrupted():
				_break_off()
			elif _left <= 0.0:
				_take_it()
		Part.PARTING:
			if _left <= 0.0:
				_part_company()


func _keep() -> void:
	var next: StringName = _whoever_has_come()
	if not is_kept():
		# Nobody there to hear it from: whoever gets there first just takes it.
		if next != &"" and _village.has_come(next):
			_take_the_empty_post(next)
		return
	if next != &"":
		_told = _told and next == _relief
		_greeted = _greeted and next == _relief
		_relief = next
		part = Part.CALLED
		_village.stand_at(holder, _post)
		# The round of a watch isn't theirs until the watch is.
		_village.stand_at(next, null)
	elif not _said_late and minutes_late() >= LATE and _is_free(holder):
		_said_late = true
		exchange.begin(FILE, &"late", [_body(holder)], _clock.total)
	else:
		exchange.go_on()


# Both have to be standing there, facing, with nothing else on.
func _meet() -> void:
	if not is_kept():
		part = Part.KEEPING
		return
	if not _can_stand(_relief):
		_relief = &""
		part = Part.KEEPING
		_village.stand_at(holder, _post, false)
		return
	if _left > 0.0 or not _village.has_come(holder) or not _village.has_come(_relief) \
			or not _is_free(holder) or not _is_free(_relief):
		return
	_village.hold(holder, self)
	_village.hold(_relief, self)
	_body(holder).face_towards(_body(_relief).global_position)
	_body(_relief).face_towards(_body(holder).global_position)
	if _told:
		_hand_over()
		return
	if not _greeted:
		_animator(_relief).play_once(&"Salute")
	_greeted = true
	_talked_for = 0.0
	part = Part.TALKING
	exchange.begin(FILE, &"relief", [_body(holder), _body(_relief)], _clock.total)


func _hand_over() -> void:
	part = Part.HANDING
	_left = maxf(maxf(_animator(holder).play_once(&"Report"),
			_animator(_relief).play_once(&"Receive")), PLAINLY)
	handed_over.emit(holder, _relief)


# The new guard has it, and goes to it. Only then does the old one leave.
func _take_it() -> void:
	var old: StringName = holder
	holder = _relief
	_relief = old
	_gone_off = old
	_village.post(holder, true)
	_village.release(holder, self)
	_body(holder).rest()
	_village.stand_at(holder, _post, false)
	_village.residents[holder].routine.set_off()
	part = Part.PARTING
	_left = LINGER
	_said_late = false
	relieved.emit(old, holder)


func _part_company() -> void:
	part = Part.KEEPING
	_village.release(_relief, self)
	_village.post(_relief, false)
	if _body(_relief) != null and not _village.is_lent(_relief):
		_body(_relief).rest()
	_relief = &""
	_told = false
	_greeted = false
	_talked_for = 0.0


func _take_the_empty_post(who: StringName) -> void:
	holder = who
	_said_late = false
	_village.post(who, true)
	_village.stand_at(who, _post, false)
	relieved.emit(&"", who)


# Startled, or you've spoken to one of them. They go back to waiting for each other.
func _break_off() -> void:
	exchange.stop()
	_told = _told or _talked_for > ENOUGH_SAID
	part = Part.CALLED
	_left = BREATH
	_village.release(holder, self)
	_village.release(_relief, self)


func _on_moved_on(who: StringName, block: DayBlock) -> void:
	if not WATCHES.has(who):
		return
	if who == _gone_off:
		_gone_off = &""
	if block.post:
		if who == holder:
			_village.post(who, true)
			_village.stand_at(who, _post, false)
		else:
			# They come to the handover and wait there, and don't start on the round.
			_village.stand_at(who, null)
	elif who == holder:
		# A story had them, and brought them back after their watch was over.
		holder = &""
		_village.post(who, false)


func _on_taken(who: StringName) -> void:
	if who != holder and who != _relief:
		return
	if part == Part.PARTING:
		_part_company()
	elif part != Part.KEEPING:
		_break_off()
		part = Part.KEEPING
		if who != holder and _can_stand(holder):
			_village.stand_at(holder, _post, false)
		_relief = &""


# Somebody whose watch it is, or nearly, and who is all but at the handover. Whoever the clock
# wants comes first; failing them, anybody who has come will do. Whoever has just gone off is asked
# only if there's nobody else.
func _whoever_has_come() -> StringName:
	var found: StringName = &""
	for who: StringName in WATCHES:
		if who == holder or not _can_stand(who) or (who == _gone_off and is_kept()):
			continue
		var gap: float = _body(who).global_position.distance_to(_village.doing(who).global_position)
		if gap < COMES_WITHIN and (found == &"" or who == on_duty()):
			found = who
	return found


func _can_stand(who: StringName) -> bool:
	var block: DayBlock = _village.doing(who)
	return _village.is_about(who) and block != null and block.post


func _is_free(who: StringName) -> bool:
	var body: Crewmate = _body(who)
	return _can_stand(who) and not body.directed and not body.head.is_busy() \
			and not Onlooker.is_busy_reacting(body) and not _village.is_held(who, self) \
			and not _animator(who).is_directed() and not _is_talked_to(body)


func _is_interrupted() -> bool:
	for who: StringName in [holder, _relief] as Array[StringName]:
		var body: Crewmate = _body(who)
		if not _can_stand(who) or body.directed or Onlooker.is_busy_reacting(body) \
				or _is_talked_to(body):
			return true
	return false


func _is_talked_to(body: Crewmate) -> bool:
	var talk: Conversation = Conversation.find(self)
	return talk != null and talk.is_active() and talk.partner == body


func _body(who: StringName) -> Crewmate:
	return _village.residents[who].body if _village.residents.has(who) else null


func _animator(who: StringName) -> CrewAnimator:
	return _village.residents[who].routine.animator
