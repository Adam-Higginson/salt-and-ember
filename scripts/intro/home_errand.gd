class_name HomeErrand
extends Node
## The last evening at home's main path (#297): the round you've done a
## hundred times. Your twin asks for a fish and herbs for the stew; the
## fisherman gives you the fish and you pick the herbs at the
## gardener's beds; you put a hand on the great chain at the summit; and once
## all three are done the bell-ringer rings the sundown bells, your cue to go
## back to the cottage (where the stew is #299's).
##
## [b]The order is data now[/b] (#327): the evening is four quests in
## [code]data/quests[/code] (#465, listed in docs/gdd/last-evening.md), which say
## what the stages are, what each one needs, what the lantern
## leans to and says, and what the fisherman's fish gives you. Its [member guide]
## ([QuestGuide]) moves the lantern's flame. [code]@quest start home_errand[/code]
## in home_wake.dlg starts it. Where it's up to is flags
## ([code]quest.home_errand.fish[/code] and so on, in [code]Game.dialogue[/code]),
## so it's saved with the voyage and the islanders' talk can check it.
##
## [b]What this does[/b], because it's the island's own and not a quest's:
## turns the herbs pickable once your twin has asked, counts the right ones
## picked, lets the gardener tease a wrong pick, rings the sundown bells once
## the Before the Bells quest starts, the twin's call when you come ashore, and the
## lantern's few words about all of those ([constant TALK]). The words
## are in the islanders' .dlg files, which set the flags
## ([code]set home_asked[/code], [code]set home_fish[/code]).
##
## It finds the islanders by their [member Person.id] and the bell tower
## (#301) by its group, so it needs no paths into other scenes. Without a
## tower it strikes [member bell] itself.

## Emitted once the sundown bells have finished ringing.
signal bells_rang

## The group it's in, to be found by [method find].
const GROUP: StringName = &"home_errand"
## The lantern's and the islanders' remarks for the errand: a file in data/dialogue.
const TALK: StringName = &"home_errand"
## The quest whose Starts When says it is time for the sundown bells (#465):
## change that condition in the Quest panel.
const BELLS_QUEST: StringName = &"home_before_bells"
## The group the bell tower (#301) is in, whose [code]ring(count)[/code] rings it.
const BELL_TOWER_GROUP: StringName = &"bell_tower"
## Seconds the bell-ringer has to get back to the rope before the bells ring anyway.
const BACK_AT_THE_ROPE: float = 5.0
## Seconds past a peal's length before it's taken as rung whatever the tower says.
const PEAL_GRACE: float = 2.0
## Both hands on the rope and his back in it: the clip the opening film has too. One pull is
## one swing of the bell.
const PULL: StringName = &"Haul_Rope"
## Seconds into [constant PULL] at which the hands are lowest and the clapper strikes.
const PULL_BOTTOM: float = 0.27
## He joins it here, on the way up, and takes this long to reach for the rope.
const PULL_JOINS: float = 0.75
const REACHES_FOR: float = 0.55
## Seconds after the last strike that he lets go, upright again with the rope on its way back
## up, and how long his arms take to come down.
const LET_GO: float = 0.6
const ARMS_DOWN: float = 0.6
## The longest a strike waits for a pull, a little over the clip's length.
const PULL_PATIENCE: float = 3.5

