class_name Onlooker
extends Node
## How one person takes the player's knife, thrown food and fly-pasts (#949).
## Every [Crewmate] makes one for itself (see [member Crewmate.reacts]), and
## [Commotion] tells it what happened.
##
## They start (a body clip from their cast file, [constant CLIPS]), turn to you,
## pull a face, make a noise ([ReactionVoices]) and say a line from
## [code]data/dialogue/reactions.dlg[/code]. Keep it up and they get cross, then
## give up on you until they've forgotten. Anything a model hasn't got (no clip,
## no face, no art at all) is left out and the rest happens.

## Emitted when they've started at something.
signal reacted(kind: Commotion.Kind)

const GROUP: StringName = &"onlookers"
## The clip each kind of start plays, by the name in the cast file.
const CLIPS: Dictionary[Commotion.Kind, StringName] = {
	Commotion.Kind.KNIFE: &"React_Flinch",
	Commotion.Kind.NEAR_MISS: &"React_Duck",
	Commotion.Kind.STRUCK: &"React_Hit",
	Commotion.Kind.FLY_PAST: &"React_Wow",
	Commotion.Kind.LANDING: &"React_Flinch",
}
## Those they only look at: no noise, and nobody minds.
const LOOKS: Array[Commotion.Kind] = [Commotion.Kind.ALOFT, Commotion.Kind.HEARD]
## The file of what they say, and the name in it for lines anybody may say.
const FILE: StringName = &"reactions"
const ANYONE: StringName = &"anyone"
## The moments [code]anyone[/code] needs a line for, or some people stay mute.
const SHARED_MOMENTS: Array[StringName] = [&"knife", &"thrown", &"struck", &"flypast",
		&"cross_knife", &"cross_thrown", &"enough", &"heavy", &"cross_heavy", &"aloft", &"landing"]
const SETTINGS: ReactionSettings = preload("res://data/reactions.tres")
## Above the feet, where their chest and head are, for what flies past.
const CHEST: float = 1.2
## How finely a throw's arc is followed when looking ahead.
const ARC_STEPS: int = 8
## How much further off than other talk a line shouted up at a flyer can be read.
const CALLING: float = 2.2
## How their noise carries: [code]unit_size[/code] and [code]max_distance[/code]
## in metres, and further for a cheer up at a flyer.
const NEAR_CARRY: Vector2 = Vector2(4.0, 22.0)
const FLYER_CARRY: Vector2 = Vector2(9.0, 40.0)

## The person this is: the parent.
var crewmate: Crewmate = null
## The distances and waits, so a test can change its own copy.
var settings: ReactionSettings = SETTINGS
## Shuffles who is quick and which line comes. Made when ready unless a test has one.
var rng: RandomNumberGenerator = null

## How often they've been provoked, forgotten bit by bit.
var annoyance: float:
	get:
		return _annoyance
## Whether they've had enough and are ignoring you.
var is_fed_up: bool:
	get:
		return _fed_up

var _annoyance: float = 0.0
var _fed_up: bool = false
var _flights: float = 0.0
var _clock: float = 0.0
var _next_body: float = 0.0
var _next_line: float = 0.0
var _next_flight: float = 0.0
var _next_aloft: float = 0.0
var _next_heard: float = 0.0
var _next_bump: float = 0.0
# When they've looked up at you for long enough.
var _watch_until: float = 0.0
## The throws already answered, by instance id.
var _seen_throws: Dictionary[int, bool] = {}
var _picker: RemarkPicker = null
var _playback: RemarkPlayback = RemarkPlayback.new()
var _voice: AudioStreamPlayer3D = null
## Seconds of the start still to run; above zero they're still looking.
var _left: float = 0.0
## Set when a start is waiting for its moment, so neighbours don't move as one.
var _waiting: bool = false
## Counts starts, so an old delayed one never plays over a newer.
var _token: int = 0
var _watched: CharacterModel = null
var _watching: Node3D = null
# What their head is still turning away from, by instance id: still ours.
var _letting_go: int = 0
var _face: FacePerformer = null
var _posed: CrewAnimator = null
var _turned: bool = false
# Which way they faced before turning to look.
var _faced: float = 0.0
# Their count of turns after ours, so we only undo a turn nobody has followed.
var _turn: int = 0
# Their line is chosen and coming, so nobody else takes one meanwhile.
var _claimed: bool = false
# Which of their animator's poses is ours, so only ours is let go.
var _pose: int = -1


