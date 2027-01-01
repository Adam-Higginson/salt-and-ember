class_name VillageDay
extends Node3D
## The village living by the clock. Each [DayPlan] under it is one resident's timetable; this
## moves them from one [DayBlock] to the next and nothing else.
##
## It is a supervisor, not a second way of walking. The resident's own [Islander] and
## [GroundWalker] still do everything between one block and the next: the round, the tools, the
## stepping aside, the stopping to talk. This tells the [Islander] where it belongs now, and
## walks people through their own front door.
##
## [b]Somebody late is never hurried or caught up.[/b] They go from wherever they are to what they
## should be doing by now, and what they missed is missed. They put down what they're holding
## first, finish what they're saying, and wait for you if you're in the way.
##
## [b]Somebody the story needs is lent to it[/b] with [method lend], and from then on this
## leaves them alone until [method give_back].

## Somebody has begun a new part of their day.
signal moved_on(who: StringName, block: DayBlock)
## Everybody has been put where the clock says, all at once: a loaded voyage, or a sleep.
signal settled

enum Where { ABOUT, GOING_IN, INSIDE, COMING_OUT, LENT }

## The door is opened when they're this near it, in metres.
const OPENS_FROM: float = 2.6
## Seconds the door is given to swing before anybody comes out of it.
const DOOR_SECONDS: float = 0.55
## Nearer their place than this they're there.
const THERE: float = 1.0
## How long somebody passing stops for you, in seconds.
const A_WORD: float = 3.5
## After this long they put down what they hold, wherever that is, in seconds.
const PATIENCE: float = 90.0
## A moment on the step before going in, in seconds.
const ON_THE_STEP: float = 0.5
## Held up by you for this long, they say so, once. In seconds, and how near you are.
const HELD_UP: float = 3.0
const IN_THE_WAY: float = 1.6
const EXCUSE_ME: String = "Mind if I get by?"
## Each of them is seen to once in this many ticks.
const TURNS: int = 4


## One resident, and how they're getting on.
class Resident:
	var name: StringName
	var plan: DayPlan
	var body: Crewmate
	var routine: Islander
	var door: DayDoor
	var block: DayBlock
	var where: Where = Where.ABOUT
	var idle: StringName
	var rest: Vector2
	## Seconds spent waiting for their hands to be free.
	var waiting: float = 0.0
	var opened: bool = false
	var pause: float = 0.0
	var held_up: float = 0.0
	var was_at: Vector3
	## Everything that has them at the moment. Theirs is the timetable's again when it's empty.
	var lent_to: Array[Object] = []
	var lent_at: Vector3
	var was_asleep: bool = false
	## Seconds since they were last seen to.
	var unminded: float = 0.0


var clock: VoyageClock
var paths: Walkways
var residents: Dictionary[StringName, Resident] = {}

var bell: DayBell = DayBell.new()

var _world: Node3D
var _last_minute: float = -1.0
var _turn: int = 0

@onready var _links: Node3D = $Links


func setup(world: Node3D, time: VoyageClock) -> void:
	_world = world
	clock = time
	add_child(bell)
	var doors: Array[DayDoor] = []
	for door: Node in find_children("*", "Node3D", true, false):
		if door is DayDoor:
			(door as DayDoor).setup(world)
			doors.append(door as DayDoor)
	paths = DayPaths.lay(world, _links, doors)
	for child: Node in get_children():
		var plan: DayPlan = child as DayPlan
		if plan != null:
			_enrol(plan)
	settle()


func _physics_process(delta: float) -> void:
	if clock == null:
		return
	# A few of them each tick, by turns: what they wait for is counted in seconds.
	_turn += 1
	var place: int = _turn
	for who: Resident in residents.values():
		who.unminded += delta
		place += 1
		if place % TURNS != 0:
			continue
		_mind(who, who.unminded)
		_say_if_held_up(who, who.unminded)
		who.unminded = 0.0
	_ring_the_hours()


