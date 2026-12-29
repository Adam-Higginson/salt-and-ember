class_name Conversation
extends Node
## A proper conversation with someone, from the first word to the last. It
## stops the player walking, turns them and the speaker to face each other,
## runs the script with a [DialogueRunner], shows it in the [DialogueBox],
## reads the buttons, and puts everything back when it's over.
##
## One lives in the world's scene; anything that wants to talk finds it with
## [method find]. The world keeps running while you talk, and the camera
## stays yours unless the script asks for a shot.
##
## A [b]cutscene[/b] is the same thing started with [method play]: a script
## nobody in particular begins, whose cues (see [CueList]) stage the scene.
## A [CueHandler] acting on a cue can make the script wait for it with
## [method hold] and [method release]. A cutscene can be skipped by holding
## [constant SKIP_ACTION]: the script then runs to its end at once, so its
## flags are set and everyone ends up where they should be.

## Emitted when a conversation begins, before its first line.
signal started(tree_id: StringName)
## Emitted when it's over and the player can move again.
signal ended(tree_id: StringName)
## Emitted when the script has a cue for the scene, e.g. &"shot".
signal cue(name: StringName, args: PackedStringArray)
## Emitted when somebody starts a line.
signal line_said(speaker: Person)
## Emitted when a press moves on to the next line.
signal advanced
## Emitted when the replies are offered, before one is picked.
signal choices_offered
## Emitted when the cursor moves between choices.
signal choice_moved
## Emitted when a choice is picked.
signal choice_made
## Emitted when Interact is pressed while a cue is holding the script, for
## a cue that's waiting for exactly that ([code]@wait_for interact[/code]).
signal pressed_while_held
## Emitted when a cutscene starts being skipped.
signal skip_started
## Emitted when the skipping is over: at the cutscene's end, or at a choice,
## which is never picked for you.
signal skip_ended
## Emitted by [method replay] once the old run has stopped, before the new one
## starts at the section [param from].
signal replaying(tree_id: StringName, from: StringName)
## The talk was put away without counting: a preview ending, or a talk about
## to be started over. Whatever tidies up after [signal ended] tidies up after
## this too; nothing that moves the story should.
signal set_aside(tree_id: StringName)

## The group this node joins, so it can be found.
const GROUP: StringName = &"conversation"
## The button held to skip a cutscene.
const SKIP_ACTION: StringName = &"skip_cutscene"
## How long it's held before the cutscene skips, in seconds.
const SKIP_HOLD_SECONDS: float = 1.0
## The cues a preview passes on: the ones that only show something. Those that
## give, pay, start a quest or travel are left out, and so is any new one
## until it's added here.
const PREVIEW_CUES: Array[StringName] = [&"knife", &"shot", &"look", &"place", &"face", &"hide",
		&"show", &"home", &"go", &"walk", &"send", &"lead", &"anim", &"mood", &"gaze", &"blink",
		&"watch", &"play", &"start", &"queue", &"say", &"say_in", &"sound", &"muffle",
		&"hush", &"lightning", &"rain", &"fade", &"title", &"evening", &"stage", &"wait",
		&"sync", &"grave", &"leaping_fish", &"night", &"fog", &"beacon", &"skip_to",
		&"hum_together"]
## The cue that says how far a player's skip goes from here
## ([code]@skip_to island_wide[/code]): to that section and no further, once.
## The opening's legend has it, so skipping that leaves the film to be watched.
const SKIP_TO_CUE: StringName = &"skip_to"

## Where the words are shown. Set by the HUD; without one the conversation
## still runs (tests do this).
var box: DialogueBox = null

## The conversation under way, or &"".
var talking: StringName:
	get:
		return _tree_id if _active else &""
## Who the conversation under way is with: the crewmate it was begun with, or
## null (a cutscene, or nothing under way).
var partner: Crewmate:
	get:
		return _speaker if _active and is_instance_valid(_speaker) else null

