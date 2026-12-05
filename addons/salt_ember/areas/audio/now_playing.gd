@tool
class_name SeAudioNowPlaying
extends VBoxContainer
## "Now playing": the music and sounds the running game says it has, with the
## buttons to start it, stop it and replay the part. The game only speaks when
## something changes, so the music's time is moved on here once a second.

const TICK_SECONDS: float = 1.0

var _link: SeLink
## Gives a sound's title from its id.
var _sound_title: Callable
var _music: Label
var _sounds: Label
var _play: SeCommandButton
var _stop: SeCommandButton
var _replay: SeCommandButton
var _timer: Timer


func _init(commands: SeCommands, editor: SeEditor, link: SeLink, sound_title: Callable) -> void:
	_link = link
	_sound_title = sound_title
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	add_child(SeSectionHeader.new("Now playing"))
	_music = _line(&"")
	_sounds = _line(&"SeSmall")
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	add_child(row)
	_play = SeCommandButton.new(commands, SePlayArea.PLAY, editor)
	row.add_child(_play)
	_stop = SeCommandButton.new(commands, SePlayArea.STOP, editor)
	row.add_child(_stop)
	_replay = SeCommandButton.new(commands, SePlayArea.REPLAY, editor)
	row.add_child(_replay)
	_timer = Timer.new()
	_timer.wait_time = TICK_SECONDS
	_timer.timeout.connect(refresh)
	add_child(_timer)
	link.now_changed.connect(refresh)
	link.running_changed.connect(refresh.unbind(1))
	link.broken_changed.connect(refresh.unbind(1))
	refresh()


# Godot calls the base class's too.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _timer != null:
		refresh()


## Shows what the link says now.
func refresh() -> void:
	var running: bool = _link.running
	_play.visible = not running
	_stop.visible = running
	_replay.visible = running
	var music: Dictionary = _link.now.get("music", {}) if running else {}
	var names: PackedStringArray = PackedStringArray()
	var sounds: Array = _link.now.get("sounds", []) if running else []
	for sound: Variant in sounds:
		var title: String = _sound_title.call(StringName(str(sound)))
		names.append(title)
	_sounds.text = "Sounds: %s" % ", ".join(names)
	_sounds.visible = not names.is_empty()
	if not running:
		_music.text = "The game isn't running."
	elif _link.broken:
		_music.text = "The game has stopped on an error. Look in Play."
	elif music.is_empty():
		_music.text = "No music is playing."
	else:
		var since: float = (Time.get_ticks_msec() - _link.now_msec) / 1000.0
		_music.text = WorkspaceNowPlaying.music_text(music, since)
	# Only while there is a clock on screen to move.
	var ticking: bool = running and not _link.broken and not music.is_empty() \
			and is_visible_in_tree()
	if not ticking:
		_timer.stop()
	elif _timer.is_stopped():
		_timer.start()


## Whether the music's time is being moved on.
func is_ticking() -> bool:
	return not _timer.is_stopped()


func se_report() -> Dictionary:
	var buttons: Array[String] = []
	for button: SeCommandButton in [_play, _stop, _replay] as Array[SeCommandButton]:
		if button.visible:
			buttons.append(button.text)
	return {"kind": "now_playing", "text": _music.text,
			"sounds": _sounds.text if _sounds.visible else "", "buttons": buttons}


func _line(variation: StringName) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label