## The walk ashore: the player, the conversation, the boat, and whether
## you're on foot yet.
@export var walk: HomeWalk
## The herbs in the gardener's beds. The ones that take are the ones wanted.
@export var herbs: Array[Gatherable3D] = []
## The top of the great chain at the summit.
@export var chain: SummitChain
## The single knock down the chain (#440): the lantern answers it.
@export var knock: ChainKnock
## Points the lantern at what the quest wants next, and nudges: turned on while
## you're on foot.
@export var guide: QuestGuide
## Struck for the bells when there's no bell tower.
@export var bell: AudioStreamPlayer3D
## Stages the fisherman's gift (@hold_up herring): given the player here.
@export var gift_cues: ChestCues
@export_group("Who")
@export var twin: StringName = &"twin"
@export var fisherman: StringName = &"fisherman"
@export var gardener: StringName = &"gardener"
@export var bell_ringer: StringName = &"bell_ringer"
@export_group("Timing")
## Seconds after the round is done that the bells start.
@export var bells_delay: float = 4.0
## The longest the bells wait for the chain's knock and the lantern's answer
## (#494), in seconds. They always ring: the stew waits on them.
@export var knock_wait_limit: float = 30.0
## How many times the bells are struck, and (with no bell tower, which has its
## own [member BellTower.peal_gap]) how far apart, in seconds.
@export var bell_strikes: int = 3
@export var strike_gap: float = 1.8
## Seconds after you've come ashore before your twin calls you over.
@export var call_delay: float = 1.5
## How near the gardener must be to tease you about a wrong pick, in metres.
## Further, and the lantern does it instead.
@export var tease_reach: float = 9.0

var _bells_ringing: bool = false
var _bells_waiting: bool = false
var _called: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	for herb: Gatherable3D in herbs:
		herb.picked.connect(_on_herb_picked.bind(herb))
	if chain != null:
		chain.touched.connect(_on_chain_touched)
		if chain.mooring == null and walk != null:
			chain.mooring = walk.summit
	if knock != null:
		knock.heard.connect(_on_knock_heard)
	if walk != null:
		walk.came_ashore.connect(_on_came_ashore)
		if gift_cues != null:
			gift_cues.player = walk.player
	for problem: String in bells_problems():
		push_error(problem)
	_refresh()


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)


func _physics_process(_delta: float) -> void:
	if guide != null:
		# After bedtime the lantern follows the night route. A daytime nudge
		# could otherwise send the player to the bells during a Hollow duel.
		guide.enabled = _is_on_foot() and not Game.dialogue.is_set(&"home_twins_asleep")


## The errand in [param tree], or null when there's none (another island).
static func find(tree: SceneTree) -> HomeErrand:
	return tree.get_first_node_in_group(GROUP) as HomeErrand if tree != null else null


## What would stop the sundown bells ringing at all: no Before the Bells quest,
## or one with no Starts When. Empty when it's fine.
func bells_problems() -> Array[String]:
	var quest: Quest = Game.quests.find(BELLS_QUEST)
	if quest == null:
		return ["there is no quest %s, so the sundown bells never ring" % BELLS_QUEST]
	if quest.starts_when.strip_edges().is_empty():
		return ["quest %s has no Starts When, so the sundown bells never ring" % BELLS_QUEST]
	return []


## Whether the round is done and the bells have rung: the stew can start.
func is_ready_for_stew() -> bool:
	return Game.dialogue.is_set(&"home_bells")


## Whether the bells are ringing now.
func is_ringing() -> bool:
	return _bells_ringing


## Rings the sundown bells now (unless they've rung): the bell tower if
## there is one, else [member bell]. Sets [code]home_bells[/code] when done.
func ring_bells() -> void:
	if _bells_ringing or Game.dialogue.is_set(&"home_bells"):
		return
	_bells_ringing = true
	var ringer: Crewmate = _person(bell_ringer)
	var routine: Islander = _hold_at_the_rope(ringer)
	var were_talking: bool = _is_busy()
	await _back_at_the_rope(routine)
	# You may have stopped them to talk on the way, more than once. Each time
	# they've still the rest of the way to walk.
	while is_inside_tree() and not were_talking and _is_busy():
		while is_inside_tree() and _is_busy():
			await get_tree().create_timer(0.2, false).timeout
		await _back_at_the_rope(routine)
	if not is_inside_tree():
		_bells_ringing = false
		return
	_islander_says(bell_ringer, &"sundown")
	var animator: CrewAnimator = null if ringer == null \
			else ringer.get_node_or_null(^"Animator") as CrewAnimator
	var pulling: bool = animator != null and not animator.is_directed() \
			and _is_at_the_rope(routine) and animator.direct(PULL, &"loop",
			PULL_JOINS, REACHES_FOR)
	var puller: CharacterModel = animator.character if pulling else null
	var tower: BellTower = get_tree().get_first_node_in_group(BELL_TOWER_GROUP) as BellTower
	if tower != null:
		# With somebody on the rope the bell swings with each pull and sounds at the bottom of it.
		tower.ring(bell_strikes, -1.0,
				_hauls.bind(puller, tower) if puller != null else Callable())
		# Wait while it rings. Never for longer than the peal should take, since
		# the stew waits on these bells.
		var waited: float = 0.0
		var each: float = PULL_PATIENCE if puller != null else tower.peal_gap
		while tower.is_ringing() and waited < bell_strikes * each + PEAL_GRACE:
			await get_tree().create_timer(0.1, false).timeout
			waited += 0.1
		if puller != null:
			await get_tree().create_timer(LET_GO, false).timeout
	else:
		if bell != null and ringer != null:
			bell.global_position = ringer.global_position + Vector3.UP * 4.0
		for strike: int in bell_strikes:
			if bell != null:
				bell.play()
			await get_tree().create_timer(strike_gap, false).timeout
	if pulling and is_instance_valid(animator):
		animator.release_pose(ARMS_DOWN)
	if is_instance_valid(routine):
		routine.start_over()
	_bells_ringing = false
	Game.dialogue.set_flag(&"home_bells")
	_say(&"bells")
	bells_rang.emit()