var _runner: DialogueRunner = DialogueRunner.new()
var _active: bool = false
var _tree_id: StringName = &""
var _player: Player3D = null
## Whether it began with a player, who must still be there for it to go on.
var _expects_player: bool = false
var _speaker: Crewmate = null
var _cast: Dictionary[StringName, Node3D] = {}
var _listeners: Dictionary[CharacterModel, Node3D] = {}
var _last_voice: Node3D
## Heads the script has turned itself, which no longer follow who's speaking.
var _directed_heads: Dictionary[CharacterModel, bool] = {}
var _selected: int = 0
var _people: Catalog = Catalog.load_default()
## Whether what's under way was started with [method play].
var _cutscene: bool = false
var _skippable: bool = true
var _skipping: bool = false
# The section a fast-forward stops at (see rewind_to), or nothing: a player's
# skip runs to the end.
var _stop_skip_at: StringName = &""
# How far a player's skip goes from here (see SKIP_TO_CUE), or nothing: to the end.
var _skip_reaches: StringName = &""
# Whether the button that has just skipped is still down: it has to be let go
# before it can skip anything more.
var _skip_spent: bool = false
## Which reply a rewind gives at each real question on its way, in order, and
## how many it has given. Empty for a skip the player started.
var _skip_answers: PackedInt32Array = PackedInt32Array()
var _skip_answered: int = 0
# The story as it was when the cutscene under way began, for rewind_to.
var _flags_at_start: Dictionary = {}
var _rewinding: bool = false
var _rewound: bool = false
var _replaying: bool = false
## How long the skip button has been held, in seconds.
var _skip_held: float = 0.0
## The holds that are open, and which node asked for each (its instance id,
## so one that's been freed can be told apart safely).
var _holds: Dictionary[int, int] = {}
## The number given to the last hold. Never reused, so a hold from an
## earlier conversation can't release this one.
var _last_hold: int = 0
## What was last started and who for, so [method replay] can start it again.
var _last_tree: DialogueTree = null
var _last_section: StringName = DialogueTree.START
var _last_player: Player3D = null
var _last_speaker: Crewmate = null
## Whether what's in the box was said in passing (see [method say_aside]).
var _aside: bool = false
## What was said in passing, and who by.
var _aside_text: String = ""
var _aside_speaker: StringName = &""
var _last_was_cutscene: bool = false
# The last film, for jumping about in it: a previewed talk leaves it be.
var _film: DialogueTree = null
var _film_player: Player3D = null
var _film_speaker: Crewmate = null
## The cues the last preview held back, as written.
var skipped_cues: PackedStringArray = PackedStringArray()
# The flags a preview reads and writes; null when the talk is for real.
var _preview: DialogueState = null
var _preview_gift: bool = false
var _dropping: bool = false
# The copy the last talk ran on, if it was a preview: kept after it ends.
var _last_preview: DialogueState = null
# The flags the last talk (not a film) began with, to show it again from.
var _talk_flags: Dictionary = {}


func _enter_tree() -> void:
	# Before anyone's _ready, so cue handlers can find it as they start.
	add_to_group(GROUP)


func _ready() -> void:
	_runner.line_shown.connect(_on_line_shown)
	_runner.choices_shown.connect(_on_choices_shown)
	_runner.cue.connect(_on_cue)
	_runner.finished.connect(_on_finished)