## Puts everybody where the clock says at once, with nobody left halfway: for a loaded voyage
## or the far side of a sleep, never in sight of the player.
func settle() -> void:
	for who: Resident in residents.values():
		if who.door != null:
			who.door.slam()
	for who: Resident in residents.values():
		if who.where != Where.LENT:
			_stand(who, who.plan.at(clock.now()))
	_last_minute = clock.now()
	settled.emit()


## Gives [param who] to [param source]: the boat, a story, somebody's quest. The timetable leaves
## them be until everything they were lent to has given them back. They're present and standing
## still where they were, or on their own step if they were indoors or in the doorway.
func lend(who: StringName, source: Object) -> void:
	var one: Resident = residents.get(who)
	if one == null or one.lent_to.has(source):
		return
	one.lent_to.append(source)
	if one.where == Where.LENT:
		return
	one.was_asleep = one.where == Where.INSIDE
	var in_the_doorway: bool = one.where != Where.ABOUT
	_come_away_from_the_door(one)
	one.where = Where.LENT
	one.routine.walker.stop()
	one.routine.start_over(false)
	if in_the_doorway:
		one.body.global_position = one.door.outside()
		one.body.face_towards(one.door.to_global(Vector3(0.0, 0.0, -DayDoor.IN)))
		one.body.snap_turn()
		one.body.reset_physics_interpolation()
	one.lent_at = one.body.global_position
	one.body.set_present(true)
	one.body.directed = true


## [param source] is done with [param who]. Once nobody else has them they walk on, from wherever
## they've been left, to whatever they'd be doing by now. Somebody got up and never moved goes
## straight back to bed.
func give_back(who: StringName, source: Object) -> void:
	var one: Resident = residents.get(who)
	if one == null or not one.lent_to.has(source):
		return
	one.lent_to.erase(source)
	if one.lent_to.is_empty():
		_take_back(one)


## Everybody lent is the timetable's again, whoever had them: a loaded voyage lends anew.
func recall_everybody() -> void:
	for who: Resident in residents.values():
		if who.where == Where.LENT:
			who.lent_to.clear()
			_take_back(who)


func rest_spots() -> Array[RestSpot]:
	var spots: Array[RestSpot] = []
	for node: Node in $Rest.get_children():
		if node is RestSpot:
			spots.append(node as RestSpot)
	return spots


func is_lent(who: StringName) -> bool:
	return residents.has(who) and residents[who].where == Where.LENT


## Whether anything besides [param source] has [param who], and so may have stood them somewhere.
func is_lent_to_others(who: StringName, source: Object) -> bool:
	if not residents.has(who):
		return false
	var others: Array[Object] = residents[who].lent_to
	return others.size() > (1 if others.has(source) else 0)


## Whether [param who] is at their work now: got there, and not on the way.
func is_at_work(who: StringName) -> bool:
	var one: Resident = residents.get(who)
	return one != null and one.where == Where.ABOUT and one.block != null and one.block.work \
			and not one.waiting > 0.0 and (one.block.stops_here() or _is_there(one))


## Whether they're out of doors, awake and not lent to anything.
func is_about(who: StringName) -> bool:
	var one: Resident = residents.get(who)
	return one != null and one.where == Where.ABOUT


func is_walking(who: StringName) -> bool:
	var one: Resident = residents.get(who)
	return one != null and one.body.is_present() and one.routine.walker.is_walking


func is_indoors(who: StringName) -> bool:
	var one: Resident = residents.get(who)
	return one != null and one.where == Where.INSIDE


## The block somebody is on now, or null.
func doing(who: StringName) -> DayBlock:
	return residents[who].block if residents.has(who) else null


## Turns [param who] back to what they were doing, if they're standing at it.
func look_back(who: StringName) -> void:
	var one: Resident = residents.get(who)
	if one != null and one.where == Where.ABOUT and one.block != null \
			and not one.routine.walker.is_walking and _is_there(one):
		one.body.face_towards(one.body.global_position - one.block.global_basis.z)


