@tool
class_name SeCatalogScript
extends SeCatalogDomain
## What a conversation can name: who can speak, what they can do, what can be
## heard, which story flags can be set, and where it plays. Shots, marks and
## moves are [SeCatalogDirect]'s.

const REGISTRY: String = "res://data/story/registry.txt"
const SOUND_CUES_SCRIPT: String = "res://scripts/cutscene/sound_cues.gd"
## How a conversation file asks for a performance, and for a speaker.
const _ANIM_LINE: String = "(?m)^\\s*@anim\\s+(\\S+)\\s+(\\S+)"
const _SPOKEN_LINE: String = "(?m)^\\s*([a-z][a-z0-9_]*):(?:\\s|$)"


## One thing that can be chosen.
class Option extends RefCounted:
	## The name a script uses.
	var id: StringName
	var title: String
	## Small print, such as where it comes from.
	var detail: String
	var group: String


static func of(catalog: SeCatalog) -> SeCatalogScript:
	return catalog.domain(&"script") as SeCatalogScript


## Everyone who can speak: those in data/people, and anyone a conversation
## already has speaking (such as the narrator).
func speakers() -> Array[Option]:
	var found: Array[Option] = []
	var kept: Array = cached(&"speakers", _read_speakers)
	found.assign(kept)
	return found


## The colour data/people gives [param id], or white.
func person_color(id: StringName) -> Color:
	var path: String = "%s/%s.tres" % [SeCatalogStory.PEOPLE, id]
	if not ResourceLoader.exists(path):
		return Color.WHITE
	var person: Resource = load(path)
	var value: Variant = person.get(&"color")
	if value is Color:
		var color: Color = value
		return color
	return Color.WHITE


## What [param who] can be asked to do. With [param location] open, everything
## their model has; otherwise what conversations already ask for (theirs
## first).
func performances(location: String, who: StringName) -> Array[Option]:
	var found: Array[Option] = []
	var listed: Dictionary[String, bool] = {}
	var figure: Node = _person_node(location, who)
	if figure != null:
		for clip: String in _clips_of(figure):
			found.append(_option(StringName(clip), WorkspaceNames.words(clip), "",
					"They can do"))
			listed[clip] = true
	var used: Dictionary = cached(&"anim_used", _read_anim_used)
	var theirs: PackedStringArray = used.get(String(who), PackedStringArray())
	var others: PackedStringArray = PackedStringArray()
	for person: String in used:
		var clips: PackedStringArray = used[person]
		if person != String(who):
			others.append_array(clips)
	for clip: String in theirs:
		if not listed.has(clip):
			found.append(_option(StringName(clip), WorkspaceNames.words(clip), "",
					"Used before"))
			listed[clip] = true
	if figure == null:
		for clip: String in others:
			if not listed.has(clip):
				found.append(_option(StringName(clip), WorkspaceNames.words(clip), "",
						"Used by others"))
				listed[clip] = true
	return found


## Whether [param who] is in the open location at [param location], so that
## [method performances] knows everything they can do.
func is_here(location: String, who: StringName) -> bool:
	return _person_node(location, who) != null


## The location's own sounds, then those in data/audio/sounds.
func sounds(location: String) -> Array[Option]:
	var found: Array[Option] = []
	var listed: Dictionary[String, bool] = {}
	for sound: String in _scene_sounds(location):
		found.append(_option(StringName(sound), WorkspaceNames.words(sound), "",
				"In this location"))
		listed[sound] = true
	for id: StringName in AudioLibrary.sound_ids():
		if listed.has(String(id)):
			continue
		var clip: SoundClip = AudioLibrary.sound(id)
		var title: String = _titled(clip, id)
		found.append(_option(id, title, "", "Sounds"))
	return found


func music() -> Array[Option]:
	var found: Array[Option] = []
	for id: StringName in AudioLibrary.music_ids():
		var track: MusicTrack = AudioLibrary.music(id)
		found.append(_option(id, _titled(track, id), "", "Music"))
	return found


## The story flags a conversation can set (data/story/registry.txt), each with
## its note.
func flags() -> Array[Option]:
	var found: Array[Option] = []
	var kept: Array = cached(&"flags", _read_flags)
	found.assign(kept)
	return found


## The moments whose start runs the conversation [param conversation].
func moments_running(conversation: StringName) -> Array[SeCatalogStory.Moment]:
	var found: Array[SeCatalogStory.Moment] = []
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(owner()).moments():
		if moment.run.get_slice(".", 0) == String(conversation):
			found.append(moment)
	return found


## Where [param conversation] plays, for its shots and marks: the open location
## [param open] if a moment there runs it, else where the first moment that
## runs it is, else [param open] if it has any shots or marks. "" if there is
## nowhere to go by.
func location_for(conversation: StringName, open: String) -> String:
	var moments: Array[SeCatalogStory.Moment] = moments_running(conversation)
	for moment: SeCatalogStory.Moment in moments:
		if moment.scene == open and not open.is_empty():
			return open
	for moment: SeCatalogStory.Moment in moments:
		if not moment.scene.is_empty() and FileAccess.file_exists(moment.scene):
			return moment.scene
	if open.is_empty():
		return ""
	var direct: SeCatalogDirect = SeCatalogDirect.of(owner())
	if direct.shots(open).is_empty() and direct.marks(open).is_empty():
		return ""
	return open


static func _option(id: StringName, title: String, detail: String, group: String) -> Option:
	var option: Option = Option.new()
	option.id = id
	option.title = title
	option.detail = detail
	option.group = group
	return option


