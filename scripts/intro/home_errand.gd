class_name HomeErrand
extends Node
## The last evening at home's main path (#297): the round you've done a
## hundred times. Your twin asks for a fish and herbs for the stew; the
## fisherman gives you the fish and the tide; you pick the herbs at the
## gardener's beds; you put a hand on the great chain at the summit; and once
## all three are done the bell-ringer rings the sundown bells, your cue to go
## back to the cottage (where the stew is #299's).
##
## [b]Where it's up to is flags[/b], in [code]Game.dialogue[/code], so it's
## saved with the voyage and the islanders' talk can check it: [constant
## FLAGS], in order. The fish and the herbs can come in any order, and so can
## the chain, but nobody gives you anything until your twin has asked.
## [member steps_done] counts them, always worked out from the flags (right
## from the start, and after a save is restored), and [signal progressed]
## says when it changes: the light (#298) steps down by it, and the stew
## (#299) waits for [method is_ready_for_stew].
##
## [b]Who does what.[/b] The words are in the islanders' .dlg files, which set
## the flags ([code]set home_asked[/code], [code]set home_fish[/code]); this
## hands over what they give (the fish onto your toolbar), turns the herbs
## pickable, counts the right ones picked, rings the bells and moves
## [member lead], where the lantern's flame leans ([constant
## LanternSpirit.LEADS_TO_GROUP]): to whoever's next. That lean and the
## lantern's few words ([constant TALK]) are the only guidance: no markers,
## no quest log. If you've done nothing for [member nudge_seconds] he says
## something gently pointed.
##
## It finds the islanders by their [member Person.id] and the bell tower
## (#301) by its group, so it needs no paths into other scenes. Without a
## tower it strikes [member bell] itself.

## Emitted when [member steps_done] changes.
signal progressed(steps_done: int)
## Emitted once the sundown bells have finished ringing.
signal bells_rang

## The group it's in, to be found by [method find].
const GROUP: StringName = &"home_errand"
## The errand's flags, in story order: your twin asked, the fish, the herbs,
## a hand on the chain, the sundown bells.
const FLAGS: Array[StringName] = [&"home_asked", &"home_fish", &"home_herbs", &"home_chain",
		&"home_bells"]
## How many steps there are: [member steps_done] goes from 0 to this.
const STEPS: int = 5
## The three things the round is, in any order: once they're done, the bells.
const ROUND: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain"]
## The stew's flag, which is #299's: after it the lantern leans to the boat.
const STEW: StringName = &"home_stew"
## What the fisherman gives you.
const FISH_ITEM: StringName = &"herring"
## The lantern's moments for the errand: a file of remarks in data/dialogue.
const TALK: StringName = &"home_errand"
## The group the bell tower (#301) is in, whose [code]ring(count)[/code] rings it.
const BELL_TOWER_GROUP: StringName = &"bell_tower"

## The walk ashore: the player, the conversation, the boat, and whether
## you're on foot yet.
@export var walk: HomeWalk
## The herbs in the gardener's beds. The ones that take are the ones wanted.
@export var herbs: Array[Gatherable3D] = []
## The top of the great chain at the summit.
@export var chain: SummitChain
## Where the lantern's flame leans: moved to what's next.
@export var lead: Marker3D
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
## How many times the bells are struck, and how far apart, in seconds.
@export var bell_strikes: int = 3
@export var strike_gap: float = 1.8
## Seconds after you've come ashore before your twin calls you over.
@export var call_delay: float = 1.5
## Seconds on foot doing nothing for the errand before the lantern nudges you.
@export var nudge_seconds: float = 75.0
## How near the gardener must be to tease you about a wrong pick, in metres.
## Further, and the lantern does it instead.
@export var tease_reach: float = 9.0

## How many of [constant FLAGS] are set, 0 to [constant STEPS].
var steps_done: int:
	get:
		return count_steps()

var _last_count: int = -1
var _bells_ringing: bool = false
var _bells_waiting: bool = false
var _idle: float = 0.0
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
	if walk != null:
		walk.came_ashore.connect(_on_came_ashore)
		if gift_cues != null:
			gift_cues.player = walk.player
	_refresh()


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)


func _physics_process(delta: float) -> void:
	_place_lead()
	if not _is_on_foot() or _is_busy():
		return
	_idle += delta
	if _idle >= nudge_seconds:
		_idle = 0.0
		_nudge()


## The errand in [param tree], or null when there's none (another island).
static func find(tree: SceneTree) -> HomeErrand:
	return tree.get_first_node_in_group(GROUP) as HomeErrand if tree != null else null


## How many of [constant FLAGS] are set, from the flags themselves.
static func count_steps() -> int:
	var count: int = 0
	for flag: StringName in FLAGS:
		if Game.dialogue.is_set(flag):
			count += 1
	return count


## Whether [param step] (one of [constant FLAGS]) is done.
func is_done(step: StringName) -> bool:
	return Game.dialogue.is_set(step)


## Whether the round is done and the bells have rung: the stew can start.
func is_ready_for_stew() -> bool:
	return Game.dialogue.is_set(&"home_bells")


## Whether the bells are ringing now.
func is_ringing() -> bool:
	return _bells_ringing