## Everybody home and indoors behind [param door].
func all_in(door: DayDoor) -> bool:
	for who: Resident in residents.values():
		if who.door == door and who.where != Where.INSIDE:
			return false
	return true


## Has somebody on their way stop to talk to whoever is at [param point] (world), then go on.
static func stop_for_a_word(who: Crewmate, point: Vector3) -> void:
	var walker: GroundWalker = who.get_node_or_null(^"Walker") as GroundWalker
	if walker != null and walker.is_walking:
		walker.pause_for(A_WORD, point)
	else:
		who.face_towards(point)


func _enrol(plan: DayPlan) -> void:
	var who: Resident = Resident.new()
	who.name = plan.name
	who.plan = plan
	who.body = _world.get_node_or_null(plan.person) as Crewmate
	if who.body == null or plan.blocks().is_empty():
		push_warning("VillageDay: nobody at '%s' for %s." % [plan.person, plan.name])
		return
	who.routine = who.body.get_node_or_null(^"Routine") as Islander
	who.door = plan.door
	who.idle = who.routine.home_animation
	who.rest = who.routine.home_seconds
	who.body.directed = false
	for block: DayBlock in plan.blocks():
		_set_on_the_ground(block)
		_give_company(block)
	residents[who.name] = who


# A post drawn a little off the ground stands on it all the same. In a room built into the hill
# the ground is the room's floor, whatever the hill does over it.
func _set_on_the_ground(block: DayBlock) -> void:
	var terrain: Terrain3D = _world.get_node(^"Island/Terrain") as Terrain3D
	var spots: Array[Node] = block.get_children()
	spots.append(block)
	for node: Node in spots:
		var spot: Node3D = node as Node3D
		var ground: float = RoomFloor.height_at(get_tree(), spot.global_position)
		if is_nan(ground):
			ground = GroundSnap.height_at(terrain, spot.global_position.x,
					spot.global_position.z)
		if is_finite(ground) and absf(ground - spot.global_position.y) < 1.2:
			spot.global_position.y = ground


# People chat only at a stop marked for it, so standing in company is a round of one.
func _give_company(block: DayBlock) -> void:
	if not block.company or block.stops_here():
		return
	var stop: IslanderStop = IslanderStop.new()
	stop.name = "Company"
	stop.company = true
	stop.animation = block.clip
	stop.seconds = Vector2(900.0, 1200.0)
	block.add_child(stop)


func _mind(who: Resident, delta: float) -> void:
	match who.where:
		Where.LENT:
			_mind_the_loan(who)
			return
		Where.GOING_IN, Where.COMING_OUT:
			_mind_the_door(who, delta)
			return
	var wanted: DayBlock = who.plan.at(clock.now())
	if wanted != who.block:
		_move_on(who, wanted, delta)
		return
	if who.where != Where.ABOUT:
		return
	if who.block.indoors:
		_near_the_door(who, delta)
	elif who.routine.place == Islander.Place.HOME and not who.routine.walker.is_walking \
			and not _is_there(who) and not _is_talking(who):
		# Something stopped them short of it. They set off again.
		who.routine.send_home()


func _take_back(who: Resident) -> void:
	who.body.directed = false
	if who.was_asleep and who.body.global_position.distance_to(who.lent_at) < THERE:
		who.where = Where.INSIDE
		who.body.set_present(false)
		return
	who.where = Where.ABOUT
	who.body.set_present(true)
	who.block = null


# Something freed without saying so has nobody any more.
func _mind_the_loan(who: Resident) -> void:
	for i: int in range(who.lent_to.size() - 1, -1, -1):
		if not is_instance_valid(who.lent_to[i]):
			who.lent_to.remove_at(i)
	if who.lent_to.is_empty():
		_take_back(who)


