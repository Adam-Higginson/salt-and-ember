class_name HomeWalk
extends Node
## The last evening at home. Fresh games run [constant OPENING_FILM] from
## the title choice into the cottage errand. The earlier lantern flight
## ([constant VIEW_TALK]) is still available to scenes and tests that
## explicitly select it. On first watch the companion stays asleep until
## the home tune plays. Both paths use the same quest gates. Boarding sends the lantern to the bow
## and starts the rowing beat in [HomeWaters].
##
## Where it's up to: [enum Phase]. ROWING is the old start (you at the oars,
## no walking): it's what home waters does on its own (F6) with no title.
## A new game's title turns walking on ([member HomeTitle.enabled]).
##
## The clip calls [method wake_lantern], [method start_flight],
## [method lantern_pleased] and [method end_flight] from its timeline.
##
## Built to be extended: each errand (#297 to #301) sets its own flag, and the
## quest data says which quests the boat waits for
## (a tick box in the Quest panel, #460, #465), so you change the gate there.
##
## [b]The stand-in.[/b] Visiting the mooring on the summit ([member summit])
## sets every flag in [member stand_in_flags]. It is empty now, since every
## errand sets its own flag, so the visit does nothing; it is kept as a hook for
## trying the opening with a shortcut.

## Emitted when the held view is over and you're on foot, in control.
signal came_ashore
## Emitted when you tried the boat and the round isn't done: the flags missing.
signal refused(missing: Array[StringName])
## Emitted as you get into the boat, before the camera swings round: your twin
## waves from the door here (#299).
signal boarding_begun
## Emitted when you've got into the boat and the camera is on the rowing view:
## the rowing beat starts here.
signal rowed_out

## Where it's up to.
enum Phase { ROWING, ASHORE, BOARDING }

## The moment the lantern says when the round isn't done.
const NOT_READY: StringName = &"not_ready"
## The cutscene of his waking, flight and talk: a file in data/dialogue.
const VIEW_TALK: StringName = &"home_wake"
const OPENING_FILM: StringName = &"opening_cinematic"
## The films that seat the twins together on the bench.
const BENCH_FILMS: Array[StringName] = [OPENING_FILM, &"check_bench"]
## How far apart the twins must be, in metres, to be solid to each other again
## after sitting together: past where their two bodies would touch.
const CLEAR_OF_EACH_OTHER: float = 1.0
## The film's section that rings the bell tower: the evening stroke under shot
## 10. The call to supper is Nell's voice now, not a second stroke.
const BELL_SECTIONS: Array[StringName] = [&"evening_bell"]
## The group a walk is in, so a film preview can wait out its hand-over.
const GROUP: StringName = &"home_walks"
const BenchTurn: GDScript = preload("res://scripts/intro/bench_turn.gd")
## How far the player is from the summit mooring to count as having visited it.
const SUMMIT_REACH: float = 4.0
## Flags only the row-out sets. A stage waiting for one can't hold the boat.
const AFTER_BOARDING: PackedStringArray = ["home_rowed_out", "home_at_buoy", "home_buoy_tended"]

## Whether a new game's title is followed by a walk ashore. Off, it ends at
## the oars, as it did before #294.
@export var walk_after_title: bool = true
## The player on foot.
@export var player: Player3D
## The boat you row out in.
@export var boat: Rowboat
## The lantern on the boat's bow pole.
@export var lantern: BowLantern
## The title, which hands over to the cutscene once you've answered.
@export var title: HomeTitle
## The rowing camera, which the rowing beat is seen through.
@export var rowing_camera: Camera3D
## Where you stand on the jetty (faces the way this node faces, -Z).
@export var stand: Marker3D
## The figure at the oars, hidden while you're ashore.
@export var rower: Node3D
## What Interact on the boat uses.
@export var boarding: Interactable3D
## The player's HUD, shown while you walk (its dialogue box shows the talk).
@export var hud: CanvasLayer
## The world's conversation engine, which plays the cutscene.
@export var conversation: Conversation
## The screen fade the opening film's [code]@fade[/code] cues drive. The title
## bows out to black through it, so the jetty and the change of camera are
## never seen between the title and the film's first shot (#573).
@export var film_fade: ScreenFade
## The mooring on the summit: visiting it is part of the round.
@export var summit: Node3D
## The flags the stand-in sets on visiting the summit. Empty now: each errand
## took its own out as it landed (the fish, the herbs and the chain are
## [HomeErrand]'s since #297, the stew is #299's).
@export var stand_in_flags: Array[StringName] = []
## Fall below this height and you're put back on the jetty.
@export var fall_below: float = -8.0

