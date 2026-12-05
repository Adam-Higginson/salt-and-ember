@tool
class_name SeAudioPanel
extends VBoxContainer
## What the Audio area shows and does. [SeAudioArea] loads it the first time it
## is needed, so none of this is compiled when the editor starts.

## What is chosen in the list.
enum Kind { NONE, MUSIC, SOUND, FILE }

## The most sound files listed at once, and places a card names.
const MOST_FILES: int = 40
const MOST_USES: int = 3
## How often the listening time is shown, in seconds.
const TICK_SECONDS: float = 1.0
## The use block's mode for each Kind.
const MODES: Array[String] = ["", "music", "sound", "file"]

var services: SeServices
## What the panel asks of Godot; a test gives its own.
var hooks: SeAudioHooks = SeAudioHooks.new()
var cues: SeCueEditor = SeCueEditor.new()
var audition: SeAudition

var _kind: Kind = Kind.NONE
## The track or sound id, or the file's path.
var _chosen: String = ""
## Where a cue would go.
var _conversation: StringName = &""
var _spot: SeCueEditor.Spot = null
# The Script panel's selected line once it has been taken as that place, so a
# choice made here afterwards stands until the selection there moves.
var _followed_line: int = 0
var _show_files: bool = false
var _timeline_player: AnimationPlayer = null
var _timeline_name: StringName = &""
# What the lists show now, so an unchanged library isn't built again: it takes
# longer than everything else a scene switch asks of the area.
var _listed: int = 0
# What the open chooser is for.
var _picking: String = ""
# The cue the banner is about, and what it said.
var _shown: SeCueEditor.Added = null
var _shown_text: String = ""
# The same for the last thing put on a timeline.
var _note: SeTimelineNote = null
var _note_text: String = ""

# A change in an open document is waiting to be read.
var _documents_changed: bool = false
# Whether the shown cue is in an open conversation that hasn't been saved since,
# and the banner's words about it ("" when the banner says something else).
var _needs_saving: bool = false
var _cue_banner: String = ""

var _now: SeAudioNowPlaying
var _search: SeSearchField
var _card: SeCard
var _missing: SeNotice
var _use: SeAudioUseBlock
var _form: SeAudioForm
var _library: VBoxContainer
var _music_list: VBoxContainer
var _music_empty: SeNotice
var _sounds_list: VBoxContainer
var _sounds_empty: SeNotice
var _files_toggle: Button
var _files_list: VBoxContainer
var _files_more: Label
var _nothing_matches: SeNotice
var _picker: SePicker
var _timer: Timer


func setup(shared: SeServices) -> void:
	services = shared
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audition = SeAudition.new()
	add_child(audition)
	audition.changed.connect(_on_audition_changed)
	cues.person_name = _person_name
	cues.shared = _open_in_script
	cues.changed.connect(_on_cues_changed)
	services.documents.changed.connect(_on_documents_changed)
	services.documents.written.connect(_on_document_written)
	services.workspace.running_changed.connect(_on_running_changed)
	services.workspace.line_changed.connect(_on_line_changed)
	_build()


## Chooses a track, a sound or a file (by its path).
func choose(kind: Kind, id: String) -> void:
	_kind = kind
	_chosen = id
	_close_form()
	_fill_all()
	services.commands.refresh()


func chosen_kind() -> Kind:
	return _kind


func chosen_id() -> String:
	return _chosen


## Sets the conversation a cue would go into.
func use_conversation(id: StringName) -> void:
	_conversation = id
	_spot = null
	services.workspace.set_conversation(id)
	refresh()


## Chooses the place in the conversation a cue goes before.
func use_spot(spot: SeCueEditor.Spot) -> void:
	_spot = spot
	_fill_use()
	services.commands.refresh()


func conversation() -> StringName:
	return _conversation


func spot() -> SeCueEditor.Spot:
	return _spot


## The places a cue can go, in the chosen conversation.
func spots() -> Array[SeCueEditor.Spot]:
	var talk: SeCatalogStory.Talk = _talk()
	if talk == null:
		return [] as Array[SeCueEditor.Spot]
	return cues.spots(talk.path)


func search(text: String) -> void:
	_search.text = text
	_fill_library()


func form() -> SeAudioForm:
	return _form


## Makes what the open form describes. Returns whether it did.
func create_from_form() -> bool:
	if _form == null or not _form.visible:
		return false
	var catalog: SeCatalogAudio = SeCatalogAudio.of(services.catalog)
	var taken: Array[StringName] = []
	for each: SeCatalogAudio.Entry in (catalog.tracks() if _form.music else catalog.sounds()):
		taken.append(each.id)
	var made: SeAudioFiles.Made
	if _form.music:
		made = SeAudioFiles.make_track(catalog.music_folder, _form.title(), _form.recording,
				_form.loops(), _form.volume_db(), _form.ducks(), taken)
	else:
		made = SeAudioFiles.make_sound(catalog.sound_folder, _form.title(), _form.recording,
				_form.volume_db(), 1.0, taken)
	if not made.error.is_empty():
		_form.show_problem(made.error)
		return false
	hooks.file_added(made.path)
	var kind: Kind = Kind.MUSIC if _form.music else Kind.SOUND
	var title: String = _form.title()
	_close_form()
	services.catalog.clear()
	choose(kind, String(made.id))
	services.say("Made “%s”." % title)
	return true