## The one on [param who], or null.
static func of(who: Crewmate) -> Onlooker:
	return null if who == null else who.get_node_or_null(^"Onlooker") as Onlooker


## Whether [param who] is in the middle of a start.
static func is_busy_reacting(who: Crewmate) -> bool:
	var onlooker: Onlooker = of(who)
	return onlooker != null and onlooker.is_reacting()


func _ready() -> void:
	crewmate = get_parent() as Crewmate
	add_to_group(GROUP)
	if rng == null:
		rng = Seeding.new_rng(self, &"onlooker")
	_picker = RemarkPicker.new(rng)
	_voice = AudioStreamPlayer3D.new()
	_voice.position.y = 1.5
	crewmate.add_child.call_deferred(_voice)
	_find_conversation.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta
	_annoyance = maxf(0.0, _annoyance - delta / maxf(settings.forget_seconds, 0.1))
	_flights = maxf(0.0, _flights - delta / maxf(settings.fly_forget_seconds, 0.1))
	if crewmate.head != null and not _playback.is_playing() and not _claimed:
		crewmate.head.bubble.reach = 1.0
	if _fed_up and _annoyance < 1.0:
		_fed_up = false
	if _left <= 0.0 and not _waiting:
		return
	if crewmate.is_performing() or not crewmate.is_present():
		drop()
		return
	_left -= delta
	if _left <= 0.0 and not _waiting:
		_settle()


## Whether they're starting, or about to.
func is_reacting() -> bool:
	return _left > 0.0 or _waiting


## Whether they're saying a line about it.
func is_speaking() -> bool:
	return _playback.is_playing()


## Cuts their line and noise short, and leaves the rest of the start to run.
func hush() -> void:
	_claimed = false
	_playback.stop(true)
	ReactionVoices.stop(_voice)


## How far their chest is from [param point], in metres.
func distance_to(point: Vector3) -> float:
	return (crewmate.global_position + Vector3.UP * CHEST).distance_to(point)


## Whether anybody (but [param except]) is saying a line about it, or is about to.
static func anybody_speaking(tree: SceneTree, except: Onlooker = null) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var other: Onlooker = node as Onlooker
		if other != null and other != except and (other.is_speaking() or other._claimed) \
				and other.crewmate.is_present():
			return true
	return false


## Whether they'd notice [param kind] happening at [param at]: near enough, in
## sight, free, and not just this moment startled.
func notices(kind: Commotion.Kind, at: Vector3, velocity: Vector3, thing: Node3D) -> bool:
	match kind:
		Commotion.Kind.KNIFE:
			var gap: Vector3 = at - crewmate.global_position
			return absf(gap.y) < 2.0 and Vector2(gap.x, gap.z).length() <= settings.knife_reach \
					and _clock >= _next_body and _is_free() and _can_see(at + Vector3.UP)
		Commotion.Kind.NEAR_MISS:
			if thing == null or _seen_throws.has(thing.get_instance_id()):
				return false
			if thing.is_in_group(Commotion.HEAVY):
				return _clock >= _next_body and rolls_past(crewmate.global_position, at,
						velocity, settings.thrown_warning) <= settings.heavy_near \
						and _is_free() and _can_see(at)
			var miss: float = closest_approach(crewmate.global_position + Vector3.UP * CHEST,
					at, velocity, settings.thrown_warning)
			# Ones coming straight at them too: they try to duck, and if it
			# misses them after all they've still seen it.
			return miss <= settings.thrown_near \
					and _clock >= _next_body and _is_free() and _can_see(at)
		Commotion.Kind.FLY_PAST:
			return velocity.length() >= settings.flying_speed and _clock >= _next_flight \
					and distance_to(at) <= settings.flying_near \
					and _flights < settings.fly_tired_of * 2.0 and _is_free() \
					and _can_see(at + Vector3.UP)
		Commotion.Kind.ALOFT:
			return at.y - crewmate.global_position.y >= settings.aloft_above \
					and distance_to(at) <= settings.aloft_near and _clock >= _next_aloft \
					and not is_reacting() and _is_free() and _can_see(at + Vector3.UP)
		Commotion.Kind.LANDING:
			var off: Vector3 = at - crewmate.global_position
			return -velocity.y >= settings.landing_speed and absf(off.y) < 1.5 \
					and off.slide(Vector3.UP).length() <= settings.landing_near \
					and _clock >= _next_bump and _is_free() and _can_see(at + Vector3.UP)
		Commotion.Kind.HEARD:
			return _clock >= _next_heard and not is_reacting() and _is_free()
	return false


