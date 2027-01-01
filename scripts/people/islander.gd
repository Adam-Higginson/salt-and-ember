class_name Islander
extends Node
## An islander's day (#295): somebody who lives on an island and has a place.
## Add it as a child of a [Crewmate] (the person you talk to) beside a
## [GroundWalker] and a [CrewAnimator].
##
## The routine is one short round: they stay at [member home] doing
## [member home_animation] for a while, stroll to the [member errand] spot and
## do [member errand_animation] there for a while, then stroll back. With no
## errand they simply stay put. A conversation with the player freezes the
## round until it's over, and a person who can't be reached (the walk was
## stopped) tries again after a pause.
##
## Somebody with more to do has a longer round (#885): [member stops], places
## gone to in order, each with its own work and perhaps something to pick up
## there. They keep to the island's footpaths ([constant Walkways.FOOTPATHS])
## where there are any.
##
## Who they are is data (their [Person], their dialogue, their model): nothing
## here belongs to any one islander, so later islands reuse it.

## Where they are, as it changes.
enum Place {
	## At [member home].
	HOME,
	## On the way to the errand.
	TO_ERRAND,
	## At the errand.
	ERRAND,
	## On the way home.
	TO_HOME,
}

## Emitted when they've set off, arrived or settled somewhere new.
signal place_changed(place: Place)

## The group every islander's routine is in.
const GROUP: StringName = &"islanders"
## Somebody on a round doesn't walk off while the player is this close, in metres.
const PLAYER_CLOSE: float = 2.2
## How near a stop somebody else has to be for it to be taken, in metres.
const ELBOW_ROOM: float = 0.8
## What the body does to pick something up or put it back, by how high its handle is: a
## share of how high their hips are. Each with the seconds it takes to get there, which is
## when the hand has to (tools/anim/react/reach_clips.py, tools/anim/island_clips.py).
const LEAN: StringName = &"Take_Up"
const STOOP: StringName = &"Stoop"
const STOOP_LOW: StringName = &"Stoop_Low"
const REACH: StringName = &"Reach"
const LOWEST: float = 0.34
const LOW: float = 0.85
const HIGH: float = 1.05
const GETS_THERE: Dictionary[StringName, float] = {LEAN: 0.45, STOOP: 0.76, STOOP_LOW: 0.76,
		REACH: 0.62}
## They face a thing before they reach for it, to within this, in radians.
const FACED: float = 0.05
## How long they take to straighten up once a thing is back, in seconds.
const STRAIGHTEN: float = 0.4
## Nearer than this, with nothing in the way, they go straight there rather than
## out to the footpath and back, in metres.
const A_FEW_STEPS: float = 2.6
## How much faster they go when they run somewhere.
const HURRY: float = 2.3
## Seconds for a hand to settle on something fixed, and to come away.
const STEADY_SECONDS: float = 0.45
## How near a thing has to be for them to pick it up, in metres.
const ARMS_REACH: float = 1.2
## How far from where they stand a thing's handle may lie, over the ground, for the hand
## to really get to it, in metres.
const TOUCHES: float = 0.72
## What to do instead by somebody whose cast has no clip for a job yet. Anything else is
## done as they'd stand at home.
const INSTEAD: Dictionary[StringName, StringName] = {
	&"Sitting_Eat": &"Sitting_Idle", &"Sitting_Drink": &"Sitting_Idle",
	&"Bench_Drink": &"Sitting_Idle", &"Write": &"Sitting_Idle",
	&"Read_Letter": &"Sitting_Idle", &"Mend_Net_Seated": &"Sitting_Idle",
	&"Spyglass": &"", &"Telescope": &"", &"Rail_Lean": &"",
	&"Lamp_Signal": &"", &"Lamp_Oil": &"", &"Stir_Pot": &"",
	&"Warm_Hands": &"", &"Flag_Signal": &"", &"Carry_Crate": &"", &"Check_Compass": &"", &"Cap_Take": &"", &"Cap_Hang": &"",
	&"Sleep": &"",
}