func _build() -> void:
	_now = SeAudioNowPlaying.new(services.commands, services.editor, services.link, _sound_title)
	add_child(_now)
	_search = SeSearchField.new("Search music and sounds…")
	_search.text_changed.connect(func(_text: String) -> void: _fill_library())
	add_child(_search)
	_form = SeAudioForm.new(services.editor)
	_form.visible = false
	_form.recording_wanted.connect(_pick_recording)
	_form.listen_wanted.connect(_listen_form)
	_form.create_wanted.connect(func() -> void: create_from_form())
	_form.cancelled.connect(_close_form)
	add_child(_form)
	_card = SeCard.new()
	add_child(_card)
	_missing = SeNotice.new()
	add_child(_missing)
	_use = SeAudioUseBlock.new(services.commands, services.editor, {
		"add_music": SeAudioArea.ADD_MUSIC, "add_sound": SeAudioArea.ADD_SOUND,
		"stop_here": SeAudioArea.STOP_HERE, "play_here": SeAudioArea.PLAY_HERE,
		"timeline": SeAudioArea.ADD_TO_TIMELINE, "timeline_stop": SeAudioArea.STOP_ON_TIMELINE,
	})
	_use.conversation_wanted.connect(_pick_conversation)
	_use.line_wanted.connect(_pick_line)
	_use.timeline_wanted.connect(_pick_timeline)
	add_child(_use)
	_build_library()
	_picker = SePicker.new()
	_picker.picked.connect(_on_picked)
	add_child(_picker)
	_timer = Timer.new()
	_timer.wait_time = TICK_SECONDS
	_timer.timeout.connect(_fill_card)
	add_child(_timer)


func _build_library() -> void:
	_library = VBoxContainer.new()
	_library.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	add_child(_library)
	_nothing_matches = SeNotice.new()
	_library.add_child(_nothing_matches)
	_library.add_child(SeSectionHeader.new("Music", SeCommandButton.new(
			services.commands, SeAudioArea.NEW_TRACK, services.editor)))
	_music_list = _list(_library)
	_music_empty = SeNotice.new("There's no music yet.", services.editor.icon(&"Info"),
			SeCommandButton.new(services.commands, SeAudioArea.NEW_TRACK, services.editor, true))
	_library.add_child(_music_empty)
	_library.add_child(SeSectionHeader.new("Sounds", SeCommandButton.new(
			services.commands, SeAudioArea.NEW_SOUND, services.editor)))
	_sounds_list = _list(_library)
	_sounds_empty = SeNotice.new("There are no sounds yet.", services.editor.icon(&"Info"),
			SeCommandButton.new(services.commands, SeAudioArea.NEW_SOUND, services.editor, true))
	_library.add_child(_sounds_empty)
	_files_toggle = Button.new()
	_files_toggle.theme_type_variation = &"SeButton"
	_files_toggle.pressed.connect(_toggle_files)
	_library.add_child(SeSectionHeader.new("Sound files", _files_toggle))
	_files_list = _list(_library)
	_files_more = Label.new()
	_files_more.theme_type_variation = &"SeSmall"
	_files_more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_library.add_child(_files_more)


## Reads what it shows again.
func refresh() -> void:
	_forget_missing_choice()
	_sync_conversation()
	_sync_spot()
	_fill_all()


# Godot calls the base class's too.
func _notification(what: int) -> void:
	# A hidden area has no Stop button on screen, so nothing keeps playing.
	if what == NOTIFICATION_VISIBILITY_CHANGED and audition != null and not is_visible_in_tree():
		audition.stop()


func _fill_all() -> void:
	_fill_library()
	_fill_card()
	_fill_use()


func _fill_library() -> void:
	var catalog: SeCatalogAudio = SeCatalogAudio.of(services.catalog)
	var query: String = _search.text.strip_edges()
	var now: int = _library_shows(catalog, query)
	if now == _listed:
		return
	_listed = now
	var tracks: Array[SeCatalogAudio.Entry] = _matching(catalog.tracks(), query)
	var sounds: Array[SeCatalogAudio.Entry] = _matching(catalog.sounds(), query)
	_fill_entries(_music_list, tracks, Kind.MUSIC)
	_fill_entries(_sounds_list, sounds, Kind.SOUND)
	_music_empty.visible = catalog.tracks().is_empty()
	_sounds_empty.visible = catalog.sounds().is_empty()
	var files: int = _fill_files(catalog, query)
	var nothing: bool = not query.is_empty() and tracks.is_empty() and sounds.is_empty() \
			and files == 0
	_nothing_matches.visible = nothing
	if nothing:
		var clear: Button = Button.new()
		clear.text = "Clear the search"
		clear.theme_type_variation = &"SeButton"
		clear.pressed.connect(search.bind(""))
		_nothing_matches.set_content("Nothing matches “%s”." % query,
				services.editor.icon(&"Search"), clear)


