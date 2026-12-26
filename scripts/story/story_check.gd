class_name StoryCheck
extends RefCounted
## The game's "Check For Problems": reads every dialogue file, script and
## scene as text and lists each name that doesn't lead anywhere, so a
## misspelling is found before you play.
##
## It checks, against the [StoryRegistry] and against each other:
## [br]- flags in a [code].dlg[/code] file (set, clear, or in a [code]?[/code]
## condition), in scripts (set_flag, is_set, a [code]*_FLAG[/code] constant) and
## in scene fields tagged [code]story:flag[/code] are all in the registry;
## [br]- a cutscene or section a tagged scene field names is a real file and
## section;
## [br]- every [code]@play[/code], [code]@start[/code] or [code]@queue[/code] names
## a clip, and every [code]@shot[/code], [code]@place[/code], [code]@go[/code],
## [code]@walk[/code], [code]@send[/code] and [code]@face[/code] names a shot, mark
## or someone, and every [code]@lead[/code] a route, that some scene really has;
## [br]- every [code]@music[/code] names a track in data/audio/music, and every
## [code]@sound[/code] a sound in data/audio/sounds or under a [SoundCues] node,
## and each track and sound has its recording;
## [br]- every key a Timeline puts on a [TimelineAudio] is something it does,
## naming a track or sound there is;
## [br]- every track of every animation points at a node that is in its scene;
## [br]- every action a scene's node does (an [InteractionPoint]'s) is filled in and
## names what there is, as a quest's own actions are;
## [br]- every moment in data/beats can be started: its scene, flags, what it runs,
## its quest and stage, and the spot it puts you at;
## [br]- no scene has mesh data saved into it (the public repo must hold none of
## a third-party model), unless the registry lists it as our own.
##
## Mistakes are [constant Severity.ERROR]; the tests fail on them. A flag that
## is set but never read is only a [constant Severity.WARNING].
##
## Scenes are read as text, never loaded, so the answer is the same whether or
## not the third-party art is on this machine. Marks, shots and clips are
## matched across all the scenes together, not scene by scene: that catches
## every misspelling, but not a real name that is in a different scene from the
## cutscene using it.
##
## [codeblock]
## var check: StoryCheck = StoryCheck.new()
## check.check_everything()
## print(check.report())
## [/codeblock]

enum Severity { ERROR, WARNING }

## The cues that name a clip, as the first word after them.
const CLIP_CUES: PackedStringArray = ["play", "start", "queue"]
## The cues that name a mark as the second word after them.
const MARK_CUES: PackedStringArray = ["place", "go", "walk", "send", "face"]
## The cues whose words are said, so have the player's name filled in (#867).
const NAMING_CUES: PackedStringArray = ["say", "say_in"]
## The cues that move a face (#415).
const FACE_CUES: PackedStringArray = ["mood", "gaze", "blink", "watch"]
## What [code]@walk[/code] and [code]@send[/code] may say instead of a mark.
const HOME: String = "home"
## The people whose clips [code]@anim[/code] checks: the ones whose model is a
## kid's [CharacterModel], whose clip names are in data/characters. The other
## islanders' clips come from Meshy files that aren't in the repo (or CI), so
## they aren't checked: a wrong one is a warning in the game when it plays.
const KID_ACTORS: PackedStringArray = ["player", "twin"]
const CHARACTER_FOLDER: String = "res://data/characters"
## What a script calls the player and the lantern, and the shots that give the camera back. The
## same as [ActorCues] and [ShotCues] say, written out here so this can be read
## without the game's autoloads (a test keeps them in step).
const PLAYER: String = "player"
const LANTERN: String = "lantern"
const FREE_SHOTS: PackedStringArray = ["free", "behind"]
const DIALOGUE_FOLDER: String = "res://data/dialogue"
const SCRIPT_FOLDERS: PackedStringArray = ["res://scripts", "res://ui"]
const SCENE_FOLDERS: PackedStringArray = ["res://scenes"]
const MESH_FOLDERS: PackedStringArray = ["res://scenes", "res://data", "res://assets/placeholder"]
## The saved mesh types that hold a model's vertices.
const MESH_TYPES: PackedStringArray = ["ArrayMesh", "ImporterMesh"]
## Where the moments live.
const BEAT_FOLDER: String = "res://data/beats"
## What a field is tagged with, in
## [code]@export_custom(PROPERTY_HINT_NONE, "story:flag")[/code]. After
## [code]story:[/code] come [code]flag[/code] (a flag the node sets, so not a fact),
## [code]condition[/code] (a flag or fact it only asks about), [code]cutscene[/code] (a file in
## data/dialogue), [code]section:look[/code] (a section of look.dlg) or
## [code]section@cutscene[/code] (a section of the file the field called
## [code]cutscene[/code] names) or [code]quest[/code] (a file in data/quests).
const TAG_PREFIX: String = "story:"
## Where the quests live.
const QUEST_FOLDER: String = "res://data/quests"
## A scene node with this script holds sounds of its own for [code]@sound[/code].
const SOUND_CUES_SCRIPT: String = "res://scripts/cutscene/sound_cues.gd"
## An array written as holding this script's class is a list of actions.
const ACTION_SCRIPT: String = "res://scripts/story/quest/quest_action.gd"
## The words [code]@music[/code] uses itself, so no track can be called them.
const MUSIC_WORDS: PackedStringArray = ["stop", "crossfade"]

## Everything that's wrong so far.
var problems: Array[Problem] = []
## The registry the names are checked against.
var registry: StoryRegistry
## How many dialogue files, scripts and scenes were read.
var dialogues_read: int = 0
var scripts_read: int = 0
var scenes_read: int = 0

