class_name GameOver
extends VoyageCover
## What you see when your hearts run out (#903): you go down, the fog closes, and
## the lantern waits by you, down to an ember. From there you go back to your last
## save, to an earlier one, or to the title.
##
## Going back turns the same picture into the loading screen (see [VoyageCover]), so
## there's one thing to look at from the last blow until you can move again.
##
## Display only: [Duellist] says you're beaten, and [VoyageKeeper] loads. Where no
## voyage is being played (a scene opened to try it) there's no save to go back to,
## and Continue stands you up to try the fight again.

## Emitted once the choices are up and can be made.
signal asked

const GROUP: StringName = &"game_over"
const CONFIRM: PackedScene = preload("res://ui/confirm_panel.tscn")
const TOLL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const BREATH: AudioStream = preload("res://assets/audio/grave/breath_out.ogg")
const GOLD: Color = Color("#ffcd72")
const TITLE: String = "Game Over"
## What he says while you choose. He plays down what things cost him.
const LINES: PackedStringArray = [
	"I'm still lit. Only just, but it counts.",
	"I've got you. Say when.",
	"There's a bit of light left. Let's use it.",
]
## What to try next time, by what beat you (see [method Duellist.foe]).
const HINTS: Dictionary[StringName, String] = {
	&"stumpback": "Wait for its eyes to flash, then dodge sideways. Cut while its fist is stuck.",
	&"hollow": "Keep locked on and watch the lantern. He flickers before it strikes, and flares when you can cut.",
	&"chainkeeper": "Dodge the hook before it catches you. Strike while the chain is stuck.",
	&"crab": "It rears up before it lunges. Sidehop at the top, then strike while it sags.",
	&"fall": "A long drop costs hearts. Look for a way down.",
	&"drowned": "Come up before your ring runs out. On top, stop and float to get your breath back.",
	&"": "Watch for the moment before a blow. That's when to dodge.",
}

## How long you're seen going down before the fog closes, in seconds.
var fall_seconds: float = 0.75
## How long the fog takes to close, and then the print to come out of it.
var close_seconds: float = 0.85
var show_seconds: float = 0.7
## How long the choices are up before one can be made, so that a blow still being
## struck doesn't make it.
var guard_seconds: float = 0.3
## Changes the scene, given its path. Tests swap it for a recorder.
var changer: Callable = Callable()

# How many have been seen since the game was started, so his line changes.
static var _seen: int = 0

var _duellist: Duellist
var _foe: StringName = &""
var _file: String = ""
var _ready_to_ask: bool = false
var _asking: bool = false
var _coming: Tween
var _side: Control = Control.new()
var _title: Label = Label.new()
var _line: Label = Label.new()
var _menu: VBoxContainer = VBoxContainer.new()
var _detail: Label = Label.new()
var _list: SaveList = SaveList.new()
var _older: VBoxContainer = VBoxContainer.new()
var _confirm: ConfirmPanel
var _scrim: ColorRect = ColorRect.new()
var _toll: AudioStreamPlayer = AudioStreamPlayer.new()
var _breath: AudioStreamPlayer = AudioStreamPlayer.new()
var _time: float = 0.0
var _putting_away: bool = false


## Shows it for [param duellist], who has just been beaten. Null if the game is
## already being left for a save.
static func begin(duellist: Duellist) -> GameOver:
	if VoyageCover.is_leaving():
		return null
	var screen: GameOver = GameOver.new()
	screen._duellist = duellist
	screen._foe = duellist.foe()
	duellist.get_tree().root.add_child(screen)
	return screen


## The one that's up, or null.
static func find(tree: SceneTree) -> GameOver:
	return tree.get_first_node_in_group(GROUP) as GameOver


func _ready() -> void:
	super()
	add_to_group(GROUP)
	_file = last_save()
	set_fog(0.0, 0.0)
	_build()
	if is_instance_valid(_duellist):
		# The scene was left some other way (a debug key): don't stay behind.
		_duellist.tree_exiting.connect(_on_left)
	Audio.stop_music(1.2)
	_breath.play()
	_coming = create_tween()
	_coming.tween_interval(fall_seconds)
	_coming.tween_method(_close, 0.0, 1.0, close_seconds)
	_coming.tween_callback(_cover_the_game)
	# It comes out of the fog, so the fog is never seen to be all there is.
	_coming.tween_method(_bring_out, 0.0, 1.0, show_seconds)
	_coming.parallel().tween_property(_title, ^"modulate:a", 1.0, show_seconds)
	_coming.tween_property(_line, ^"modulate:a", 1.0, 0.3)
	_coming.parallel().tween_property(_menu, ^"modulate:a", 1.0, 0.3)
	_coming.tween_callback(_ask)