func _process(delta: float) -> void:
	if not _active:
		return
	# Whoever you were talking to has gone (a scene change): let go. (A
	# cutscene begun with nobody, like the one in the Grave, has no one to lose.)
	if _expects_player and not is_instance_valid(_player):
		_runner.stop()
		return
	# A handler that's gone can't release its hold: do it for them, or the
	# script would wait for ever.
	for id: int in _holds.keys():
		var holder: Node = null
		if is_instance_id_valid(_holds[id]):
			holder = instance_from_id(_holds[id]) as Node
		if holder == null or not holder.is_inside_tree():
			release(id)
	var pressed: bool = InputMap.has_action(SKIP_ACTION) and Input.is_action_pressed(SKIP_ACTION)
	_skip_spent = _skip_spent and pressed
	if _cutscene and _skippable and not _skipping and pressed and not _skip_spent:
		_skip_held += delta
		if _skip_held >= SKIP_HOLD_SECONDS:
			_skip_spent = true
			skip()
	else:
		_skip_held = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _active or not InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		press()
	elif _runner.is_choosing():
		if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			get_viewport().set_input_as_handled()
			move_choice(-1)
		elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			get_viewport().set_input_as_handled()
			move_choice(1)


## The world's conversation, looked for from [param from], or null if the
## scene hasn't one.
static func find(from: Node) -> Conversation:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_tree().get_first_node_in_group(GROUP) as Conversation


## Starts the conversation called [param tree_id] (a file in
## [code]data/dialogue[/code]) for [param player], with [param speaker]
## turning to face them, at [param from_section]. Returns whether it started: not
## if one's already under way or there's no such conversation or section.
func begin(tree_id: StringName, player: Player3D, speaker: Crewmate = null,
		from_section: StringName = DialogueTree.START) -> bool:
	if _active:
		return false
	return begin_tree(DialogueLibrary.find(tree_id), player, speaker, from_section)


## Starts [param tree], a conversation already read (see [method begin]).
func begin_tree(tree: DialogueTree, player: Player3D, speaker: Crewmate = null,
		from_section: StringName = DialogueTree.START) -> bool:
	return _start(tree, player, speaker, from_section, false)


## Plays the cutscene called [param tree_id] (a file in
## [code]data/dialogue[/code]) for [param player], from [param from_section].
## Returns whether it started.
func play(tree_id: StringName, player: Player3D,
		from_section: StringName = DialogueTree.START, skippable: bool = true) -> bool:
	if _active:
		return false
	return _start(DialogueLibrary.find(tree_id), player, null, from_section, true, null, skippable)


## Plays [param tree], a cutscene already read (see [method play]).
func play_tree(tree: DialogueTree, player: Player3D,
		from_section: StringName = DialogueTree.START) -> bool:
	return _start(tree, player, null, from_section, true)


## Whether a conversation is under way.
func is_active() -> bool:
	return _active


## Whether there are words on screen: a line, the replies, or something said
## in passing. (Without a box, as in tests: a line or choice is being waited on.)
func is_showing_words() -> bool:
	if box != null:
		return box.visible
	return _active and not _runner.is_held()


## Whether what's under way is a cutscene (started with [method play]).
func is_cutscene() -> bool:
	return _active and _cutscene


## Whether a cutscene is being skipped: cues should happen at once.
func is_skipping() -> bool:
	return _active and _skipping


## A skip button held down already doesn't skip what plays next: it has to be let go of
## first.
func spend_skip() -> void:
	_skip_spent = InputMap.has_action(SKIP_ACTION) and Input.is_action_pressed(SKIP_ACTION)
	_skip_held = 0.0


## Whether holding the skip button now would skip a cutscene.
func can_skip() -> bool:
	return is_cutscene() and _skippable and not _skipping and not _runner.is_choosing()


## How far the skip button is towards skipping, from 0 to 1.
func skip_progress() -> float:
	return clampf(_skip_held / SKIP_HOLD_SECONDS, 0.0, 1.0)


## The section of the script being read now, or &"" when nothing's under way.
func section() -> StringName:
	return _runner.section()


## Where the script has got to, for pointing at a mistake in it:
## "intro.dlg, line 12".
func where() -> String:
	return "%s%s, line %d" % [_tree_id, DialogueLibrary.ENDING, _runner.line_number()]