@export_group("The wake-up")
## The cutscene played when the title hands over (see [constant VIEW_TALK]).
## Empty for none: the lantern then just floats to you (tests).
@export var view_talk: StringName = VIEW_TALK
## Where in the opening film to begin: a new game has seen its first parts already, while
## the island was being made (see [Overture]).
var film_from: StringName = DialogueTree.START
## The lantern's way from his hook to your side.
@export var flight: LanternFlight
## The cutscene's first camera, put exactly where the title's camera is when
## it hands over, so there's no jump.
@export var opening_camera: Camera3D
## The view over your shoulder the cutscene ends on.
@export var view_camera: Camera3D
## The film may still be fading from black when the free camera is set.
## Use the standing mark, since the player can still be at the jetty.
@export var film_start: Marker3D
## Where the player should be looking as the director releases the last shot.
@export var film_destination: Marker3D
## Where the view and the player look when the film gives you your feet back: up
## the way your twin has just gone, so there is somebody there to follow.
@export var film_way_on: Marker3D
## The sibling's approach and final standing mark in the opening film.
@export var film_sibling: CrewAnimator
@export var film_seat: Marker3D
## How long he takes to yawn and stretch on his hook, in seconds.
@export var wake_seconds: float = 2.2
## How long he takes to grow to the walking lantern's size as he settles
## beside you, in seconds.
@export var grow_seconds: float = 1.5
## The least seconds the view is held before it swings into your own camera.
## It's held longer while the cutscene is still going.
@export var hold_seconds: float = 1.0
## Seconds the camera takes to swing from the held view to your own camera.
@export var hand_over_seconds: float = 3.0
## Where the lantern ends up beside you, from where you stand: at your left
## and a little ahead, in the held view's picture.
@export var lantern_beside: Vector3 = Vector3(-1.7, 1.75, -0.9)

@export_group("Rowing out")
## Seconds the camera takes to swing from the jetty to the rowing view.
@export var boarding_seconds: float = 1.8

## Terrain and line caches for this walk only.
var survey: HomeSurvey
## Whether the storm night comes before the crossing, so the boat waits for it.
var night_first: bool = false
## Where it's up to.
var phase: Phase = Phase.ROWING
## Whether this run walks the island first: there's a title, and
## [member walk_after_title]. Decided when the scene starts.
var walks: bool = false
## The full prologue defers the spirit until the music box. Earlier standalone
## rehearsals can still select the old flight explicitly.
var first_watch: bool = false

## Whether this evening goes on from a save made in the middle of it.
var going_back: bool = false
## Called just before you're given control, to put you where you should be.
var before_ashore: Callable = Callable()

## Whether the view over your shoulder is being held.
var _holding: bool = false
var _hold_time: float = 0.0
## Whether the cutscene has been started.
var _talking: bool = false
var _film_grass: Array[IslandGrass] = []
var _blend_camera: Camera3D = null
var _blend_goal: Camera3D = null
var _blend_then: Callable = Callable()
var _blend_from: Transform3D = Transform3D.IDENTITY
var _blend_fov: float = 60.0
var _blend: float = 0.0
var _blend_tween: Tween = null
## The marker on the player where the lantern goes: beside you for the held
## view, then at his shoulder.
var _shoulder: Marker3D = null
var _swapped: bool = false
## Whether he has been sent off his pole to you.
var _lantern_sent: bool = false
# The sibling while the player may pass through them (see [method _let_them_sit_close]).
var _seated_beside: Crewmate = null


