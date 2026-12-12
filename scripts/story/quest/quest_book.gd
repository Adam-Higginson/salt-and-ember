class_name QuestBook
extends RefCounted
## Every quest in [code]data/quests[/code] and where each one is up to (#327).
## The game's is [code]Game.quests[/code], next to [code]Game.dialogue[/code].
## Tests make their own.
##
## [b]Progress is flags[/b], in the [DialogueState]: [code]quest.<quest>.started[/code],
## [code]quest.<quest>.<stage>[/code] for each stage done, and
## [code]quest.<quest>.done[/code]. So it is saved with the voyage, logged like
## any flag, settable from the console or a beat preset, and readable from a
## dialogue ([code]? quest.home_errand.fish[/code]).
##
## [b]How it moves.[/b] A quest is [i]started[/i] when its started flag is set:
## by [method start] (the [code]@quest start[/code] cue) or by its
## [member Quest.starts_when] holding. After that, every time a flag changes, each
## stage not yet done whose [member QuestStage.done_when] now holds is done:
## its flag is set, and its [member QuestStage.on_done] actions run, in whatever
## order the stages come to be done. Stages never go back: a done stage stays
## done even if the flags in its condition are cleared. The [i]current[/i]
## stage is the first one not done. When all are done the quest is finished
## and its [member Quest.on_complete] actions run.
##
## [b]Jumps run nothing.[/b] Flags changed in bulk (a saved voyage restored, a
## beat preset setting them, the console's [code]quest set[/code]) bring the
## stage flags into line quietly: no actions. See [method quietly]. A quest
## that starts in live play with some of its stages already true completes
## those at once, in order, and runs their actions: the player still gets the
## reward.

## Emitted when a quest starts in live play.
signal started(quest: Quest)
## Emitted when a stage is done in live play, before its actions run.
signal stage_done(quest: Quest, stage: QuestStage)
## Emitted after a change when a quest's current stage is now another one
## (null once it's finished), whether it was live or quiet.
signal stage_changed(quest: Quest, stage: QuestStage)
## Emitted after a change when the number of stages done is different.
signal progressed(quest: Quest, done_count: int)
## Emitted when a quest finishes in live play.
signal finished(quest: Quest)
## Emitted for each action as it runs, so the debug log can say so.
signal action_ran(quest: Quest, action: QuestAction)

## Where the quests live.
const FOLDER: String = "res://data/quests"
## How many times a change may set off more changes before it is called a loop.
const MAX_PASSES: int = 32

## The scene tree the actions look for the player and lantern in. The game's
## by default.
var tree: SceneTree = Engine.get_main_loop() as SceneTree
## Tests give actions this context instead of one built from the tree.
var context_override: QuestContext = null

var _dialogue: DialogueState = null
var _quests: Array[Quest] = []
var _seen_started: Dictionary[StringName, bool] = {}
var _started_order: Dictionary[StringName, int] = {}
var _next_order: int = 0
var _known_counts: Dictionary[StringName, int] = {}
var _known_current: Dictionary[StringName, StringName] = {}
var _settling: bool = false
var _quiet_depth: int = 0
var _quiet_pending: bool = false


## A book of [param quests], kept in [param state]'s flags.
func _init(state: DialogueState, quests: Array[Quest] = []) -> void:
	_dialogue = state
	_quests = quests
	_dialogue.flag_changed.connect(_on_flag_changed)
	_dialogue.restored.connect(_on_restored)
	_resync()


## The book of every quest saved in [constant FOLDER].
static func load_default(state: DialogueState) -> QuestBook:
	return QuestBook.new(state, load_all())


## Every quest saved in [constant FOLDER], by file name.
static func load_all() -> Array[Quest]:
	var found: Array[Quest] = []
	var names: PackedStringArray = DirAccess.get_files_at(FOLDER)
	names.sort()
	for file_name: String in names:
		# An exported game lists resources with a .remap ending.
		var path: String = "%s/%s" % [FOLDER, file_name.trim_suffix(".remap")]
		if not path.ends_with(".tres"):
			continue
		var quest: Quest = load(path) as Quest
		if quest != null:
			found.append(quest)
	return found


## Every quest.
func all() -> Array[Quest]:
	return _quests