# Everything the lists are built from, as one number.
func _library_shows(catalog: SeCatalogAudio, query: String) -> int:
	var parts: Array = [query, _kind, _chosen, audition.key(), _show_files]
	for each: SeCatalogAudio.Entry in catalog.tracks() + catalog.sounds():
		parts.append_array([each.path, each.title, each.loop, each.ready])
	if _show_files or not query.is_empty():
		for each: SeCatalogAudio.SoundFile in catalog.sound_files():
			parts.append(each.path)
	return hash(parts)


# Returns how many sound files match.
func _fill_files(catalog: SeCatalogAudio, query: String) -> int:
	var shown: bool = _show_files or not query.is_empty()
	_files_toggle.text = "Hide" if shown else "Show"
	_files_toggle.disabled = not query.is_empty()
	_clear(_files_list)
	_files_more.visible = false
	if not shown:
		return 0
	var started: int = SePerf.start()
	var found: Array[SeCatalogAudio.SoundFile] = []
	var words: PackedStringArray = query.to_lower().split(" ", false)
	for each: SeCatalogAudio.SoundFile in catalog.sound_files():
		var said: String = ("%s %s %s" % [each.name, each.group, each.path.get_file()]).to_lower()
		if _has_every(said, words):
			found.append(each)
	var group: String = ""
	for index: int in mini(found.size(), MOST_FILES):
		var each: SeCatalogAudio.SoundFile = found[index]
		if each.group != group:
			group = each.group
			var heading: Label = Label.new()
			heading.theme_type_variation = &"SeSmall"
			heading.text = group
			_files_list.add_child(heading)
		_add_row(_files_list, Kind.FILE, each.path, each.name, "")
	if found.size() > MOST_FILES:
		_files_more.text = "%d more. Search to narrow the list." % (found.size() - MOST_FILES)
		_files_more.visible = true
	elif found.is_empty() and query.is_empty():
		_files_more.text = "No sound files found. Put them in assets/third_party/audio."
		_files_more.visible = true
	SePerf.report("audio files list", started)
	return found.size()


func _fill_entries(list: VBoxContainer, entries: Array[SeCatalogAudio.Entry], kind: Kind) -> void:
	_clear(list)
	for each: SeCatalogAudio.Entry in entries:
		var secondary: String = "missing"
		if each.ready:
			secondary = ("loops" if each.loop else "once") if kind == Kind.MUSIC else ""
		_add_row(list, kind, String(each.id), each.title, secondary)


func _add_row(list: VBoxContainer, kind: Kind, id: String, title: String,
		secondary: String) -> void:
	var icon: StringName = &"AudioStreamPlayer" if kind != Kind.FILE else &"AudioStreamWAV"
	var row: SeListRow = SeListRow.new(title, secondary, services.editor.icon(icon))
	row.selected = _kind == kind and _chosen == id
	row.chosen.connect(choose.bind(kind, id))
	row.activated.connect(_toggle_listen.bind(kind, id))
	var playing: bool = audition.is_playing(_key(kind, id))
	row.add_action(services.editor.icon(&"Stop" if playing else &"Play"),
			"Stop" if playing else "Listen", _toggle_listen.bind(kind, id))
	list.add_child(row)


func _fill_card() -> void:
	var catalog: SeCatalogAudio = SeCatalogAudio.of(services.catalog)
	var entry: SeCatalogAudio.Entry = _entry()
	_card.visible = _kind != Kind.NONE and not _form.visible
	_missing.visible = false
	if not _card.visible:
		return
	var kicker: String = "Sound file"
	var title: String = WorkspaceNames.words(_chosen.get_file().get_basename())
	var details: PackedStringArray = PackedStringArray()
	var uses: Array[SeCatalogAudio.Use] = []
	var started: int = SePerf.start()
	if entry != null:
		kicker = "Music" if _kind == Kind.MUSIC else "Sound"
		title = entry.title
		details.append(_about(entry, catalog))
		var verb: StringName = WorkspaceAudioCues.MUSIC if _kind == Kind.MUSIC \
				else WorkspaceAudioCues.SOUND
		uses = catalog.cue_uses(verb, entry.id)
		if not entry.ready:
			_missing.set_content("Its recording isn't on this machine, so it's silent here.",
					services.editor.icon(&"StatusWarning"), SeCommandButton.new(
					services.commands, SeAudioArea.DETAILS, services.editor, true, "Choose another"))
			_missing.visible = true
	else:
		var length: float = catalog.length_of(_chosen)
		details.append("%s%s" % [catalog.group_of(_chosen),
				" · %s" % _length_words(length) if length > 0.0 else ""])
		uses = catalog.file_uses(_chosen)
	details.append(_used(uses))
	if audition.is_playing(_key(_kind, _chosen)):
		var total: float = audition.length()
		details.append("[b]Listening[/b] %s%s" % [_clock(audition.position()),
				" of %s" % _clock(total) if total > 0.0 else ""])
	SePerf.report("audio card", started)
	_card.set_content(kicker, title, "\n".join(details))
	var listening: bool = audition.is_playing(_key(_kind, _chosen))
	var primary: Button = SeCommandButton.new(services.commands,
			SeAudioArea.STOP_LISTENING if listening else SeAudioArea.LISTEN, services.editor, true,
			"Stop" if listening else "Listen")
	var others: Array[Button] = []
	if _kind == Kind.FILE:
		others.append(SeCommandButton.new(
				services.commands, SeAudioArea.TRACK_FROM_FILE, services.editor))
		others.append(SeCommandButton.new(
				services.commands, SeAudioArea.SOUND_FROM_FILE, services.editor))
	else:
		others.append(SeCommandButton.new(services.commands, SeAudioArea.DETAILS, services.editor))
	others.append(SeCommandButton.new(services.commands, SeAudioArea.SHOW_FILE, services.editor))
	_card.set_actions(primary, others)
	_card.tooltip_text = entry.path if entry != null else _chosen