## The line of the script file showing: the line being said, the choice the
## cursor is on, or the cue the script is waiting at. 0 when nothing's under way.
func line_number() -> int:
	if not _active:
		return 0
	if _runner.line != null:
		return _runner.line.line_number
	if _runner.is_choosing():
		return _runner.choices[_selected].line_number
	return _runner.line_number()


## The words on screen: the line being said, the choice the cursor is on, or
## something said in passing. "" when there are none (a cue is working).
func shown_text() -> String:
	return Game.with_name(written_text())


## [method shown_text] as the script file has it, with [code]{name}[/code] not
## filled in: for finding the line in the file again.
func written_text() -> String:
	if not _active:
		return ""
	if _aside:
		return _aside_text
	if _runner.line != null:
		return _runner.line.text
	if _runner.is_choosing():
		return _runner.choices[_selected].text
	return ""


## Who says [method shown_text]: a [Person]'s id, or &"" for a narrator or
## when nothing is said.
func shown_speaker() -> StringName:
	if not _active:
		return &""
	if _aside:
		return _aside_speaker
	if _runner.line != null:
		return _runner.line.speaker
	if _runner.is_choosing():
		return DialogueStep.HERO
	return &""


## Whether the words are still appearing a letter at a time. A press then
## shows the rest of the line instead of moving on from it.
func is_typing() -> bool:
	return _active and box != null and box.is_typing()


## How many replies are up, waiting to be picked: 0 when none are, 1 for a
## reply that is made for you rather than chosen, more for a real question.
func choices_waiting() -> int:
	if not _active or not _runner.is_choosing():
		return 0
	return _runner.choices.size()


## Whether the script is waiting for the player to press something: to read
## on from a line, or to pick a choice. A cue that holds it for a press
## ([code]@wait_for[/code]) isn't counted here.
func is_waiting_for_player() -> bool:
	if not _active or _runner.is_held():
		return false
	return _runner.line != null or _runner.is_choosing()


## Makes the script wait for [param by], a node acting on a cue, until it
## calls [method release] with the number this returns. Returns -1, holding
## nothing, if nothing's under way or a cutscene is being skipped (so
## there's nothing to wait for and the cue should happen at once).
func hold(by: Node) -> int:
	if not _active or _skipping:
		return -1
	# Whatever was last said has been read: the box steps aside for the
	# scene. (Something said in passing stays: it goes when its time is up.)
	if box != null and not _aside:
		box.close()
	_last_hold += 1
	_holds[_last_hold] = by.get_instance_id()
	_runner.hold()
	return _last_hold


## Lets go of the hold numbered [param id]. The script carries on once
## every hold is released. A hold that's already gone (the conversation
## ended, or was skipped) is ignored.
func release(id: int) -> void:
	if _holds.erase(id):
		_runner.release()


## Whether the hold numbered [param id] is still open: false once it's
## released, skipped past, or the conversation has ended.
func is_holding(id: int) -> bool:
	return _holds.has(id)


## Shows [param tree] from [param from] without it counting: the script reads
## and writes [param state] (a [method DialogueState.copy]), only the cues in
## [constant PREVIEW_CUES] are passed on, and it ends with [signal set_aside],
## never [signal ended]. Takes over from another preview; returns false while a
## film or a real talk is under way.
func preview(tree: DialogueTree, player: Player3D, speaker: Crewmate, from: StringName,
		state: DialogueState) -> bool:
	if _active and _preview == null:
		return false
	drop()
	return _start(tree, player, speaker, from, false, state)


## Show a named item already earned in a standalone voyage. Unnamed chest cues,
## rewards and campaign history remain disabled, just as in an ordinary preview.
func preview_gift(tree: DialogueTree, player: Player3D, from: StringName) -> bool:
	if _active:
		return false
	_preview_gift = true
	if _start(tree, player, null, from, false, DialogueState.new(), false):
		return true
	_preview_gift = false
	return false


## Whether what's under way is a preview (see [method preview]).
func is_preview() -> bool:
	return _preview != null