## If they're already looking up at the player, goes on with it for a while. Returns
## whether they are.
func keep_watching(at: Vector3) -> bool:
	if _clock >= _watch_until or not is_reacting():
		return false
	if _can_see(at + Vector3.UP) and distance_to(at) <= settings.aloft_near * 1.3:
		_left = maxf(_left, 1.0)
	return true


## How near to somebody's feet at [param feet] something rolling along at [param at] will
## pass within [param seconds], in metres, or INF if it's going away or on another level.
static func rolls_past(feet: Vector3, at: Vector3, velocity: Vector3, seconds: float) -> float:
	var going: Vector3 = velocity.slide(Vector3.UP)
	var gap: Vector3 = (feet - at).slide(Vector3.UP)
	if absf(feet.y - at.y) > 2.0 or gap.dot(going) <= 0.0:
		return INF
	return gap.distance_to(Geometry3D.get_closest_point_to_segment(gap, Vector3.ZERO,
			going * seconds))


## How near to [param point] something thrown, at [param at] going at
## [param velocity], comes within [param seconds] as it falls, in metres, or INF
## if it's already going away.
static func closest_approach(point: Vector3, at: Vector3, velocity: Vector3,
		seconds: float) -> float:
	if velocity.length_squared() < 0.01 or (point - at).dot(velocity) <= 0.0:
		return INF
	var falls: float = ThrownFood.gravity()
	var nearest: float = INF
	var from: Vector3 = at
	for step: int in range(1, ARC_STEPS + 1):
		var time: float = seconds * step / ARC_STEPS
		var to: Vector3 = at + velocity * time + Vector3.DOWN * falls * time * time / 2.0
		nearest = minf(nearest, point.distance_to(
				Geometry3D.get_closest_point_to_segment(point, from, to)))
		from = to
	return nearest


## Starts them at [param kind], about [param thing] (the food) or else the
## player, speaking if [param may_speak]. Returns whether they took the say.
func react(kind: Commotion.Kind, thing: Node3D, may_speak: bool) -> bool:
	if not _is_free():
		return false
	var heavy: bool = thing != null and thing.is_in_group(Commotion.HEAVY)
	# A hit after a duck at the same throw is one provocation, not two.
	var ducked: bool = thing != null and _seen_throws.has(thing.get_instance_id())
	if heavy:
		# It's the same barrel each time, so the wait between one bump and the next counts.
		ducked = is_reacting()
		if kind == Commotion.Kind.STRUCK:
			if _clock < _next_bump:
				return false
			_next_bump = _clock + settings.body_wait * 2.0
	elif thing != null and kind != Commotion.Kind.HEARD:
		if kind == Commotion.Kind.STRUCK and _seen_throws.get(thing.get_instance_id(), false):
			return false
		_seen_throws[thing.get_instance_id()] = kind == Commotion.Kind.STRUCK
	var line_of: StringName = _provoke(kind, ducked, heavy)
	# Having had enough, they're only moved by something hitting them.
	if line_of == &"" and kind in [Commotion.Kind.KNIFE, Commotion.Kind.NEAR_MISS]:
		return false
	if not kind in LOOKS:
		_next_body = _clock + settings.body_wait
	var head_only: bool = kind == Commotion.Kind.FLY_PAST and _flights > settings.fly_tired_of
	# Whoever it landed on has the floor, over anybody talking about it going by.
	var hit: bool = kind == Commotion.Kind.STRUCK
	var speaks: bool = may_speak and line_of != &"" and not head_only \
			and (hit or (_clock >= _next_line and not anybody_speaking(get_tree())))
	if speaks and hit:
		_hush_the_others()
	# The one with the say is heard even while their line has to wait, so a
	# second swing is never a silent one.
	var noisy: bool = not kind in LOOKS and (speaks or hit or kind == Commotion.Kind.LANDING \
			or (may_speak and line_of != &"" and not head_only \
			and not anybody_speaking(get_tree(), self)))
	_claimed = speaks
	# A thrown thing must be ducked now; otherwise the near ones are quickest.
	var delay: float = 0.0
	if kind == Commotion.Kind.KNIFE:
		delay = rng.randf_range(0.04, 0.2)
	elif kind == Commotion.Kind.FLY_PAST:
		delay = rng.randf_range(0.05, 0.6)
	elif kind in LOOKS:
		delay = rng.randf_range(0.15, 0.9)
	elif kind == Commotion.Kind.LANDING:
		delay = rng.randf_range(0.02, 0.1)
	_token += 1
	_waiting = delay > 0.0
	if _waiting:
		var token: int = _token
		get_tree().create_timer(delay, false, true).timeout.connect(func() -> void:
			if token != _token:
				return
			if _is_free():
				# Somebody hit since may have taken the floor.
				_start(kind, thing, line_of, speaks and _claimed,
						noisy and speaks == (speaks and _claimed), head_only)
			else:
				_claimed = false
				_waiting = false)
	else:
		_start(kind, thing, line_of, speaks, noisy, head_only)
	return speaks