# Returns as [param puller] starts to haul, just long enough before their hands are lowest for
# [param tower]'s bell to swing out, or after [constant PULL_PATIENCE] if their clip has stopped.
func _hauls(puller: CharacterModel, tower: BellTower) -> void:
	var start: float = fposmod(PULL_BOTTOM - tower.swing_out_seconds(),
			maxf(puller.clip_length(PULL), 0.1))
	var last: float = puller.clip_time()
	var waited: float = 0.0
	while waited < PULL_PATIENCE and is_inside_tree():
		await get_tree().process_frame
		if get_tree().paused:
			continue
		var now: float = puller.clip_time()
		var went_round: bool = now < last
		if (last < start and (now >= start or went_round)) or (went_round and now >= start):
			return
		last = now
		waited += get_process_delta_time()


# Whether they are where the rope hangs between their hands. One held up on the way back
# leaves the bells to ring without them.
func _is_at_the_rope(routine: Islander) -> bool:
	return routine == null or routine.place == Islander.Place.HOME


# Sends [param ringer] back to the rope, to stay there while the bells ring.
# Returns their round, or null if they've none or a scene has them.
func _hold_at_the_rope(ringer: Crewmate) -> Islander:
	var routine: Islander = null if ringer == null \
			else ringer.get_node_or_null(^"Routine") as Islander
	if routine == null or routine.stops == null or ringer.directed or routine.is_resting():
		return null
	routine.stay_home()
	return routine


# Never for long: the stew waits on these bells.
func _back_at_the_rope(routine: Islander) -> void:
	var waited: float = 0.0
	while is_inside_tree() and is_instance_valid(routine) \
			and routine.place != Islander.Place.HOME and waited < BACK_AT_THE_ROPE:
		await get_tree().create_timer(0.1, false).timeout
		waited += 0.1


# The islander whose [member Person.id] is [param id], or null.
func _person(id: StringName) -> Crewmate:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate != null and crewmate.person != null and crewmate.person.id == id:
			return crewmate
	return null


func _on_flag_changed(_flag: StringName, _value: int) -> void:
	_refresh()


# Brings everything in line with the flags: the herbs, the bells.
func _refresh() -> void:
	var asked: bool = Game.dialogue.is_set(&"home_asked")
	var have_herbs: bool = Game.dialogue.is_set(&"home_herbs")
	for herb: Gatherable3D in herbs:
		# Nell's supper wants Gran's wild thyme, not Bea's ([AskTheBees], #792).
		herb.set_pickable(asked and not have_herbs
				and not Game.dialogue.is_set(&"home_family_supper"))
	if _bells_are_due() \
			and not Game.dialogue.is_set(&"home_bells") and not _bells_ringing \
			and is_inside_tree():
		_bells_after_a_moment()