## Whether the last talk to start was a preview, over or not.
func was_preview() -> bool:
	return _last_preview != null


## The last talk or film to start, or "" before any has.
func last_talk() -> StringName:
	return _last_tree.id if _last_tree != null else &""


## The flags the last preview has set differently from how it found them:
## what the talk would have done had it counted.
func preview_sets() -> Dictionary:
	var sets: Dictionary = {}
	if _last_preview == null:
		return sets
	var now: Dictionary = _last_preview.to_dict()
	for name: String in now:
		if now[name] != _talk_flags.get(name, 0):
			sets[name] = now[name]
	for name: String in _talk_flags:
		if not now.has(name):
			sets[name] = 0
	return sets


## Ends what's under way without it counting as heard (see [signal set_aside]).
func drop() -> void:
	_dropping = true
	_runner.stop()
	_dropping = false


## Whether the script is waiting for something to finish before going on.
func is_held() -> bool:
	return _active and _runner.is_held()


## The replies on offer, or none while a line is up.
func choice_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	if _active and _runner.is_choosing():
		for choice: DialogueStep in _runner.choices:
			texts.append(Game.with_name(choice.text))
	return texts


## What the Interact button does while talking: shows the rest of a line
## that's still typing, picks the choice the cursor is on, or moves on.
func press() -> void:
	if not _active:
		return
	if _runner.is_held():
		pressed_while_held.emit()
	elif box != null and box.is_typing():
		box.finish_typing()
	elif _runner.is_choosing():
		choice_made.emit()
		_runner.choose(_selected)
	else:
		advanced.emit()
		_runner.advance()


## Moves the cursor [param step] choices down (or up, if negative), wrapping
## round at either end.
func move_choice(step: int) -> void:
	if not _runner.is_choosing():
		return
	_selected = posmod(_selected + step, _runner.choices.size())
	if box != null:
		box.select(_selected)
	choice_moved.emit()


## Which choice the cursor is on, from 0.
func selected_choice() -> int:
	return _selected


## Ends the conversation now, wherever it had got to.
func stop() -> void:
	_runner.stop()


## Has [param speaker_id] (a [Person]'s id) say [param text] in passing: it
## shows in the dialogue box like any line, but the script doesn't wait for
## it to be read and the box doesn't step aside when a cue holds the
## script. Whoever asked puts it away with [method end_aside]. See
## [SpeechCues].
func say_aside(speaker_id: StringName, text: String) -> void:
	_aside = true
	_aside_text = text
	_aside_speaker = speaker_id
	if box != null:
		box.show_line(_people.find_person(speaker_id), Game.with_player_name(text), true, false)


## The hero (the player) as a [Person], for the name on what he says, or
## null until the player has named them (see [member GameState.hero_name]).
func hero() -> Person:
	var person: Person = _people.find_person(DialogueStep.HERO)
	if person == null or Game.hero_name.is_empty():
		return null
	# A copy: the catalog's own is shared, and the name belongs to the voyage.
	var named: Person = person.duplicate() as Person
	named.display_name = Game.hero_name
	return named


## Puts away what was said in passing, if it's still up.
func end_aside() -> void:
	if not _aside:
		return
	_aside = false
	if box != null:
		box.close()


## Whether something said in passing is up.
func is_aside_up() -> bool:
	return _aside


## Skips the cutscene under way: the script runs to its end now, with every
## wait and fade made instant. It stops at a choice, if it comes to one
## (a choice with only one answer is made for you).
## Does nothing in an ordinary conversation.
func skip() -> void:
	if not _active or not _cutscene or not _skippable or _skipping or _runner.is_choosing():
		return
	# Replies belong to the rewind that was given them, and a rewind gets here
	# with its section to stop at already set. A skip of the player's own takes
	# none, even if a rewind that never arrived left some over, or it would
	# answer a question that is theirs to answer.
	if _stop_skip_at == &"":
		_skip_answers = PackedInt32Array()
		_skip_answered = 0
		_stop_skip_at = _skip_reaches
	_skipping = true
	_skip_held = 0.0
	_aside = false
	if box != null:
		box.close()
	skip_started.emit()
	_holds.clear()
	if _runner.is_held():
		_runner.release_all()
	else:
		_runner.advance()