## The save to go back to: where the voyage being played is now, or its newest if
## that can't be read. "" if there's none.
static func last_save() -> String:
	if not VoyageSlots.being_played:
		return ""
	for file: String in [SaveGame.path, VoyageSlots.newest_file(VoyageSlots.current)]:
		if SaveGame.state(file) == SaveGame.State.READY:
			return file
	return ""


## Whether a choice can be made now.
func is_asking() -> bool:
	return _asking


## Brings the choices up at once.
func hurry() -> void:
	if get_tree().paused and _coming.is_running():
		# They may still be pressing: longer, before a press can choose.
		guard_seconds = maxf(guard_seconds, 0.6)
		_coming.custom_step(10.0)


## Back to the last save. With none, or in a fight that keeps your place, up again
## where the fight (or the part of it you lost) began.
func carry_on() -> void:
	if not _asking:
		return
	if _file.is_empty() or _keeps_place():
		_stand_up()
	else:
		_load(_file)


func advance(delta: float) -> void:
	super(delta)
	_time += delta
	if _putting_away:
		_side.modulate.a = move_toward(_side.modulate.a, 0.0, delta * 3.5)
		_side.visible = _side.modulate.a > 0.0
	_side.queue_redraw()


# An impatient press brings the choices at once. It never makes one.
func _input(event: InputEvent) -> void:
	if _asking or _loading or _lifting:
		return
	var pressed: bool = event.is_action_pressed(&"ui_accept") \
			or event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact") \
			or PadPress.pressed(event, &"use_tool")
	if pressed:
		get_viewport().set_input_as_handled()
		hurry()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if _asking and _older.visible and (event.is_action_pressed(&"ui_cancel")
			or event.is_action_pressed(&"menu_back")):
		get_viewport().set_input_as_handled()
		_show_older(false)


func _build() -> void:
	add_child(_side)
	_side.name = "Side"
	_side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.draw.connect(_draw_cursor)
	_label(_title, TITLE, FONT, 34)
	_label(_line, "\u201c%s\u201d" % LINES[_seen % LINES.size()], HearthUI.BODY, 11)
	_label(_detail, _where_to(), HearthUI.BODY, 9)
	_seen += 1
	_detail.modulate = Color(1, 1, 1, 0.8)
	_side.add_child(_menu)
	_menu.add_theme_constant_override(&"separation", 2)
	_menu.modulate.a = 0.0
	_button(_menu, "Continue" if not _file.is_empty() else "Try again", carry_on)
	var under: MarginContainer = MarginContainer.new()
	under.add_theme_constant_override(&"margin_left", 6)
	under.add_theme_constant_override(&"margin_bottom", 5)
	_menu.add_child(under)
	_detail.reparent(under)
	if not _file.is_empty():
		_button(_menu, "Earlier saves", _show_older.bind(true))
	_button(_menu, "Quit to title", _ask_to_quit)
	_side.add_child(_older)
	_older.hide()
	_older.add_child(_list)
	_list.custom_minimum_size.y = 118.0
	_list.picked.connect(func(file: String, _number: int) -> void: _load(file))
	_button(_older, "Back", _show_older.bind(false))
	_confirm = CONFIRM.instantiate() as ConfirmPanel
	_scrim.color = Color("#08162e", 0.55)
	add_child(_scrim)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.hide()
	add_child(_confirm)
	# Its layer is its own, not above this one's for being in it.
	_confirm.layer = LAYER + 1
	_confirm.visibility_changed.connect(func() -> void: _scrim.visible = _confirm.visible)
	_confirm.confirmed.connect(_quit)
	_confirm.cancelled.connect(func() -> void:
		get_tree().paused = true
		_focus("QuitToTitle"))
	for sound: AudioStreamPlayer in [_toll, _breath]:
		add_child(sound)
	_toll.stream = TOLL
	_toll.volume_db = -13.0
	_toll.pitch_scale = 0.62
	_breath.stream = BREATH
	_breath.volume_db = -7.0
	_side.resized.connect(_layout)
	_layout()


func _layout() -> void:
	var left: float = maxf(_side.size.x * 0.085, 22.0)
	_title.position = Vector2(left, _side.size.y * 0.2)
	_line.position = Vector2(left + 1.0, _side.size.y * 0.2 + 45.0)
	_menu.position = Vector2(left - 6.0, _side.size.y * 0.52)
	_older.position = Vector2(left - 6.0, _side.size.y * 0.42)


func _keeps_place() -> bool:
	return is_instance_valid(_duellist) and _duellist.keeps_place


# What Continue goes back to, in words.
func _where_to() -> String:
	if _keeps_place():
		return "Back to this part of the fight"
	if _file.is_empty():
		return "Back to the start of the fight"
	var held: VoyageSummary = VoyageSummary.read(_file)
	var ago: String = VoyageKeeper.how_long(Time.get_unix_time_from_system() - held.saved_at)
	var where: String = held.doing if not held.doing.is_empty() else held.place()
	return "%s, saved %s ago" % [where.left(1).to_upper() + where.substr(1), ago]