func _ready() -> void:
	if conversation != null:
		conversation.started.connect(_on_conversation_started)
	add_to_group(GROUP)
	for problem: String in gate_problems():
		push_error("HomeWalk: " + problem)
	walks = walk_after_title and title != null and title.enabled
	if boarding != null:
		boarding.interacted.connect(_on_boarding_used)
		boarding.describe_interact = func(_who: Player3D) -> String: return prompt()
	if not walks:
		_stand_down()
		return
	survey = HomeSurvey.new(GroundSnap.terrain_in(get_tree()))
	_stand_ready()
	if view_talk == OPENING_FILM:
		# Wait for the island's paths and clearings to register before first draw.
		_prepare_film_grass.call_deferred()
		if film_sibling != null and film_sibling.walker != null and film_seat != null:
			film_sibling.walker.walking_changed.connect(_on_approach_stride)
			film_sibling.walker.arrived.connect(_on_approach_arrived)
	if title != null:
		# Only the film: the lantern's flight carries the camera over without
		# a cut, so that hand-over must not be covered.
		if view_talk == OPENING_FILM:
			title.exit_fade = film_fade
		title.pull_handed_off = opening_camera != null
		title.landing_camera = opening_camera if opening_camera != null else view_camera
		title.pulling_back.connect(_on_pulling_back)
		title.started.connect(_on_title_started)


# The only ground close to the lens is the village and the lookout. Both fit
# in one carpet. Grow it once before the title, instead of throwing it away
# over the water and rebuilding it even for a shot looking up at the bell.
func _prepare_film_grass() -> void:
	if film_start == null or not IslandGrass.grows_by_itself or not _film_grass.is_empty():
		return
	for node: Node in get_tree().get_nodes_in_group(&"follows_camera"):
		var grass: IslandGrass = node as IslandGrass
		if grass == null or not get_parent().is_ancestor_of(grass):
			continue
		if not grass.enabled or not grass.is_processing() or grass.terrain == null:
			continue
		grass.set_process(false)
		_film_grass.append(grass)
		# Include the first walking view, a short boom behind the player.
		var anchor: Vector3 = film_start.global_position
		if film_destination != null:
			anchor = anchor.move_toward(film_destination.global_position, -2.4)
		grass.update(anchor)
		grass.push_from(film_start.global_position)


func _release_film_grass() -> void:
	for grass: IslandGrass in _film_grass:
		if is_instance_valid(grass):
			grass.set_process(true)
	_film_grass.clear()


func _process(_delta: float) -> void:
	if _blend_camera != null:
		_place_blend()


func _physics_process(delta: float) -> void:
	_part_from_the_bench()
	if phase != Phase.ASHORE:
		return
	if _holding:
		_hold_time += delta
		if _hold_is_over():
			_end_the_hold()
	if survey != null and not _holding and player.controls_enabled and player.is_on_floor():
		survey.observe(player, Game.home_exploration, delta)
	if player.global_position.y < fall_below:
		Island.stand_at(player, stand)
	# The walking lantern takes over once the view's let go, so the change
	# happens as the camera swings round, never in the held shot.
	if _lantern_sent and not _swapped and not _holding and lantern != null \
			and lantern.has_arrived() and not lantern.is_following():
		_swap_to_spirit()
	if not stand_in_flags.is_empty() and summit != null and at_summit():
		_visit_summit()


## What Interact on the boat would do, for the HUD: "" when it can't be used.
func prompt() -> String:
	if phase != Phase.ASHORE or _holding:
		return ""
	return "Row out" if is_ready() else "Look at the boat"


## Whether every stage of every quest the boat waits for is done.
func is_ready() -> bool:
	return missing().is_empty()


## The stages not done yet of the quests marked [member Quest.holds_the_boat].
## A stage counts as done when the quest marked it or its condition holds now,
## so it doesn't matter whether the quest has been started (a skipped cutscene,
## a loaded moment). The gate fails open: no quest marked waits for nothing, and
## a stage that could never be done before boarding (no condition, or one only
## the row-out can meet) is skipped; [method gate_problems] says why.
func missing() -> Array[StringName]:
	var left: Array[StringName] = []
	for quest: Quest in _gate_quests():
		for stage: QuestStage in quest.stages:
			if stage == null or _never_before_boarding(stage):
				continue
			if not Game.quests.is_stage_done(quest.id, stage.id) \
					and not stage.is_met(Game.dialogue):
				left.append(stage.id)
	return left