func _about(entry: SeCatalogAudio.Entry, catalog: SeCatalogAudio) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if _kind == Kind.MUSIC:
		parts.append("Loops" if entry.loop else "Plays once")
	var length: float = catalog.length_of(entry.recording)
	if length > 0.0:
		parts.append(_length_words(length))
	if entry.volume_db != 0.0:
		parts.append("%s (%s dB)" % ["quieter" if entry.volume_db < 0.0 else "louder",
				String.num(entry.volume_db, 1).trim_suffix(".0")])
	if entry.duck:
		parts.append("quieter while people talk")
	return " · ".join(parts) if not parts.is_empty() else "As recorded"


func _used(uses: Array[SeCatalogAudio.Use]) -> String:
	if uses.is_empty():
		return "Not used anywhere yet."
	var said: PackedStringArray = PackedStringArray()
	for index: int in mini(uses.size(), MOST_USES):
		var use: SeCatalogAudio.Use = uses[index]
		var where: String = "[b]%s[/b]" % use.place
		if use.kind == "conversation":
			where += " (%s, line %d)" % [use.section, use.line]
		elif use.kind == "timeline":
			where += " (%s timeline)" % WorkspaceNames.words(String(use.section))
		said.append(where)
	var more: String = "" if uses.size() <= MOST_USES \
			else " and %d more" % (uses.size() - MOST_USES)
	return "Used in %s%s." % [", ".join(said), more]


func _fill_use() -> void:
	_use.visible = not _form.visible
	if not _use.visible:
		return
	var talk: SeCatalogStory.Talk = _talk()
	_use.set_target(talk.title if talk != null else "",
			_spot.label if _spot != null else "", _spot.detail if _spot != null else "")
	_use.set_mode(MODES[_kind])
	var timeline: String = ""
	var target: SeTimelineSound.Target = _timeline_target()
	if target != null:
		var name: StringName = _timeline_of(target)
		if name != &"":
			timeline = "%s ▾" % WorkspaceNames.words(String(name))
	_use.set_timeline(timeline)
	services.commands.refresh()


# What the editor looks at may have gone (a deleted track).
func _forget_missing_choice() -> void:
	var gone: bool = false
	match _kind:
		Kind.MUSIC, Kind.SOUND:
			gone = _entry() == null
		Kind.FILE:
			gone = not FileAccess.file_exists(_chosen)
	if gone:
		_kind = Kind.NONE
		_chosen = ""


# The conversation the rest of the workspace is on, else the one chosen here,
# else the one a moment in this location runs.
func _sync_conversation() -> void:
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var shared: SeCatalogStory.Talk = story.conversation(services.workspace.conversation)
	if shared != null and not shared.remarks:
		_conversation = shared.id
		return
	if story.conversation(_conversation) != null:
		return
	_conversation = &""
	for moment: SeCatalogStory.Moment in story.moments():
		if moment.run.is_empty() or services.workspace.location.is_empty() \
				or ResourceUID.ensure_path(moment.scene) != services.workspace.location:
			continue
		var id: StringName = StringName(moment.run.get_slice(".", 0))
		if story.conversation(id) != null:
			_conversation = id
			return


func _on_line_changed(line: int) -> void:
	_followed_line = 0
	if line != 0:
		_sync_spot()
		_fill_use()
		services.commands.refresh()


# The line just selected in the Script panel, if it's in this conversation.
func _newly_selected(found: Array[SeCueEditor.Spot]) -> SeCueEditor.Spot:
	var line: int = services.workspace.line
	if line == 0 or line == _followed_line or services.workspace.conversation != _conversation:
		return null
	for each: SeCueEditor.Spot in found:
		if each.id == line and each.section == services.workspace.section:
			_followed_line = line
			return each
	return null


# A line newly selected in the Script panel is the place. Else keeps the chosen
# line while the file allows, else takes the first spoken one of the current
# section, else of the conversation.
func _sync_spot() -> void:
	var found: Array[SeCueEditor.Spot] = spots()
	var selected: SeCueEditor.Spot = _newly_selected(found)
	if selected != null:
		_spot = selected
		return
	if _spot != null:
		for each: SeCueEditor.Spot in found:
			if each.id == _spot.id and each.section == _spot.section and each.raw == _spot.raw:
				_spot = each
				return
		for each: SeCueEditor.Spot in found:
			if each.raw == _spot.raw and each.section == _spot.section:
				_spot = each
				return
	_spot = found[0] if not found.is_empty() else null
	var said: SeCueEditor.Spot = null
	for each: SeCueEditor.Spot in found:
		if not each.spoken:
			continue
		if each.section == services.workspace.section:
			_spot = each
			return
		if said == null:
			said = each
	if said != null:
		_spot = said