## Stops everything at once: a conversation or cutscene wants them.
func drop() -> void:
	_token += 1
	_waiting = false
	_claimed = false
	_playback.stop()
	ReactionVoices.stop(_voice)
	_left = 0.0
	_settle()


# Counts the provocation and returns the moment to speak of, or &"" for nothing.
func _provoke(kind: Commotion.Kind, ducked: bool, heavy: bool) -> StringName:
	match kind:
		Commotion.Kind.ALOFT:
			_watch_until = _clock + settings.aloft_seconds
			_next_aloft = _watch_until + settings.aloft_wait
			return &"aloft"
		Commotion.Kind.HEARD:
			_next_heard = _clock + settings.heard_wait
			return &""
		Commotion.Kind.LANDING:
			_next_bump = _clock + settings.body_wait * 2.0
			return &"landing"
	if kind == Commotion.Kind.FLY_PAST:
		_next_flight = _clock + settings.fly_wait
		_flights += 1.0
		return &"grumble" if _has_own(&"grumble") else &"flypast"
	if _fed_up:
		return &""
	if kind == Commotion.Kind.STRUCK:
		_annoyance += 0.5 if ducked else 1.5
	else:
		_annoyance += 1.0
	if _annoyance > settings.enough - 1:
		_fed_up = true
		return &"enough"
	var cross: bool = _annoyance > 1.6
	if heavy:
		return &"cross_heavy" if cross else &"heavy"
	if kind == Commotion.Kind.KNIFE:
		return &"cross_knife" if cross else &"knife"
	if cross:
		return &"cross_thrown"
	return &"struck" if kind == Commotion.Kind.STRUCK else &"thrown"


func _start(kind: Commotion.Kind, thing: Node3D, moment: StringName, speaks: bool,
		noisy: bool, head_only: bool) -> void:
	_waiting = false
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	var looked_at: Node3D = player
	if kind in [Commotion.Kind.NEAR_MISS, Commotion.Kind.HEARD]:
		looked_at = thing
	get_tree().call_group(Greetings.WAVERS, &"yield_to", crewmate)
	var seconds: float = 0.0
	if not head_only:
		seconds = _move(kind, looked_at, thing != null and thing.is_in_group(Commotion.HEAVY))
	_look(looked_at)
	var grumbling: bool = moment == &"grumble"
	var mood: StringName = &"surprised"
	if moment.begins_with("cross") or moment == &"enough" or grumbling:
		mood = &"angry"
	elif kind == Commotion.Kind.ALOFT and _has_own(&"grumble"):
		mood = &"angry"
	elif kind in [Commotion.Kind.FLY_PAST, Commotion.Kind.ALOFT]:
		mood = &"smile"
	_face = FacePerformer.of(crewmate)
	if _face != null:
		_face.set_mood(mood, 1.0, 0.12)
		if looked_at != null:
			_face.gaze_at(looked_at, 0.1)
	_left = maxf(seconds, 1.6 if head_only else 2.0)
	_claimed = false
	if speaks:
		_say(moment)
		if kind in [Commotion.Kind.FLY_PAST, Commotion.Kind.ALOFT] and crewmate.head != null:
			crewmate.head.bubble.reach = CALLING
	if noisy:
		var carry: Vector2 = FLYER_CARRY if kind == Commotion.Kind.FLY_PAST else NEAR_CARRY
		_voice.unit_size = carry.x
		_voice.max_distance = carry.y
		ReactionVoices.play(_voice, crewmate.person, kind, grumbling or moment.begins_with("cross") \
				or moment == &"enough", rng)
	reacted.emit(kind)


