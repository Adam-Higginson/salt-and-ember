class_name ToolRequest
extends RefCounted
## What the trace and film tools were asked for, checked (#599). A tool that
## warned and carried on would record some other scenario, and two recordings
## of the wrong scenario compare as a success.

## trace.gd's options that are followed by a value.
const VALUED: PackedStringArray = ["--scene", "--beat", "--ticks", "--input", "--out"]


## Why trace.gd can't take [param args] as written, or nothing. An option it
## would pass over (misspelt, written "--beat=x", or left without its value) is
## as good as not asked for, so none are let through.
static func option_problem(args: PackedStringArray) -> String:
	var seed_problem: String = Seeding.problem_in(args)
	if not seed_problem.is_empty():
		return seed_problem
	for i: int in args.size():
		var arg: String = args[i]
		if not arg.begins_with("--"):
			continue
		if arg == Seeding.ARGUMENT or arg.begins_with(Seeding.ARGUMENT + "=") \
				or arg == "--compare":
			continue
		if arg not in VALUED:
			return "there is no option %s (values go after a space)" % arg
		if i + 1 >= args.size() or args[i + 1].begins_with("--"):
			return "%s needs a value" % arg
	return ""


## Why [param preset] can't be started on [param scene] (from
## [param scene_path]), or nothing.
static func preset_problem(preset: BeatPreset, scene: Node, scene_path: String) -> String:
	var wrong: PackedStringArray = preset.problems(StoryRegistry.load_default())
	if not wrong.is_empty():
		return "the beat %s has problems: %s" % [preset.id(), "; ".join(wrong)]
	if preset.scene != "" and DebugHub.scene_path(preset.scene) != scene_path:
		return "the beat %s is for %s, not %s" % [preset.id(),
				DebugHub.scene_path(preset.scene), scene_path]
	if _starter(scene) == null:
		return "%s has no StartAtBeat to start %s" % [scene_path, preset.id()]
	return ""


## Puts the beat at [param beat_path] into [param scene]'s [StartAtBeat], before
## the scene is in the tree. Returns why it can't be, or nothing.
static func put_beat(scene: Node, scene_path: String, beat_path: String) -> String:
	if not ResourceLoader.exists(beat_path):
		return "there is no beat at %s" % beat_path
	var preset: BeatPreset = load(beat_path) as BeatPreset
	if preset == null:
		return "%s isn't a BeatPreset" % beat_path
	var problem: String = preset_problem(preset, scene, scene_path)
	if problem.is_empty():
		_starter(scene).preset = preset
	return problem


## What went wrong while a beat was being set up in the running scene (a mark
## that isn't there, a cutscene that wouldn't play), or nothing so far.
static func beat_failure(tree: SceneTree) -> String:
	var hub: DebugHub = tree.root.get_node_or_null("DebugTools") as DebugHub
	if hub == null:
		return "there is no DebugTools to start a beat with"
	return "; ".join(hub.commands.beat_failures)


## Whether the beat at [param beat_path] has been set up in the running scene.
static func beat_applied(tree: SceneTree, beat_path: String) -> bool:
	var hub: DebugHub = tree.root.get_node_or_null("DebugTools") as DebugHub
	return hub != null and hub.last_beat != null and hub.last_beat == load(beat_path)


static func _starter(scene: Node) -> StartAtBeat:
	for child: Node in scene.get_children():
		if child is StartAtBeat:
			return child as StartAtBeat
	return null