func _talk() -> SeCatalogStory.Talk:
	return SeCatalogStory.of(services.catalog).conversation(_conversation)


func _entry() -> SeCatalogAudio.Entry:
	var catalog: SeCatalogAudio = SeCatalogAudio.of(services.catalog)
	if _kind == Kind.MUSIC:
		return catalog.track(StringName(_chosen))
	if _kind == Kind.SOUND:
		return catalog.sound(StringName(_chosen))
	return null


func _person_name(id: StringName) -> String:
	return SeCatalogStory.of(services.catalog).person_name(id)


func _sound_title(id: StringName) -> String:
	var found: SeCatalogAudio.Entry = SeCatalogAudio.of(services.catalog).sound(id)
	return found.title if found != null else WorkspaceNames.words(String(id))


func _open_in_script(path: String) -> SeDlgDocument:
	return services.documents.find(path) as SeDlgDocument


# Words typed in the Script panel arrive one change at a time: read them once.
func _on_documents_changed() -> void:
	if not _documents_changed:
		_documents_changed = true
		_read_documents.call_deferred()


func _read_documents() -> void:
	_documents_changed = false
	cues.sync_shared()
	_sync_spot()
	_fill_use()


func _on_document_written(document: SeDocument) -> void:
	# A saved conversation changes what's used where.
	services.catalog.clear()
	_fill_card()
	if _shown != null and document == _shown.shared:
		_needs_saving = false
		if not _cue_banner.is_empty():
			_show_cue()


# What the banner says of the shown cue.
func _show_cue() -> void:
	var words: String = "Taken out again."
	if _shown.applied:
		words = _shown_text
		if _needs_saving:
			words += " Not saved yet: Ctrl+S in the Script panel, or Play, saves it."
	_cue_banner = words
	_show_result(words, _shown.applied)


func can_play_here() -> bool:
	return _spot != null and not services.save_first.is_asking()


## Starts the game at the section the cue goes into, to hear it there.
func play_here() -> void:
	var talk: SeCatalogStory.Talk = _talk()
	if talk == null or _spot == null:
		services.say("Choose a conversation and a line first.", true)
		return
	var moment: SeCatalogStory.Moment = _moment_to_play()
	if moment == null:
		services.say("No moment plays %s yet, so there's nowhere to play it." % talk.title, true)
		return
	audition.stop()
	services.player.play(moment.id, "%s.%s" % [_conversation, _spot.section])


# As the Script panel chooses: a moment that runs the conversation, in the open
# location if one does, else any moment of the open location.
func _moment_to_play() -> SeCatalogStory.Moment:
	var running: Array[SeCatalogStory.Moment] = SeCatalogScript.of(services.catalog) \
			.moments_running(_conversation)
	var here: String = services.workspace.location
	for moment: SeCatalogStory.Moment in running:
		if not here.is_empty() and services.player.scene_of(moment.id) == here:
			return moment
	if not running.is_empty():
		return running[0]
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(services.catalog).moments():
		if not here.is_empty() and services.player.scene_of(moment.id) == here:
			return moment
	return null


func _key(kind: Kind, id: String) -> String:
	return "%d:%s" % [kind, id]


func has_choice() -> bool:
	return _kind != Kind.NONE


func is_listening() -> bool:
	return audition != null and audition.is_playing()


func _toggle_listen(kind: Kind, id: String) -> void:
	if audition.is_playing(_key(kind, id)):
		audition.stop()
		return
	choose(kind, id)
	listen_chosen()


func listen_chosen() -> void:
	var entry: SeCatalogAudio.Entry = _entry()
	var stream: AudioStream = null
	var volume: float = 0.0
	var pitch: float = 1.0
	var bus: StringName = &"Master"
	if entry != null:
		volume = entry.volume_db
		pitch = entry.pitch_scale
		bus = entry.bus
		if _kind == Kind.MUSIC:
			var track: MusicTrack = load(entry.path) as MusicTrack
			stream = track.load_stream() if track != null else null
		elif entry.ready:
			stream = load(entry.recording) as AudioStream
	elif _kind == Kind.FILE and ResourceLoader.exists(_chosen):
		stream = load(_chosen) as AudioStream
	if not audition.play(_key(_kind, _chosen), stream, volume, pitch, bus):
		services.say("There's nothing to hear: its recording isn't on this machine.", true)


func stop_listening() -> void:
	audition.stop()


func _listen_form() -> void:
	if _form.recording.is_empty() or not ResourceLoader.exists(_form.recording):
		_form.show_problem("Choose a sound file first.")
		return
	audition.play("form", load(_form.recording) as AudioStream, _form.volume_db())