## Whether the cutscene under way was put here by [method rewind_to], so what a
## player's skip eases back in should simply be there.
func was_rewound() -> bool:
	return _rewound


## The story flags as they were when the last cutscene began.
func flags_at_start() -> Dictionary:
	return _flags_at_start.duplicate()


## The last cutscene's script, read afresh, or null if none has played or its
## player has gone.
func last_film() -> DialogueTree:
	if _film == null or not is_instance_valid(_film_player):
		return null
	var fresh: DialogueTree = DialogueLibrary.reread(_film.id)
	return fresh if fresh != null else _film


## Puts the last cutscene at [param section] without reloading anything (#602):
## the story goes back to how it was when the film began, the script runs from
## its start with everything instant, and from the section it plays as usual.
## Returns false, changing nothing, if there's no film or no such section.
func rewind_to(section: StringName, answers: PackedInt32Array = PackedInt32Array()) -> bool:
	var tree: DialogueTree = last_film()
	if tree == null or not tree.has_section(section):
		return false
	var speaker: Crewmate = _film_speaker if is_instance_valid(_film_speaker) else null
	stop()
	var put_back: Callable = func() -> void:
		Game.dialogue.reset()
		Game.dialogue.restore(_flags_at_start)
	Game.quests.quietly(put_back)
	# Which reply to give at each real question on the way. The rewind gets to
	# its section by skipping, and a skip stops at a question, so without these
	# nothing past one can be reached.
	_skip_answers = answers
	_skip_answered = 0
	_rewinding = true
	var started_again: bool = _start(tree, _film_player, speaker, DialogueTree.START, true)
	_rewinding = false
	if started_again and _runner.section() != section:
		_stop_skip_at = section
		skip()
	return started_again


## Starts the last conversation or cutscene again from the section it had
## reached (or the one it began at, if it's over), reading its file afresh
## first. For tuning a scene while the game runs: edit the file, save,
## replay. If the edited file has mistakes they're reported and the version
## already read is played instead. Returns whether anything started.
func replay() -> bool:
	if _last_tree == null or not is_instance_valid(_last_player):
		return false
	var from: StringName = _last_section
	if _active and _runner.section() != &"":
		from = _runner.section()
	var fresh: DialogueTree = DialogueLibrary.reread(_last_tree.id)
	var tree: DialogueTree = fresh if fresh != null else _last_tree
	if not tree.has_section(from):
		from = DialogueTree.START
	var speaker: Crewmate = _last_speaker if is_instance_valid(_last_speaker) else null
	if not _last_was_cutscene:
		return _replay_talk(tree, speaker, from)
	stop()
	replaying.emit(tree.id, from)
	_replaying = true
	var started_again: bool = _start(tree, _last_player, speaker, from, true)
	_replaying = false
	return started_again


# A talk under way for real starts over, and still counts, once. One that's
# over is looked at again on a copy of the flags it began with, and nothing
# comes of it.
func _replay_talk(tree: DialogueTree, speaker: Crewmate, from: StringName) -> bool:
	var real: bool = _active and _preview == null
	var began: Dictionary = _talk_flags
	var state: DialogueState = null
	if not real:
		state = Game.dialogue.copy()
		state.restore(began)
	drop()
	replaying.emit(tree.id, from)
	_replaying = true
	var started_again: bool = _start(tree, _last_player, speaker, from, false, state)
	_replaying = false
	_talk_flags = began
	return started_again