## The person this is the routine of: the parent, found if unset.
@export var crewmate: Crewmate
## Their walker.
@export var walker: GroundWalker
## Their animator, if their model has animations to play.
@export var animator: CrewAnimator
## Where they belong, a mark facing the way they stand. Unset means where
## they were put in the scene, facing as they were.
@export var home: Node3D
## The one other place they go, a mark. Unset means they stay home.
@export var errand: Node3D
## Their round: a node whose [IslanderStop] children they go to in turn, then
## home. Set, it takes the place of [member errand].
@export var stops: Node3D
## The animation at home, and at the errand (names in the model's file).
@export var home_animation: StringName = &""
@export var errand_animation: StringName = &""
## How long, in seconds, they stay at home between walks: somewhere between.
@export var home_seconds: Vector2 = Vector2(25.0, 45.0)
## How long they stay at the errand.
@export var errand_seconds: Vector2 = Vector2(12.0, 25.0)
## The colour of the greybox's coat and hat, so each stand-in reads as
## somebody. (A real model brings its own.)
@export var coat_colour: Color = Color(0.42, 0.48, 0.55)
## The greybox meshes dyed [member coat_colour].
@export var coat_meshes: Array[MeshInstance3D] = []
## How long to wait before trying again after a walk was stopped, in seconds.
@export var retry_seconds: float = 3.0
## Somebody has them for a moment where they are (two people talking): the round waits, but they
## start at things, and are talked to, like anybody else.
var held: bool = false
## Shuffles the waits. Made when they're ready, unless a test has given one.
var rng: RandomNumberGenerator = null

## Where they are now.
var place: Place = Place.HOME:
	get:
		return _place
## Seconds until they next set off, when they're staying somewhere.
var wait_left: float:
	get:
		return _wait

var _place: Place = Place.HOME
var _wait: float = 0.0
var _arrived: bool = false
var _home_spot: Transform3D = Transform3D.IDENTITY
## The stop they're at and the one they're off to; null for home (or the errand).
var _at: IslanderStop = null
var _to: IslanderStop = null
## What they've picked up, and whether their hands are busy taking or putting it
## back: they stay until that's done.
var _prop: HeldProp = null
var _busy: bool = false
## What they'll do once they've turned to [member _about], a place in the world.
var _next_move: Callable = Callable()
var _about: Vector3 = Vector3.ZERO
## The hand resting on something fixed at this stop.
var _steady: HandClasp = null
## Whether a cutscene has them, and whether they're keeping off their round.
var _stood_down: bool = false
var _resting: bool = false
## They're wanted at home, as soon as they're up from what they're sitting or kneeling at.
var _wanted_home: bool = false
## The bed they're in, or getting in or out of.
var _abed: BedRest = null
var _unseen: bool = false
## Their walking pace, once a run has changed it.
var _stroll: float = NAN


func _ready() -> void:
	add_to_group(GROUP)
	if crewmate == null:
		crewmate = get_parent() as Crewmate
	if rng == null:
		rng = Seeding.new_rng(self, &"islander")
	_dye_coat()
	_home_spot = crewmate.global_transform if home == null else home.global_transform
	if walker != null:
		walker.arrived.connect(func() -> void: _arrived = true)
		walker.walk_ended.connect(_on_walk_ended)
	_settle(Place.HOME)


func _notification(what: int) -> void:
	# Hidden, or gone indoors: what they held mustn't hang where they were.
	if what == NOTIFICATION_DISABLED and is_node_ready():
		_leave_bed()
		if animator != null:
			animator.start_standing(home_animation)
		_let_go()


func _physics_process(delta: float) -> void:
	# A cutscene is directing them: the round waits (#328).
	if crewmate.directed:
		if not _stood_down:
			_stood_down = true
			_leave_bed()
			_let_go()
		return
	_stood_down = false
	_mind_the_hand()
	if _wanted_home and not _is_talking():
		_get_up_and_go_home()
		return
	if _place == Place.TO_ERRAND or _place == Place.TO_HOME:
		return
	if _next_move.is_valid():
		_turn_to_it()
		return
	if _busy or _resting or held or is_abed():
		return
	if (errand == null and stops == null) or walker == null or _is_talking():
		return
	_wait -= delta
	# Not in the middle of a gesture, or they'd slide off still making it.
	if animator != null and animator.is_directed():
		return
	if _wait <= 0.0 and not (stops != null and _is_player_close()):
		set_off()