func _on_audition_changed() -> void:
	if audition.is_playing():
		_timer.start()
	else:
		_timer.stop()
	_fill_library()
	_fill_card()
	services.commands.refresh()


func _on_running_changed(running: bool) -> void:
	if running:
		audition.stop()


## Opens the form for a new track, or a new sound.
func new_form(music: bool) -> void:
	audition.stop()
	_form.start(music, _chosen if _kind == Kind.FILE else "")
	_form.visible = true
	_fill_card()
	_fill_use()


func _close_form() -> void:
	if _form == null or not _form.visible:
		return
	audition.stop()
	_form.visible = false
	_fill_card()
	_fill_use()


func _toggle_files() -> void:
	_show_files = not _show_files
	_fill_library()


func _pick_conversation() -> void:
	var items: Array[SePickerItem] = []
	for talk: SeCatalogStory.Talk in SeCatalogStory.of(services.catalog).conversations():
		if not talk.remarks:
			items.append(SePickerItem.new(String(talk.id), talk.title, "",
					talk.path.get_file()))
	_open_picker("conversation", items, _use)


func _pick_line() -> void:
	var items: Array[SePickerItem] = []
	var found: Array[SeCueEditor.Spot] = spots()
	for index: int in found.size():
		var each: SeCueEditor.Spot = found[index]
		# No small text: the line itself needs the width.
		items.append(SePickerItem.new(str(index), each.label,
				WorkspaceNames.words(String(each.section)), ""))
	_open_picker("line", items, _use)


func _pick_recording() -> void:
	var items: Array[SePickerItem] = []
	for each: SeCatalogAudio.SoundFile in SeCatalogAudio.of(services.catalog).sound_files():
		items.append(SePickerItem.new(each.path, each.name, each.group, each.path.get_file()))
	_open_picker("recording", items, _form, _preview_file)


func _pick_timeline() -> void:
	var items: Array[SePickerItem] = []
	var players: Array[AnimationPlayer] = SeTimelineSound.players(services.editor.edited_root())
	for index: int in players.size():
		for name: String in SeTimelineSound.timelines(players[index]):
			items.append(SePickerItem.new("%d/%s" % [index, name], WorkspaceNames.words(name),
					String(players[index].name), name))
	_open_picker("timeline", items, _use)


func _preview_file(path: String) -> void:
	if ResourceLoader.exists(path):
		audition.play("preview:%s" % path, load(path) as AudioStream)


func _open_picker(purpose: String, items: Array[SePickerItem], anchor: Control,
		preview: Callable = Callable()) -> void:
	_picking = purpose
	_picker.set_items(items, preview, services.editor.icon(&"Play"))
	if anchor.is_visible_in_tree():
		_picker.open_under(anchor)


## The chooser the panel opens (tests choose through it).
func picker() -> SePicker:
	return _picker


func _on_picked(id: String) -> void:
	match _picking:
		"conversation":
			use_conversation(StringName(id))
		"line":
			var found: Array[SeCueEditor.Spot] = spots()
			var index: int = id.to_int()
			if index >= 0 and index < found.size():
				use_spot(found[index])
		"recording":
			audition.stop()
			_form.set_recording(id)
		"timeline":
			var players: Array[AnimationPlayer] = \
					SeTimelineSound.players(services.editor.edited_root())
			# "player/timeline", and a timeline in a library has a slash of its own.
			var split: int = id.find("/")
			var index: int = id.left(split).to_int()
			if index < players.size():
				_timeline_player = players[index]
				_timeline_name = StringName(id.substr(split + 1))
				hooks.show_timeline(_timeline_player, _timeline_name)
				_fill_use()


# What the commands ask to know whether they can run.
func can_add_music() -> bool:
	return _kind == Kind.MUSIC and _spot != null


func can_add_sound() -> bool:
	return _kind == Kind.SOUND and _spot != null


func can_stop_here() -> bool:
	return _spot != null


func can_undo() -> bool:
	return cues.last_added != null


func can_edit_details() -> bool:
	return _kind == Kind.MUSIC or _kind == Kind.SOUND


func is_file() -> bool:
	return _kind == Kind.FILE


func add_music() -> void:
	_add(WorkspaceAudioCues.MUSIC,
			WorkspaceAudioCues.music_args(StringName(_chosen), _use_way()))


func add_sound() -> void:
	_add(WorkspaceAudioCues.SOUND, WorkspaceAudioCues.sound_args(StringName(_chosen)))


func stop_here() -> void:
	var way: WorkspaceAudioCues.Way = _use.stop_way() if _use != null \
			else WorkspaceAudioCues.stop_ways()[0]
	_add(WorkspaceAudioCues.MUSIC, WorkspaceAudioCues.stop_args(way))


func _use_way() -> WorkspaceAudioCues.Way:
	return _use.music_way() if _use != null else WorkspaceAudioCues.music_ways()[0]