## What is wrong with the gate: no quest is marked for the boat to wait for, or
## a stage of one that is has no [member QuestStage.done_when] (a half-made
## stage) or can only be done once you've boarded. Empty when it's fine.
func gate_problems() -> Array[String]:
	var quests: Array[Quest] = _gate_quests()
	if quests.is_empty():
		return ["no quest is marked 'The boat waits for this', so the boat is open"]
	var problems: Array[String] = []
	for quest: Quest in quests:
		for stage: QuestStage in quest.stages:
			if stage == null:
				continue
			if stage.done_when.strip_edges().is_empty():
				problems.append("stage '%s' of %s holds the boat but has no done_when"
						% [stage.id, quest.id])
			elif _never_before_boarding(stage):
				problems.append("stage '%s' of %s holds the boat but needs you to board first"
						% [stage.id, quest.id])
	return problems


func _gate_quests() -> Array[Quest]:
	var found: Array[Quest] = []
	for quest: Quest in Game.quests.all():
		# Only a landing the player triggered changes the old evening's route.
		var at_quay: bool = quest.id in [&"home_landing",
				&"home_nets", &"home_music_box", &"home_song_of_chain"]
		if Game.dialogue.is_set(&"home_first_watch") and quest.id == &"home_bedtime":
			at_quay = true
		var bed: bool = night_first and quest.id == &"home_bedtime"
		if quest.holds_the_boat or bed or (at_quay and Game.quests.is_active(quest.id)):
			found.append(quest)
	return found


# A stage nothing but the row-out could finish would shut you out of it.
func _never_before_boarding(stage: QuestStage) -> bool:
	var condition: String = stage.done_when.strip_edges()
	if condition.is_empty():
		return true
	# Only a check that fails with the flag unset needs you to have boarded:
	# "not home_rowed_out" holds on the jetty.
	for check: String in DialogueCondition.checks_of(condition):
		for flag: StringName in DialogueCondition.names_in(check):
			if String(flag) in AFTER_BOARDING \
					and not DialogueCondition.holds(check, DialogueState.new()):
				return true
	return false


## Whether the held view over your shoulder is up (you can't move yet).
func is_holding() -> bool:
	return _holding


## Whether [param film] was this walk's own and has ended, the game gone on from
## it: the held view is down, and putting the film back wouldn't raise it.
func has_moved_on_from(film: StringName) -> bool:
	return view_talk == film and not _holding


## Whether the camera and the controls are about to be handed to the player, or
## are being: the view still held with no film to hold it, or swinging round.
func is_handing_over() -> bool:
	return (_holding and not is_talking()) or _blend_camera != null


## Whether the cutscene over the held view is still going.
func is_talking() -> bool:
	return _talking and conversation != null and conversation.is_active()


## Whether the player is up at the summit mooring.
func at_summit() -> bool:
	if summit == null or player == null:
		return false
	return Vector2(player.global_position.x, player.global_position.z).distance_to(
			Vector2(summit.global_position.x, summit.global_position.z)) < SUMMIT_REACH \
			and absf(player.global_position.y - summit.global_position.y) < 6.0


## Tries to get in the boat: if the round is done, the lantern goes back on his
## pole and the rowing begins; otherwise he says it isn't time, and what's left. Returns whether
## you got in.
func board() -> bool:
	if phase != Phase.ASHORE or _holding or _blend_camera != null:
		return false
	var left: Array[StringName] = missing()
	if not left.is_empty():
		_say_not_ready(left)
		refused.emit(left)
		return false
	_begin_boarding()
	return true


## Gets in whatever is left of the round: the night the beacon goes out.
func board_in_the_storm() -> void:
	if phase == Phase.ASHORE and _blend_camera == null:
		_begin_boarding()


## Called by the clip as shot 10 opens: the bells are already swinging, the first
## due to be struck in [param seconds].
func swing_evening_bell(seconds: float) -> void:
	var tower: BellTower = _evening_tower()
	if tower != null:
		tower.swing_up(seconds)