## What's next, in story order: the flag of the first step not done, or
## [constant STEW] once the bells have rung, or &"" once the stew's done.
func next_step() -> StringName:
	for flag: StringName in FLAGS:
		if not Game.dialogue.is_set(flag):
			return flag
	return STEW if not Game.dialogue.is_set(STEW) else &""


## Where the lantern leans now: whoever or whatever [method next_step] needs,
## or null while you wait for the bells.
func lead_target() -> Node3D:
	match next_step():
		&"home_asked":
			return _person(twin)
		&"home_fish":
			return _person(fisherman)
		&"home_herbs":
			return _person(gardener)
		&"home_chain":
			return chain
		&"home_bells":
			return null
		STEW:
			return _person(twin)
	return walk.boat if walk != null else null


## Rings the sundown bells now (unless they've rung): the bell tower if
## there is one, else [member bell]. Sets [code]home_bells[/code] when done.
func ring_bells() -> void:
	if _bells_ringing or Game.dialogue.is_set(&"home_bells"):
		return
	_bells_ringing = true
	var ringer: Crewmate = _person(bell_ringer)
	_islander_says(bell_ringer, &"sundown")
	var tower: Node = get_tree().get_first_node_in_group(BELL_TOWER_GROUP)
	if tower != null and tower.has_method(&"ring"):
		tower.call(&"ring", bell_strikes)
		await get_tree().create_timer(strike_gap * bell_strikes, false).timeout
	else:
		if bell != null and ringer != null:
			bell.global_position = ringer.global_position + Vector3.UP * 4.0
		for strike: int in bell_strikes:
			if bell != null:
				bell.play()
			await get_tree().create_timer(strike_gap, false).timeout
	_bells_ringing = false
	Game.dialogue.set_flag(&"home_bells")
	_say(&"bells")
	bells_rang.emit()


# The islander whose [member Person.id] is [param id], or null.
func _person(id: StringName) -> Crewmate:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate != null and crewmate.person != null and crewmate.person.id == id:
			return crewmate
	return null


# Puts the fish on your toolbar (or at your feet, if it's full).
func _give_fish() -> void:
	var player: Player3D = walk.player if walk != null else null
	if player == null or player.toolbar.has_item(FISH_ITEM):
		return
	var item: Item = Catalog.load_default().find_item(FISH_ITEM)
	if item == null:
		push_warning("HomeErrand: there's no item called '%s'" % FISH_ITEM)
		return
	var fish: ItemInstance = ItemInstance.new(item, ItemInstance.MIN_QUALITY)
	if not player.toolbar.add(fish):
		Pickup3D.spawn(player.get_parent(), player.global_position + player.facing * 0.6, fish)


func _on_flag_changed(flag: StringName, value: int) -> void:
	if not FLAGS.has(flag) and flag != STEW:
		return
	if flag == &"home_fish" and value > 0:
		_give_fish()
	_refresh()


# Brings everything in line with the flags: the herbs, the count, the bells.
func _refresh() -> void:
	var asked: bool = Game.dialogue.is_set(&"home_asked")
	var have_herbs: bool = Game.dialogue.is_set(&"home_herbs")
	for herb: Gatherable3D in herbs:
		herb.set_pickable(asked and not have_herbs)
	var count: int = count_steps()
	if count != _last_count:
		if _last_count >= 0:
			_idle = 0.0
		_last_count = count
		progressed.emit(count)
	if _round_done() and not Game.dialogue.is_set(&"home_bells") and not _bells_ringing \
			and is_inside_tree():
		_bells_after_a_moment()


func _round_done() -> bool:
	for flag: StringName in ROUND:
		if not Game.dialogue.is_set(flag):
			return false
	return Game.dialogue.is_set(&"home_asked")


func _bells_after_a_moment() -> void:
	if _bells_waiting:
		return
	_bells_waiting = true
	await get_tree().create_timer(bells_delay, false).timeout
	# Not over somebody's words: the fisherman may still be talking.
	while _is_busy():
		await get_tree().create_timer(0.5, false).timeout
	_bells_waiting = false
	ring_bells()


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
func _tease(item: Item) -> void:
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


func _on_came_ashore() -> void:
	if _called or Game.dialogue.is_set(&"home_asked"):
		return
	_called = true
	await get_tree().create_timer(call_delay, false).timeout
	if not Game.dialogue.is_set(&"home_asked"):
		_islander_says(twin, &"twin_calls")


# The lantern's gentle point at what's next, after a while doing nothing.
func _nudge() -> void:
	var step: StringName = next_step()
	if step == &"" or step == &"home_bells":
		return
	_say(StringName("nudge_%s" % String(step).trim_prefix("home_")))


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


# Moves [member lead] to what's next, in the lantern's group only while
# you're on foot.
func _place_lead() -> void:
	if lead == null:
		return
	var target: Node3D = lead_target() if _is_on_foot() else null
	if target == null:
		if lead.is_in_group(LanternSpirit.LEADS_TO_GROUP):
			lead.remove_from_group(LanternSpirit.LEADS_TO_GROUP)
		return
	lead.global_position = target.global_position
	if not lead.is_in_group(LanternSpirit.LEADS_TO_GROUP):
		lead.add_to_group(LanternSpirit.LEADS_TO_GROUP)
