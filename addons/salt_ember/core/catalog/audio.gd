@tool
class_name SeCatalogAudio
extends SeCatalogDomain
## Music tracks (data/audio/music), the sounds [code]@sound[/code] can ask for
## (data/audio/sounds), the sound files there are to make them from, and where
## each is used.
## [codeblock]
## SeCatalogAudio.of(services.catalog).tracks()
## [/codeblock]

## Where the sound files are: the game's own, and the third-party ones.
const RECORDING_FOLDERS: PackedStringArray = [
	"res://assets/audio", "res://assets/third_party/audio",
]
## Where something that mentions a sound file might be.
const MENTION_FOLDERS: PackedStringArray = [
	"res://assets/audio", "res://data", "res://scenes", "res://scripts", "res://ui",
]
## The endings of recordings. A [code].tres[/code] that is an audio stream (a
## set of variations) counts too.
const ENDINGS: PackedStringArray = [".ogg", ".wav", ".mp3"]


## A music track or a sound the game can ask for by name.
class Entry extends RefCounted:
	var id: StringName
	var title: String
	## The data file.
	var path: String
	var recording: String
	var volume_db: float = 0.0
	var pitch_scale: float = 1.0
	var bus: StringName = &"Master"
	## Music only.
	var loop: bool = false
	var duck: bool = false
	## Whether the recording is on this machine.
	var ready: bool = false


## A recording that can be made into a track or a sound.
class SoundFile extends RefCounted:
	var path: String
	var name: String
	## The folder it's in, in words.
	var group: String
	## Kept outside the repository, in assets/third_party.
	var third_party: bool = false


## Somewhere a track, sound or file is used.
class Use extends RefCounted:
	## "conversation", "timeline", "script", "music", "sound" or "file".
	var kind: String
	var path: String
	## The conversation, location, track or file, in words.
	var place: String
	## The conversation's section, or the location's timeline.
	var section: StringName
	## The line of the file, 0 if it doesn't matter.
	var line: int = 0
	## What it does there, in words.
	var words: String


## Where it reads. Tests give their own folders.
var music_folder: String = AudioLibrary.MUSIC_FOLDER
var sound_folder: String = AudioLibrary.SOUND_FOLDER
var recording_folders: PackedStringArray = RECORDING_FOLDERS
var dialogue_folder: String = SeCatalogStory.DIALOGUE
var script_folders: PackedStringArray = ["res://scripts"]
var mention_folders: PackedStringArray = MENTION_FOLDERS
var scene_folders: PackedStringArray = ["res://scenes"]

# Reading every script and the top of every scene takes a few tenths of a
# second, so what was read is kept past [method clear] and a file is read again
# only when it changes: path -> [modified time, the text worth searching].
var _texts: Dictionary[String, Array] = {}


static func of(catalog: SeCatalog) -> SeCatalogAudio:
	return catalog.domain(&"audio") as SeCatalogAudio


## Every music track, by title.
func tracks() -> Array[Entry]:
	var found: Array[Entry] = []
	var kept: Array = cached(&"tracks", _read_entries.bind(music_folder, true))
	found.assign(kept)
	return found


## Every library sound, by title.
func sounds() -> Array[Entry]:
	var found: Array[Entry] = []
	var kept: Array = cached(&"sounds", _read_entries.bind(sound_folder, false))
	found.assign(kept)
	return found


func track(id: StringName) -> Entry:
	return _with_id(tracks(), id)


func sound(id: StringName) -> Entry:
	return _with_id(sounds(), id)


## Every recording there is, by folder and then name.
func sound_files() -> Array[SoundFile]:
	var found: Array[SoundFile] = []
	var kept: Array = cached(&"files", _read_files)
	found.assign(kept)
	return found


