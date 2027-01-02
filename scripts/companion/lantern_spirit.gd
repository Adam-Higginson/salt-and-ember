class_name LanternSpirit
extends Node3D
## The lantern spirit: a small floating lantern with eyes who pulled you from
## the sea and now never leaves your side. He floats by your shoulder with a
## lazy bob, lighting the way; when you stop at something for a moment he
## drifts over to hover above it, curious; he blinks now and then.
##
## His body is a [LanternFace], which shows what he feels: pleased when
## something good happens, tired when he's dim, worried or set when a fight
## calls for it, his flame as strong as his [member warmth], rain on his
## glass when he's out in it. A cutscene can take his look over.
##
## He lives in the world, not on the player (he's top-level), so he lags a
## little behind when you walk off and catches up. Whatever you stand on
## (the sailing ship) carries him along too, so he never trails behind the
## ship as it sails.

## Emitted when he settles on something new to look at, or null when he
## comes back to you.
signal attention_changed(target: Node3D)

## What his light is saying about a fight. See [method set_mood].
enum Mood {
	## Nothing to say: his usual glow.
	CALM,
	## Flickering hard: something is about to strike.
	WARNING,
	## Bright and steady: there's an opening.
	OPEN,
}

## What he can do with his whole body when a cutscene asks: [code]@anim lantern Give[/code]
## (see [method act]). Breathe_In lasts until the next.
const MOVES: Array[StringName] = [&"Breathe_In", &"Give", &"Start", &"Hop", &"Sag", &"Nod",
		&"Settle"]
## A marker in this group is his home: he stays there instead of following.
const HOME_GROUP: StringName = &"lantern_home"
## The file of his reactions to things you do, in [code]data/dialogue[/code]:
## each section is tagged with the moment it's for, like [code][on caught][/code].
const MOMENTS: StringName = &"moments"
## The story flag that says he's gone low (#158): home from the sea small
## and blue, and silent until he's fed (#155). Set by the intro,
## cleared by the remedy, saved with the voyage.
const LOW_FLAG: StringName = &"ship_lantern_low"
## While he's low his flame leans, barely, toward a node in this group: the
## galley's hob, the one nudge he can still give.
const LONGS_FOR_GROUP: StringName = &"lantern_longs_for"
## How far his flame leans while he's low, 0 to 1.
const LOW_LEAN: float = 0.45
## While he's well his flame leans toward a node in this group: what's next,
## his only way of pointing (#297; on the home island, [HomeErrand] moves one
## there). Separate from [constant LONGS_FOR_GROUP], whose hob is always there.
const LEADS_TO_GROUP: StringName = &"lantern_leads_to"
## How far his flame leans toward what's next, 0 to 1: a gentle tip.
const LEAD_LEAN: float = 0.35

## Where he floats relative to the player, in metres: to the right, up, and
## behind (along the way the player faces).
@export var follow_offset: Vector3 = Vector3(0.55, 1.7, 0.45)
## How hard he's pulled towards where he wants to be.
@export var stiffness: float = 16.0
## How quickly his drifting settles (higher is less floaty).
@export var damping: float = 7.5
## How far he bobs up and down, in metres, and how often, per second.
@export var bob_height: float = 0.07
@export var bob_rate: float = 0.6
## How far above something he hovers when he goes to look at it, in metres.
@export var hover_height: float = 1.45
## How long you must face something before he goes to look at it, in seconds,
## so he doesn't dart about as you walk past things.
@export var dwell_seconds: float = 0.6
## If he's ever further than this from you (say, after you're moved), he
## simply reappears by your side.
@export var leash: float = 6.0
## How hard it must be raining for it to run down his glass, 0 to 1.
@export var streak_rain: float = 0.3
## How long his glass stays fogged after he comes in from the rain, in seconds.
@export var fog_seconds: float = 4.0

## Below this warmth he floats weaker (see [method weakness]): lower, lagging
## further behind, bobbing more and with a guttering light.
@export var weak_below: float = 0.6
## How much lower than usual he floats at his weakest, in metres.
@export var weak_drop: float = 0.4
## How much further behind you he floats at his weakest, in metres.
@export var weak_lag: float = 0.3
## How much slower to catch up he is at his weakest, as a share of his
## usual stiffness.
@export_range(0.1, 1.0) var weak_stiffness: float = 0.4

