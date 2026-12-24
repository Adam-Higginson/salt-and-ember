class_name FilmTimeline
extends RefCounted
## Where a cutscene stands as it reaches a section, read from its script alone
## (#602): how far the music has got, and which clips were started on the way.
## A fast-forward finishes every clip it passes; this is how the ones still
## running are put back where the film would have them.
##
## Only what the script says is counted: [code]@wait[/code],
## [code]@sync[/code] and the music. So the clock is right where a
## [code]@sync[/code] has just set it, and short after anything that holds the
## script for as long as it takes (a walk, a line waiting to be read):
## [member untimed] names what.

## The cues that hold the script for a time the script doesn't say.
const UNTIMED: Array[StringName] = [&"walk", &"play", &"wait_for", &"fade", &"title",
		&"title_drop", &"read", &"open", &"hold_up", &"who_are_you", &"hum_together", &"leave_table"]
## The cues that don't hold it. With [constant UNTIMED], [code]wait[/code] and
## [code]sync[/code] this is every cue there is; a test says so, so that a new
## one can't put the clock out unnoticed.
const UNHELD: Array[StringName] = [&"shot", &"place", &"face", &"hide", &"show", &"home",
		&"go", &"send", &"lead", &"anim", &"mood", &"gaze", &"watch", &"blink", &"stage", &"start",
		&"queue", &"say", &"say_in", &"sound", &"music", &"muffle", &"hush", &"grave",
		&"lightning", &"rain", &"travel", &"clear", &"leaping_fish", &"look",
		&"continue_voyage", &"put_away", &"give", &"pay", &"earn", &"quest", &"break", &"evening",
		&"night", &"fog", &"beacon", &"skip_to", &"knife"]

## Whether the script gets to the section.
var found: bool = false
## Seconds from the start of the film.
var clock: float = 0.0
## The track playing there, or nothing.
var music: StringName = &""
## How far into the track that is.
var music_time: float = 0.0
## Each clip started on the way, in the order they were started, with the
## seconds it has been since.
var clips: Dictionary[StringName, float] = {}
## Each actor still in a pose an [code]@anim[/code] put them in, with the seconds
## since.
var poses: Dictionary[StringName, float] = {}
## What has held the script for an uncounted time since the music last set the
## clock.
var untimed: PackedStringArray = PackedStringArray()
## The section whose question stopped the read, when one did. Empty when the
## film simply never goes to the section asked for, which is a different fault.
var stopped_at: StringName = &""
## How many answers that question offered.
var stopped_choices: int = 0

var _music_from: float = 0.0


## The film as it reaches [param section] of [param tree], played from its start
## with the story flags [param flags] (see [method DialogueState.to_dict]).
## Nothing in the game is touched.
##
## [param answers] is which reply to give at each real question on the way, in
## the order they come. Without them the read stops at the first one and says
## so in [member stopped_at], because a choice can't be made for the player.
static func read(tree: DialogueTree, section: StringName, flags: Dictionary,
		answers: PackedInt32Array = PackedInt32Array()) -> FilmTimeline:
	var timeline: FilmTimeline = FilmTimeline.new()
	var state: DialogueState = DialogueState.new()
	state.restore(flags)
	var runner: DialogueRunner = DialogueRunner.new()
	runner.cue.connect(func(cue_name: StringName, args: PackedStringArray) -> void:
		if runner.section() == section:
			timeline.found = true
			runner.stop()
			return
		timeline._pass(cue_name, args))
	var answered: int = 0
	if runner.start(tree, state):
		# Lines wait to be read, so read them. As a skip does, give a lone
		# answer; a real choice can't be made for the player, though the
		# section that offers it has been reached.
		while runner.is_active():
			# Waiting on a line of the section's own: it may have no cue at all.
			if runner.section() == section:
				timeline.found = true
				runner.stop()
			elif runner.choices.size() > 1:
				# A real choice can't be made for the player, so the read stops
				# at the section that offers it unless the caller said which
				# answer to give. An answer out of range stops it the same way,
				# rather than quietly standing in for the one that was meant.
				if answered >= answers.size() or answers[answered] < 0 \
						or answers[answered] >= runner.choices.size():
					timeline.stopped_at = runner.section()
					timeline.stopped_choices = runner.choices.size()
					break
				timeline._leave_out("a reply's wait")
				runner.choose(answers[answered])
				answered += 1
			elif runner.is_choosing():
				timeline._leave_out("a reply's wait")
				runner.choose(0)
			else:
				timeline._leave_out("a line's wait to be read")
				runner.advance()
	if timeline.music != &"":
		timeline.music_time = timeline.clock - timeline._music_from
	for clip: StringName in timeline.clips:
		timeline.clips[clip] = timeline.clock - timeline.clips[clip]
	for actor: StringName in timeline.poses:
		timeline.poses[actor] = timeline.clock - timeline.poses[actor]
	return timeline


func _leave_out(what: String) -> void:
	if not untimed.has(what):
		untimed.append(what)


func _pass(cue_name: StringName, args: PackedStringArray) -> void:
	if UNTIMED.has(cue_name):
		_leave_out("@%s" % cue_name)
	match cue_name:
		&"wait":
			clock += args[0].to_float()
		&"music":
			var crossing: bool = args[0] == "crossfade" and args.size() > 1
			var track: StringName = &"" if args[0] == "stop" \
					else StringName(args[1] if crossing else args[0])
			if track != music:
				music = track
				_music_from = clock
		&"sync":
			if music != &"":
				clock = maxf(clock, _music_from + args[0].to_float())
				untimed.clear()
			elif args.size() > 1:
				clock += args[1].to_float()
		&"start", &"play", &"queue":
			var clip: StringName = StringName(args[0])
			clips.erase(clip)
			clips[clip] = clock
		&"anim":
			poses[StringName(args[0])] = clock
		# Moved, they're out of the pose.
		&"walk", &"send", &"lead", &"place", &"home", &"go":
			poses.erase(StringName(args[0]))