# Turns and plays the start. Returns how long it takes.
func _move(kind: Commotion.Kind, looked_at: Node3D, heavy: bool) -> float:
	var animator: CrewAnimator = crewmate.get_node_or_null(^"Animator") as CrewAnimator
	# Sat, knelt or bent to a job, only the head turns: a standing start would
	# swivel the seat or pop them upright.
	var walking: PersonWalker = _child_of_type_walker()
	# A walker's idle may still be the job they've just left.
	if animator != null and _is_low(animator) and (walking == null or not walking.is_walking):
		return 0.0
	var armed: bool = animator != null and animator.character != null
	var left: bool = armed and _holds(animator, true)
	var right: bool = armed and _holds(animator, false)
	if crewmate.hands_full:
		return 0.0
	# Both hands on a broom or the like: turning or stopping would swing it
	# through them, so only the head turns and they carry on.
	if left and right:
		return 0.0
	if looked_at != null and kind != Commotion.Kind.FLY_PAST:
		if walking != null and walking.is_walking and kind in LOOKS:
			# They look as they go.
			return 0.0
		if walking != null and walking.is_walking:
			walking.pause_for(2.2, looked_at.global_position)
		elif kind != Commotion.Kind.NEAR_MISS:
			if not _turned:
				_faced = crewmate.facing
			crewmate.face_towards(looked_at.global_position)
			_turned = true
			_turn = crewmate.turns
	if animator == null:
		return 0.0
	# Mid-stride, a standing start would skate.
	if walking != null and walking.is_walking and not walking.is_waiting \
			and kind == Commotion.Kind.FLY_PAST:
		return 0.0
	if not CLIPS.has(kind):
		return 0.0
	# There's no ducking under a barrel.
	var clip: StringName = CLIPS[Commotion.Kind.KNIFE] \
			if heavy and kind == Commotion.Kind.NEAR_MISS else CLIPS[kind]
	if animator.character == null or animator.character.clip_length(clip) <= 0.0:
		return 0.0
	# One hand full, and that arm stays where it was.
	clip = animator.character.keeping_hands(clip, left, right)
	animator.release_pose()
	var seconds: float = animator.play_once(clip)
	_posed = animator
	_pose = animator.pose_number()
	return seconds


func _holds(animator: CrewAnimator, left: bool) -> bool:
	var rig: Skeleton3D = animator.character.skeleton
	if rig == null:
		return false
	for node: Node in rig.get_children():
		var clasp: HandClasp = node as HandClasp
		if clasp != null and not clasp.is_queued_for_deletion() \
				and clasp.side == ("_l" if left else "_r"):
			return true
	return false


func _look(at: Node3D) -> void:
	var animator: CrewAnimator = crewmate.get_node_or_null(^"Animator") as CrewAnimator
	var model: CharacterModel = null if animator == null else animator.character
	if at == null or model == null:
		return
	if not crewmate.looks_up and is_instance_valid(model.watch) and model.watch != _watching \
			and model.watch.get_instance_id() != _letting_go:
		return
	model.watch = at
	model.turn_head(0.85, 0.18)
	_watched = model
	_watching = at


# Back to what they were doing.
func _settle() -> void:
	_left = 0.0
	if is_instance_valid(_watched) and (_watched.watch == _watching or _watched.watch == null):
		_watched.turn_head(0.0, 0.4)
		var model: CharacterModel = _watched
		# By its id: thrown food can be gone by then.
		var target: int = _watching.get_instance_id() if is_instance_valid(_watching) else 0
		_letting_go = target
		get_tree().create_timer(0.45, false).timeout.connect(func() -> void:
			# Unless a newer start has the head, or somebody else has turned it
			# again or given them something else to look at.
			if is_instance_valid(model) and _watched != model and model.head_turn < 0.01 \
					and (not is_instance_valid(model.watch)
							or model.watch.get_instance_id() == target):
				model.watch = null
				_letting_go = 0)
	_watched = null
	_watching = null
	if is_instance_valid(_face):
		_face.release()
	_face = null
	if is_instance_valid(_posed) and _posed.pose_number() == _pose:
		_posed.release_pose()
	_posed = null
	# Only if nobody has turned them since: a tease or a job keeps its facing.
	if _turned and crewmate.turns == _turn:
		crewmate.facing = _faced
	_turned = false