## How much warmth he loses a minute, 0 to 1. A warm meal shared with him
## brings it back (see [SupperSpot]).
@export var warmth_per_minute: float = 0.025
## The least warmth he fades to: dim, but never out.
@export var min_warmth: float = 0.25
## How strong his flame is at his weakest, as a share of his full flame.
@export_range(0.0, 1.0) var weakest_flame: float = 0.35
## How far over he has fallen, in radians: 0 is upright.
var slumped: float = 0.0

## How near you must be for him to see what you do and say something about
## it, in metres, when he's at home rather than at your shoulder.
@export var earshot: float = 8.0

## The player he follows. Set by the scene (he's in the player's scene).
@export var player: Player3D
## The player's interaction detector, which tells him what you're facing.
@export var detector: InteractionDetector3D

## What he's looking at now (hovering over), or null when he's with you.
var attention: Node3D:
	get:
		return _attention

## How warm and bright he is, 0 to 1: it fades slowly, and a shared meal
## rekindles him. His light's brightness and reach follow it.
var warmth: float = 1.0:
	set(value):
		warmth = clampf(value, min_warmth, 1.0)
		if warmth > 0.45:
			_said_dim = false

## The warmth he's held at while he's low (#249), or below zero for his
## usual weakest, [member min_warmth]. The ship's dark start holds him a
## little above it, so giving the stove his flame can take him lower.
var low_warmth: float = -1.0
## Someone else has put his flame out for a moment, so he has nothing to say about it.
var is_snuffed: bool = false

## What his light is saying about a fight (see [method set_mood]).
var mood: Mood:
	get:
		return _mood

## Where he lives, if anywhere: he hovers there rather than following you,
## and you go to him. Found by [constant HOME_GROUP] when the scene starts.
var home: Node3D = null

## Where a cutscene has put him, if anywhere: he stays there over anything
## else until let go (see [method hold_at]).
var held: Node3D:
	get:
		return _held if is_instance_valid(_held) else null

var _held: Node3D = null
## Whether something has his weight where he's held, a table or a hook: he doesn't bob.
var set_down: bool = false
var _afloat: float = 1.0

var _attention: Node3D = null
## What he's been sent to hover over in a fight (the lock-on target), or null.
var _cutscene_gaze: Node3D
## The move he's making (see [constant MOVES]), and what it adds to where and how he is:
## metres forward and up, and how far he tips forward, in radians.
var _acting: Tween = null
var _lunge: float = 0.0
var _lift: float = 0.0
var _dip: float = 0.0
## How far he's tipped to look up or down at something, in radians.
var _look_tilt: float = 0.0
var _watched: Node3D = null
var _mood: Mood = Mood.CALM
## His light's usual waver, kept so a fight can change it and put it back.
var _calm_amount: float = 0.0
var _calm_speed: float = 0.0
## Whether he's been told to leave home and follow, so he doesn't look for
## a home again.
var _left_home: bool = false
## Where his home was last tick, so he rides along as the ship carries it.
var _home_was: Vector3 = Vector3.ZERO
## Somewhere he's been asked to go for a moment (a meal on a table).
var _visit: Node3D = null
var _visit_left: float = 0.0
var _said_dim: bool = false
## Warmth from the remedy, waiting for him to be well enough to take it.
var _owed_warmth: float = 0.0
## How long it takes him to come round once he's fed, in seconds.
var comes_round_in: float = 0.0
var _warming: Tween = null
var _candidate: Node3D = null
var _candidate_time: float = 0.0
var _velocity: Vector3 = Vector3.ZERO
## Where he is, before his bob is added.
var _spot: Vector3 = Vector3.ZERO
var _time: float = 0.0
## Seconds left of an excited little dance.
var _excited: float = 0.0
## Seconds left of fogged glass, after coming in from the rain.
var _fogged_left: float = 0.0
## The weather, found when first needed. Null in a scene with none.
var _weather: Weather = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _moments: RemarkPicker = null

@onready var _body: LanternFace = $Body
@onready var _light: Flicker = $Light
@onready var _voice: Speaker = $Voice
@onready var _hum: Hum = $Hum