## The cues, timeline keys and calls that ask for the music ([param verb]
## [constant WorkspaceAudioCues.MUSIC]) or sound called [param id].
func cue_uses(verb: StringName, id: StringName) -> Array[Use]:
	var all: Dictionary = cached(StringName("uses.%s" % verb), _read_cue_uses.bind(verb))
	var found: Array[Use] = []
	var kept: Array = all.get(id, [])
	found.assign(kept)
	return found


## Everything that names the recording at [param path]: tracks, sounds, then
## scenes, resources and scripts.
func file_uses(path: String) -> Array[Use]:
	var found: Array[Use] = []
	var kept: Array = cached(StringName("file.%s" % path), _read_file_uses.bind(path))
	found.assign(kept)
	return found


## How long the recording at [param path] is, in seconds, or 0 if that isn't
## known (it isn't here, or it's a set of variations).
func length_of(path: String) -> float:
	if path.is_empty() or not ResourceLoader.exists(path):
		return 0.0
	var stream: AudioStream = load(path) as AudioStream
	return stream.get_length() if stream != null else 0.0


## The folder of [param path] in words, such as "Combat" or "Third party: ship".
func group_of(path: String) -> String:
	for folder: String in recording_folders:
		if not path.begins_with(folder + "/"):
			continue
		var within: String = path.trim_prefix(folder + "/").get_base_dir()
		if folder.begins_with(ExportList.THIRD_PARTY):
			return "Third party" if within.is_empty() else "Third party: %s" % within
		return "Game sounds" if within.is_empty() else WorkspaceNames.words(within)
	return WorkspaceNames.words(path.get_base_dir().get_file())


func _with_id(entries: Array[Entry], id: StringName) -> Entry:
	for each: Entry in entries:
		if each.id == id:
			return each
	return null


func _read_entries(folder: String, music: bool) -> Array:
	var found: Array[Entry] = []
	if not DirAccess.dir_exists_absolute(folder):
		return found
	for path: String in files_in(folder, ".tres"):
		var data: Resource = load(path)
		if data == null or data.get(&"recording") == null:
			continue
		var each: Entry = Entry.new()
		each.id = StringName(path.get_file().get_basename())
		each.path = path
		each.title = str(data.get(&"title"))
		if each.title.is_empty():
			each.title = WorkspaceNames.words(String(each.id))
		each.recording = str(data.get(&"recording"))
		each.volume_db = data.get(&"volume_db")
		each.bus = data.get(&"bus")
		if music:
			each.loop = data.get(&"loop")
			each.duck = data.get(&"duck_under_dialogue")
		else:
			each.pitch_scale = data.get(&"pitch_scale")
		each.ready = not each.recording.is_empty() and ResourceLoader.exists(each.recording)
		found.append(each)
	found.sort_custom(func(a: Entry, b: Entry) -> bool:
			return a.title.naturalnocasecmp_to(b.title) < 0)
	return found


func _read_files() -> Array:
	var found: Array[SoundFile] = []
	for folder: String in recording_folders:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		var paths: PackedStringArray = PackedStringArray()
		for ending: String in ENDINGS:
			paths.append_array(files_in(folder, ending))
		for path: String in files_in(folder, ".tres"):
			if _is_stream(path):
				paths.append(path)
		for path: String in paths:
			var each: SoundFile = SoundFile.new()
			each.path = path
			each.name = WorkspaceNames.words(path.get_file().get_basename())
			each.group = group_of(path)
			each.third_party = path.begins_with(ExportList.THIRD_PARTY)
			found.append(each)
	found.sort_custom(func(a: SoundFile, b: SoundFile) -> bool:
			if a.group != b.group:
				return a.group.naturalnocasecmp_to(b.group) < 0
			return a.name.naturalnocasecmp_to(b.name) < 0)
	return found


