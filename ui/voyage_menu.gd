class_name VoyageMenu
extends Control
## The live title over home waters. HomeTitle owns the choice and the camera.

signal new_game_requested
signal continue_requested

const LOGO: Texture2D = preload("res://assets/placeholder/voyage/logo.png")
const FONT: Font = preload("res://assets/fonts/title_font.tres")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const GOLD: Color = Color("#ffcd72")
const CONFIRM: PackedScene = preload("res://ui/confirm_panel.tscn")
const BUILD_TAG: PackedScene = preload("res://ui/build_tag.tscn")

var has_save: bool = false
## The slot the voyage asked for is in, or 0 until one is.
var chosen_slot: int = 0
## The save to go on from, or "" for the voyage's newest.
var chosen_file: String = ""
var logo: TextureRect = TextureRect.new()
var _main: VBoxContainer = VBoxContainer.new()
var _settings: VBoxContainer = VBoxContainer.new()
var _advanced: VBoxContainer = VBoxContainer.new()
var _preset_row: Array[GraphicsRows.Row] = [GraphicsRows.preset()]
var _preset: Array[Button] = []
var _rows: Array[GraphicsRows.Row] = GraphicsRows.all()
var _pictures: Array[Button] = []
var _voyages: VBoxContainer = VBoxContainer.new()
var _cards: VoyageCards = VoyageCards.new()
var _saves: VBoxContainer = VBoxContainer.new()
var _save_list: SaveList = SaveList.new()
var _saves_of: int = 1
var _confirm: ConfirmPanel
var _build_tag: BuildTag
# What Yes does, for the question being asked, and the slot it is about.
var _on_yes: Callable
var _asked_about: int = 1
var _leaving: bool = false
var _time: float = 0.0
var _burst: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.texture = LOGO
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for column: VBoxContainer in [_main, _settings, _advanced, _voyages, _saves]:
		add_child(column)
		column.add_theme_constant_override(&"separation", 1)
	_settings.hide()
	_advanced.hide()
	_voyages.hide()
	_saves.hide()
	var start: Button = _button(_main, "New Game", _new_game)
	var resume: Button = _button(_main, "Continue", _resume)
	resume.disabled = not has_save
	resume.focus_mode = FOCUS_ALL if has_save else FOCUS_NONE
	_button(_main, "Voyages", _open_voyages.bind(false))
	_button(_main, "Settings", _toggle_settings)
	_button(_main, "Quit", get_tree().quit)
	_button(_settings, "Toggle sound", GameSettings.toggle_sound)
	_button(_settings, "Fullscreen", GameSettings.toggle_fullscreen)
	_preset = GraphicsRows.fill(_preset_row, _row_in.bind(_settings))
	_button(_settings, "Advanced graphics", _turn_advanced.bind(true))
	_button(_settings, "Back", _toggle_settings)
	_pictures = GraphicsRows.fill(_rows, _row_in.bind(_advanced))
	_button(_advanced, "Back", _turn_advanced.bind(false))
	# Ten rows, one more than fits at the other pages' size, or eleven with DLSS.
	_advanced.add_theme_constant_override(&"separation", 0)
	var letters: int = 11 if _advanced.get_child_count() <= 10 else 10
	for row: Node in _advanced.get_children():
		(row as Button).add_theme_font_size_override(&"font_size", letters)
	_voyages.add_child(_cards)
	_cards.picked.connect(_on_picked)
	_cards.delete_asked.connect(_ask_to_delete)
	_button(_voyages, "Back", _close_voyages).size_flags_horizontal = SIZE_SHRINK_BEGIN
	_cards.saves_asked.connect(_open_saves)
	_save_list.custom_minimum_size.y = 118
	_saves.add_child(_save_list)
	_save_list.picked.connect(func(file: String, _number: int) -> void:
		_continue(_saves_of, file))
	_button(_saves, "Back", _close_saves).size_flags_horizontal = SIZE_SHRINK_BEGIN
	_confirm = CONFIRM.instantiate() as ConfirmPanel
	add_child(_confirm)
	_confirm.confirmed.connect(func() -> void: _on_yes.call())
	_confirm.cancelled.connect(func() -> void: _cards.focus_card(_asked_about))
	_build_tag = BUILD_TAG.instantiate() as BuildTag
	add_child(_build_tag)
	visibility_changed.connect(_say_the_build)
	_say_the_build()
	resized.connect(_layout)
	_layout()
	if has_save:
		resume.grab_focus()
	else:
		start.grab_focus()