func _add(verb: StringName, args: PackedStringArray) -> void:
	var talk: SeCatalogStory.Talk = _talk()
	if talk == null or _spot == null:
		services.say("Choose a conversation and a line first.", true)
		return
	var words: String = WorkspaceAudioCues.describe(verb, args, _title_of(verb, args))
	# Godot's undo, so Ctrl+Z takes it out again.
	var added: SeCueEditor.Added = cues.add(talk.path, _spot, verb, args, hooks.undo_history())
	if added == null:
		return
	var where: String = "at the end of %s." % talk.title
	if not _spot_is_end(added):
		var line: String = _shortened(added.line_label)
		# A line that ends its own sentence needs no full stop after the quote.
		var stop: String = "" if line.right(1) in [".", "?", "!", "…"] else "."
		where = "before “%s”%s" % [line, stop]
	var warning: String = " It plays even when that line is skipped." if added.guarded else ""
	_shown = added
	_shown_text = "Added: %s, %s%s" % [words, where, warning]
	_needs_saving = added.shared != null
	_show_cue()
	services.say("Added to %s." % talk.title)


func _spot_is_end(added: SeCueEditor.Added) -> bool:
	return added.line_label == "After the last line"


func _title_of(verb: StringName, args: PackedStringArray) -> String:
	var catalog: SeCatalogAudio = SeCatalogAudio.of(services.catalog)
	var id: StringName = WorkspaceAudioCues.named_in(verb, args)
	var found: SeCatalogAudio.Entry = catalog.track(id) if verb == WorkspaceAudioCues.MUSIC \
			else catalog.sound(id)
	return found.title if found != null else ""


func _show_result(text: String, can_undo: bool) -> void:
	if _use == null:
		return
	var choices: Array[Button] = []
	if can_undo:
		choices.append(SeCommandButton.new(services.commands, SeAudioArea.UNDO, services.editor))
	_use.show_result(text, choices)


func undo_cue() -> void:
	cues.take_back(cues.last_added)


# A cue added, refused or taken back (by Ctrl+Z too): the banner follows, and
# what's used where is read again.
func _on_cues_changed() -> void:
	if not cues.last_error.is_empty():
		_cue_banner = ""
		_show_result(cues.last_error, false)
		services.say(cues.last_error, true)
		return
	# With unsaved work, an open conversation isn't on disk yet. Otherwise the
	# file was written: one opened with nothing unsaved is read again at once.
	var held: SeDocument = services.documents.find(cues.last_path)
	if not cues.last_path.is_empty() and (held == null or not held.is_dirty()):
		hooks.file_added(cues.last_path)
		services.documents.check_disk()
	if _shown != null:
		# Taken out of, or put back into, an open conversation: unsaved again.
		if _shown.shared != null and services.documents.find(_shown.path) == _shown.shared:
			_needs_saving = _shown.shared.is_dirty()
		_show_cue()
	services.catalog.clear()


func edit_details() -> void:
	var entry: SeCatalogAudio.Entry = _entry()
	if entry != null:
		hooks.edit_resource(entry.path)


func show_file() -> void:
	var entry: SeCatalogAudio.Entry = _entry()
	hooks.show_in_files(entry.path if entry != null else _chosen)


func _timeline_target() -> SeTimelineSound.Target:
	# A scene closed since takes its player with it, and a freed one can't even be
	# handed on to be checked.
	if not is_instance_valid(_timeline_player):
		_timeline_player = null
	var selected: Array[Node] = services.editor.selected_nodes()
	return SeTimelineSound.target(services.editor.edited_root(),
			selected[0] if selected.size() == 1 else null, _timeline_player)


# The clip a sound would go on: the Animation panel's, else the one chosen
# here, else the player's first.
func _timeline_of(target: SeTimelineSound.Target) -> StringName:
	if target.animation != &"":
		return target.animation
	if _timeline_name != &"" and target.player.has_animation(_timeline_name):
		return _timeline_name
	var all: PackedStringArray = SeTimelineSound.timelines(target.player)
	return StringName(all[0]) if not all.is_empty() else &""


func can_add_to_timeline() -> bool:
	return _kind != Kind.NONE and can_stop_on_timeline()


func can_stop_on_timeline() -> bool:
	return services != null \
			and not SeTimelineSound.players(services.editor.edited_root()).is_empty()


## Puts what is chosen on the timeline: music and a third-party sound as keys
## that name them, the game's own sounds as audio keys.
func add_to_timeline() -> void:
	var entry: SeCatalogAudio.Entry = _entry()
	if _kind == Kind.MUSIC and entry != null:
		var way: WorkspaceAudioCues.Way = _use.timeline_music_way() if _use != null \
				else WorkspaceAudioCues.music_ways()[0]
		_add_key(SeTimelineCue.music(entry.id, way), WorkspaceAudioCues.describe(
				WorkspaceAudioCues.MUSIC,
				WorkspaceAudioCues.music_args(entry.id, way), entry.title))
	elif _kind == Kind.SOUND and entry != null \
			and entry.recording.begins_with(ExportList.THIRD_PARTY):
		# By name, so the location never holds a file that may not be there.
		_add_key(SeTimelineCue.sound(entry.id), WorkspaceAudioCues.describe(
				WorkspaceAudioCues.SOUND,
				WorkspaceAudioCues.sound_args(entry.id), entry.title))
	else:
		_add_recording(entry)