## Sets off for wherever they aren't (the errand from home, home from the
## errand), straight away rather than when their wait is over. Returns
## whether they set off.
func set_off() -> bool:
	if _place == Place.TO_ERRAND or _place == Place.TO_HOME or walker == null:
		return false
	if stops != null:
		return _go_round()
	if errand == null:
		return false
	_arrived = false
	if _place == Place.HOME:
		_set_place(Place.TO_ERRAND)
		return walker.walk_to(errand)
	_set_place(Place.TO_HOME)
	return walker.walk_to_point(_home_spot.origin, -_home_spot.basis.z)


## Sends them home, wherever they are, now.
func send_home() -> void:
	if walker == null:
		return
	if _place == Place.TO_ERRAND:
		walker.stop()
	elif _place == Place.TO_HOME:
		return
	_leave_bed()
	_let_go()
	_hurry(false)
	_arrived = false
	_wanted_home = false
	_to = null
	_set_place(Place.TO_HOME)
	if not _walk(_home_spot.origin, -_home_spot.basis.z):
		_settle(Place.HOME)


## Starts the round again from its beginning, with nothing in their hands:
## somebody has just put them where they're to stand. With [param on_round]
## false they stay there until this is called again.
func start_over(on_round: bool = true) -> void:
	if walker != null:
		walker.stop()
	_leave_bed()
	if animator != null:
		animator.start_standing(home_animation)
	_let_go()
	_resting = not on_round
	_wanted_home = false
	_to = null
	if stops != null:
		for child: Node in stops.get_children():
			var stop: IslanderStop = child as IslanderStop
			if stop != null and stop.takes != null:
				stop.takes.start_again()
	_settle(Place.HOME)


## Goes on from what they're doing at one stop to [param stop], which is the same place.
func go_straight_on(stop: IslanderStop) -> void:
	_to = stop
	_settle(Place.ERRAND)


## Starts the round at [param stop], already doing what's done there: somebody has just put
## them on it, unseen.
func start_at(stop: IslanderStop) -> void:
	start_over(true)
	_to = stop
	_unseen = true
	_settle(Place.ERRAND)
	_unseen = false
	if animator != null:
		animator.skip_getting_down()


## Has them walk home now, and stay there until [method start_over] or [method go_round_again].
## Somebody sitting or kneeling gets up first.
func stay_home() -> void:
	_resting = true
	if _place == Place.ERRAND and animator != null and (animator.is_down() or is_abed()):
		_wanted_home = true
	elif _place != Place.HOME:
		send_home()


## Gives them another round, [param to], and [param post] to belong at. They walk there and begin it
## from there. Somebody sitting or kneeling gets up first.
func change_round(to: Node3D, post: Transform3D) -> void:
	if _place == Place.TO_HOME or _place == Place.TO_ERRAND:
		walker.stop()
	stops = to
	_home_spot = post
	stay_home()
	_resting = false
	if _place == Place.HOME and _home_spot.origin.distance_to(crewmate.global_position) > 0.2:
		send_home()


## Lets them go round again from where they are, after [method stay_home].
func go_round_again() -> void:
	_resting = false
	_wanted_home = false


## Whether they're in bed, or getting in or out of it.
func is_abed() -> bool:
	return is_instance_valid(_abed) and not _abed.is_queued_for_deletion()


## Has them get up, if they're in bed. They stand beside it when they have.
func get_up() -> void:
	if is_abed():
		_abed.get_up(home_animation)


## Moves where they belong to [param post], for somebody the story has given
## another place to be.
func move_home(post: Transform3D) -> void:
	_home_spot = post


## Whether they're keeping off their round (see [method start_over]).
func is_resting() -> bool:
	return _resting


## Where the errand is, in the world, or their home if they've none.
func errand_point() -> Vector3:
	var next: IslanderStop = _to if _to != null else _at
	if next != null:
		return next.global_position
	return _home_spot.origin if errand == null else errand.global_position


## The stop they're at, or null at home or on the way.
func current_stop() -> IslanderStop:
	return _at if _place == Place.ERRAND else null