var _marks: Dictionary[String, String] = {}
## The routes someone can lead you along: a Path3D in the group "routes".
var _routes: Dictionary[String, String] = {}
var _shots: Dictionary[String, String] = {}
var _clips: Dictionary[String, String] = {}
var _actors: Dictionary[String, bool] = {}
## The sounds the scenes' [SoundCues] nodes have.
var _scene_sounds: Dictionary[String, bool] = {}
## The clip names the kids' models can play, found the first time a script needs them.
var _kid_clips: Dictionary[String, bool] = {}
## Where each flag is set, and whether anything reads it.
var _sets: Dictionary[StringName, String] = {}
var _reads: Dictionary[StringName, bool] = {}
var _trees: Dictionary[StringName, DialogueTree] = {}
## Script path to the fields in it that name something in the story.
var _tagged: Dictionary[String, Array] = {}
var _seen: Dictionary[String, bool] = {}
## The activities the [ActivitySpot]s have, with where, and the ones schedule
## rows ask for, as [tag, place] pairs.
var _spot_tags: Dictionary[StringName, String] = {}
var _activity_uses: Array[Array] = []
## Scene path to the script on its root, kept once found.
var _root_scripts: Dictionary[String, String] = {}
## The quests in data/quests by id, read the first time they're asked for.
var _quests: Dictionary[StringName, Quest] = {}
var _quests_read: bool = false


## One thing wrong, and where.
class Problem extends RefCounted:
	var severity: Severity
	## What kind: flag, cutscene, section, clip, shot, mark, route, music, sound, track,
	## action, mesh, registry, moment, syntax or unused.
	var category: StringName
	## The file (and line or node) it's in.
	var place: String
	var message: String

	func _init(new_severity: Severity, new_category: StringName, new_place: String,
			new_message: String) -> void:
		severity = new_severity
		category = new_category
		place = new_place
		message = new_message

	## One line, as printed.
	func text() -> String:
		var label: String = "ERROR  " if severity == Severity.ERROR else "warning"
		return "%s [%s] %s: %s" % [label, category, place, message]


func _init(use: StoryRegistry = null) -> void:
	registry = use if use != null else StoryRegistry.load_default()
	for person: Person in Catalog.load_default().crew:
		_actors[String(person.id)] = true
	_actors[PLAYER] = true
	_actors[LANTERN] = true


## Reads the whole game: the registry, every scene, every script, every
## dialogue file.
func check_everything() -> void:
	check_registry()
	# Scripts first: they say which scene fields to check.
	for folder: String in SCRIPT_FOLDERS:
		for path: String in _files_under(folder, ["gd"]):
			check_script_text(path, FileAccess.get_file_as_string(path))
	for folder: String in SCENE_FOLDERS:
		for path: String in _files_under(folder, ["tscn"]):
			check_scene_text(path, FileAccess.get_file_as_string(path))
	for folder: String in MESH_FOLDERS:
		for path: String in _files_under(folder, ["tscn", "tres"]):
			check_meshes(path, FileAccess.get_file_as_string(path))
	check_audio()
	# After the scenes, which say what marks there are.
	check_quests()
	check_shops()
	check_beats()
	for id: StringName in DialogueLibrary.all_ids():
		var path: String = "%s/%s%s" % [DIALOGUE_FOLDER, id, DialogueLibrary.ENDING]
		check_dialogue_text(id, FileAccess.get_file_as_string(path))
	check_entries()
	check_usage()


## The problems of kind [param severity], one line each.
func lines(severity: Severity) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for problem: Problem in problems:
		if problem.severity == severity:
			found.append(problem.text())
	return found


## Whether a scene has a mark (a Marker3D in the group "marks") called
## [param name], as a script says it.
func has_mark(name: String) -> bool:
	return _marks.has(name)


## Whether a scene has a shot called [param name].
func has_shot(name: String) -> bool:
	return _shots.has(name)


## Whether a scene has a clip called [param name] in an AnimationPlayer in the
## group "clips".
func has_clip(name: String) -> bool:
	return _clips.has(name)


## Whether a scene's [SoundCues] node has a sound called [param name].
func has_scene_sound(name: String) -> bool:
	return _scene_sounds.has(name)


## Whether anything is wrong that should stop the game being built.
func has_errors() -> bool:
	return not lines(Severity.ERROR).is_empty()


## Every problem, errors first, with a count at the end: what a person reads.
func report() -> String:
	var out: PackedStringArray = PackedStringArray()
	out.append_array(lines(Severity.ERROR))
	out.append_array(lines(Severity.WARNING))
	out.append("Checked %d dialogue files, %d scripts and %d scenes: %d errors, %d warnings." % [
			dialogues_read, scripts_read, scenes_read, lines(Severity.ERROR).size(),
			lines(Severity.WARNING).size()])
	return "\n".join(out)


## Checks the registry file's own lines, that its flags are prefixed, and that
## the files it names are there.
func check_registry() -> void:
	for message: String in registry.errors:
		_add(Severity.ERROR, &"registry", StoryRegistry.PATH, message)
	for name: StringName in registry.flags:
		if StoryRegistry.is_family(name) or registry.has_prefix(name):
			continue
		_add(Severity.ERROR, &"registry", StoryRegistry.PATH,
				"the flag '%s' doesn't start with a prefix (%s): put the island or quest first, "
				% [name, _prefix_list()] + "like home_fish")
	for path: String in registry.own_meshes:
		if not FileAccess.file_exists(path):
			_add(Severity.ERROR, &"registry", StoryRegistry.PATH,
					"own_mesh '%s' isn't a file any more" % path)


## Checks every track in data/audio/music and sound in data/audio/sounds (see
## [method check_recording]), and that no track is called by one of
## [constant MUSIC_WORDS].
func check_audio() -> void:
	for id: StringName in AudioLibrary.music_ids():
		var path: String = "%s/%s.tres" % [AudioLibrary.MUSIC_FOLDER, id]
		var track: MusicTrack = AudioLibrary.music(id)
		if track == null:
			_add(Severity.ERROR, &"music", path, "isn't a MusicTrack")
			continue
		if MUSIC_WORDS.has(String(id)):
			_add(Severity.ERROR, &"music", path,
					"can't be called '%s': @music uses that word" % id)
		check_recording(&"music", path, track.recording)
	for id: StringName in AudioLibrary.sound_ids():
		var path: String = "%s/%s.tres" % [AudioLibrary.SOUND_FOLDER, id]
		var clip: SoundClip = AudioLibrary.sound(id)
		if clip == null:
			_add(Severity.ERROR, &"sound", path, "isn't a SoundClip")
			continue
		check_recording(&"sound", path, clip.recording)