func _start(tree: DialogueTree, player: Player3D, speaker: Crewmate, from: StringName,
		cutscene: bool, state: DialogueState = null, skippable: bool = true) -> bool:
	if _active or tree == null or not tree.has_section(from):
		return false
	_active = true
	CrashTrail.note("talk %s %s" % [tree.id, from])
	_cutscene = cutscene
	_skippable = skippable
	_skipping = false
	_skip_held = 0.0
	_holds.clear()
	_tree_id = tree.id
	_player = player
	_expects_player = player != null
	_speaker = speaker
	_last_tree = tree
	_last_section = from
	_last_player = player
	_last_speaker = speaker
	_last_was_cutscene = cutscene
	if state == null:
		_film = tree if cutscene else null
		_film_player = player
		_film_speaker = speaker
	_preview = state
	_last_preview = state
	skipped_cues.clear()
	var reads: DialogueState = state if state != null else Game.dialogue
	if not cutscene:
		_talk_flags = reads.to_dict()
	_stop_skip_at = &""
	_skip_reaches = &""
	_rewound = _rewinding
	# A replay or a rewind starts a film already under way: how it found the
	# story and the drifting scenery stands.
	if cutscene and not _rewinding and not _replaying:
		_flags_at_start = Game.dialogue.to_dict()
		get_tree().call_group(FarShip.DRIFTING, &"note_film_start")
	if is_instance_valid(player):
		player.controls_enabled = false
		if is_instance_valid(speaker):
			player.face_towards(speaker.global_position)
			speaker.face_towards(player.global_position)
	started.emit(_tree_id)
	if not cutscene and is_instance_valid(player) and is_instance_valid(speaker):
		_gather_listeners(tree, player, speaker)
	_runner.start(tree, reads, from)
	return true


func _on_line_shown(line: DialogueStep) -> void:
	_end_skip_on_arrival()
	# Skipping: nobody's reading, so go straight on.
	if _skipping:
		_runner.advance()
		return
	var speaker: Person = _people.find_person(line.speaker) if line.speaker != &"" else null
	_aside = false
	if box != null:
		box.show_line(speaker, Game.with_player_name(line.text))
	_follow_voice(line.speaker)
	line_said.emit(speaker)


# Ordinary talks borrow the head pose of nearby participants only. Films,
# directed looks and unrelated bystanders keep their own choreography.
func _gather_listeners(tree: DialogueTree, player: Player3D, partner_actor: Crewmate) -> void:
	_cast[&"player"] = player
	var roles: Array[StringName] = tree.speakers()
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var actor: Crewmate = node as Crewmate
		if actor == null or actor.person == null or not actor.is_visible_in_tree():
			continue
		if actor != partner_actor and (not roles.has(actor.person.id) \
				or actor.global_position.distance_to(player.global_position) > 6.0 \
				or absf(actor.global_position.y - player.global_position.y) > 2.0):
			continue
		_cast[actor.person.id] = actor
	for actor: Node3D in _cast.values():
		for node: Node in actor.find_children("*", "Node3D", true, false):
			var model: CharacterModel = node as CharacterModel
			if model != null and not is_instance_valid(model.watch):
				_listeners[model] = actor


func _follow_voice(id: StringName) -> void:
	var voice: Node3D = _cast[id] if _cast.has(id) else null
	if not is_instance_valid(voice) or voice == _last_voice:
		return
	for model: CharacterModel in _listeners:
		if not is_instance_valid(model) or _directed_heads.has(model):
			continue
		var target: Node3D = voice
		if _listeners[model] == voice:
			target = _last_voice if is_instance_valid(_last_voice) else _player
		if target == _listeners[model] or target == model.watch:
			continue
		model.watch = target
		model.turn_head(0.92, 0.36)
	_last_voice = voice


