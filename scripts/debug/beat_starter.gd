class_name BeatStarter
extends RefCounted
## Puts a scene into a [BeatPreset]'s moment (#325), in the two steps a scene
## needs: [method prepare] as its root enters the tree (before any node's
## [code]_ready[/code], so a scene can still be told how to open), and
## [method settle] once it's all ready (to put the player at a mark and start
## a cutscene).


## Sets the preset's flags (clearing all the others first) and tells
## [param root] how to open. Call it before the scene's nodes are ready.
## [param quests] (the game's) is told the flags are a jump: any quest the flags
## put partway through is brought into line without running its actions (#327).
static func prepare(preset: BeatPreset, root: Node, state: DialogueState,
		quests: QuestBook = null) -> void:
	state.reset()
	var set_flags: Callable = func() -> void:
		for flag: StringName in preset.flags:
			state.set_flag(flag, preset.flags[flag])
	if quests != null:
		quests.quietly(set_flags)
	else:
		set_flags.call()
	var waters: HomeWaters = root as HomeWaters
	if waters != null and preset.home_entry != BeatPreset.HomeEntry.NONE:
		waters.begin_at_opening(preset.home_entry == BeatPreset.HomeEntry.ASHORE)


## Puts the player at the preset's spawn, jumps its quest to its stage and
## starts its cutscene, once the scene is ready. The stage is set before the
## cutscene so the cutscene sees it. Returns what each step said, so the log
## can show it.
static func settle(preset: BeatPreset, commands: DebugCommands) -> PackedStringArray:
	var said: PackedStringArray = PackedStringArray()
	if preset.spawn != &"":
		said.append(commands.goto_mark(String(preset.spawn)))
	if preset.quest != &"" and preset.stage != &"":
		said.append(commands.set_quest_stage(preset.quest, preset.stage))
	if preset.run != "":
		said.append(commands.run_cutscene(preset.run))
	return said