## The quest called [param id], or null.
func find(id: StringName) -> Quest:
	for quest: Quest in _quests:
		if quest.id == id:
			return quest
	return null


## Whether [param id] has started (finished or not).
func is_started(id: StringName) -> bool:
	return _dialogue.is_set(Quest.started_flag(id))


## Whether [param id] is finished.
func is_done(id: StringName) -> bool:
	return _dialogue.is_set(Quest.done_flag(id))


## Whether [param id] has started and isn't finished.
func is_active(id: StringName) -> bool:
	return is_started(id) and not is_done(id)


## Whether stage [param stage_id] of [param id] is done.
func is_stage_done(id: StringName, stage_id: StringName) -> bool:
	return _dialogue.is_set(Quest.stage_flag(id, stage_id))


## The first stage of [param id] not done, or null if it hasn't started, is
## finished, or there's no such quest.
func current_stage(id: StringName) -> QuestStage:
	var quest: Quest = find(id)
	if quest == null or not is_active(id):
		return null
	for stage: QuestStage in quest.stages:
		if not is_stage_done(id, stage.id):
			return stage
	return null


## How many stages of [param id] are done, in any order.
func done_count(id: StringName) -> int:
	var quest: Quest = find(id)
	if quest == null:
		return 0
	var count: int = 0
	for stage: QuestStage in quest.stages:
		if is_stage_done(id, stage.id):
			count += 1
	return count


## Starts [param id] (sets its started flag): the same as a dialogue's
## [code]@quest start[/code]. Returns false if there's no such quest.
func start(id: StringName) -> bool:
	if find(id) == null:
		push_warning("QuestBook: there's no quest called '%s'" % id)
		return false
	_dialogue.set_flag(Quest.started_flag(id))
	return true


## The quest the lantern follows: of the active quests whose current stage has
## a hint target that [param resolves] accepts (a Callable taking the target's
## name and returning whether it's here), the one with the highest
## [member Quest.priority]; of equals, the one started most recently. Null if
## there's none.
func lead_quest(resolves: Callable) -> Quest:
	var best: Quest = null
	for quest: Quest in _quests:
		var stage: QuestStage = current_stage(quest.id)
		if stage == null or stage.hint_target == &"" or not resolves.call(stage.hint_target):
			continue
		if best == null or quest.priority > best.priority or (quest.priority == best.priority
				and _started_order.get(quest.id, 0) > _started_order.get(best.id, 0)):
			best = quest
	return best


## Runs [param change] and brings the quests into line with the flags
## afterwards without running any actions: for changing flags in bulk (a beat
## preset, a debug jump).
func quietly(change: Callable) -> void:
	_quiet_depth += 1
	change.call()
	_quiet_depth -= 1
	if _quiet_depth == 0 and _quiet_pending:
		_quiet_pending = false
		_settle(false)


## One line about where [param id] is, for the debug overlay and console:
## "home_errand: fish (2/9)", "home_errand: done (9/9)" or "home_errand: not started".
func status(id: StringName) -> String:
	var quest: Quest = find(id)
	if quest == null:
		return "%s: no such quest" % id
	if not is_started(id):
		return "%s: not started" % id
	var stage: QuestStage = current_stage(id)
	var where: String = "done" if is_done(id) else (String(stage.id) if stage != null else "?")
	return "%s: %s (%d/%d)" % [id, where, done_count(id), quest.stages.size()]


## Looks again at every stage, for a condition that changed without a flag
## changing (a fact, such as [code]holds.herbs[/code] as the player picks one
## up). Acts like a flag changing: actions run.
func recheck() -> void:
	_on_flag_changed(&"", 0)


## A debug jump: makes [param stage_id] the current stage of [param id], going
## back or forward, with no actions run. The stages before it become done (their
## conditions are made true where that is possible, as is the quest's own
## [member Quest.starts_when]), it and the later ones not.
## Returns "" or what went wrong.
func set_stage(id: StringName, stage_id: StringName) -> String:
	var quest: Quest = find(id)
	if quest == null:
		return "there's no quest called '%s'" % id
	if quest.stage(stage_id) == null:
		return "quest %s has no stage '%s'" % [id, stage_id]
	quietly(func() -> void:
		_dialogue.set_flag(Quest.started_flag(id))
		_dialogue.clear(Quest.done_flag(id))
		# What it takes for the quest to have started is part of the story so far.
		DialogueCondition.satisfy(quest.starts_when, _dialogue)
		var reached: bool = false
		for stage: QuestStage in quest.stages:
			reached = reached or stage.id == stage_id
			if reached:
				_dialogue.clear(Quest.stage_flag(id, stage.id))
				DialogueCondition.unsatisfy(stage.done_when, _dialogue)
			else:
				DialogueCondition.satisfy(stage.done_when, _dialogue)
				_dialogue.set_flag(Quest.stage_flag(id, stage.id)))
	return ""