func _layout() -> void:
	var center: float = size.x * 0.21
	# The settings and the voyages are longer than fits under the whole logo
	# (#714), so while they show the logo is drawn smaller, higher up.
	var open: bool = _settings.visible or _advanced.visible or _voyages.visible \
			or _saves.visible
	logo.size = Vector2(size.x * 0.42, size.y * (0.3 if open else 0.53))
	logo.position = Vector2(center - logo.size.x * 0.5, size.y * 0.044)
	for column: VBoxContainer in [_main, _settings, _advanced]:
		column.size = Vector2(138, 0)
		column.position = Vector2(center - column.size.x / 2.0,
				size.y * (0.62 if column == _main else 0.36))
	# Left of the middle, so the delete buttons have room beside the cards.
	_voyages.size = Vector2(VoyageCards.CARD_SIZE.x, 0)
	_voyages.position = Vector2(maxf(center - VoyageCards.CARD_SIZE.x / 2.0, 8.0), size.y * 0.36)
	_saves.size = Vector2(SaveList.ROW.x + 10.0, 0)
	_saves.position = Vector2(maxf(center - SaveList.ROW.x / 2.0, 8.0), size.y * 0.36)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var shade: Color = Color("#08162eb0")
	var clear: Color = Color(shade, 0.0)
	var edge: Vector2 = Vector2(size.x * 0.61, 0)
	var down: Vector2 = Vector2(0, size.y)
	draw_polygon(PackedVector2Array([Vector2.ZERO, edge, edge + down, down]),
			PackedColorArray([shade, clear, clear, shade]))
	var origin: Vector2 = logo.position + logo.size * 0.5
	for i: int in 36:
		var t: float = fmod(_time * 0.16 + i * 0.618, 1.0)
		var start: Vector2 = Vector2(sin(i * 43.1) * 87.0, cos(i * 2.4) * 51.0)
		var drift: Vector2 = Vector2(sin(i + t * 4.0) * 10.0, 45.0 - t * 90.0)
		var gust: Vector2 = Vector2(230 + i * 5, -30 + 65 * sin(i)) * _burst
		var point: Vector2 = origin + start + drift + gust
		var ink: Color = Color(GOLD, sin(t * PI) * (0.55 + 0.45 * _burst))
		draw_circle(point, 0.6 + _burst, ink, true, -1.0, true)
		draw_circle(point, 2.6, Color(ink, ink.a * 0.18), true, -1.0, true)
	if _leaving:
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus):
		var cursor: Vector2 = focus.global_position - global_position \
				+ Vector2(minf(6.0, _words_start(focus) - 8.0), focus.size.y / 2)
		draw_circle(cursor, 5.0 + sin(_time * 4), Color(1, 0.5, 0.1, 0.25))
		draw_circle(cursor, 1.8, GOLD, true, -1.0, true)