func _ready() -> void:
	top_level = true
	Seeding.apply(_rng, self, &"lantern_spirit")
	_moments = RemarkPicker.new(_rng)
	_calm_amount = _light.amount
	_calm_speed = _light.speed
	if is_instance_valid(detector):
		detector.focus_changed.connect(_on_focus_changed)
	Game.dialogue.flag_changed.connect(func(flag: StringName, value: int) -> void:
		if flag == LOW_FLAG and value == 0 and _owed_warmth > 0.0:
			var owed: float = _owed_warmth
			_owed_warmth = 0.0
			rekindle(owed, comes_round_in))
	# He's a child of the player, so he's ready before the player is: wait
	# until the player has its model before finding its shoulder.
	_settle.call_deferred()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_time += delta
	_notice(delta)
	_cool(delta)
	_visit_left = maxf(_visit_left - delta, 0.0)
	# Ride along with whatever carries him (where he's held, his home, or
	# what the player stands on), then drift towards where he wants to be.
	var carrier: Node3D = _carrier()
	if carrier != null:
		_spot += carrier.global_position - _home_was
		_home_was = carrier.global_position
	else:
		_spot += player.get_platform_velocity() * delta
	var goal: Vector3 = goal_spot()
	if _spot.distance_to(goal) > leash:
		snap_to_player()
		return
	var pull: Vector3 = (goal - _spot) * lerpf(stiffness, stiffness * weak_stiffness,
			weakness()) - _velocity * damping
	_velocity += pull * delta
	_spot += _velocity * delta
	_excited = maxf(_excited - delta, 0.0)
	var hop: float = absf(sin(_time * 14.0)) * 0.14 * minf(_excited, 1.0)
	_afloat = move_toward(_afloat, 0.0 if set_down else 1.0, delta * 3.0)
	_face(delta)
	var ahead: Vector3 = -_body.global_basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	global_position = _spot + Vector3.UP * ((bob_offset(_time) + hop) * _afloat + _lift) \
			+ ahead * _lunge


func _process(delta: float) -> void:
	_express(delta)


## Puts him straight back where he belongs, at rest: at home if he has one,
## otherwise by the player's shoulder.
func snap_to_player() -> void:
	if not is_instance_valid(player):
		return
	_velocity = Vector3.ZERO
	var carrier: Node3D = _carrier()
	if carrier != null:
		_home_was = carrier.global_position
	_spot = goal_spot()
	global_position = _spot
	reset_physics_interpolation()


## Keeps him at [param spot] (a mark), over anything else he'd do, until
## [method let_go]: a cutscene placing him. With [param at_once] he's simply
## there; otherwise he floats over.
func hold_at(spot: Node3D, at_once: bool = false) -> void:
	_held = spot
	if at_once:
		snap_to_player()
	else:
		_home_was = spot.global_position


## Lets him go back to where he'd be (home, or your shoulder), floating there.
func let_go() -> void:
	_held = null
	var carrier: Node3D = _carrier()
	if carrier != null:
		_home_was = carrier.global_position


## Gives some of his own flame away (#249: lighting the galley stove): he
## goes dimmer by [param amount], and if he's low, to his weakest.
func give_flame(amount: float) -> void:
	low_warmth = -1.0
	warmth -= amount
	_apply_warmth()


## Says [param words] in a speech bubble beside him, quietly: a murmur he
## can manage even when he's low and silent to everything else (#249).
func murmur(words: String) -> void:
	_voice.say(words)


## How weak he looks, 0 (his usual self) to 1 (as weak as he gets), from how
## warm he is while he's low: below [member weak_below] he floats lower and lags, bobs more
## and his light gutters.
func weakness() -> float:
	# Only while he's low (the ship's dark start): an ordinary dim spell in
	# play doesn't make him sag.
	if not is_low():
		return 0.0
	return clampf(remap(warmth, min_warmth, weak_below, 1.0, 0.0), 0.0, 1.0)