# Off to [param next], once their hands are free.
func _move_on(who: Resident, next: DayBlock, delta: float) -> void:
	if who.where == Where.INSIDE:
		who.block = next
		if not next.indoors:
			_come_out(who)
		moved_on.emit(who.name, next)
		return
	if not _hands_are_free(who, delta):
		return
	who.waiting = 0.0
	who.block = next
	who.routine.walker.stop()
	_belongs(who, next)
	who.routine.send_home()
	moved_on.emit(who.name, next)


func _hands_are_free(who: Resident, delta: float) -> bool:
	if _is_talking(who) or Onlooker.is_busy_reacting(who.body):
		return false
	var routine: Islander = who.routine
	who.waiting += delta
	if who.waiting > PATIENCE:
		return true
	if routine.is_busy():
		return false
	if routine.is_carrying():
		# On to the stop where it goes back, not staying to work at the ones between.
		if routine.place == Islander.Place.ERRAND and not routine.animator.is_directed():
			routine.set_off()
		return false
	if routine.animator.is_down():
		routine.animator.set_idle(who.idle)
		return false
	return not routine.animator.is_directed()


# Tells the routine where they belong for [param block].
func _belongs(who: Resident, block: DayBlock) -> void:
	who.routine.move_home(_post(who, block))
	# A seat is taken at the stop, so that they get there on their feet.
	var stands: bool = block.clip == &"" or block.indoors or block.clip in CrewAnimator.SEATED
	who.routine.home_animation = who.idle if stands else block.clip
	who.routine.errand = null
	# A round, even an empty one, is what puts them on the footpaths.
	who.routine.stops = block
	who.routine.home_seconds = who.rest
	if block.company:
		who.routine.home_seconds = Vector2(0.4, 0.8)
	if not block.round_path.is_empty() and not block.indoors:
		var round_there: Node3D = _world.get_node_or_null(block.round_path) as Node3D
		if round_there != null:
			who.routine.stops = round_there


func _post(who: Resident, block: DayBlock) -> Transform3D:
	if not block.indoors or who.door == null:
		return block.global_transform
	var at: Transform3D = who.door.global_transform
	at.origin = who.door.outside()
	return at


func _is_there(who: Resident) -> bool:
	var gap: Vector3 = who.body.global_position - _post(who, who.block).origin
	return Vector2(gap.x, gap.z).length() < THERE and absf(gap.y) < 2.0


func _is_talking(who: Resident) -> bool:
	if who.body.head != null and who.body.head.is_busy():
		return true
	var talk: Conversation = Conversation.find(self)
	return talk != null and talk.is_active() and talk.partner == who.body


# Puts them where [param block] has them, straight away.
func _stand(who: Resident, block: DayBlock) -> void:
	who.block = block
	who.waiting = 0.0
	who.opened = false
	who.pause = 0.0
	who.body.directed = false
	who.routine.walker.stop()
	_belongs(who, block)
	if block.indoors:
		who.routine.start_over(false)
		who.where = Where.INSIDE
		who.body.set_present(false)
		return
	who.where = Where.ABOUT
	who.body.set_present(true)
	var post: Transform3D = _post(who, block)
	who.body.global_position = post.origin
	who.body.rest()
	who.body.global_rotation.y = post.basis.get_euler().y
	who.body.snap_turn()
	who.body.reset_physics_interpolation()
	var seat: IslanderStop = block.get_node_or_null(^"Company") as IslanderStop
	if seat != null and block.clip in CrewAnimator.SEATED:
		who.routine.start_at(seat)
	else:
		who.routine.start_over(true)


# --- The front door ---