## Checks one track's or sound's recording: it has one, written as a path (so
## a build carries it), and it's there. Third-party files, which aren't in the
## repo, needn't be on this machine.
func check_recording(category: StringName, place: String, recording: String) -> void:
	if recording.is_empty():
		_add(Severity.ERROR, category, place, "has no recording")
	elif not recording.begins_with("res://"):
		_add(Severity.ERROR, category, place, ("its recording must be a res:// path, not '%s' "
				% recording) + "(a build wouldn't carry it)")
	elif not recording.begins_with(ExportList.THIRD_PARTY) \
			and not FileAccess.file_exists(recording):
		_add(Severity.ERROR, category, place, "there's no file %s" % recording)


## Checks every quest saved in data/quests (see [method check_quest]).
func check_quests() -> void:
	for id: StringName in _all_quests():
		check_quest(_all_quests()[id], "%s/%s.tres" % [QUEST_FOLDER, id])


## Checks one quest ([method Quest.problems]: conditions, flags, targets, nudge
## lines, actions) and notes the flags it sets and asks about, so they aren't
## reported as unused.
func check_quest(quest: Quest, place: String) -> void:
	for message: String in quest.problems(registry, has_mark):
		_add(Severity.ERROR, &"quest", place, message)
	var conditions: Array[String] = [quest.starts_when]
	var actions: Array[QuestAction] = []
	actions.append_array(quest.on_complete)
	for stage: QuestStage in quest.stages:
		conditions.append(stage.done_when)
		actions.append_array(stage.on_done)
	for condition: String in conditions:
		for name: StringName in DialogueCondition.names_in(condition):
			_reads[name] = true
			_check_quest_flag(name, place)
	for action: QuestAction in actions:
		_note_action(action, place)


## Checks every shop saved in data/shops ([method Shop.problems]) and notes the
## flags each reads and sets, so they aren't reported as unused.
func check_shops() -> void:
	for shop: Shop in Shop.load_all():
		var place: String = "%s/%s.tres" % [Shop.FOLDER, shop.id]
		for message: String in shop.problems(registry):
			_add(Severity.ERROR, &"shop", place, message)
		for row: ShopStock in shop.stock:
			if row == null:
				continue
			for name: StringName in DialogueCondition.names_in(row.requires):
				_reads[name] = true
			for action: QuestAction in row.on_bought:
				if action != null:
					_note_action(action, place)


# Notes the flag an action sets, so it isn't reported as unused.
func _note_action(action: QuestAction, place: String) -> void:
	var sets_flag: SetFlagAction = action as SetFlagAction
	if sets_flag != null and sets_flag.flag != &"":
		if not _sets.has(sets_flag.flag):
			_sets[sets_flag.flag] = place
		_check_quest_flag(sets_flag.flag, place)


# Checks the lists of actions a scene's nodes hold, as a quest's own are
# checked. The scene isn't loaded: each action is made from what the file says.
func _check_scene_actions(path: String, scene: SceneText) -> void:
	for node: SceneText.SceneNode in scene.nodes:
		for field: String in node.fields:
			var value: String = node.fields[field]
			var typed: RegExMatch = SceneText.regex("typed_array",
					"^Array\\[ExtResource\\(\"([^\"]+)\"\\)\\]\\(\\[(.*)\\]\\)\\s*$").search(value)
			if typed == null or scene.scripts.get(typed.get_string(1), "") != ACTION_SCRIPT:
				continue
			# By its path, not its name: several points can share a name.
			var named: String = node.path if not node.path.is_empty() else node.name
			var place: String = "%s, node %s (%s)" % [path, named, field]
			for slot: String in typed.get_string(2).split(",", false):
				_check_action_slot(slot.strip_edges(), scene, place)


func _check_action_slot(slot: String, scene: SceneText, place: String) -> void:
	if slot == "null":
		_add(Severity.ERROR, &"action", place, "an action slot is empty")
		return
	var action: QuestAction = null
	var found: RegExMatch = SceneText.regex("slot",
			"^(SubResource|ExtResource)\\(\"([^\"]+)\"\\)$").search(slot)
	if found == null:
		return
	if found.get_string(1) == "ExtResource":
		var file: String = scene.resources.get(found.get_string(2), "")
		if ResourceLoader.exists(file):
			action = load(file) as QuestAction
	else:
		action = _action_from(scene, found.get_string(2))
	if action == null:
		_add(Severity.ERROR, &"action", place, "an action slot is empty")
		return
	_note_action(action, place)
	for message: String in action.problems(null, registry):
		_add(Severity.ERROR, &"action", place, message)


# The action written into the scene under [param id], or null if it isn't one.
func _action_from(scene: SceneText, id: String) -> QuestAction:
	var written: SceneText.Written = scene.written.get(id)
	if written == null:
		return null
	var script_path: String = scene.scripts.get(written.script_id, "")
	if not ResourceLoader.exists(script_path):
		return null
	var script: GDScript = load(script_path) as GDScript
	var made: Object = script.new()
	var action: QuestAction = made as QuestAction
	if action == null:
		return null
	for field: String in written.fields:
		if field != "script" and not field.begins_with("metadata/"):
			action.set(field, str_to_var(written.fields[field]))
	return action


## Checks every moment saved in data/beats (see [method check_beat]).
func check_beats() -> void:
	for path: String in _files_under(BEAT_FOLDER, ["tres"]):
		var preset: BeatPreset = load(path) as BeatPreset
		if preset == null:
			_add(Severity.ERROR, &"moment", path, "can't be read as a moment")
			continue
		check_beat(preset, path)