## The opening's tower strokes, each a key in the clip: [param which] is the bell.
func strike_evening_bell(which: int = 0) -> void:
	var tower: BellTower = _evening_tower()
	if tower != null:
		tower.strike(which)


# The bell tower while the film is on its shot, else null. Seeking to the last
# frame on skip can also dispatch a method key, sometimes after the conversation
# ends, so the section is checked too.
func _evening_tower() -> BellTower:
	if conversation == null or conversation.is_skipping() \
			or conversation.section() not in BELL_SECTIONS:
		return null
	return get_tree().get_first_node_in_group(BellTower.GROUP) as BellTower


## Called by the clip: he yawns and stretches on his hook.
func wake_lantern() -> void:
	if lantern != null:
		lantern.wake(wake_seconds)


## Called by the clip: he leaves his hook and follows the flight's point,
## which the clip moves along the way to your side.
func start_flight() -> void:
	if lantern == null:
		return
	_lantern_sent = true
	if flight == null or flight.along == null:
		lantern.carry_to(_shoulder)
		return
	flight.prepare(lantern.face.global_position, _shoulder.global_position)
	flight.along.progress_ratio = 0.0
	lantern.follow(flight.along)


## Called by the clip: he's enjoying himself.
func lantern_pleased() -> void:
	if lantern != null and lantern.face != null:
		lantern.face.direct("pleased")


## Called by the clip: he's at your side and stays there.
func end_flight() -> void:
	if lantern != null and _shoulder != null:
		_lantern_sent = true
		lantern.stop_following(_shoulder)
		lantern.grow_to_walking(grow_seconds)


# The place you stand and the things that go with it, before the title ends.
func _stand_ready() -> void:
	phase = Phase.ASHORE
	if rower != null:
		rower.visible = false
	if player != null:
		player.controls_enabled = false
		var model: Node3D = player.get_node_or_null("Model") as Node3D
		if model != null:
			model.visible = false
		Island.stand_at(player, stand)
		_hide_spirit()
		_shoulder = Marker3D.new()
		_shoulder.name = "Shoulder"
		_shoulder.position = lantern_beside
		player.add_child(_shoulder)
	if hud != null:
		hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# Rowing from the start: the player isn't part of this.
func _stand_down() -> void:
	phase = Phase.ROWING
	if player != null:
		player.visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.controls_enabled = false
	if hud != null:
		hud.visible = false
	if rowing_camera != null:
		rowing_camera.make_current()


# You've said who you are: you're there on the jetty, and the title hands
# over to the cutscene, its first camera exactly where the title's is.
func _on_pulling_back() -> void:
	# The title normally bows out through the same fade before it gets here.
	# If it hasn't, put the black up now: showing the model below and changing
	# the camera in [method _on_title_started] must not be seen (#573).
	if view_talk == OPENING_FILM and film_fade != null and not film_fade.is_covering():
		film_fade.cover_now()
	var model: Node3D = player.get_node_or_null("Model") as Node3D
	if model != null:
		model.visible = true
	if title == null or not title.pull_handed_off:
		return
	var seen_from: Camera3D = title.title_camera()
	if seen_from != null:
		# Continue the locked shot through the wake-up, even though the
		# hook camera lives under the moving boat in the editor.
		if title.boat != null and title.boat.is_ancestor_of(opening_camera):
			opening_camera.top_level = true
		opening_camera.global_transform = seen_from.global_transform
		opening_camera.fov = seen_from.fov
	title.release_lantern()
	title.end_pull()


func _approaching_seat() -> bool:
	return _talking and view_talk == OPENING_FILM and conversation.section() == &"twin_arrives" \
			and film_sibling.character != null and film_sibling.character.skeleton != null


# Shoulder to shoulder is closer than two standing bodies fit: without this
# the player is shoved along the bench as the sibling sits down. They are solid
# to each other again once the film is over and they've moved apart. Hung on
# the film itself, so a jump point that starts part way through gets it too.
func _on_conversation_started(tree_id: StringName) -> void:
	if tree_id in BENCH_FILMS:
		_let_them_sit_close()