## Whether they've something in their hands.
func is_carrying() -> bool:
	return _prop != null


## Whether their hands are busy picking something up or putting it back.
func is_busy() -> bool:
	return _busy


func _get_up_and_go_home() -> void:
	if is_abed():
		get_up()
	elif animator.is_down():
		_show(home_animation)
	elif not animator.is_directed():
		send_home()


# Off to the next stop that's open, or home after the last. What this stop has
# them put down goes back first.
func _go_round() -> bool:
	if _busy:
		return false
	var next: IslanderStop = _next_stop()
	if next == _at:
		# Nowhere to be just now: stay, and look again in a while.
		_wait = retry_seconds
		return false
	if animator != null and animator.is_down():
		# Off their knees first. They go as soon as they're up, as after any gesture.
		_show(home_animation)
		_wait = 0.0
		return false
	if _at != null and _prop != null and _at.puts_down == _prop:
		_busy = true
		if animator != null:
			animator.set_idle(home_animation)
		_face_then(_prop.handle_at_rest(_at.puts_at), _put_back)
		return true
	_take_hand_away(STEADY_SECONDS)
	_arrived = false
	_to = next
	if next == null:
		_set_place(Place.TO_HOME)
		_hurry(false)
		return _walk(_home_spot.origin, -_home_spot.basis.z)
	_set_place(Place.TO_ERRAND)
	_hurry(next.hurries)
	return _walk(next.global_position, -next.global_basis.z)


func _put_back() -> void:
	if _prop == null or _at == null:
		_busy = false
		return
	if not _prop.returned.is_connected(_on_put_back):
		_prop.returned.connect(_on_put_back, CONNECT_ONE_SHOT)
	_prop.put_back(_at.puts_at, _go_down_to(_prop.handle_at_rest(_at.puts_at)))


func _on_put_back() -> void:
	_prop = null
	_busy = false
	_turn_back()
	# Upright again before they walk, or they'd slide off still bent over.
	_wait = STRAIGHTEN


# The first open stop after the one they're at.
func _next_stop() -> IslanderStop:
	var passed: bool = _at == null
	for child: Node in stops.get_children():
		var stop: IslanderStop = child as IslanderStop
		if stop == null:
			continue
		if passed and stop.is_open(Game.dialogue) \
				and (stop.needs == null or stop.needs == _prop):
			if not _is_taken(stop):
				return stop
			# What they're carrying has to go back here, so nowhere else will do.
			if _prop != null and stop.puts_down == _prop:
				return _at
		if stop == _at:
			passed = true
	return null


# Whether somebody else is standing at [param stop], or on their way to it.
func _is_taken(stop: IslanderStop) -> bool:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Islander = node as Islander
		if other == null or other == self or other.crewmate == null:
			continue
		var there: Vector3 = other.crewmate.global_position
		if other._place == Place.TO_HOME:
			there = other._home_spot.origin
		elif other._place == Place.TO_ERRAND:
			there = other.errand_point()
		if there.distance_to(stop.global_position) < ELBOW_ROOM:
			return true
	return false


# Along the footpaths, if there are any here, or straight there.
func _walk(point: Vector3, facing: Vector3) -> bool:
	if _prop != null:
		_prop.carry(true)
	var from: Vector3 = crewmate.global_position
	var ways: Walkways = Walkways.footpaths_near(self, from) if stops != null else null
	var nearby: bool = from.distance_to(point) < A_FEW_STEPS and walker.is_way_clear(point)
	if ways != null and not nearby:
		var path: PackedVector3Array = ways.route_in_world(from, point)
		if not path.is_empty():
			return walker.walk_via(path, facing)
	return walker.walk_to_point(point, facing)


# Runs, or walks again.
func _hurry(running: bool) -> void:
	if is_nan(_stroll):
		_stroll = walker.speed
	walker.speed = _stroll * (HURRY if running else 1.0)