# A flag changed: look again, unless we're the cause (the loop below does that)
# or flags are being changed in bulk.
func _on_flag_changed(_flag: StringName, _value: int) -> void:
	if _settling:
		return
	if _quiet_depth > 0:
		_quiet_pending = true
		return
	_settle(true)


# Flags were replaced wholesale (a save restored, everything reset).
func _on_restored() -> void:
	_resync()


# Forgets what was seen and brings everything into line, quietly.
func _resync() -> void:
	for quest: Quest in _quests:
		var now_started: bool = is_started(quest.id)
		if now_started and not _seen_started.get(quest.id, false):
			_started_order[quest.id] = _next_order
			_next_order += 1
		_seen_started[quest.id] = now_started
	_settle(false)


# Brings every quest into line with the flags, again and again until nothing
# changes (an action can set a flag that finishes another stage). [param live]
# is whether the stages found done run their actions.
func _settle(live: bool) -> void:
	if _settling:
		return
	_settling = true
	var passes: int = 0
	var changed: bool = true
	while changed and passes < MAX_PASSES:
		passes += 1
		changed = false
		for quest: Quest in _quests:
			if _step(quest, live):
				changed = true
	if changed:
		push_error("QuestBook: quests kept setting each other off after %d passes (%s)"
				% [MAX_PASSES, ", ".join(_quest_ids())])
	_settling = false
	_announce()


# One quest, one look: returns whether anything changed.
func _step(quest: Quest, live: bool) -> bool:
	var changed: bool = false
	var id: StringName = quest.id
	if not is_started(id):
		if quest.starts_when.strip_edges().is_empty() \
				or not DialogueCondition.holds(quest.starts_when, _dialogue):
			_seen_started[id] = false
			return false
		_dialogue.set_flag(Quest.started_flag(id))
		changed = true
	if not _seen_started.get(id, false):
		_seen_started[id] = true
		_started_order[id] = _next_order
		_next_order += 1
		changed = true
		if live:
			started.emit(quest)
	for stage: QuestStage in quest.stages:
		if is_stage_done(id, stage.id) or not stage.is_met(_dialogue):
			continue
		_dialogue.set_flag(Quest.stage_flag(id, stage.id))
		changed = true
		if live:
			stage_done.emit(quest, stage)
			_run(quest, stage.on_done)
	if not is_done(id) and not quest.stages.is_empty() and done_count(id) == quest.stages.size():
		_dialogue.set_flag(Quest.done_flag(id))
		changed = true
		if live:
			finished.emit(quest)
			_run(quest, quest.on_complete)
	return changed


func _run(quest: Quest, actions: Array[QuestAction]) -> void:
	for action: QuestAction in actions:
		if action == null:
			continue
		var context: QuestContext = context_override
		if context == null:
			context = QuestContext.make(quest, _dialogue, tree)
		context.quest = quest
		if context.dialogue == null:
			context.dialogue = _dialogue
		action_ran.emit(quest, action)
		action.perform(context)


# Tells listeners where each quest is now, if it has moved.
func _announce() -> void:
	for quest: Quest in _quests:
		var count: int = done_count(quest.id)
		var stage: QuestStage = current_stage(quest.id)
		var current: StringName = stage.id if stage != null else &""
		var count_moved: bool = _known_counts.get(quest.id, 0) != count
		var stage_moved: bool = _known_current.get(quest.id, &"") != current
		_known_counts[quest.id] = count
		_known_current[quest.id] = current
		if stage_moved:
			stage_changed.emit(quest, stage)
		if count_moved:
			progressed.emit(quest, count)


func _quest_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for quest: Quest in _quests:
		ids.append(String(quest.id))
	return ids