## Checks one moment: what [method BeatPreset.problems] finds, and that the spot
## it puts you at is in its scene. A moment's flags aren't counted as setting
## them: they are only the state it starts from.
func check_beat(preset: BeatPreset, place: String) -> void:
	for message: String in preset.problems(registry):
		_add(Severity.ERROR, &"moment", place, message)
	if preset.spawn == &"" or preset.scene.is_empty():
		return
	if not _scene_has_node(_scene_path(preset.scene), String(preset.spawn)):
		_add(Severity.WARNING, &"moment", place,
				"spawn: no node called '%s' is in the scene, so you start where it puts you"
				% preset.spawn)


## Checks that each entry in the registry is a section that exists in the
## dialogue files read so far.
func check_entries() -> void:
	for entry: StringName in registry.entries:
		var parts: PackedStringArray = String(entry).split(".", true, 1)
		if parts.size() < 2 or not _trees.has(StringName(parts[0])):
			_add(Severity.ERROR, &"section", StoryRegistry.PATH,
					"entry '%s': there's no dialogue file called '%s'" % [entry, parts[0]])
		elif not _trees[StringName(parts[0])].has_section(StringName(parts[1])):
			_add(Severity.ERROR, &"section", StoryRegistry.PATH,
					"entry '%s': %s.dlg has no section '~ %s'" % [entry, parts[0], parts[1]])


## Warns about flags that are set but never read, and registered flags nothing
## uses; fails on a schedule row asking for an activity no [ActivitySpot] has,
## and warns about a spot nobody asks for. Call it after everything has been read.
func check_usage() -> void:
	var asked: Dictionary[StringName, bool] = {}
	for use: Array in _activity_uses:
		asked[use[0]] = true
		if not _spot_tags.has(use[0]):
			_add(Severity.ERROR, &"activity", str(use[1]),
					"no ActivitySpot has the activity '%s'" % str(use[0]))
	for tag: StringName in _spot_tags:
		if not asked.has(tag):
			_add(Severity.WARNING, &"unused", String(_spot_tags[tag]),
					"nobody's schedule asks for the activity '%s'" % tag)
	for flag: StringName in _sets:
		if _reads.has(flag) or not registry.flags.has(flag):
			continue
		_add(Severity.WARNING, &"unused", _sets[flag],
				"'%s' is set but nothing reads it" % flag)
	for flag: StringName in registry.flags:
		if StoryRegistry.is_family(flag) or _sets.has(flag) or _reads.has(flag):
			continue
		_add(Severity.WARNING, &"unused", StoryRegistry.PATH,
				"'%s' is registered but nothing uses it" % flag)


## Checks one dialogue file's text, called [param id]: its syntax, each flag
## it sets or asks about, and each name its cues use. Read the scenes first
## (see [method check_scene_text]), or the cues' names have nothing to match.
func check_dialogue_text(id: StringName, text: String) -> void:
	dialogues_read += 1
	var tree: DialogueTree = DialogueScript.parse(text, id, DialogueLibrary.is_remarks(id))
	_trees[id] = tree
	for message: String in tree.errors:
		_add(Severity.ERROR, &"syntax", "%s.dlg" % id, message)
	for section: StringName in tree.section_guards:
		_read_condition(tree.section_guards[section], "%s.dlg, ~ %s" % [id, section])
	for step: DialogueStep in tree.steps:
		var place: String = "%s.dlg line %d" % [id, step.line_number]
		if not step.guard.is_empty():
			_read_condition(step.guard, place)
		if step.kind == DialogueStep.Kind.SET:
			_flag_set(step.flag, place)
		elif step.kind == DialogueStep.Kind.CUE:
			_check_cue(step, place)
		_check_name(step, place)


## Checks one script's text: the flags it names, and any fields tagged for the
## story (see [constant TAG_PREFIX]), with their starting values.
func check_script_text(path: String, text: String) -> void:
	scripts_read += 1
	text = _without_comments(text)
	for found: RegExMatch in SceneText.regex("writes",
			"\\b(?:dialogue|state)\\.(?:set_flag|add|clear)\\(\\s*&\"([a-z_][a-z0-9_.]*)\"") \
			.search_all(text):
		_flag_set(StringName(found.get_string(1)), path)
	# The lantern's tell(moment, &"flag") sets one as well.
	for found: RegExMatch in SceneText.regex("tells",
			"\\b_?tell\\(\\s*(?:\\w+\\s*,\\s*)?&\"[a-z_]+\"\\s*,\\s*&\"([a-z_][a-z0-9_.]*)\"") \
			.search_all(text):
		_flag_set(StringName(found.get_string(1)), path)
	for found: RegExMatch in SceneText.regex("reads",
			"\\b(?:dialogue|state)\\.(?:is_set|value)\\(\\s*&\"([a-z_][a-z0-9_.]*)\"") \
			.search_all(text):
		_flag_read(StringName(found.get_string(1)), path)
	# const SOMETHING_FLAG: StringName = &"x", or const FLAGS: Array[StringName] = [...]
	for found: RegExMatch in SceneText.regex("constants",
			"const\\s+\\w*FLAGS?\\w*\\s*:[^=\\n]*=\\s*(?:\\[[^\\]]*\\]|&\"[^\"]*\")") \
			.search_all(text):
		for quoted: RegExMatch in SceneText.regex("quoted", "&?\"([^\"]+)\"") \
				.search_all(found.get_string()):
			_flag_mention(StringName(quoted.get_string(1)), path)
	var tags: Array[Tag] = []
	for found: RegExMatch in SceneText.regex("tags", "@export_custom\\(\\s*PROPERTY_HINT_NONE\\s*,"
			+ "\\s*\"" + TAG_PREFIX + "(flag|condition|cutscene|section|id|person|activity|spot|quest)(?::(\\w+)|@(\\w+))?\"\\s*\\)"
			+ "\\s*var\\s+(\\w+)\\s*:\\s*\\w+(?:\\s*=\\s*(&?\"[^\"]*\"))?").search_all(text):
		var tag: Tag = Tag.new()
		tag.kind = found.get_string(1)
		tag.file = found.get_string(2)
		tag.sibling = found.get_string(3)
		tag.variable = found.get_string(4)
		tag.start = SceneText.unquote(found.get_string(5))
		tags.append(tag)
	if tags.is_empty():
		return
	_tagged[path] = tags
	var starts: Dictionary[String, String] = {}
	for tag: Tag in tags:
		starts[tag.variable] = tag.start
	for tag: Tag in tags:
		var sibling: String = starts.get(tag.sibling, "")
		_check_field(tag, tag.start, sibling, "%s (%s)" % [path, tag.variable])