# Whether a resource file holds a stream, told by its first line.
func _is_stream(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	return file.get_line().contains("type=\"AudioStream")


func _read_cue_uses(verb: StringName) -> Dictionary:
	var found: Dictionary[StringName, Array] = {}
	for path: String in files_in(dialogue_folder, ".dlg"):
		# Reading a conversation costs more than looking for the verb in it.
		if not FileAccess.get_file_as_string(path).contains("@%s" % verb):
			continue
		var document: DlgDocument = DlgDocument.load_file(path)
		for line: DlgLine in document.all_lines():
			if line.kind != DlgLine.Kind.CUE or line.verb != verb:
				continue
			var id: StringName = WorkspaceAudioCues.named_in(verb, line.args)
			if id == &"":
				continue
			var use: Use = Use.new()
			use.kind = "conversation"
			use.path = path
			use.place = WorkspaceNames.words(path.get_file().get_basename())
			use.section = line.section
			use.line = line.number
			use.words = WorkspaceAudioCues.describe(verb, line.args, _title_of(verb, id))
			_add_use(found, id, use)
	_read_timeline_uses(verb, found)
	_read_script_uses(verb, found)
	return found


func location_changed(_path: String) -> void:
	# The open location's timelines are read live, so another one is read now.
	for key: StringName in _cache.keys():
		if String(key).begins_with("uses."):
			_cache.erase(key)


# The keys on [TimelineAudio] nodes: the open location's from its live tree (so
# a key just added counts before it's saved), every other scene's from its file.
func _read_timeline_uses(verb: StringName, into: Dictionary[StringName, Array]) -> void:
	var methods: Array[String] = ["play_sound"]
	if verb == WorkspaceAudioCues.MUSIC:
		methods = ["play_music", "crossfade_music"]
	var root: Node = owner().editor.edited_root()
	var open: String = root.scene_file_path if root != null else ""
	if root != null:
		_read_open_timelines(root, methods, into)
	for folder: String in scene_folders:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for path: String in files_in(folder, ".tscn"):
			# Only a scene that has the node can have its keys.
			if path == open or not _kept_text(path).contains(SceneText.TIMELINE_AUDIO_SCRIPT):
				continue
			var scene: SceneText = SceneText.parse(FileAccess.get_file_as_string(path))
			for node: SceneText.SceneNode in scene.nodes:
				for library: String in node.library_ids:
					var clips: Dictionary = scene.libraries.get(library, {})
					for clip: String in clips:
						for keyed: SceneText.MethodCall in scene.timeline_audio_calls(
								node, str(clips[clip])):
							if methods.has(keyed.method) and not keyed.first.is_empty():
								_add_timeline_use(into, StringName(keyed.first), path,
										StringName(clip))


func _read_open_timelines(root: Node, methods: Array[String],
		into: Dictionary[StringName, Array]) -> void:
	var place: String = root.scene_file_path
	if place.is_empty():
		place = String(root.name)
	for found: Node in root.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = found as AnimationPlayer
		var base: Node = player.get_node_or_null(player.root_node)
		if player.owner != root or base == null:
			continue
		for clip: StringName in player.get_animation_list():
			var animation: Animation = player.get_animation(clip)
			for track: int in animation.get_track_count():
				if animation.track_get_type(track) != Animation.TYPE_METHOD:
					continue
				var node: Node = base.get_node_or_null(animation.track_get_path(track))
				var script: Script = node.get_script() if node != null else null
				if script == null or script.resource_path != SceneText.TIMELINE_AUDIO_SCRIPT:
					continue
				for key: int in animation.track_get_key_count(track):
					var method: String = String(animation.method_track_get_name(track, key))
					var args: Array = animation.method_track_get_params(track, key)
					if methods.has(method) and not args.is_empty() and not str(args[0]).is_empty():
						_add_timeline_use(into, StringName(str(args[0])), place, clip)


# One mention per timeline, however many keys it has.
func _add_timeline_use(into: Dictionary[StringName, Array], id: StringName, scene: String,
		clip: StringName) -> void:
	for each: Use in into.get(id, []):
		if each.kind == "timeline" and each.path == scene and each.section == clip:
			return
	var use: Use = Use.new()
	use.kind = "timeline"
	use.path = scene
	use.place = WorkspaceNames.words(scene.get_file().get_basename())
	use.section = clip
	use.words = "A key on a timeline"
	_add_use(into, id, use)


func _read_script_uses(verb: StringName, into: Dictionary[StringName, Array]) -> void:
	var calls: String = "(?:play_music|crossfade_music)" \
			if verb == WorkspaceAudioCues.MUSIC else "play_sound"
	var named: RegEx = RegEx.create_from_string("\\b%s\\(\\s*&?\"([a-z0-9_]+)\"" % calls)
	for folder: String in script_folders:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for path: String in files_in(folder, ".gd"):
			var text: String = _kept_text(path)
			for match_found: RegExMatch in named.search_all(text):
				var use: Use = Use.new()
				use.kind = "script"
				use.path = path
				use.place = path.get_file()
				use.line = text.left(match_found.get_start()).count("\n") + 1
				use.words = "Asked for by the game's code"
				_add_use(into, StringName(match_found.get_string(1)), use)


func _add_use(into: Dictionary[StringName, Array], id: StringName, use: Use) -> void:
	if not into.has(id):
		into[id] = []
	into[id].append(use)


func _title_of(verb: StringName, id: StringName) -> String:
	var found: Entry = track(id) if verb == WorkspaceAudioCues.MUSIC else sound(id)
	return found.title if found != null else ""


func _read_file_uses(path: String) -> Array:
	var found: Array[Use] = []
	for kind: String in ["music", "sound"]:
		for each: Entry in (tracks() if kind == "music" else sounds()):
			if each.recording == path:
				var use: Use = Use.new()
				use.kind = kind
				use.path = each.path
				use.place = each.title
				use.words = "Music track" if kind == "music" else "Sound"
				found.append(use)
	var quoted: String = "\"%s\"" % path
	var mentions: Array = cached(&"mentions", _read_mentions)
	for pair: Array in mentions:
		var text: String = pair[1]
		if text.contains(quoted):
			var use: Use = Use.new()
			use.kind = "file"
			use.path = pair[0]
			use.place = use.path.get_file()
			use.words = "Names this file"
			found.append(use)
	return found


# Every scene, resource and script that could name a sound file, as
# [path, the part that would]. Read once for all the files asked about.
func _read_mentions() -> Array:
	var found: Array = []
	for folder: String in mention_folders:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file: String in files_in(folder, ""):
			# A track or sound is listed by its title, not as a file.
			if file.begins_with(music_folder + "/") or file.begins_with(sound_folder + "/"):
				continue
			if not file.get_extension() in ["gd", "tscn", "tres"]:
				continue
			var text: String = _kept_text(file)
			if not text.is_empty():
				found.append([file, text])
	return found


# What of a script, scene or resource file is worth searching for audio.
func _kept_text(path: String) -> String:
	var changed: int = FileAccess.get_modified_time(path)
	var kept: Array = _texts.get(path, [])
	if not kept.is_empty() and kept[0] == changed:
		return kept[1]
	var text: String = _script_naming_audio(path) if path.ends_with(".gd") else _references_in(path)
	_texts[path] = [changed, text]
	return text


# A script's text if it could name music or a sound, else "".
static func _script_naming_audio(path: String) -> String:
	var text: String = FileAccess.get_file_as_string(path)
	if text.contains("_music(") or text.contains("_sound(") or text.contains("/audio/"):
		return text
	return ""


# The top of a scene or resource file, where it names the files it uses. The
# rest can be megabytes of mesh and terrain.
static func _references_in(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var head: PackedStringArray = PackedStringArray()
	while not file.eof_reached():
		var line: String = file.get_line()
		var section: bool = line.begins_with("[")
		var heading: bool = line.begins_with("[gd_") or line.begins_with("[ext_resource")
		if section and not heading:
			break
		head.append(line)
	# Only searched for a quoted path, so the line breaks don't matter.
	return " ".join(head)