func _titled(data: Resource, id: StringName) -> String:
	var value: Variant = data.get(&"title") if data != null else null
	var title: String = str(value) if value != null else ""
	return title if not title.is_empty() else WorkspaceNames.words(String(id))


func _read_speakers() -> Array:
	var ids: Dictionary[String, bool] = {}
	for path: String in files_in(SeCatalogStory.PEOPLE, ".tres"):
		ids[path.get_file().get_basename()] = true
	var spoken: RegEx = RegEx.create_from_string(_SPOKEN_LINE)
	for path: String in files_in(SeCatalogStory.DIALOGUE, ".dlg"):
		for found: RegExMatch in spoken.search_all(FileAccess.get_file_as_string(path)):
			ids[found.get_string(1)] = true
	var story: SeCatalogStory = SeCatalogStory.of(owner())
	var options: Array[Option] = []
	for id: String in ids:
		options.append(_option(StringName(id), story.person_name(StringName(id)), "", ""))
	options.sort_custom(func(a: Option, b: Option) -> bool:
			return a.title.naturalnocasecmp_to(b.title) < 0)
	return options


# Who -> the performances any conversation asks of them.
func _read_anim_used() -> Dictionary:
	var used: Dictionary = {}
	var anim: RegEx = RegEx.create_from_string(_ANIM_LINE)
	for path: String in files_in(SeCatalogStory.DIALOGUE, ".dlg"):
		for found: RegExMatch in anim.search_all(FileAccess.get_file_as_string(path)):
			var who: String = found.get_string(1)
			var clips: PackedStringArray = used.get(who, PackedStringArray())
			if not clips.has(found.get_string(2)):
				clips.append(found.get_string(2))
			used[who] = clips
	return used


func _read_flags() -> Array:
	var options: Array[Option] = []
	for raw: String in FileAccess.get_file_as_string(REGISTRY).split("\n"):
		var line: String = raw.strip_edges()
		if not line.begins_with("flag "):
			continue
		var parts: PackedStringArray = line.split(" ", false, 2)
		if parts.size() < 2 or parts[1].contains("*"):
			continue
		var prefix: String = parts[1].get_slice("_", 0)
		options.append(_option(StringName(parts[1]),
				WorkspaceNames.words(parts[1].trim_prefix(prefix + "_")),
				parts[2] if parts.size() > 2 else "", WorkspaceNames.words(prefix)))
	return options


# The node for [param who] in the open location, if [param location] is open.
func _person_node(location: String, who: StringName) -> Node:
	var root: Node = owner().editor.edited_root()
	if root == null or location.is_empty() or root.scene_file_path != location:
		return null
	var waiting: Array[Node] = [root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_front()
		var thing: WorkspaceThing = WorkspaceThing.from_node(node, root)
		if thing.kind == WorkspaceThing.PERSON and thing.id == String(who):
			return node
		waiting.append_array(node.get_children())
	return null


# Every animation the person's model can play. Read as properties: in the
# editor a script without @tool is a placeholder.
func _clips_of(person: Node) -> PackedStringArray:
	var files: PackedStringArray = PackedStringArray()
	var borrowed: PackedStringArray = PackedStringArray()
	var nodes: Array[Node] = [person]
	nodes.append_array(person.find_children("*", "", true, false))
	for node: Node in nodes:
		var animation_files: Variant = node.get(&"animation_files")
		if animation_files is PackedStringArray:
			var more: PackedStringArray = animation_files
			files.append_array(more)
		var model: Variant = node.get(&"model")
		if model is PackedScene:
			var scene: PackedScene = model
			files.append(scene.resource_path)
		var extra: Variant = node.get(&"borrowed")
		if extra is Dictionary:
			var clips: Dictionary = extra
			for clip: Variant in clips:
				borrowed.append(str(clip))
		var walk: Variant = node.get(&"walk_animation_from")
		if walk is String and not str(walk).is_empty():
			borrowed.append(str(node.get(&"walk_animation")))
	var found: Dictionary[String, bool] = {}
	for path: String in files:
		var inside: PackedStringArray = cached(StringName("clips:" + path), _read_clips.bind(path))
		for clip: String in inside:
			found[clip] = true
	for clip: String in borrowed:
		found[clip] = true
	var names: PackedStringArray = PackedStringArray(found.keys())
	names.sort()
	return names


# The animations a model file holds; none without its art.
static func _read_clips(path: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if not ResourceLoader.exists(path):
		return names
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return names
	var made: Node = scene.instantiate()
	for node: Node in made.find_children("*", "AnimationPlayer", true, false):
		for full: String in (node as AnimationPlayer).get_animation_list():
			var clip: String = full.get_slice("/", 1) if full.contains("/") else full
			if clip != "RESET" and not clip.to_lower().contains("tpose"):
				names.append(clip)
	made.free()
	return names


# The sounds of the location's SoundCues nodes, as @sound names them.
func _scene_sounds(location: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if location.is_empty() or not FileAccess.file_exists(location):
		return names
	var scene: SceneText = SceneText.parse(FileAccess.get_file_as_string(location))
	var holders: Dictionary[String, bool] = {}
	for node: SceneText.SceneNode in scene.nodes:
		if scene.scripts.get(node.script_id, "") == SOUND_CUES_SCRIPT:
			holders[node.path] = true
	for node: SceneText.SceneNode in scene.nodes:
		if not node.path.is_empty() and holders.has(node.path.get_base_dir()):
			names.append(node.name.to_snake_case())
	return names