## Checks one scene's text: the marks, shots, clips and props it has, its
## animation tracks, the tagged fields it sets and the actions its nodes do.
func check_scene_text(path: String, text: String) -> void:
	scenes_read += 1
	var scene: SceneText = SceneText.parse(text)
	var known: Dictionary[String, bool] = scene.node_paths()
	for node: SceneText.SceneNode in scene.nodes:
		var key: String = node.name.to_snake_case()
		if node.type == "Marker3D" and node.groups.has("marks"):
			_marks[key] = path
		if node.type == "Path3D" and node.groups.has("routes"):
			_routes[key] = path
		if (node.type == "Marker3D" or node.type == "Camera3D") and node.groups.has("shots"):
			_shots[key] = path
		if node.groups.has("props"):
			_actors[key] = true
	_read_scene_sounds(scene)
	for node: SceneText.SceneNode in scene.nodes:
		if node.type != "AnimationPlayer":
			continue
		for library_id: String in node.library_ids:
			var named: Dictionary = scene.libraries.get(library_id, {})
			for clip: String in named:
				if node.groups.has("clips"):
					_clips[clip] = path
				var tracks: PackedStringArray = scene.animations.get(str(named[clip]), PackedStringArray())
				if not scene.is_inherited():
					_check_tracks(path, node, tracks, known, scene)
					_check_timeline_audio(path, node,
							scene.timeline_audio_calls(node, str(named[clip])))
	_check_scene_fields(path, scene)
	_check_scene_actions(path, scene)


## Checks one scene or resource's text for a mesh saved into it. Pointing at a
## model file of its own (an .obj) is fine: the scene holds none of its data.
func check_meshes(path: String, text: String) -> void:
	if registry.own_meshes.has(path):
		return
	var held: String = SceneText.regex("model_file",
			"\\[ext_resource [^\\n]*path=\"[^\"]*\\.obj\"[^\\n]*\\]").sub(text, "", true)
	for mesh: String in MESH_TYPES:
		if held.contains("type=\"%s\"" % mesh):
			_add(Severity.ERROR, &"mesh", path,
					"has %s data saved in it. A model from third-party art must never be saved "
					% mesh + "into a scene (this repo is public). If this one is our own, "
					+ "list it in the registry: own_mesh %s" % path)
			return


# ---- flags -----------------------------------------------------------------

# A flag a script or dialogue sets.
func _flag_set(flag: StringName, place: String) -> void:
	if not _sets.has(flag):
		_sets[flag] = place
	_check_quest_flag(flag, place)
	var problem: String = registry.flag_problem(flag)
	if not problem.is_empty():
		_add(Severity.ERROR, &"flag", place, problem)


# A flag or fact something asks about.
func _flag_read(flag: StringName, place: String) -> void:
	_reads[flag] = true
	_check_quest_flag(flag, place)
	if not registry.knows_name(flag):
		_add(Severity.ERROR, &"flag", place, registry.unknown_name(flag))


# A flag named in a constant or a field: it may be set, read or both.
func _flag_mention(flag: StringName, place: String, writes: bool = false) -> void:
	if flag == &"":
		return
	if not _sets.has(flag):
		_sets[flag] = place
	if writes and not registry.flag_problem(flag).is_empty():
		_add(Severity.ERROR, &"flag", place, registry.flag_problem(flag))
		_reads[flag] = true
		return
	_flag_read(flag, place)


# A quest's progress flag (quest.<quest>.<stage>) must name a quest and a stage
# that exist, or ".started" or ".done".
func _check_quest_flag(flag: StringName, place: String) -> void:
	var parts: PackedStringArray = String(flag).split(".")
	if parts.size() != 3 or parts[0] != Quest.FLAG_FAMILY:
		return
	var quests: Dictionary[StringName, Quest] = _all_quests()
	var quest: Quest = quests.get(StringName(parts[1]))
	if quest == null:
		_add_once(Severity.ERROR, &"quest", place, "'%s': there's no quest called '%s'%s"
				% [flag, parts[1], _near(parts[1], quests.keys())])
	elif parts[2] != "started" and parts[2] != "done" \
			and quest.stage(StringName(parts[2])) == null:
		_add_once(Severity.ERROR, &"quest", place, "'%s': quest %s has no stage '%s'"
				% [flag, parts[1], parts[2]])


# Every quest in data/quests by id, read the first time.
func _all_quests() -> Dictionary[StringName, Quest]:
	if not _quests_read:
		_quests_read = true
		for quest: Quest in QuestBook.load_all():
			_quests[quest.id] = quest
	return _quests


func _read_condition(condition: String, place: String) -> void:
	for name: StringName in DialogueCondition.names_in(condition):
		_flag_read(name, place)


# ---- cues ------------------------------------------------------------------

# The player's name and buttons' names, in words that are said or shown. Only what
# is said has them filled in: a prompt or a title would show {name} as it is.
func _check_name(step: DialogueStep, place: String) -> void:
	var words: String = step.text
	if step.kind == DialogueStep.Kind.CUE:
		words = " ".join(step.args)
		if not NAMING_CUES.has(String(step.cue)) and (words.contains(PlayerName.TOKEN)
				or words.contains("{button:") or words.contains("{press:")):
			_add(Severity.ERROR, &"syntax", place,
					"@%s doesn't fill in %s or a button: only lines, replies and @say do"
					% [step.cue, PlayerName.TOKEN])
	for found: RegExMatch in RegEx.create_from_string(InputGlyphs.TOKEN_PATTERN).search_all(words):
		var action: StringName = StringName(found.get_string(1))
		if not InputGlyphs.knows(action):
			_add(Severity.ERROR, &"syntax", place,
					"%s: no input action is called '%s'" % [found.get_string(), action])
	for wrong: String in PlayerName.mistakes_in(words):
		_add(Severity.ERROR, &"syntax", place,
				"'%s' would be shown as it is: the player's name is written %s"
				% [wrong, PlayerName.TOKEN])