# Turned to somebody, they take their hand off what it rests on, or the arm would
# be pulled across them. It goes back when they turn back.
func _mind_the_hand() -> void:
	if _place != Place.ERRAND or _busy or _at == null or _at.steadies == null:
		return
	if crewmate.is_turned_away() or Onlooker.is_busy_reacting(crewmate) \
			or crewmate.global_position.distance_to(_at.global_position) > ELBOW_ROOM:
		_take_hand_away(STEADY_SECONDS)
	elif _steady == null and (_at.takes == null or _prop == _at.takes):
		_steady_a_hand()


# Closes a hand on the fixed thing here, if there is one.
func _steady_a_hand() -> void:
	if _at == null or _at.steadies == null or animator == null:
		return
	_steady = HandClasp.close_on(animator.character, _at.steadies_left, _at.steadies,
			_at.steadies_radius)
	if _steady == null:
		return
	_steady.body = animator.character
	_steady.closed = 0.0
	var settle: Tween = _steady.create_tween().set_trans(Tween.TRANS_SINE)
	settle.tween_property(_steady, "amount", 1.0, STEADY_SECONDS)
	settle.tween_property(_steady, "closed", 1.0, 0.16)


func _take_hand_away(seconds: float) -> void:
	var hand: HandClasp = _steady
	_steady = null
	if not is_instance_valid(hand):
		return
	if seconds <= 0.0:
		hand.queue_free()
		return
	var away: Tween = hand.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	away.tween_property(hand, "closed", 0.0, seconds * 0.5)
	away.tween_property(hand, "amount", 0.0, seconds)
	away.chain().tween_callback(hand.queue_free)


# Picks up what this stop has for them, then gets to work.
func _start_work() -> void:
	var clip: StringName = _at.animation if _at.animation != &"" else home_animation
	if _at.bed != null and animator != null:
		_abed = BedRest.lie_down(crewmate, walker, animator, _at.global_transform, _at.bed,
				_unseen)
		return
	if _prop != null and _at.animation != &"":
		_prop.carry(false)
	if _at.needs != null and _at.needs != _prop:
		# It was dropped on the way here.
		_show(home_animation)
		_wait = minf(_wait, retry_seconds)
		return
	if _at.takes == null or _prop != null or animator == null or animator.character == null:
		_show(clip)
		_steady_a_hand()
		return
	_show(home_animation)
	# A body with no fingers can't hold it, so they don't mime the work either.
	# Nor can they reach it if it was dropped somewhere else.
	if not _is_in_reach(_at.takes) or animator.character.finger_bones().is_empty():
		return
	_busy = true
	_face_then(_at.takes.handle_at_rest(), _pick_up)


func _pick_up() -> void:
	var thing: HeldProp = _at.takes if _at != null else null
	if thing == null or thing.is_held():
		_busy = false
		crewmate.rest()
		return
	thing.take(animator.character, _go_down_to(thing.handle_at_rest()))
	_prop = thing
	_prop.taken.connect(_on_taken, CONNECT_ONE_SHOT)


# Has them turn to [param point] (world), then do [param next].
func _face_then(point: Vector3, next: Callable) -> void:
	_about = point
	_next_move = next


func _turn_to_it() -> void:
	if _is_talking():
		return
	var before: float = crewmate.facing
	var turns: int = crewmate.turns
	crewmate.face_towards(_about)
	# Somebody just arrived is still coming round to the way their stop faces, so the
	# way to the thing goes on changing: they'd be carried past it.
	if absf(angle_difference(before, crewmate.facing)) >= 0.001:
		return
	crewmate.turns = turns
	if crewmate.has_turned(FACED):
		var next: Callable = _next_move
		_next_move = Callable()
		next.call()


## What the body does for a handle [param high] up, a share of the hips' height.
static func way_down_to(high: float) -> StringName:
	if high < LOW:
		return STOOP_LOW if high < LOWEST else STOOP
	return REACH if high > HIGH else LEAN


# Goes down, or leans in, to a handle at [param point] (world). Returns the seconds until
# the hand can be there.
func _go_down_to(point: Vector3) -> float:
	var body: CharacterModel = animator.character if animator != null else null
	if body == null or body.skeleton == null:
		return -1.0
	var hips: float = body.skeleton.motion_scale * body.skeleton.global_basis.get_scale().y
	var way: StringName = way_down_to((point.y - crewmate.global_position.y) / maxf(hips, 0.1))
	if way == STOOP_LOW and body.clip_length(way) <= 0.0:
		way = STOOP
	if body.clip_length(way) <= 0.0:
		way = LEAN
	animator.play_once(way)
	return GETS_THERE[way]


