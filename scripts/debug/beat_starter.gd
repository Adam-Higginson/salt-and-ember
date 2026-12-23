class_name BeatStarter
extends RefCounted
## Puts a scene into a [BeatPreset]'s moment (#325), in the two steps a scene
## needs: [method prepare] as its root enters the tree (before any node's
## [code]_ready[/code], so a scene can still be told how to open), and
## [method settle] once it's all ready (to put the player at a mark and start
## a cutscene).

const NightCheckpoint = preload("res://scripts/night/night_checkpoint.gd")


## Sets the preset's flags (clearing all the others first) and tells
## [param root] how to open. Call it before the scene's nodes are ready.
## [param quests] (the game's) is told the flags are a jump: any quest the flags
## put partway through is brought into line without running its actions (#327).
## A [param request] for a section of its own, or for a quest stage, skips the
## opening cutscene: it would be in the way.
static func prepare(preset: BeatPreset, root: Node, state: DialogueState,
		quests: QuestBook = null, request: LaunchRequest = null) -> void:
	state.reset()
	# Only a moment being tried: it mustn't save over the player's voyage.
	VoyageSlots.being_played = false
	var set_flags: Callable = func() -> void:
		for flag: StringName in preset.flags:
			state.set_flag(flag, preset.flags[flag])
	if quests != null:
		quests.quietly(set_flags)
	else:
		set_flags.call()
	var entry: BeatPreset.HomeEntry = preset.home_entry
	var opens: bool = entry == BeatPreset.HomeEntry.OPENING \
			or entry == BeatPreset.HomeEntry.NEW_GAME
	if opens and not opens_with_film(preset, request):
		entry = BeatPreset.HomeEntry.ASHORE
	var waters: HomeWaters = root as HomeWaters
	NightCheckpoint.trying = preset.night
	if preset.night != &"" and waters != null:
		NightCheckpoint.prepare()
		waters.walk.first_watch = true
		waters.begin_at_opening(true)
		return
	if waters != null and entry != BeatPreset.HomeEntry.NONE:
		waters.begin_at_opening(entry == BeatPreset.HomeEntry.ASHORE)
		if entry == BeatPreset.HomeEntry.NEW_GAME:
			waters.open_on_the_film()


## Puts the player at the preset's spawn, jumps its quest to its stage and
## starts its cutscene, once the scene is ready. The stage is set before the
## cutscene so the cutscene sees it. A [param request] names a section or quest
## stage in place of the preset's own; asked for a stage and no section, nothing
## plays, as you asked to be at the stage and not to watch how the moment opens.
## Returns what each step said, so the log can show it; a step that couldn't be
## done is also a warning.
static func settle(preset: BeatPreset, commands: DebugCommands,
		request: LaunchRequest = null) -> PackedStringArray:
	var run: String = preset.run
	var quest: StringName = preset.quest
	var stage: StringName = preset.stage
	if request != null:
		if _asks_for_a_stage(request):
			quest = request.quest
			stage = request.stage
			run = ""
		if not request.run.is_empty():
			run = request.run
	var said: PackedStringArray = PackedStringArray()
	if preset.spawn != &"":
		_note(said, preset, commands, commands.goto_mark(String(preset.spawn)))
	if quest != &"" and stage != &"":
		_note(said, preset, commands, commands.set_quest_stage(quest, stage))
	if run != "":
		_note(said, preset, commands, commands.run_cutscene(run))
	return said


## Whether the scene itself plays a film as it opens on this moment, which it
## does a little after it is ready. Not when [param request] asks for something
## else in its place.
static func opens_with_film(preset: BeatPreset, request: LaunchRequest = null) -> bool:
	if preset.home_entry not in [BeatPreset.HomeEntry.OPENING, BeatPreset.HomeEntry.NEW_GAME]:
		return false
	return request == null or (request.run.is_empty() and not _asks_for_a_stage(request))


static func _asks_for_a_stage(request: LaunchRequest) -> bool:
	return request.quest != &"" and request.stage != &""


static func _note(said: PackedStringArray, preset: BeatPreset, commands: DebugCommands,
		answer: String) -> void:
	said.append(answer)
	if not commands.ok:
		commands.beat_failures.append(answer)
		push_warning("%s: %s" % [preset.id(), answer])