func _let_them_sit_close() -> void:
	if film_sibling == null or film_sibling.crewmate == null:
		return
	_seated_beside = film_sibling.crewmate
	player.add_collision_exception_with(_seated_beside)


func _part_from_the_bench() -> void:
	if _seated_beside == null or not player.controls_enabled:
		return
	if conversation != null and conversation.is_cutscene():
		return
	if player.global_position.distance_to(_seated_beside.global_position) < CLEAR_OF_EACH_OTHER:
		return
	player.remove_collision_exception_with(_seated_beside)
	_seated_beside = null


func _on_approach_stride(moving: bool) -> void:
	if moving and _approaching_seat():
		# Match the cadence of the approach on both casts. At the boy's
		# native cadence his shin meets the plank on the last stride.
		var body: CharacterModel = film_sibling.character
		if body.stride_speed() > 0.0:
			body.walking_speed = film_sibling.walker.speed * body.stride_speed() / 1.17


func _on_approach_arrived() -> void:
	if not _approaching_seat():
		return
	var actor: Crewmate = film_sibling.crewmate
	if actor == null or actor.global_position.distance_to(film_seat.global_position) > 0.1:
		return
	var body: CharacterModel = film_sibling.character
	if body.skeleton.find_bone("Hips") < 0:
		return
	for bone: String in ["foot_l", "foot_r", "calf_l", "calf_r", "thigh_l", "thigh_r"]:
		if body.skeleton.find_bone(body.bone_name(bone)) < 0:
			return
	var turn: BenchTurn = BenchTurn.new()
	turn.actor = actor
	turn.model = body
	turn.walker = film_sibling.walker
	turn.yaw = actor.rotation.y
	turn.sweep = angle_difference(turn.yaw, film_seat.rotation.y)
	body.skeleton.add_child(turn)


# The title is done: the cutscene plays (or, without one, he floats to you
# and the view over your shoulder is held a moment).
func _on_title_started() -> void:
	if phase != Phase.ASHORE:
		return
	# Night checkpoints restore the island before this title handoff.
	if not going_back and not Game.dialogue.is_set(&"home_night_rescue"):
		Game.home_exploration.reset()
	if first_watch:
		Game.dialogue.set_flag(&"home_first_watch")
		if view_talk == VIEW_TALK:
			view_talk = &"home_sails"
	_holding = true
	_hold_time = 0.0
	_talking = false
	# The conversation's Interact needs the mouse captured, as in play.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if hud != null:
		hud.visible = true
	if view_talk == OPENING_FILM:
		# The director takes its return camera from the current viewport.
		player.camera_rig.camera.make_current()
		if lantern != null:
			lantern.set_shown(false)
	if view_talk != &"" and conversation != null:
		_talking = conversation.play(view_talk, player,
				film_from if view_talk == OPENING_FILM else DialogueTree.START)
		# A button still held from the title's sweep skips nothing of the film.
		conversation.spend_skip()
		if _talking and view_talk == OPENING_FILM \
				and film_start != null and film_destination != null:
			player.camera_rig.look_along(_film_look_direction())
		if _talking:
			conversation.ended.connect(_on_talk_ended, CONNECT_ONE_SHOT)
	if not _talking:
		if view_camera != null:
			view_camera.make_current()
		if lantern != null and _shoulder != null and not _sleeping():
			lantern.carry_to(_shoulder)
			_lantern_sent = true


# The conversation gives you your feet back as it ends; while the view is
# still held (it can end before [member hold_seconds]), not yet.
func _on_talk_ended(_tree_id: StringName) -> void:
	if _holding:
		player.controls_enabled = false


# The view is held for at least [member hold_seconds] and until the cutscene
# has ended (it can be skipped as any cutscene can).
func _hold_is_over() -> bool:
	return _hold_time >= hold_seconds and not is_talking()