# Where a button's words begin, so the cursor stays clear of a long row's.
func _words_start(control: Control) -> float:
	var button: Button = control as Button
	if button == null:
		return control.size.x
	var words: float = button.get_theme_font(&"font").get_string_size(button.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
	return (button.size.x - words) / 2.0


func _unhandled_input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back")
	if not back or _leaving:
		return
	if _advanced.visible:
		get_viewport().set_input_as_handled()
		_turn_advanced(false)
	elif _settings.visible:
		get_viewport().set_input_as_handled()
		_toggle_settings()
	elif _saves.visible:
		get_viewport().set_input_as_handled()
		_close_saves()
	elif _voyages.visible:
		get_viewport().set_input_as_handled()
		_close_voyages()


## Keep the film's animated parent and the timing of its piano cue.
func install_crest(reveal: Control) -> void:
	for label: Node in reveal.get_children():
		(label as CanvasItem).hide()
	var crest: TextureRect = TextureRect.new()
	reveal.add_child(crest)
	crest.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crest.texture = LOGO
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crest.offset_bottom = 37.0
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _button(column: VBoxContainer, caption: String, action: Callable) -> Button:
	var button: Button = Button.new()
	column.add_child(button)
	button.name = caption.replace(" ", "")
	button.text = caption
	button.flat = true
	button.add_theme_font_override(&"font", FONT)
	button.add_theme_font_size_override(&"font_size", 13)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override(&"font_color", Color.FLORAL_WHITE)
	button.add_theme_color_override(&"font_focus_color", GOLD)
	button.add_theme_color_override(&"font_hover_color", GOLD)
	button.add_theme_color_override(&"font_outline_color", Color("#131830"))
	button.add_theme_constant_override(&"outline_size", 3)
	button.mouse_entered.connect(func() -> void:
		# Not from behind a question, which pauses the game.
		if not button.disabled and not get_tree().paused:
			button.grab_focus())
	button.pressed.connect(action)
	return button


func _row_in(column: VBoxContainer) -> Button:
	return _button(column, "Row", func() -> void: pass)


# Which build this is, in the corner for as long as the menu is up. It's a layer of
# its own, so it doesn't hide with the menu by itself.
func _say_the_build() -> void:
	if is_visible_in_tree() and not _leaving:
		_build_tag.show_tag()
	else:
		_build_tag.hide_tag()


# From the settings to every picture setting on its own, and back.
func _turn_advanced(open: bool) -> void:
	_advanced.visible = open
	_settings.visible = not open
	GraphicsRows.say(_preset_row, _preset)
	GraphicsRows.say(_rows, _pictures)
	_layout()
	if open:
		_pictures[0].grab_focus()
	else:
		(_settings.get_node(^"Advancedgraphics") as Button).grab_focus()


func _toggle_settings() -> void:
	_settings.visible = not _settings.visible
	GraphicsRows.say(_preset_row, _preset)
	_main.visible = not _settings.visible
	_layout()
	var entry: Node = _settings.get_child(0) if _settings.visible \
			else _main.get_node(^"Settings")
	var first: Control = entry as Control
	first.grab_focus()


# A new voyage takes the first empty slot. With none, one has to be given up.
func _new_game() -> void:
	var empty: int = VoyageSlots.first_empty()
	if empty == 0:
		_open_voyages(true)
	else:
		_start(empty)


func _open_voyages(to_replace: bool) -> void:
	if _leaving:
		return
	_cards.fill(to_replace)
	_main.hide()
	_voyages.show()
	_layout()
	_cards.focus_card(maxi(VoyageSlots.last_played(), 1))


func _close_voyages() -> void:
	_voyages.hide()
	_main.show()
	_layout()
	(_main.get_node(^"Voyages") as Button).grab_focus()


# Every save of the voyage in [param slot], to go on from any of them.
func _open_saves(slot: int) -> void:
	if _leaving:
		return
	_saves_of = slot
	_save_list.fill(slot, false)
	_voyages.hide()
	_saves.show()
	_layout()
	if not _save_list.focus_row():
		(_saves.get_node(^"Back") as Button).grab_focus()


func _close_saves() -> void:
	_saves.hide()
	_voyages.show()
	_layout()
	_cards.focus_card(_saves_of)


func _on_picked(slot: int) -> void:
	var held: VoyageSummary = VoyageSlots.summary(slot)
	if _cards.replacing:
		_ask(slot, "Replace this voyage?",
				"It goes for good once you've named your new character.", _start.bind(slot))
	elif held.is_empty():
		_start(slot)
	else:
		_continue(slot)


func _ask_to_delete(slot: int) -> void:
	var held: VoyageSummary = VoyageSlots.summary(slot)
	var whose: String = "%s's voyage" % held.hero_name if held.can_continue() else "this voyage"
	_ask(slot, "Delete %s?" % whose, "It can't be brought back.", _delete.bind(slot))


func _ask(slot: int, question: String, detail: String, on_yes: Callable) -> void:
	_asked_about = slot
	_on_yes = on_yes
	_confirm.ask(question, detail, true)


func _delete(slot: int) -> void:
	VoyageSlots.erase(slot)
	_cards.fill(false)
	_cards.focus_card(slot)
	has_save = VoyageSlots.last_played() != 0
	var resume: Button = _main.get_node(^"Continue") as Button
	resume.disabled = not has_save
	resume.focus_mode = FOCUS_ALL if has_save else FOCUS_NONE


func _start(slot: int) -> void:
	if _leaving:
		return
	_leaving = true
	_say_the_build()
	chosen_slot = slot
	_main.hide()
	_voyages.hide()
	var bell: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(bell)
	bell.stream = BELL
	bell.volume_db = -12.0
	bell.play()
	var gust: Tween = create_tween().set_parallel()
	gust.tween_property(self, "_burst", 1.0, 1.2).set_trans(Tween.TRANS_QUAD)
	gust.tween_property(logo, "self_modulate:a", 0.0, 0.85)
	new_game_requested.emit()


func _resume() -> void:
	if has_save:
		_continue(VoyageSlots.last_played())


func _continue(slot: int, file: String = "") -> void:
	if _leaving:
		return
	_leaving = true
	_say_the_build()
	chosen_slot = slot
	chosen_file = file
	_main.hide()
	_voyages.hide()
	_saves.hide()
	continue_requested.emit()