func _on_choices_shown(choices: Array[DialogueStep]) -> void:
	_selected = 0
	# A section that is only a choice is arrived at here, before it is answered.
	_end_skip_on_arrival()
	if _skipping and choices.size() == 1:
		# One answer isn't a choice (your silent replies on waking, #184):
		# it's made for you, and the skip goes on.
		_runner.choose(0)
		return
	# A rewind can be told which reply to give, so a preview can reach a shot
	# that lies past a real question. Only a rewind sets these: a skip the
	# player started still stops and hands the question to them.
	if _skipping and _skip_answered < _skip_answers.size():
		var answer: int = _skip_answers[_skip_answered]
		_skip_answered += 1
		if answer >= 0 and answer < choices.size():
			_runner.choose(answer)
			return
	# A choice is yours to make, even when skipping.
	if _skipping:
		_skipping = false
		skip_ended.emit()
	choices_offered.emit()
	if box == null:
		return
	var options: PackedStringArray = PackedStringArray()
	for choice: DialogueStep in choices:
		options.append(Game.with_player_name(choice.text))
	# The replies are the hero's to say: his name, or none while he has none.
	box.show_choices(options, hero())


func _on_cue(cue_name: StringName, args: PackedStringArray) -> void:
	_end_skip_on_arrival()
	if cue_name == SKIP_TO_CUE:
		_skip_reaches = StringName(args[0])
		return
	var gift: bool = _preview_gift and (cue_name == &"put_away"
			or (cue_name == &"hold_up" and not args.is_empty()))
	if _preview != null and not gift and not PREVIEW_CUES.has(cue_name):
		skipped_cues.append(("%s %s" % [cue_name, " ".join(args)]).strip_edges())
		return
	if cue_name == &"watch" and not args.is_empty():
		_leave_to_script(StringName(args[0]))
	cue.emit(cue_name, args)


# A look the script asks for stays until the talk ends (#1062).
func _leave_to_script(id: StringName) -> void:
	if not _cast.has(id):
		return
	for model: CharacterModel in _listeners:
		if _listeners[model] == _cast[id]:
			_directed_heads[model] = true


# A fast-forward to a section (see rewind_to) ends as the script gets there,
# before anything is done or said.
func _end_skip_on_arrival() -> void:
	if _runner.section() == _skip_reaches:
		_skip_reaches = &""
	if _skipping and _stop_skip_at != &"" and _runner.section() == _stop_skip_at:
		_stop_skip_at = &""
		# The replies were for the way here. Any the rewind did not need are
		# spent too: they are not the player's to be answered with later.
		_skip_answers = PackedInt32Array()
		_skip_answered = 0
		_skipping = false
		skip_ended.emit()


func _on_finished() -> void:
	if not _active:
		return
	_active = false
	for model: CharacterModel in _listeners:
		if is_instance_valid(model) \
				and (_cast.values().has(model.watch) or _directed_heads.has(model)):
			model.watch = null
			model.turn_head(0.0, 0.3)
	_listeners.clear()
	_directed_heads.clear()
	_cast.clear()
	_last_voice = null
	_holds.clear()
	var was_skipping: bool = _skipping
	_skipping = false
	_cutscene = false
	if was_skipping:
		skip_ended.emit()
	_aside = false
	if box != null:
		box.close()
	if is_instance_valid(_player):
		_player.controls_enabled = true
	if is_instance_valid(_speaker):
		_speaker.rest()
	var was_preview: bool = _preview != null
	var counts: bool = not was_preview and not _dropping
	_preview = null
	_preview_gift = false
	CrashTrail.note("talk over %s" % _tree_id)
	if counts:
		# And which parts were heard, so a quest can wait for one: talked.heron.news.
		for heard: StringName in _runner.visited_sections():
			Game.dialogue.add(StringName("talked.%s.%s" % [_tree_id, heard]))
		# So scripts can tell a first meeting from a fifth: talked.heron.
		Game.dialogue.add(StringName("talked.%s" % _tree_id))
	_player = null
	_speaker = null
	if counts:
		ended.emit(_tree_id)
	else:
		set_aside.emit(_tree_id)