func _close(amount: float) -> void:
	set_fog(amount, 0.0)


func _bring_out(amount: float) -> void:
	set_fog(1.0, amount)


# Nothing of the game can be seen now, so nothing in it needs to go on.
func _cover_the_game() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_toll.play()


func _ask() -> void:
	await get_tree().create_timer(guard_seconds, true, false, true).timeout
	if not is_inside_tree() or _loading:
		return
	_asking = true
	_focus(String(_menu.get_child(0).name))
	asked.emit()


func _load(file: String) -> void:
	_asking = false
	_put_words_away()
	begin_loading(HINTS[_foe])
	if VoyageKeeper.go_back(get_tree(), file, true, changer):
		get_tree().paused = false
		return
	_loading = false
	progress = 0.0
	say("That save can't be loaded.")
	_asking = true
	_putting_away = false
	_side.show()
	_side.modulate.a = 1.0
	_file = last_save()
	_show_older(true)


func _stand_up() -> void:
	_asking = false
	_put_words_away()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_chime.play()
	if is_instance_valid(_duellist):
		_duellist.tree_exiting.disconnect(_on_left)
		_duellist.stand_up()
	lift(0.1)


func _show_older(shown: bool) -> void:
	_older.visible = shown
	_menu.visible = not shown
	_line.visible = not shown
	if not shown:
		_focus("EarlierSaves")
		return
	_list.fill(VoyageSlots.current, false)
	if not _list.focus_row():
		(_older.get_node(^"Back") as Button).grab_focus()


func _ask_to_quit() -> void:
	if _asking:
		_confirm.ask("Quit to title?", VoyageKeeper.last_save_words(), true)


func _quit() -> void:
	_asking = false
	var tree: SceneTree = get_tree()
	tree.paused = false
	VoyageSlots.being_played = false
	if changer.is_valid():
		changer.call(OpeningFlow.FLOW_SCENE)
	else:
		tree.change_scene_to_file(OpeningFlow.FLOW_SCENE)
	Game.new_game()
	queue_free()


func _on_left() -> void:
	if not _loading and not is_queued_for_deletion():
		get_tree().paused = false
		queue_free()


func _put_words_away() -> void:
	get_viewport().gui_release_focus()
	_putting_away = true


func _focus(called: String) -> void:
	var button: Button = _menu.get_node_or_null(NodePath(called)) as Button
	if button != null:
		button.grab_focus()


func _label(label: Label, text: String, font: Font, font_size: int) -> void:
	HearthUI.caption(label)
	label.text = text
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.modulate.a = 0.0
	_side.add_child(label)


func _button(column: VBoxContainer, caption: String, action: Callable) -> void:
	var button: Button = Button.new()
	column.add_child(button)
	button.name = caption.to_pascal_case()
	button.text = caption
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_override(&"font", FONT)
	button.add_theme_font_size_override(&"font_size", 13)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box: StyleBoxEmpty = StyleBoxEmpty.new()
		box.content_margin_left = 6.0
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override(&"font_color", Color.FLORAL_WHITE)
	button.add_theme_color_override(&"font_focus_color", GOLD)
	button.add_theme_color_override(&"font_hover_color", GOLD)
	button.add_theme_color_override(&"font_pressed_color", GOLD)
	button.add_theme_color_override(&"font_hover_pressed_color", GOLD)
	button.add_theme_color_override(&"font_outline_color", Color("#0a1322"))
	button.add_theme_constant_override(&"outline_size", 3)
	button.mouse_entered.connect(func() -> void:
		if _asking and not _confirm.is_open():
			button.grab_focus())
	button.pressed.connect(func() -> void:
		if _asking:
			action.call())


# The same ember that marks a choice on the title.
func _draw_cursor() -> void:
	# The same shade under the words as on the title.
	var shade: Color = Color(Color("#08162e"), 0.69 * _title.modulate.a)
	var clear: Color = Color(shade, 0.0)
	var edge: Vector2 = Vector2(_side.size.x * 0.61, 0.0)
	var down: Vector2 = Vector2(0.0, _side.size.y)
	_side.draw_polygon(PackedVector2Array([Vector2.ZERO, edge, edge + down, down]),
			PackedColorArray([shade, clear, clear, shade]))
	var chosen: Button = _side.get_viewport().gui_get_focus_owner() as Button
	if not _asking or chosen == null or not chosen.flat or not _side.is_ancestor_of(chosen):
		return
	var at: Vector2 = chosen.global_position + Vector2(-3.0, chosen.size.y / 2.0)
	var swell: float = 0.0 if GameSettings.steady_hud else sin(_time * 4.0)
	_side.draw_circle(at, 5.0 + swell, Color(1, 0.5, 0.1, 0.25), true, -1.0, true)
	_side.draw_circle(at, 1.8, GOLD, true, -1.0, true)