func _check_cue(step: DialogueStep, place: String) -> void:
	var cue: String = String(step.cue)
	if CLIP_CUES.has(cue) and not step.args.is_empty():
		if not _clips.has(step.args[0]):
			_add(Severity.ERROR, &"clip", place,
					"@%s %s: no AnimationPlayer in the group 'clips' has a clip called '%s'%s"
					% [cue, step.args[0], step.args[0], _near(step.args[0], _clips.keys())])
	elif cue == "shot" and not step.args.is_empty():
		if not FREE_SHOTS.has(step.args[0]) and not _shots.has(step.args[0]):
			_add(Severity.ERROR, &"shot", place,
					"@shot %s: no Marker3D or Camera3D in the group 'shots' is called that%s"
					% [step.args[0], _near(step.args[0], _shots.keys())])
	elif cue == "anim" and step.args.size() >= 2:
		_check_anim(step.args[0], step.args[1], place)
	elif FACE_CUES.has(cue) and not step.args.is_empty():
		_check_face(cue, step.args, place)
	elif cue == "music" and not step.args.is_empty():
		_check_music(step.args, place)
	elif cue == "sound" and not step.args.is_empty():
		_check_sound(step.args[0], place)
	elif cue == "quest" and step.args.size() == 2 and step.args[0] == "start":
		if not _all_quests().has(StringName(step.args[1])):
			_add(Severity.ERROR, &"quest", place,
					"@quest start %s: there's no quest file data/quests/%s.tres%s"
					% [step.args[1], step.args[1], _near(step.args[1], _all_quests().keys())])
	elif cue == "lead" and step.args.size() >= 2:
		if not _routes.has(step.args[1]):
			_add(Severity.ERROR, &"route", place,
					"@lead %s %s: no Path3D in the group 'routes' is called '%s'%s"
					% [step.args[0], step.args[1], step.args[1],
					_near(step.args[1], _routes.keys())])
	elif MARK_CUES.has(cue) and step.args.size() >= 2:
		var mark: String = step.args[1]
		var fine: bool = _marks.has(mark)
		if cue == "face":
			fine = fine or _actors.has(mark)
		elif cue == "walk" or cue == "send":
			fine = fine or mark == HOME
		if not fine:
			_add(Severity.ERROR, &"mark", place,
					"@%s %s %s: no Marker3D in the group 'marks' is called '%s'%s"
					% [cue, step.args[0], mark, mark, _near(mark, _marks.keys())])


# @music: the track it names exists.
func _check_music(args: PackedStringArray, place: String) -> void:
	if args[0] == "stop":
		return
	var at: int = 1 if args[0] == "crossfade" else 0
	if args.size() <= at or AudioLibrary.has_music(StringName(args[at])):
		return
	_add(Severity.ERROR, &"music", place, "@music %s: there's no track %s/%s.tres%s"
			% [" ".join(args), AudioLibrary.MUSIC_FOLDER, args[at],
			_near(args[at], AudioLibrary.music_ids())])


# @sound: some scene's SoundCues node has it, or the library does.
func _check_sound(sound_name: String, place: String) -> void:
	if _scene_sounds.has(sound_name) or AudioLibrary.has_sound(StringName(sound_name)):
		return
	var known: Array = _scene_sounds.keys()
	known.append_array(AudioLibrary.sound_ids())
	_add(Severity.ERROR, &"sound", place, ("@sound %s: no SoundCues node has a sound called that, "
			% sound_name) + "and there's no file %s/%s.tres%s"
			% [AudioLibrary.SOUND_FOLDER, sound_name, _near(sound_name, known)])


# Check the performer and any eye or head target. Only eyes accept "ahead"
# without a named target. Whether a given face has the mood is only known in
# the game (the rehearsal room's report says), so that is not checked here.
func _check_face(cue: String, args: PackedStringArray, place: String) -> void:
	var who: String = args[0]
	if not _actors.has(who):
		_add(Severity.ERROR, &"actor", place,
				"@%s %s: nobody is called '%s'%s (a crewmate's Person id or 'player')"
				% [cue, who, who, _near(who, _actors.keys())])
		return
	if who == LANTERN:
		_add(Severity.WARNING, &"face", place,
				"@%s lantern: the lantern has no face to move; his eyes are @look" % cue)
	if cue in ["gaze", "watch"] and args.size() >= 2:
		var target: String = args[1]
		if cue == "gaze" and target == FaceMoods.AHEAD:
			return
		if not _marks.has(target) and not _actors.has(target):
			var known: Array = _marks.keys()
			known.append_array(_actors.keys())
			var hint: String = " (or say '%s')" % FaceMoods.AHEAD if cue == "gaze" else ""
			_add(Severity.ERROR, &"mark", place,
					"@%s %s %s: no mark or person is called '%s'%s%s"
					% [cue, who, target, target, _near(target, known), hint])


# @anim [param who] [param clip]: who is somebody, and a kid's clip exists.
func _check_anim(who: String, clip: String, place: String) -> void:
	if not _actors.has(who):
		_add(Severity.ERROR, &"actor", place,
				"@anim %s %s: nobody is called '%s'%s (a crewmate's Person id, 'player' or "
				% [who, clip, who, _near(who, _actors.keys())] + "'lantern')")
		return
	if who == LANTERN:
		if StringName(clip) not in LanternSpirit.MOVES:
			_add(Severity.ERROR, &"anim", place, "@anim lantern %s: he can't do that%s"
					% [clip, _near(clip, Array(LanternSpirit.MOVES))])
		return
	if not KID_ACTORS.has(who):
		return
	if _kid_clips.is_empty():
		_load_kid_clips()
	if not _kid_clips.has(clip):
		_add(Severity.ERROR, &"anim", place,
				"@anim %s %s: the kids' models (data/characters) have no clip called '%s'%s"
				% [who, clip, clip, _near(clip, _kid_clips.keys())])