## Ends the music at the timeline's playhead.
func stop_on_timeline() -> void:
	var way: WorkspaceAudioCues.Way = _use.timeline_stop_way() if _use != null \
			else WorkspaceAudioCues.stop_ways()[0]
	_add_key(SeTimelineCue.stop(way), WorkspaceAudioCues.describe(
			WorkspaceAudioCues.MUSIC, WorkspaceAudioCues.stop_args(way)))


## Shows "Or on a timeline", for whatever opened the area to add to one.
func reveal_timeline() -> void:
	if _use != null:
		_fill_use()
		_use.reveal_timeline()


# Where on a timeline something would go: the player, its clip and the playhead.
# Null, having said why, with no timeline.
func _timeline_spot() -> SeTimelineSound.Target:
	var target: SeTimelineSound.Target = _timeline_target()
	var name: StringName = _timeline_of(target) if target != null else &""
	if name == &"":
		services.say("This location has no timeline.", true)
		return null
	if target.animation != name:
		target.position = 0.0
	target.animation = name
	return target


func _add_key(key: SeTimelineCue.Call, what: String) -> void:
	var target: SeTimelineSound.Target = _timeline_spot()
	if target == null:
		return
	var note: SeTimelineNote = SeTimelineNote.new()
	var why: String = SeTimelineCue.add(hooks.undo_history(), services.editor.edited_root(),
			target.player, target.animation, target.position, key, note)
	var text: String = "Added to %s, %s: %s." % [
			WorkspaceNames.words(String(target.animation)), _moment(target.position), what]
	if note.replaced:
		text += " It took the place of the music already there."
	text += " It happens in the game, so nothing sounds while you scrub."
	_put_on_timeline(why, target, note, text)


func _add_recording(entry: SeCatalogAudio.Entry) -> void:
	var target: SeTimelineSound.Target = _timeline_spot()
	if target == null:
		return
	var recording: String = entry.recording if entry != null else _chosen
	var stream: AudioStream = load(recording) as AudioStream \
			if ResourceLoader.exists(recording) else null
	var title: String = entry.title if entry != null \
			else WorkspaceNames.words(_chosen.get_file().get_basename())
	var settings: Dictionary = {}
	if entry != null:
		settings = {"volume_db": entry.volume_db, "pitch_scale": entry.pitch_scale,
				"bus": entry.bus}
	var note: SeTimelineNote = SeTimelineNote.new()
	var why: String = SeTimelineSound.add(hooks.undo_history(), services.editor.edited_root(),
			target.player, target.animation, target.position, stream, title, settings, note)
	var text: String = "Added “%s” to %s, %s." % [
			title, WorkspaceNames.words(String(target.animation)), _moment(target.position)]
	_put_on_timeline(why, target, note, text)


# Says how it went, and shows what was added in the Animation panel.
func _put_on_timeline(why: String, target: SeTimelineSound.Target, note: SeTimelineNote,
		text: String) -> void:
	if not why.is_empty():
		_show_timeline_result(why)
		services.say(why, true)
		return
	_note = note
	_note_text = text + " Ctrl+Z takes it out; save the location to keep it."
	note.changed.connect(_on_note_changed.bind(note))
	hooks.show_timeline(target.player, target.animation)
	_show_timeline_result(_note_text)
	_read_uses_again()


func _moment(seconds: float) -> String:
	return "at the start" if seconds <= 0.0 else "at %s s" % String.num(seconds, 2)


# What's used where has changed in the open location.
func _read_uses_again() -> void:
	SeCatalogAudio.of(services.catalog).clear()
	_fill_card()


# Ctrl+Z, or redo, on something put on a timeline.
func _on_note_changed(note: SeTimelineNote) -> void:
	_read_uses_again()
	if note == _note:
		_show_timeline_result(_note_text if note.applied else "Taken off the timeline again.")


func _show_timeline_result(text: String) -> void:
	if _use != null:
		_use.show_timeline_result(text)


static func _matching(entries: Array[SeCatalogAudio.Entry],
		query: String) -> Array[SeCatalogAudio.Entry]:
	var words: PackedStringArray = query.to_lower().split(" ", false)
	var found: Array[SeCatalogAudio.Entry] = []
	for each: SeCatalogAudio.Entry in entries:
		var said: String = ("%s %s %s" % [each.title, each.id,
				each.recording.get_file()]).to_lower()
		if _has_every(said, words):
			found.append(each)
	return found


static func _has_every(text: String, words: PackedStringArray) -> bool:
	for word: String in words:
		if not text.contains(word):
			return false
	return true


static func _shortened(line: String) -> String:
	return line if line.length() <= 50 else line.left(48).strip_edges() + "…"


static func _length_words(seconds: float) -> String:
	return "%.1f s" % seconds if seconds < 10.0 else _clock(seconds)


static func _clock(seconds: float) -> String:
	var whole: int = floori(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


static func _list(parent: Control) -> VBoxContainer:
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override(&"separation", SeStyle.px(2))
	parent.add_child(list)
	return list


static func _clear(list: Node) -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
