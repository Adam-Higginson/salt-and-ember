class_name AudioService
extends Node
## The game's music and one-off sounds: the autoload [code]Audio[/code]. It
## outlives scene changes, so music carries on into whatever comes next.
##
## It listens to every [Conversation] for two cues, so no scene needs a node
## for them:
## [br]- [code]@music sunset_sit 2.0[/code], [code]@music crossfade storm 3.0[/code]
## and [code]@music stop 2.0[/code] (tracks in [constant AudioLibrary.MUSIC_FOLDER]);
## [br]- [code]@sound bell[/code], when the scene has no [SoundCues] sound of that
## name: it plays the one in [constant AudioLibrary.SOUND_FOLDER].
##
## Restarting and replaying leave sensible music. When the story starts over
## (a beat, F7, a new game) the music goes out, and the scene's own cues bring
## in what they want. Carrying on a saved voyage leaves it playing, so what the
## title asked for carries into the day. Replaying a conversation puts back the
## music that was on when that part last began. Asking for what's already on
## never starts it again.

## Emitted when what's playing changes: music starts, stops or finishes
## fading, or a one-off sound plays.
signal changed
## Emitted when a one-off sound is asked for.
signal sound_played(id: StringName)

## Seconds the music takes to go when the story starts over.
const RESTART_FADE: float = 0.5
## Seconds the music takes to change back when a conversation is replayed.
const REPLAY_FADE: float = 0.3
## The most one-off sounds at once; the oldest goes to make room.
const MOST_SOUNDS: int = 8

## The score. Ask the service rather than this, so tracks are found by id.
var music: MusicPlayer = null

var _sounds: Array[AudioStreamPlayer] = []
## The section of the conversation under way that was last seen.
var _section_seen: StringName = &""
## The music asked for as each section of each conversation began.
var _music_at: Dictionary[String, StringName] = {}


# Listening for conversations starts here, not in _ready: a scene the game starts
# on (F6, or the main scene) enters the tree before any autoload is ready.
func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


func _ready() -> void:
	# The music goes on while the debug tools hold the game still.
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = MusicPlayer.new()
	music.name = "Music"
	add_child(music)
	music.changed.connect(func() -> void: changed.emit())
	Game.dialogue.cleared.connect(_on_story_cleared)


func _physics_process(_delta: float) -> void:
	var conversation: Conversation = \
			get_tree().get_first_node_in_group(Conversation.GROUP) as Conversation
	music.set_ducked(conversation != null and conversation.is_showing_words())


## Plays the track called [param id], coming up over [param fade] seconds.
## Returns false, changing nothing, if there's no such track.
func play_music(id: StringName, fade: float = MusicPlayer.DEFAULT_FADE) -> bool:
	var track: MusicTrack = AudioLibrary.music(id)
	if track == null:
		return false
	music.play(id, track, fade)
	return true


## Crossfades to the track called [param id] over [param seconds]. Returns
## false, changing nothing, if there's no such track.
func crossfade_music(id: StringName,
		seconds: float = MusicPlayer.DEFAULT_CROSSFADE) -> bool:
	var track: MusicTrack = AudioLibrary.music(id)
	if track == null:
		return false
	music.crossfade(id, track, seconds)
	return true


## Fades the music out over [param fade] seconds.
func stop_music(fade: float = MusicPlayer.DEFAULT_STOP) -> void:
	music.stop(fade)


## Plays the sound called [param id] from the library, whatever the scene.
## Returns false if there's no such sound. One whose recording isn't on this
## machine is silent.
func play_sound(id: StringName) -> bool:
	var clip: SoundClip = AudioLibrary.sound(id)
	if clip == null:
		return false
	var stream: AudioStream = clip.load_stream()
	if stream != null:
		while _sounds.size() >= MOST_SOUNDS:
			_end_sound(_sounds[0])
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		# Unlike the music, a sound holds while the game is paused.
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
		player.stream = stream
		player.volume_db = clip.volume_db
		player.pitch_scale = clip.pitch_scale
		player.bus = clip.bus if AudioServer.get_bus_index(clip.bus) >= 0 else &"Master"
		player.set_meta(&"sound", id)
		_sounds.append(player)
		add_child(player)
		player.finished.connect(_end_sound.bind(player))
		player.play()
	sound_played.emit(id)
	changed.emit()
	return true


## The names of the library sounds still playing.
func sounds_playing() -> Array[String]:
	var names: Array[String] = []
	for player: AudioStreamPlayer in _sounds:
		names.append(str(player.get_meta(&"sound")))
	return names


## What's playing, as plain data for the live link:
## [code]{"music": {...}, "sounds": [...]}[/code] (see
## [method MusicPlayer.now_playing]; music is {} when there's none).
func now_playing() -> Dictionary:
	return {"music": music.now_playing(), "sounds": sounds_playing()}