# Reads the names of the clips every character in data/characters can play.
func _load_kid_clips() -> void:
	for path: String in _files_under(CHARACTER_FOLDER, ["tres"]):
		var parts: CharacterParts = load(path) as CharacterParts
		if parts == null:
			continue
		for clip: StringName in parts.whole_clips:
			_kid_clips[String(clip)] = true


# ". Did you mean 'x'?" for the one of [param among] nearest [param name].
func _near(name: String, among: Array) -> String:
	var best: String = ""
	var best_score: float = 0.55
	for candidate: Variant in among:
		var score: float = name.similarity(str(candidate))
		if score > best_score:
			best_score = score
			best = str(candidate)
	return ". Did you mean '%s'?" % best if not best.is_empty() else ""


# ---- scenes ----------------------------------------------------------------

# Notes the sounds each SoundCues node in a scene holds, as @sound names them.
func _read_scene_sounds(scene: SceneText) -> void:
	var holders: Dictionary[String, bool] = {}
	for node: SceneText.SceneNode in scene.nodes:
		if scene.scripts.get(node.script_id, "") == SOUND_CUES_SCRIPT:
			holders[node.path] = true
	for node: SceneText.SceneNode in scene.nodes:
		if not node.path.is_empty() and holders.has(node.path.get_base_dir()):
			_scene_sounds[node.name.to_snake_case()] = true


# Checks that each track of one animation of [param player] leads to a node.
func _check_tracks(path: String, player: SceneText.SceneNode, tracks: PackedStringArray,
		known: Dictionary[String, bool], scene: SceneText) -> void:
	var root: String = SceneText.animation_root(player)
	for track: String in tracks:
		var node_part: String = track.get_slice(":", 0)
		if node_part.contains("%") or node_part.begins_with("/"):
			continue
		var target: String = SceneText.join_path(root, node_part)
		if target.is_empty() or known.has(target) or target.begins_with(".."):
			continue
		# Inside another scene put in here, which we can't see.
		var inside_another_scene: bool = false
		for node: SceneText.SceneNode in scene.nodes:
			if node.is_scene and target.begins_with("%s/" % node.path):
				inside_another_scene = true
		if not inside_another_scene:
			_add_once(Severity.ERROR, &"track", "%s, AnimationPlayer %s" % [path, player.name],
					"a track points at '%s', which isn't a node in this scene" % target)


# A Timeline's keys on a TimelineAudio: something it does, naming what there is.
func _check_timeline_audio(path: String, player: SceneText.SceneNode,
		calls: Array[SceneText.MethodCall]) -> void:
	var place: String = "%s, AnimationPlayer %s" % [path, player.name]
	for keyed: SceneText.MethodCall in calls:
		# Godot adds a key with its name left empty.
		if keyed.first.is_empty() and keyed.method in ["play_music", "crossfade_music",
				"play_sound"]:
			_add_once(Severity.ERROR, &"sound" if keyed.method == "play_sound" else &"music",
					place, "a %s key has no name: type it in the key's first Arg" % keyed.method)
			continue
		match keyed.method:
			"play_music", "crossfade_music":
				if not AudioLibrary.has_music(StringName(keyed.first)):
					_add_once(Severity.ERROR, &"music", place,
							"a key plays the track '%s': there's no %s/%s.tres%s" % [keyed.first,
							AudioLibrary.MUSIC_FOLDER, keyed.first,
							_near(keyed.first, AudioLibrary.music_ids())])
			"play_sound":
				if not AudioLibrary.has_sound(StringName(keyed.first)):
					_add_once(Severity.ERROR, &"sound", place,
							"a key plays the sound '%s': there's no %s/%s.tres%s" % [keyed.first,
							AudioLibrary.SOUND_FOLDER, keyed.first,
							_near(keyed.first, AudioLibrary.sound_ids())])
			"stop_music":
				pass
			_:
				_add_once(Severity.ERROR, &"music", place,
						"a key calls TimelineAudio.%s, which it doesn't have" % keyed.method)


# A moment's scene as a path: it may be written as a uid:// one.
func _scene_path(scene: String) -> String:
	return ResourceUID.ensure_path(scene) if scene.begins_with("uid://") else scene


# Whether the scene at [param path], or one put inside it, has a node called
# [param node_name]. A scene it can't read counts as having it.
func _scene_has_node(path: String, node_name: String, depth: int = 0) -> bool:
	if depth > 4 or not FileAccess.file_exists(path):
		return true
	var scene: SceneText = SceneText.parse(FileAccess.get_file_as_string(path))
	for node: SceneText.SceneNode in scene.nodes:
		if node.name == node_name:
			return true
	for node: SceneText.SceneNode in scene.nodes:
		if node.is_scene and _scene_has_node(scene.scene_file(node.scene_id), node_name, depth + 1):
			return true
	return false


# Joins [param base] and [param relative], taking out each "." and "..".
# Checks the tagged fields a scene's nodes set. A field a node leaves alone
# was checked once, with its script's own starting value.
func _check_scene_fields(path: String, scene: SceneText) -> void:
	var ids: Dictionary[String, String] = {}
	for node: SceneText.SceneNode in scene.nodes:
		var script_path: String = scene.scripts.get(node.script_id, "")
		if script_path.is_empty() and node.is_scene:
			# A scene put in here: its script is its root's.
			script_path = _root_script_of(scene.scene_file(node.scene_id))
		if script_path.is_empty() or not _tagged.has(script_path):
			continue
		var tags: Array[Tag] = []
		tags.assign(_tagged[script_path])
		for tag: Tag in tags:
			if tag.kind == "id":
				_check_id(path, node, tag, ids)
				continue
			# A field the scene leaves alone has its script's starting value. It is
			# only checked again here if the field it depends on has changed.
			var given: bool = node.fields.has(tag.variable)
			var sibling_given: bool = not tag.sibling.is_empty() and node.fields.has(tag.sibling)
			if not given and not sibling_given:
				continue
			var value: String = SceneText.unquote(node.field(tag.variable)) if given else tag.start
			var sibling: String = _start_of(tags, tag.sibling)
			if sibling_given:
				sibling = SceneText.unquote(node.field(tag.sibling))
			_check_field(tag, value, sibling,
					"%s, node %s (%s)" % [path, node.name, tag.variable])


