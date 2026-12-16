class_name FilmTimeline
extends RefCounted
## Where a cutscene stands as it reaches a section, read from its script alone
## (#602): how far the music has got, and which clips were started on the way.
## A fast-forward finishes every clip it passes; this is how the ones still
## running are put back where the film would have them.
##
## Only what the script says is counted: [code]@wait[/code],
## [code]@sync[/code] and the music. A cue that holds the script for as long as
## something takes ([code]@play[/code]) isn't timed, though the next
## [code]@sync[/code] sets the clock right again.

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

var _music_from: float = 0.0


## The film as it reaches [param section] of [param tree], played from its start
## with the story flags [param flags] (see [method DialogueState.to_dict]).
## Nothing in the game is touched.
static func read(tree: DialogueTree, section: StringName, flags: Dictionary) -> FilmTimeline:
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
				break
			elif runner.is_choosing():
				runner.choose(0)
			else:
				runner.advance()
	if timeline.music != &"":
		timeline.music_time = timeline.clock - timeline._music_from
	for clip: StringName in timeline.clips:
		timeline.clips[clip] = timeline.clock - timeline.clips[clip]
	for actor: StringName in timeline.poses:
		timeline.poses[actor] = timeline.clock - timeline.poses[actor]
	return timeline


func _pass(cue_name: StringName, args: PackedStringArray) -> void:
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
			elif args.size() > 1:
				clock += args[1].to_float()
		&"start", &"play", &"queue":
			var clip: StringName = StringName(args[0])
			clips.erase(clip)
			clips[clip] = clock
		&"anim":
			poses[StringName(args[0])] = clock
		# Moved, they're out of the pose.
		&"walk", &"send", &"place", &"home", &"go":
			poses.erase(StringName(args[0]))