func _near_the_door(who: Resident, delta: float) -> void:
	var away: float = who.body.global_position.distance_to(who.door.outside())
	if not who.opened and away < OPENS_FROM:
		who.opened = true
		who.door.open()
	if who.routine.place != Islander.Place.HOME or who.routine.walker.is_walking:
		return
	if not _is_there(who):
		who.routine.send_home()
	elif not _is_talking(who):
		if not who.opened:
			who.opened = true
			who.door.open()
		who.pause += delta
		if who.pause < ON_THE_STEP:
			return
		who.where = Where.GOING_IN
		who.pause = 0.0
		who.body.directed = true
		who.body.rest()
		var way: PackedVector3Array = who.door.way_in()
		who.routine.walker.walk_via(way.slice(1), -who.door.global_basis.z)


func _come_out(who: Resident) -> void:
	who.where = Where.COMING_OUT
	who.opened = true
	who.pause = DOOR_SECONDS
	who.door.open()
	who.body.global_position = who.door.inside()
	who.body.face_towards(who.door.to_global(Vector3(0.0, 0.0, -DayDoor.IN)))
	who.body.rest()
	who.body.snap_turn()
	who.body.set_present(true)
	who.body.directed = true
	who.body.reset_physics_interpolation()


func _mind_the_door(who: Resident, delta: float) -> void:
	if who.where == Where.COMING_OUT and who.pause > 0.0:
		who.pause -= delta
		if who.pause <= 0.0:
			_step_out(who)
		return
	if who.routine.walker.is_walking:
		return
	if who.where == Where.GOING_IN and not who.opened:
		# Round the corner, till the door is to.
		who.pause -= delta
		if who.pause > 0.0:
			return
		who.pause = 0.0
		who.where = Where.INSIDE
		who.routine.start_over(false)
		who.body.set_present(false)
		return
	who.opened = false
	who.door.shut()
	if who.where == Where.GOING_IN:
		who.pause = who.door.seconds_to_shut()
		return
	who.pause = 0.0
	who.where = Where.ABOUT
	who.body.directed = false
	who.routine.start_over(true)
	_belongs(who, who.block)
	who.routine.send_home()


func _step_out(who: Resident) -> void:
	var way: PackedVector3Array = who.door.way_in()
	way.reverse()
	who.routine.walker.walk_via(way.slice(1), who.door.global_basis.z)


func _come_away_from_the_door(who: Resident) -> void:
	if who.opened:
		who.opened = false
		who.door.shut()


# Somebody waiting for you to move waits as long as it takes, but not without a word.
func _say_if_held_up(who: Resident, delta: float) -> void:
	var here: Vector3 = who.body.global_position
	var stopped: bool = here.distance_to(who.was_at) < 0.2 * delta
	who.was_at = here
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	if not who.body.is_present() or not who.routine.walker.is_walking or player == null \
			or player.global_position.distance_to(here) > IN_THE_WAY:
		who.held_up = 0.0
	elif stopped and not _is_talking(who):
		var before: float = who.held_up
		who.held_up += delta
		if before < HELD_UP and who.held_up >= HELD_UP and who.body.head != null:
			who.body.head.say_now(EXCUSE_ME)


# --- The bell ---

# Whoever has the rope rings the hours their block names, if they've got there.
func _ring_the_hours() -> void:
	var now: float = clock.now()
	var was: float = _last_minute
	_last_minute = now
	if was < 0.0 or now <= was or now - was > 5.0:
		return
	for who: Resident in residents.values():
		if who.block == null or who.block.bells.is_empty() or who.where != Where.ABOUT:
			continue
		for minute: int in who.block.bell_minutes():
			var ready: float = float(minute) - DayBell.AHEAD
			if was < ready and now >= ready:
				who.routine.stay_home()
			elif was < float(minute) and now >= float(minute):
				_ring(who, minute)


func _ring(who: Resident, minute: int) -> void:
	if bell.can_ring(who.body) and not _is_talking(who):
		await bell.ring(who.body, minute)
	if is_inside_tree() and who.where == Where.ABOUT and who.block.stops_here():
		who.routine.start_over(true)