# The Before the Bells quest says when: it has started, or its condition holds.
func _bells_are_due() -> bool:
	if Game.quests.is_started(BELLS_QUEST):
		return true
	var quest: Quest = Game.quests.find(BELLS_QUEST)
	return quest != null and not quest.starts_when.is_empty() \
			and DialogueCondition.holds(quest.starts_when, Game.dialogue)


func _bells_after_a_moment() -> void:
	if _bells_waiting:
		return
	_bells_waiting = true
	await _chain_beat_over()
	await get_tree().create_timer(bells_delay, false).timeout
	# Not over somebody's words: the fisherman may still be talking.
	while _is_busy():
		await get_tree().create_timer(0.5, false).timeout
	_bells_waiting = false
	ring_bells()


# The chain is often the last errand, so the bells would ring over its knock:
# wait for it, and for the lantern to finish answering (#494).
func _chain_beat_over() -> void:
	if knock == null or not knock.is_pending():
		return
	var waited: float = 0.0
	while waited < knock_wait_limit and (knock.is_pending() or _is_lantern_talking()):
		await get_tree().create_timer(0.25, false).timeout
		waited += 0.25


func _is_lantern_talking() -> bool:
	var spirit: LanternSpirit = _spirit()
	var voice: Speaker = spirit.get_node_or_null(^"Voice") as Speaker if spirit != null else null
	return voice != null and voice.is_busy()


func _on_herb_picked(item: Item, taken: bool, herb: Gatherable3D) -> void:
	if not herb.takes:
		_tease(item)
		return
	if not taken:
		return
	for wanted: Gatherable3D in herbs:
		if wanted.takes and not wanted.is_bare:
			_say(&"one_herb")
			return
	Game.dialogue.set_flag(&"home_herbs")
	_say(&"got_herbs")


# The gardener teases you about a wrong pick, if she's near enough to see.
func _tease(_item: Item) -> void:
	var her: Crewmate = _person(gardener)
	var player: Player3D = walk.player if walk != null else null
	if her != null and player != null \
			and her.global_position.distance_to(player.global_position) <= tease_reach:
		her.face_towards(player.global_position)
		_islander_says(gardener, &"tease")
		return
	_say(&"wrong_herb")


func _on_chain_touched() -> void:
	_say(&"hum")
	if not Game.dialogue.is_set(&"home_chain"):
		Game.dialogue.set_flag(&"home_chain")


func _on_knock_heard() -> void:
	_say(&"chain_knock")


func _on_came_ashore() -> void:
	if _called or Game.dialogue.is_set(&"home_asked"):
		return
	_called = true
	await get_tree().create_timer(call_delay, false).timeout
	if not Game.dialogue.is_set(&"home_asked"):
		_islander_says(twin, &"twin_calls")


# The islander [param id] says what they say at [param moment], from
# [constant TALK], in speech bubbles over their head.
func _islander_says(id: StringName, moment: StringName) -> void:
	var them: Crewmate = _person(id)
	if them == null:
		return
	for remark: Remark in DialogueLibrary.remarks(TALK):
		if remark.moment == moment and remark.speakers.has(id):
			for line: DialogueStep in RemarkPlayback.lines_of(remark, Game.dialogue):
				them.head.say(line.text, Speaker.style_for(line.tag))
			return
	push_warning("HomeErrand: %s has nothing to say for '%s' in %s" % [id, moment, TALK])


# The lantern says what he says at [param moment], from [constant TALK].
func _say(moment: StringName) -> void:
	var spirit: LanternSpirit = _spirit()
	if spirit != null and spirit.visible:
		spirit.remark(moment, TALK)


func _spirit() -> LanternSpirit:
	var player: Player3D = walk.player if walk != null else null
	return player.get_node_or_null(^"LanternSpirit") as LanternSpirit if player != null else null


func _is_on_foot() -> bool:
	return walk != null and walk.phase == HomeWalk.Phase.ASHORE and not walk.is_holding()


func _is_busy() -> bool:
	var conversation: Conversation = walk.conversation if walk != null else null
	return conversation != null and conversation.is_active()