# Done with the thing, they face the way they stand again. Not away from somebody who has
# started talking to them meanwhile: the conversation turns them back as it ends.
func _turn_back() -> void:
	if not _is_talking():
		crewmate.rest()


func _on_taken() -> void:
	_busy = false
	_turn_back()
	if _at == null:
		return
	if _at.animation != &"" and _prop != null:
		_prop.carry(false)
	_show(_at.animation if _at.animation != &"" else home_animation)
	_steady_a_hand()


func _is_in_reach(prop: HeldProp) -> bool:
	var gap: Vector3 = prop.global_position - crewmate.global_position
	return Vector2(gap.x, gap.z).length() <= ARMS_REACH


# Lets go of anything at once and stops work: a cutscene wants them, or they're
# sent home. Their round goes on from the next stop when they're free.
func _let_go() -> void:
	if _busy:
		crewmate.rest()
	_busy = false
	_next_move = Callable()
	_take_hand_away(0.0)
	var held: HeldProp = _prop
	_prop = null
	if is_instance_valid(held):
		if held.taken.is_connected(_on_taken):
			held.taken.disconnect(_on_taken)
		held.drop()
	if stops != null and _place == Place.ERRAND:
		_wait = minf(_wait, retry_seconds)
		_show(home_animation)


func _leave_bed() -> void:
	if is_abed():
		_abed.leave_at_once()
	_abed = null


func _is_player_close() -> bool:
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	return player != null and player.visible \
			and player.global_position.distance_to(crewmate.global_position) < PLAYER_CLOSE


func _show(clip: StringName) -> void:
	if animator == null or clip == &"":
		return
	var body: CharacterModel = animator.character
	# Without this they'd go on with the last stop's work here.
	if body != null and clip != home_animation and body.clip_length(&"Idle") > 0.0 \
			and body.clip_length(clip) <= 0.0:
		if not INSTEAD.has(clip):
			push_warning("Islander: %s has no animation '%s' in their cast file"
					% [crewmate.name, clip])
		clip = INSTEAD.get(clip, &"")
		if clip == &"":
			clip = home_animation
	animator.set_idle(clip)


# Dyes the greybox's coat.
func _dye_coat() -> void:
	if coat_meshes.is_empty():
		return
	var cloth: StandardMaterial3D = StandardMaterial3D.new()
	cloth.albedo_color = coat_colour
	cloth.roughness = 1.0
	for mesh: MeshInstance3D in coat_meshes:
		mesh.material_override = cloth


# They stay at [param where] for a while: the animation for it, and a wait.
func _settle(where: Place) -> void:
	_set_place(where)
	_at = _to if where == Place.ERRAND else null
	_to = null
	if _at != null:
		_wait = rng.randf_range(_at.seconds.x, maxf(_at.seconds.x, _at.seconds.y))
		_start_work()
		return
	var staying: Vector2 = home_seconds if where == Place.HOME else errand_seconds
	_wait = rng.randf_range(staying.x, maxf(staying.x, staying.y))
	var clip: StringName = home_animation if where == Place.HOME else errand_animation
	_show(clip)


func _on_walk_ended() -> void:
	if _arrived:
		_settle(Place.ERRAND if _place == Place.TO_ERRAND else Place.HOME)
		return
	# Stopped on the way (a cutscene, or the walk was cancelled): back to
	# where they set off from, to try again in a moment.
	_to = null
	if stops != null:
		_set_place(Place.HOME if _at == null else Place.ERRAND)
	else:
		_set_place(Place.ERRAND if _place == Place.TO_HOME else Place.HOME)
	_wait = retry_seconds


func _set_place(where: Place) -> void:
	if where == _place:
		return
	_place = where
	place_changed.emit(where)


func _is_talking() -> bool:
	var conversation: Conversation = Conversation.find(self)
	return conversation != null and conversation.is_active() \
			and conversation.partner == crewmate