# About, free, and not somebody a cutscene, conversation or pose has.
func _is_free() -> bool:
	if crewmate == null or not crewmate.is_present() or crewmate.is_performing() \
			or not crewmate.can_process():
		return false
	var animator: CrewAnimator = crewmate.get_node_or_null(^"Animator") as CrewAnimator
	# Their own wave hello gives way; a pose somebody else holds doesn't.
	if animator != null and animator.is_directed() and animator != _posed \
			and not _is_waving(animator):
		return false
	# Fast asleep, they sleep through it.
	if crewmate.asleep:
		return false
	if animator != null and (String(animator.idle_animation).contains("Asleep")
			or String(animator.idle_animation).begins_with("Lay")):
		return false
	var conversation: Conversation = Conversation.find(self)
	return conversation == null or not conversation.is_active()


func _is_waving(animator: CrewAnimator) -> bool:
	for node: Node in get_tree().get_nodes_in_group(Greetings.WAVERS):
		var greetings: Greetings = node as Greetings
		if greetings != null and greetings.is_waving(animator):
			return true
	return false


func _is_low(animator: CrewAnimator) -> bool:
	var doing: String = String(animator.idle_animation)
	return animator.is_down() or doing.begins_with("Sit") or doing.begins_with("Lay") or doing.begins_with("Bench_") \
			or doing.begins_with("Farm_") or doing.contains("Kneel")


func _can_see(point: Vector3) -> bool:
	var head: Speaker = crewmate.head
	if head == null:
		return true
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	head.listener = player
	return head.in_sight_of(point)


func _hush_the_others() -> void:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Onlooker = node as Onlooker
		if other != null and other != self and (other.is_speaking() or other._claimed):
			other.hush()


func _child_of_type_walker() -> PersonWalker:
	for child: Node in crewmate.get_children():
		var walker: PersonWalker = child as PersonWalker
		if walker != null:
			return walker
	return null


func _has_own(moment: StringName) -> bool:
	return not _lines(moment, _id()).is_empty()


func _id() -> StringName:
	return &"" if crewmate.person == null else crewmate.person.id


func _lines(moment: StringName, speaker: StringName) -> Array[Remark]:
	var found: Array[Remark] = []
	for remark: Remark in DialogueLibrary.remarks(FILE):
		if remark.moment == moment and remark.speakers.size() == 1 \
				and remark.speakers[0] == speaker:
			found.append(remark)
	return found


# Their own line if there is one (mostly), else anybody's.
func _say(moment: StringName) -> void:
	var head: Speaker = crewmate.head
	if head == null or head.muted:
		return
	var own: Array[Remark] = _lines(moment, _id())
	var shared: Array[Remark] = _lines(moment, ANYONE)
	var from: Array[Remark] = own
	if own.is_empty() or (rng.randf() > 0.7 and not shared.is_empty()):
		from = shared
	if from.is_empty():
		return
	var places: Dictionary[StringName, Vector3] = {_id(): head.global_position,
			ANYONE: head.global_position}
	var remark: Remark = _picker.pick(from, places, Game.dialogue, _clock, moment)
	if remark == null:
		return
	# Cut passing talk and their own last line, not what the story queued behind.
	Chatter.hush_all(get_tree(), true)
	_playback.stop(true)
	# Anything of theirs up now is a line the story gave them: leave it.
	if head.is_busy():
		return
	head.listener = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	var speakers: Dictionary[StringName, Speaker] = {_id(): head, ANYONE: head}
	if _playback.start(remark, speakers, Game.dialogue):
		_picker.said(remark, _clock)
		_next_line = _clock + settings.line_wait


func _find_conversation() -> void:
	var conversation: Conversation = Conversation.find(self)
	if conversation != null:
		conversation.started.connect(func(_tree_id: StringName) -> void: drop())