# The held view is over: the lantern comes to his usual place, and the camera
# swings round to your own.
func _end_the_hold() -> void:
	_holding = false
	_release_film_grass()
	# The conversation gave you your feet back when it ended: not yet.
	player.controls_enabled = false
	if view_talk == OPENING_FILM and _talking:
		_finish_opening_film()
		return
	if _sleeping():
		_swapped = true
		if lantern != null:
			lantern.set_shown(false)
		_swing_camera(player.camera_rig.camera, hand_over_seconds, _take_control)
		return
	# Skipped, the clip's last calls may not have happened: he's at your side.
	if lantern != null and (lantern.is_following() or not _lantern_sent):
		end_flight()
	if not _swapped and lantern != null and lantern.has_arrived():
		_swap_to_spirit()
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		spirit.let_go()
	_shoulder.position = _spirit_offset()
	_swing_camera(player.camera_rig.camera, hand_over_seconds, _take_control)


func _sleeping() -> bool:
	return Game.dialogue.is_set(&"home_first_watch") and not Game.dialogue.is_set(
			&"home_lantern_awake")


# Where the view faces as the film lets go: from the bench towards the cottage
# path, the way the twin leaves and the way you follow. Used by the hand-off and
# by the skip, so both land facing the same way.
func _film_look_direction() -> Vector3:
	var ahead: Marker3D = film_way_on if film_way_on != null else film_destination
	if film_start == null or ahead == null:
		return player.camera_rig.camera.global_basis.z * -1.0
	return ahead.global_position - film_start.global_position


# The director has already returned the view with @shot free. Cover skips
# too: settle the companion at the new start and keep the bow lantern dark
# until the walk sends it back to the boat.
func _finish_opening_film() -> void:
	# On first watch the music box wakes the spirit later. Keep the film's
	# camera hand-off even if the player skipped the last shot.
	if _sleeping():
		_swapped = true
		if lantern != null:
			lantern.set_shown(false)
		var direction: Vector3 = _film_look_direction()
		player.camera_rig.look_along(direction)
		player.face_towards(player.global_position + direction)
		player.camera_rig.camera.make_current()
		_take_control()
		return
	_shoulder.position = _spirit_offset()
	if lantern != null:
		lantern.carry_to(_shoulder)
		lantern.set_shown(false)
		_lantern_sent = true
		_swapped = true
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		spirit.let_go()
		spirit.snap_to_player()
		spirit.visible = true
	player.camera_rig.camera.make_current()
	_take_control()


func _take_control() -> void:
	if _sleeping():
		_hide_spirit()
		# Skipping the opening can bypass its last quest cue.
		if not Game.quests.is_started(&"home_errand"):
			Game.quests.start(&"home_errand")
	# A jump-point beat (BeatStarter.settle) starts its own cutscene while the
	# landing is still finishing, and the landing would hand movement straight
	# back, letting you stroll out of the shot. Leave it held: the cutscene
	# gives your feet back itself when it ends.
	player.controls_enabled = conversation == null or not conversation.is_cutscene()
	if hud != null:
		hud.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if before_ashore.is_valid():
		before_ashore.call()
	came_ashore.emit()


# He has floated to his place: the walking lantern takes over, where he is.
func _swap_to_spirit() -> void:
	_swapped = true
	var spirit: LanternSpirit = _spirit()
	if spirit == null:
		return
	spirit.global_position = lantern.face.global_position
	spirit.global_rotation.y = lantern.face.global_rotation.y
	spirit.reset_physics_interpolation()
	spirit.visible = true
	lantern.set_shown(false)


func _on_boarding_used(_who: Player3D) -> void:
	board()


# You asked for the boat, so he always answers, over whatever he was saying:
# not yet, and then what's left to do.
func _say_not_ready(left: Array[StringName]) -> void:
	if _sleeping() and conversation != null:
		conversation.play(&"home_before_light", player)
		return
	var spirit: LanternSpirit = _spirit()
	var speaker: Speaker = null
	if spirit != null:
		speaker = spirit.get_node_or_null("Voice") as Speaker
	if speaker == null:
		return
	speaker.hush()
	for line: DialogueStep in HomeWaters.lines_for(NOT_READY) + _what_is_left(left):
		speaker.say(line.text, Speaker.style_for(line.tag))