# Checks a placed entity's id: it must have one, and no other entity in the
# scene may share it (a copy and paste), or their once-flags would be one.
# [param ids] is the ids met so far in this scene. A scene's root is the
# prefab itself, whose id stays empty.
func _check_id(path: String, node: SceneText.SceneNode, tag: Tag,
		ids: Dictionary[String, String]) -> void:
	if node.path.is_empty():
		return
	var place: String = "%s, node %s" % [path, node.name]
	var value: String = SceneText.unquote(node.field(tag.variable))
	if value.is_empty():
		_add(Severity.ERROR, &"id", place,
				"has no id: open the scene in the editor (one is made when it's dropped in)")
	elif ids.has(value):
		_add(Severity.ERROR, &"id", place,
				"the id '%s' is also on %s: clear one so it gets a new one" % [value, ids[value]])
	else:
		ids[value] = node.name


# What the script gives the field called [param variable] to begin with, or "".
func _start_of(tags: Array[Tag], variable: String) -> String:
	for tag: Tag in tags:
		if tag.variable == variable:
			return tag.start
	return ""


# The script on the root of the scene at [param scene_path], or "" if it has
# none. Follows a scene that is itself another scene with changes.
func _root_script_of(scene_path: String, depth: int = 0) -> String:
	if scene_path.is_empty() or depth > 4 or not FileAccess.file_exists(scene_path):
		return ""
	if not _root_scripts.has(scene_path):
		var scene: SceneText = SceneText.parse(FileAccess.get_file_as_string(scene_path))
		var root: SceneText.SceneNode = scene.nodes[0] if not scene.nodes.is_empty() else null
		var found: String = ""
		if root != null:
			found = scene.scripts.get(root.script_id, "")
			if found.is_empty() and root.is_scene:
				found = _root_script_of(scene.scene_file(root.scene_id), depth + 1)
		_root_scripts[scene_path] = found
	return _root_scripts[scene_path]


# Checks the value of a tagged field. [param sibling] is what the field it
# depends on holds, for story:section@cutscene.
func _check_field(tag: Tag, value: String, sibling: String, place: String) -> void:
	if value.is_empty():
		return
	match tag.kind:
		"flag":
			_flag_mention(StringName(value), place, true)
		"condition":
			var unreadable: String = DialogueCondition.error_in(value)
			if unreadable.is_empty():
				_read_condition(value, place)
			else:
				_add(Severity.ERROR, &"flag", place, unreadable)
		"quest":
			if not FileAccess.file_exists("%s/%s.tres" % [QUEST_FOLDER, value]):
				_add(Severity.ERROR, &"quest", place,
						"there's no quest data/quests/%s.tres" % value)
		"person":
			if not FileAccess.file_exists("res://data/people/%s.tres" % value):
				_add(Severity.ERROR, &"person", place,
						"there's no person data/people/%s.tres" % value)
		"spot":
			_spot_tags[StringName(value)] = place
		"activity":
			_activity_uses.append([StringName(value), place])
		"cutscene":
			if not _has_dialogue_file(value):
				_add(Severity.ERROR, &"cutscene", place,
						"there's no file data/dialogue/%s%s" % [value, DialogueLibrary.ENDING])
		"section":
			var file: String = tag.file if not tag.file.is_empty() else sibling
			if _has_dialogue_file(file) and not _tree_in_file(file).has_section(
					StringName(value)):
				_add(Severity.ERROR, &"section", place,
						"%s.dlg has no section '~ %s'" % [file, value])


func _has_dialogue_file(file: String) -> bool:
	return not file.is_empty() and FileAccess.file_exists(
			"%s/%s%s" % [DIALOGUE_FOLDER, file, DialogueLibrary.ENDING])


# The conversation in data/dialogue/[param file].dlg, read once.
func _tree_in_file(file: String) -> DialogueTree:
	var id: StringName = StringName(file)
	if not _trees.has(id):
		_trees[id] = DialogueScript.parse(FileAccess.get_file_as_string(
				"%s/%s%s" % [DIALOGUE_FOLDER, file, DialogueLibrary.ENDING]), id,
				DialogueLibrary.is_remarks(id))
	return _trees[id]


# ---- reading text ----------------------------------------------------------

func _add(severity: Severity, category: StringName, place: String, message: String) -> void:
	problems.append(Problem.new(severity, category, place, message))


# As [method _add], unless this same problem has been added already.
func _add_once(severity: Severity, category: StringName, place: String, message: String) -> void:
	var key: String = "%s|%s|%s" % [category, place, message]
	if _seen.has(key):
		return
	_seen[key] = true
	_add(severity, category, place, message)


func _prefix_list() -> String:
	var found: PackedStringArray = PackedStringArray()
	for prefix: StringName in registry.prefixes:
		found.append("%s_" % prefix)
	return ", ".join(found)


# [param text] without the lines that are only a comment, so a name in a doc
# example isn't taken for one the game uses.
func _without_comments(text: String) -> String:
	var kept: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		if not line.strip_edges().begins_with("#"):
			kept.append(line)
	return "\n".join(kept)


# Every file under [param folder] (and its folders) ending in one of
# [param endings], by path.
func _files_under(folder: String, endings: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if endings.has(file.get_extension()):
			found.append("%s/%s" % [folder, file])
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_files_under("%s/%s" % [folder, sub], endings))
	return found



## A field tagged for the story, read from its script.
class Tag extends RefCounted:
	## flag, cutscene or section.
	var kind: String = ""
	## For a section: the file it's in, or "" if it's in the file another field names.
	var file: String = ""
	## For a section: the field that names its file.
	var sibling: String = ""
	var variable: String = ""
	## What the script gives it to begin with.
	var start: String = ""