## Holds the score where it is for as long as the tree is paused (a cutscene's
## shots are timed to it), or lets it play on through a pause again.
func hold_music(held: bool) -> void:
	music.process_mode = Node.PROCESS_MODE_PAUSABLE if held else Node.PROCESS_MODE_INHERIT


## Quietens everything, over [param fade] seconds for the music, and forgets
## what was on when each section began.
func reset(fade: float = 0.0) -> void:
	_section_seen = &""
	_music_at.clear()
	for player: AudioStreamPlayer in _sounds.duplicate():
		_end_sound(player)
	music.stop(fade)


func _end_sound(player: AudioStreamPlayer) -> void:
	if not _sounds.has(player):
		return
	_sounds.erase(player)
	player.stop()
	player.queue_free()
	changed.emit()


# The story started over: the moment has jumped, and the scene that follows
# says what it wants to hear. A saved voyage coming back isn't this: the
# Opening loads it after the title cutscene, whose music has to carry on.
func _on_story_cleared() -> void:
	reset(RESTART_FADE)


func _on_node_added(node: Node) -> void:
	var conversation: Conversation = node as Conversation
	if conversation == null or conversation.has_meta(&"audio_listening"):
		return
	conversation.set_meta(&"audio_listening", true)
	# Connected as it enters the tree, so ahead of the scene's cue handlers.
	conversation.cue.connect(_on_cue.bind(conversation))
	conversation.line_said.connect(_on_line_said.bind(conversation))
	conversation.choices_offered.connect(_note_section.bind(conversation))
	conversation.started.connect(_on_started)
	conversation.replaying.connect(_on_replaying)


func _on_cue(cue: StringName, args: PackedStringArray, conversation: Conversation) -> void:
	_note_section(conversation)
	if args.is_empty():
		return
	if cue == &"music":
		_music_cue(args, conversation)
	elif cue == &"sound":
		_sound_cue(args[0], conversation)


# A skipped cutscene still ends with the music it asked for, at once.
func _music_cue(args: PackedStringArray, conversation: Conversation) -> void:
	var at_once: bool = conversation.is_skipping()
	if args[0] == "stop":
		stop_music(0.0 if at_once else _seconds(args, 1, MusicPlayer.DEFAULT_STOP))
		return
	var crossing: bool = args[0] == "crossfade" and args.size() > 1
	var id: StringName = StringName(args[1] if crossing else args[0])
	var seconds: float = _seconds(args, 2 if crossing else 1,
			MusicPlayer.DEFAULT_CROSSFADE if crossing else MusicPlayer.DEFAULT_FADE)
	if at_once:
		seconds = 0.0
	var found: bool = crossfade_music(id, seconds) if crossing else play_music(id, seconds)
	if not found:
		push_warning("%s: no music track called '%s' in %s"
				% [conversation.where(), id, AudioLibrary.MUSIC_FOLDER])


# The scene's own sound wins: the library only plays what it hasn't got.
func _sound_cue(id: String, conversation: Conversation) -> void:
	if conversation.is_skipping():
		return
	var has_a_node: bool = false
	for node: Node in get_tree().get_nodes_in_group(SoundCues.GROUP):
		var cues: SoundCues = node as SoundCues
		if cues.find_sound(id) != null:
			return
		has_a_node = true
	# With a node in the scene, it does the complaining.
	if not play_sound(StringName(id)) and not has_a_node:
		push_warning("%s: no sound called '%s' in %s"
				% [conversation.where(), id, AudioLibrary.SOUND_FOLDER])


func _on_line_said(_speaker: Person, conversation: Conversation) -> void:
	_note_section(conversation)


func _on_started(_tree_id: StringName) -> void:
	_section_seen = &""


# Remembers what was on as this section began, before anything in it changes it.
func _note_section(conversation: Conversation) -> void:
	var section: StringName = conversation.section()
	if section == _section_seen:
		return
	_section_seen = section
	_music_at[_key(conversation.talking, section)] = music.current()


# Put back what was on when this part began, so it plays as it did then.
func _on_replaying(tree_id: StringName, section: StringName) -> void:
	var key: String = _key(tree_id, section)
	if not _music_at.has(key):
		return
	var before: StringName = _music_at[key]
	if before == &"":
		stop_music(REPLAY_FADE)
	else:
		crossfade_music(before, REPLAY_FADE)


func _key(tree_id: StringName, section: StringName) -> String:
	return "%s/%s" % [tree_id, section]


func _seconds(args: PackedStringArray, index: int, otherwise: float) -> float:
	return args[index].to_float() if args.size() > index else otherwise