## Warms him back up by [param amount] (0 to 1): a meal shared with him. Over
## [param seconds] it comes up from his wick, through his glass, and leaps past
## itself once before it settles.
func rekindle(amount: float, seconds: float = 0.0) -> void:
	if _warming != null:
		_warming.kill()
	if seconds <= 0.0 or not is_inside_tree():
		warmth += amount
		_apply_warmth()
		return
	_warming = create_tween()
	_warming.tween_property(self, ^"warmth", minf(warmth + amount, 1.0), seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_warming.parallel().tween_property(_body, ^"swell", 1.55, seconds * 0.35) \
			.set_delay(seconds * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_warming.tween_property(_body, ^"swell", 1.0, 0.7).set_trans(Tween.TRANS_SINE)


## Warms him by [param amount] now, or, while he's low, the moment he's well
## again (#155): fed the remedy, the warmth arrives as he comes back.
func rekindle_when_well(amount: float) -> void:
	if not is_low():
		rekindle(amount)
		return
	_owed_warmth += amount


## Goes to hover just over [param place] for [param seconds] (to eat
## something set down there), then comes back.
func visit(place: Node3D, seconds: float) -> void:
	_visit = place
	_visit_left = seconds


## Whether he's off visiting somewhere just now.
func is_visiting() -> bool:
	return _visit_left > 0.0 and is_instance_valid(_visit)


## Sends him to hover over [param target] and watch it (what the player is
## locked on to), or with null, calls him back. At home he stays put.
func watch(target: Node3D) -> void:
	_watched = target


## What he's been sent to watch, or null.
func watching() -> Node3D:
	return _watched if is_instance_valid(_watched) else null


## Makes his light say something about a fight: flickering hard as a
## warning, bright and steady for an opening, or back to his usual glow.
func set_mood(value: Mood) -> void:
	_mood = value
	_apply_warmth()


## Leaves home to follow at the player's shoulder, as he used to, and
## doesn't go back.
func leave_home() -> void:
	_left_home = true
	home = null
	snap_to_player()


## Whether he's near enough to see what you're doing: always, at your
## shoulder; within [member earshot] of you, at home.
func is_in_earshot() -> bool:
	if not is_instance_valid(home) or not is_instance_valid(player):
		return true
	return global_position.distance_to(player.global_position) <= earshot


## Reacts to [param moment] (&"caught": you've landed a fish) if he's near
## enough to have seen it and you're not busy talking to somebody.
## Otherwise he missed it, and [param news] (if given) is flagged so he can
## bring it up when you next talk to him. Returns whether he said something.
func tell(moment: StringName, news: StringName = &"") -> bool:
	if is_low():
		return false
	if is_in_earshot() and not _is_in_conversation():
		remark(moment)
		return true
	if news != &"":
		Game.dialogue.set_flag(news)
	return false


## Says what he says at [param moment], picked from [param file] (a file of
## remarks in data/dialogue, [constant MOMENTS] unless given), in speech
## bubbles beside him, with a hop. Any chatter stops so he's heard.
func remark(moment: StringName, file: StringName = MOMENTS) -> void:
	if is_low():
		return
	var places: Dictionary[StringName, Vector3] = {_voice.who: _voice.global_position}
	var now: float = Seeding.seconds()
	var picked: Remark = _moments.pick(DialogueLibrary.remarks(file), places, Game.dialogue,
			now, moment)
	if picked == null:
		push_warning("LanternSpirit: nothing to say for the moment '%s' in %s" % [moment, file])
		return
	_moments.said(picked, now)
	if is_inside_tree():
		Chatter.hush_all(get_tree())
	for line: DialogueStep in RemarkPlayback.lines_of(picked, Game.dialogue):
		_voice.say(line.text, Speaker.style_for(line.tag))
	excite()


## Hums the memory melody, the few notes of it you have so far.
func hum() -> void:
	_hum.hum()


## Whether he's humming right now.
func is_humming() -> bool:
	return _hum.is_humming


## What he's saying now, or "" when he's quiet.
func saying() -> String:
	return _voice.saying


## Makes one of his [constant MOVES], for a cutscene. Returns whether he knows it.
func act(move: StringName) -> bool:
	if move not in MOVES:
		return false
	if move == &"Hop":
		excite()
		return true
	if _acting != null:
		_acting.kill()
	_acting = create_tween().set_trans(Tween.TRANS_SINE)
	match move:
		&"Breathe_In":
			# Down and back before he goes forward, and he swells with it.
			_pose_to(0.16, -0.02, -0.02, 0.07, 0.94, 0.85)
			_pose_to(0.45, -0.11, 0.035, -0.17, 1.07, 1.45)
		&"Give":
			_acting.tween_property(_body, ^"door", 1.0, 0.09)
			_pose_to(0.13, 0.27, -0.03, 0.27, 1.1, 1.9, true)
			_pose_to(0.16, 0.22, -0.05, 0.2, 0.9, 0.45)
			_pose_to(0.4, -0.05, -0.03, -0.08, 0.96, 0.6)
			_acting.parallel().tween_property(_body, ^"door", 0.0, 0.5)
			_pose_to(0.6, 0.0, 0.0, 0.0, 1.0, 1.0)
		&"Start":
			_pose_to(0.1, 0.0, -0.01, 0.05, 0.86, 0.8)
			_pose_to(0.13, 0.0, 0.05, -0.1, 1.14, 1.35)
			_pose_to(0.13, 0.0, 0.0, 0.0, 0.95, 1.1)
			_pose_to(0.16, 0.0, 0.0, 0.0, 1.0, 1.0)
		&"Sag":
			_pose_to(0.45, 0.02, -0.07, 0.15, 0.95, 0.7)
		&"Nod":
			_pose_to(0.16, 0.03, -0.02, 0.2, 0.97, 1.0)
			_pose_to(0.22, 0.0, 0.0, 0.0, 1.0, 1.0)
		&"Settle":
			_pose_to(0.4, 0.0, 0.0, 0.0, 1.0, 1.0)
	return true


# One step of a move, over [param seconds]: how far forward and up he goes, how far he
# tips, how he's squashed and how tall his flame stands.
func _pose_to(seconds: float, lunge: float, lift: float, dip: float, squash: float,
		swell: float, together: bool = false) -> void:
	if together:
		_acting.parallel()
	_acting.tween_property(self, ^"_lunge", lunge, seconds)
	_acting.parallel().tween_property(self, ^"_lift", lift, seconds)
	_acting.parallel().tween_property(self, ^"_dip", dip, seconds)
	_acting.parallel().tween_property(_body, ^"squash", squash, seconds)
	_acting.parallel().tween_property(_body, ^"swell", swell, seconds)


## Hops about excitedly for a moment, a little brighter: something's
## happening (a fish on the line).
func excite() -> void:
	_excited = 1.6
	blink()
	if is_instance_valid(_light):
		_light.base_energy = 1.7


## Whether he's in the middle of an excited hop.
func is_excited() -> bool:
	return _excited > 0.0


## Blinks once, now.
func blink() -> void:
	_body.blink()


## Whether he's gone low from the sea and not yet been fed (#158).
func is_low() -> bool:
	return Game.dialogue.is_set(LOW_FLAG)


## The way his flame leans while he's low, in his own space: toward the
## nearest node in [constant LONGS_FOR_GROUP], level, [constant LOW_LEAN]
## long; zero if there's none.
func longing_lean() -> Vector3:
	return _lean_toward(LONGS_FOR_GROUP, LOW_LEAN)


## The way his flame leans while he's well, in his own space: toward the
## nearest node in [constant LEADS_TO_GROUP], level, [constant LEAD_LEAN]
## long; zero if there's none (aboard, where nothing leads).
func guiding_lean() -> Vector3:
	return _lean_toward(LEADS_TO_GROUP, LEAD_LEAN)


## His face: his eyes, his flame and his glass.
func face() -> LanternFace:
	return _body


## The look his eyes should have now, from what's going on: a fight's
## signal first, then how tired he is, then a moment's delight. (Tired
## wins over delight: he hops when he tells you he's dim, and shouldn't
## look pleased about it.)
func everyday_expression() -> LanternFace.Look:
	match _mood:
		Mood.WARNING:
			return LanternFace.Look.WORRIED
		Mood.OPEN:
			return LanternFace.Look.DETERMINED
	if warmth < 0.4 or is_low():
		return LanternFace.Look.TIRED
	if _excited > 0.0:
		return LanternFace.Look.PLEASED
	return LanternFace.Look.CALM


## How strong his flame is for how warm he is, 0 to 1: never quite out.
func flame_strength() -> float:
	return remap(warmth, min_warmth, 1.0, weakest_flame, 1.0)


## Keeps his eyes on a cutscene actor until the conversation releases him.
func face_actor(target: Node3D) -> void:
	_cutscene_gaze = target


## Where he wants to be now: at home if he has one; otherwise hovering over
## what he's looking at, or by the player's shoulder.
func goal_spot() -> Vector3:
	if held != null:
		return held.global_position
	if _visit_left > 0.0 and is_instance_valid(_visit):
		return _visit.global_position + Vector3.UP * 0.45
	if is_instance_valid(home):
		return home.global_position
	if is_instance_valid(_watched):
		# Beside it, clear of the lock-on arrow.
		var toward: Vector3 = Duellist.flat_direction(player.global_position, _watched.global_position)
		return _hover_over(_watched) + toward.cross(Vector3.UP) * 0.4
	if is_instance_valid(_attention):
		return _hover_over(_attention)
	var weak: float = weakness()
	var offset: Vector3 = follow_offset + Vector3(0.0, -weak_drop, weak_lag) * weak
	return follow_spot(player.global_position, player.facing, offset)


## The spot by the shoulder of a player at [param player_position] facing
## [param facing], [param offset] metres to the right, up and behind.
static func follow_spot(player_position: Vector3, facing: Vector3, offset: Vector3) -> Vector3:
	var forward: Vector3 = Vector3(facing.x, 0.0, facing.z)
	forward = forward.normalized() if forward.length() > 0.001 else Vector3.FORWARD
	var right: Vector3 = forward.cross(Vector3.UP)
	return player_position + right * offset.x + Vector3.UP * offset.y - forward * offset.z


# The spot just above [param what], leaning a little towards the player.
func _hover_over(what: Node3D) -> Vector3:
	var toward_player: Vector3 = player.global_position - what.global_position
	toward_player.y = 0.0
	var lean: Vector3 = toward_player.normalized() * 0.35 if toward_player.length() > 0.01 \
			else Vector3.ZERO
	return what.global_position + Vector3.UP * hover_height + lean


## How far up or down his bob has taken him at [param time] seconds.
func bob_offset(time: float) -> float:
	# Stiller while a cutscene has him look at somebody: the camera is close.
	var share: float = 0.35 if is_instance_valid(_cutscene_gaze) else 1.0
	return sin(time * TAU * bob_rate) * bob_height * (1.0 + weakness()) * share


# Decides whether to go and look at what the player's facing: only once
# they've faced it for a moment.
func _notice(delta: float) -> void:
	if _candidate == _attention:
		return
	if _candidate == null:
		_set_attention(null)
		return
	_candidate_time += delta
	if _candidate_time >= dwell_seconds:
		_set_attention(_candidate)


# Fades a little, and lets you know when he's getting low. Gone low from the
# sea, he's as dim as he goes and says nothing about it.
func _cool(delta: float) -> void:
	if is_low():
		warmth = low_warmth if low_warmth >= 0.0 else min_warmth
		_apply_warmth()
		return
	warmth -= warmth_per_minute * delta / 60.0
	_apply_warmth()
	if warmth < 0.4 and not _said_dim and not is_snuffed:
		_said_dim = true
		tell(&"dim")


# His light follows his warmth: dimmer and closer in when he's cold.
func _apply_warmth() -> void:
	if not is_instance_valid(_light):
		return
	_light.omni_range = lerpf(2.4, 4.5, warmth)
	var bright: float = 1.35 if _attention != null else 1.1
	# Weak, his light gutters: more waver, and quicker.
	_light.amount = lerpf(_calm_amount, 0.5, weakness())
	_light.speed = lerpf(_calm_speed, 9.0, weakness())
	match _mood:
		Mood.WARNING:
			_light.amount = 0.9
			_light.speed = 26.0
		Mood.OPEN:
			bright = 2.6
	# A fight's signal matters more than an excited hop's extra glow.
	if _excited <= 0.0 or _mood != Mood.CALM:
		_light.base_energy = bright * lerpf(0.4, 1.0, warmth)


# What he rides along with as it moves: where he's held, or his home, or
# null (then he rides with what the player stands on).
func _carrier() -> Node3D:
	if held != null:
		return held
	return home if is_instance_valid(home) else null


# Finds his home, if the scene has one, and goes to where he belongs.
func _settle() -> void:
	# Put off to the end of the first frame: the scene may be gone by then.
	if not is_inside_tree():
		return
	if not _left_home:
		home = get_tree().get_first_node_in_group(HOME_GROUP) as Node3D
	snap_to_player()


# Whether you're in a proper conversation with somebody: he won't interrupt.
func _is_in_conversation() -> bool:
	if not is_inside_tree():
		return false
	var conversation: Conversation = Conversation.find(self)
	return conversation != null and conversation.talking != &""


func _set_attention(target: Node3D) -> void:
	if target == _attention:
		return
	_attention = target
	# A little brighter when he's interested in something.
	_apply_warmth()
	attention_changed.emit(target)


func _on_focus_changed(interactable: Interactable3D) -> void:
	_candidate = interactable
	_candidate_time = 0.0


# Turns to look where he's going: at what he's interested in, or the way the
# player faces.
func _face(delta: float) -> void:
	_body.rotation.z = rotate_toward(_body.rotation.z, slumped, delta * 7.0)
	var looking: bool = is_instance_valid(_cutscene_gaze) and absf(slumped) < 0.5
	if (slumped != 0.0 or set_down) and is_instance_valid(_held) and not looking:
		# Fallen, or set down on something, he sits whichever way the mark points.
		_tilt_to(0.0 if slumped != 0.0 else _slope(), delta)
		_turn_towards(-_held.global_basis.z, delta)
		return
	var look: Vector3 = player.facing
	if looking:
		# At somebody's eyes, not the floor they stand on.
		look = FacePerformer.look_point(_cutscene_gaze) - global_position
		var pitch: float = atan2(look.y, Vector2(look.x, look.z).length())
		_tilt_to(clampf(pitch, -0.24, 0.24), delta)
		_turn_towards(look, delta)
		return
	_tilt_to(0.0, delta)
	if is_instance_valid(home):
		# At home he watches you, when you're near enough to watch.
		if not is_in_earshot():
			return
		look = player.global_position - global_position
	elif is_instance_valid(_watched):
		look = _watched.global_position - global_position
	elif is_instance_valid(_attention):
		look = _attention.global_position - global_position
	_turn_towards(look, delta)


# How far what he's set down on tips him back, in radians, whichever way up it is.
func _slope() -> float:
	var up: Vector3 = _held.global_basis.y.normalized()
	var ahead: Vector3 = -_held.global_basis.z
	up *= signf(up.y) if up.y != 0.0 else 1.0
	return asin(clampf(-up.dot(Vector3(ahead.x, 0.0, ahead.z).normalized()), -0.5, 0.5))


func _tilt_to(pitch: float, delta: float) -> void:
	_look_tilt = rotate_toward(_look_tilt, pitch, delta)
	_body.rotation.x = _look_tilt - _dip


func _turn_towards(look: Vector3, delta: float) -> void:
	if Vector2(look.x, look.z).length() < 0.01:
		return
	var yaw: float = atan2(-look.x, -look.z)
	_body.rotation.y = rotate_toward(_body.rotation.y, yaw, delta * 4.0)


# Shows what he feels on his face, unless a cutscene is directing it.
func _express(delta: float) -> void:
	_body.strength = flame_strength()
	_light.light_color = _body.flame_colour()
	var in_rain: bool = _is_in_rain()
	if _body.streaked and not in_rain:
		_fogged_left = fog_seconds
	_fogged_left = maxf(_fogged_left - delta, 0.0)
	_voice.muted = is_low()
	if _body.directed:
		return
	_body.expression = everyday_expression()
	# Since #183 the sea leaves him dim, never cracked: his glass stays whole.
	_body.cracked = false
	_body.lean = longing_lean() if is_low() else guiding_lean()
	_body.streaked = in_rain
	_body.fogged = _fogged_left > 0.0


# Whether he's out in rain hard enough to run down his glass: at your
# shoulder, with no roof over you. At home he's indoors.
func _is_in_rain() -> bool:
	if is_instance_valid(home) or not is_inside_tree():
		return false
	if not is_instance_valid(_weather):
		_weather = get_tree().get_first_node_in_group(Weather.GROUP) as Weather
		if _weather == null:
			return false
	return _weather.intensity >= streak_rain and not _weather.sheltered


# A level lean, [param amount] long, toward the nearest node in [param group].
func _lean_toward(group: StringName, amount: float) -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	var nearest: Node3D = null
	for node: Node in get_tree().get_nodes_in_group(group):
		var place: Node3D = node as Node3D
		if place != null and (nearest == null or global_position.distance_to(place.global_position)
				< global_position.distance_to(nearest.global_position)):
			nearest = place
	if nearest == null:
		return Vector3.ZERO
	var toward: Vector3 = _body.global_basis.inverse() * (nearest.global_position - global_position)
	toward.y = 0.0
	if toward.length() < 0.01:
		return Vector3.ZERO
	return toward.normalized() * amount
