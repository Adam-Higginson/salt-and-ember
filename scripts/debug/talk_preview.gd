class_name TalkPreview
extends Node
## Shows a conversation and steps through it for the live link (#602), without
## it counting (see [method Conversation.preview]). Everything asked is
## answered once, with where the talk has got to.

var link: WorkspaceLink = null
var hub: DebugHub = null
var registry: StoryRegistry = StoryRegistry.load_default()

## How far in front of somebody a talk with them is shown from, in metres.
const BESIDE: float = 1.6

# Whether something has been asked and not yet answered.
var _asked: bool = false
# The real flags and pockets as the preview began, to say if anything moved.
var _real: Dictionary = {}


## [code]{script, section, flags}[/code] shows a talk, [code]{choose}[/code]
## takes a reply (from 1), and anything else goes on to the next line.
func handle(said: Dictionary) -> void:
	LivePreview.protect_saves()
	_asked = true
	var talk: Conversation = Conversation.find(self)
	if talk == null:
		_answer("There's no conversation to play in this scene.")
		return
	_follow(talk)
	if said.has("script"):
		_show(talk, said)
	elif said.has("choose"):
		_choose(talk, int(str(said["choose"]).to_float()))
	else:
		_next(talk)


## Replays (F8), and answers with where that got to.
func replay() -> void:
	_asked = true
	var talk: Conversation = Conversation.find(self)
	if talk != null:
		_follow(talk)
	if not hub.replay_cutscene():
		_answer("Nothing to replay.")
	elif talk.is_cutscene():
		# A film may take its time to its next line.
		_answer()


func _show(talk: Conversation, said: Dictionary) -> void:
	var id: StringName = StringName(str(said["script"]))
	var section: StringName = StringName(str(said.get("section", DialogueTree.START)))
	var tree: DialogueTree = DialogueLibrary.reread(id)
	if tree == null:
		_answer("There's no conversation called '%s'." % id)
		return
	if not tree.has_section(section):
		_answer("'%s' has no section '%s'." % [id, section])
		return
	var state: DialogueState = Game.dialogue.copy()
	var flags: Variant = said.get("flags", {})
	if flags is Dictionary:
		var wanted: Dictionary = flags
		for name: Variant in wanted:
			var flag: StringName = StringName(str(name))
			var problem: String = registry.flag_problem(flag)
			if not problem.is_empty():
				_answer(problem)
				return
			state.set_flag(flag, int(str(wanted[name]).to_float()))
	if talk.is_active() and not talk.is_preview():
		_answer("A film or a talk is under way: finish it, or replay it.")
		return
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	var speaker: Crewmate = _speaker_of(id)
	_stand_beside(player, speaker)
	talk.preview(tree, player, speaker, section, state)


func _choose(talk: Conversation, number: int) -> void:
	var replies: int = talk.choice_texts().size()
	if replies == 0:
		_answer("There's nothing to choose here.")
	elif number < 1 or number > replies:
		_answer("Choose 1 to %d." % replies)
	else:
		_finish_typing(talk)
		talk.move_choice(number - 1 - talk.selected_choice())
		talk.press()


func _next(talk: Conversation) -> void:
	if not talk.is_active():
		_answer("No talk is under way.")
	elif not talk.choice_texts().is_empty():
		_answer("There's a reply to choose: send choose.")
	elif talk.is_held():
		_answer("Still playing: try again in a moment.")
	else:
		_finish_typing(talk)
		talk.press()


# Who in the scene would be saying it, to face.
func _speaker_of(id: StringName) -> Crewmate:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null
	for node: Node in scene.find_children("*", "Crewmate", true, false):
		var mate: Crewmate = node as Crewmate
		if mate.talk == id:
			return mate
	return null


func _story() -> Dictionary:
	var story: Dictionary = Game.dialogue.to_dict()
	story["pockets"] = Game.pockets.to_dict()
	return story


# The names of what has changed for real since the preview began: standing the
# player somewhere can set off whatever is waiting there.
func _moved() -> Array:
	var now: Dictionary = _story()
	var moved: Array = []
	for name: String in now:
		if _real.get(name) != now[name]:
			moved.append(name)
	for name: String in _real:
		if not now.has(name):
			moved.append(name)
	return moved


# Stands the player where they'd be talking from, so the picture is the one a
# player would get, with the speaker to one side of the hero.
func _stand_beside(player: Player3D, speaker: Crewmate) -> void:
	if player == null or speaker == null or not player.visible:
		return
	var ahead: Vector3 = -speaker.global_basis.z
	ahead.y = 0.0
	var spot: Marker3D = Marker3D.new()
	get_tree().current_scene.add_child(spot)
	spot.global_position = speaker.global_position + ahead.normalized() * BESIDE
	Island.stand_at(player, spot)
	spot.queue_free()
	var towards: Vector3 = speaker.global_position - player.global_position
	player.camera_rig.look_along(towards.rotated(Vector3.UP, deg_to_rad(35.0)))


# A press while a line is still typing only finishes it.
func _finish_typing(talk: Conversation) -> void:
	if talk.box != null and talk.box.is_typing():
		talk.box.finish_typing()


func _follow(talk: Conversation) -> void:
	if talk.line_said.is_connected(_on_line):
		return
	talk.started.connect(_on_started)
	talk.line_said.connect(_on_line)
	talk.choices_offered.connect(_on_choices)
	talk.ended.connect(_on_over)
	talk.set_aside.connect(_on_over)


# Every preview is measured from its own start, a replayed talk's too.
func _on_started(_id: StringName) -> void:
	var talk: Conversation = Conversation.find(self)
	if talk != null and talk.is_preview():
		_real = _story()


func _on_line(_speaker: Person) -> void:
	_answer.call_deferred()


func _on_choices() -> void:
	_answer.call_deferred()


func _on_over(_id: StringName) -> void:
	_answer_if_over.call_deferred()


# Not when one talk has ended only for another to start.
func _answer_if_over() -> void:
	var talk: Conversation = Conversation.find(self)
	if talk == null or not talk.is_active():
		_answer()


func _answer(problem: String = "") -> void:
	if not _asked:
		return
	_asked = false
	var reply: Dictionary = {}
	var talk: Conversation = Conversation.find(self)
	if not problem.is_empty():
		reply["error"] = problem
		if link != null:
			link.report(problem)
	elif talk != null:
		var choices: PackedStringArray = talk.choice_texts()
		reply = {"script": String(talk.last_talk()), "section": String(talk.section()),
				"choices": Array(choices), "done": not talk.is_active(),
				"preview": talk.was_preview(), "sets": talk.preview_sets(),
				"skipped_cues": Array(talk.skipped_cues)}
		if choices.is_empty() and talk.is_active():
			reply["speaker"] = String(talk.shown_speaker())
			reply["text"] = talk.shown_text()
		if talk.was_preview() and not _real.is_empty():
			var moved: Array = _moved()
			if not moved.is_empty():
				reply["changed_for_real"] = moved
		var wrong: PackedStringArray = DialogueLibrary.mistakes(talk.last_talk())
		if not wrong.is_empty():
			reply["errors"] = Array(wrong)
	if link != null:
		link.send.call(LinkMessages.TALK, [reply])