# The dawdle line (a stage's Nudge) for the step to do next: of the quests the
# boat waits for, highest priority first, the first one whose earliest missing
# stage has such a line. Empty when none has, as while you wait for the bells.
func _what_is_left(left: Array[StringName]) -> Array[DialogueStep]:
	var quests: Array[Quest] = _gate_quests()
	quests.sort_custom(func(a: Quest, b: Quest) -> bool: return a.priority > b.priority)
	for quest: Quest in quests:
		for stage: QuestStage in quest.stages:
			if stage == null or stage.id not in left \
					or Game.quests.is_stage_done(quest.id, stage.id) \
					or stage.is_met(Game.dialogue):
				continue
			var lines: Array[DialogueStep] = _nudge_lines(quest, stage)
			if not lines.is_empty():
				return lines
			# A later stage of this quest comes after this one: don't name it.
			break
	return []


# The first of the lantern's lines for [param stage]'s Nudge that may be said.
func _nudge_lines(quest: Quest, stage: QuestStage) -> Array[DialogueStep]:
	if stage.nudge == &"" or quest.remarks == &"":
		return []
	for remark: Remark in DialogueLibrary.remarks(quest.remarks):
		if remark.moment == stage.nudge and (remark.guard.is_empty()
				or DialogueCondition.holds(remark.guard, Game.dialogue)):
			return RemarkPlayback.lines_of(remark, Game.dialogue)
	return []


# You get in: the lantern goes back on his pole and the camera swings round to
# the rowing view.
func _begin_boarding() -> void:
	phase = Phase.BOARDING
	boarding_begun.emit()
	player.controls_enabled = false
	_swing_camera(rowing_camera, boarding_seconds, _finish_boarding)
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		if lantern != null:
			lantern.set_shown(true)
			lantern.jump_to(spirit.global_position)
		spirit.visible = false
	if lantern != null:
		lantern.send_home()
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	if rower != null:
		rower.visible = true
	if hud != null:
		hud.visible = false


# Swings the view from the camera on screen to [param goal] over [param seconds],
# then makes [param goal] the current camera and calls [param then].
func _swing_camera(goal: Camera3D, seconds: float, then: Callable) -> void:
	var from: Camera3D = get_viewport().get_camera_3d()
	_blend_from = from.global_transform
	_blend_fov = from.fov
	_blend_goal = goal
	_blend_then = then
	_blend_camera = Camera3D.new()
	_blend_camera.name = "SwingCamera"
	_blend_camera.far = goal.far
	add_child(_blend_camera)
	_blend_camera.global_transform = _blend_from
	_blend_camera.fov = _blend_fov
	_blend_camera.make_current()
	_blend = 0.0
	if _blend_tween != null and _blend_tween.is_valid():
		_blend_tween.kill()
	_blend_tween = create_tween()
	_blend_tween.tween_property(self, "_blend", 1.0, maxf(seconds, 0.01))
	_blend_tween.tween_callback(_end_swing)


func _place_blend() -> void:
	var eased: float = ease(_blend, -2.0)
	var goal: Transform3D = _blend_goal.global_transform
	_blend_camera.global_transform = Transform3D(
			_blend_from.basis.slerp(goal.basis, eased),
			_blend_from.origin.lerp(goal.origin, eased))
	_blend_camera.fov = lerpf(_blend_fov, _blend_goal.fov, eased)


func _end_swing() -> void:
	_blend_goal.make_current()
	_blend_camera.queue_free()
	_blend_camera = null
	_blend_then.call()


func _finish_boarding() -> void:
	phase = Phase.ROWING
	Game.dialogue.set_flag(&"home_rowed_out")
	rowed_out.emit()


# The stand-in for the errands: a hand on the chain at the summit, once.
func _visit_summit() -> void:
	for flag: StringName in stand_in_flags:
		Game.dialogue.set_flag(flag)
	stand_in_flags = []


func _spirit() -> LanternSpirit:
	if player == null:
		return null
	return player.get_node_or_null("LanternSpirit") as LanternSpirit


func _spirit_offset() -> Vector3:
	var spirit: LanternSpirit = _spirit()
	return spirit.follow_offset if spirit != null else Vector3(0.55, 1.7, 0.45)


func _hide_spirit() -> void:
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		spirit.visible = false
