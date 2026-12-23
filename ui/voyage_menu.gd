class_name VoyageMenu
extends Control
## The live title over home waters. HomeTitle owns the choice and the camera.

signal new_game_requested
signal continue_requested

const LOGO: Texture2D = preload("res://assets/placeholder/voyage/logo.png")
const FONT: Font = preload("res://assets/fonts/title_font.tres")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const GOLD: Color = Color("#ffcd72")

var has_save: bool = false
var logo: TextureRect = TextureRect.new()
var _main: VBoxContainer = VBoxContainer.new()
var _settings: VBoxContainer = VBoxContainer.new()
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
	for column: VBoxContainer in [_main, _settings]:
		add_child(column)
		column.add_theme_constant_override(&"separation", 1)
	_settings.hide()
	var start: Button = _button(_main, "New Game", _start)
	var resume: Button = _button(_main, "Continue", _resume)
	resume.disabled = not has_save
	resume.focus_mode = FOCUS_ALL if has_save else FOCUS_NONE
	_button(_main, "Settings", _toggle_settings)
	_button(_main, "Quit", get_tree().quit)
	_button(_settings, "Toggle sound", GameSettings.toggle_sound)
	_button(_settings, "Fullscreen", GameSettings.toggle_fullscreen)
	var scale: Button = _button(_settings, GameSettings.render_scale_text(),
			GameSettings.next_render_scale)
	scale.name = "RenderScale"
	scale.pressed.connect(func() -> void: scale.text = GameSettings.render_scale_text())
	var cap: Button = _button(_settings, GameSettings.frame_cap_text(), GameSettings.next_frame_cap)
	cap.name = "FrameCap"
	cap.pressed.connect(func() -> void: cap.text = GameSettings.frame_cap_text())
	var shadows: Button = _button(_settings, GameSettings.shadows_text(),
			GameSettings.next_shadow_level)
	shadows.name = "Shadows"
	shadows.pressed.connect(func() -> void: shadows.text = GameSettings.shadows_text())
	var stones: Button = _button(_settings, GameSettings.stone_shadows_text(),
			GameSettings.toggle_stone_shadows)
	stones.name = "StoneShadows"
	stones.pressed.connect(func() -> void: stones.text = GameSettings.stone_shadows_text())
	var reach: Button = _button(_settings, GameSettings.draw_distance_text(),
			GameSettings.next_draw_distance)
	reach.name = "DrawDistance"
	reach.pressed.connect(func() -> void: reach.text = GameSettings.draw_distance_text())
	_button(_settings, "Back", _toggle_settings)
	resized.connect(_layout)
	_layout()
	if has_save:
		resume.grab_focus()
	else:
		start.grab_focus()


func _layout() -> void:
	var center: float = size.x * 0.21
	# The settings are a longer list than fits under the whole logo (#714), so
	# while they show the logo is drawn smaller, higher up.
	var open: bool = _settings.visible
	logo.size = Vector2(size.x * 0.42, size.y * (0.3 if open else 0.53))
	logo.position = Vector2(center - logo.size.x * 0.5, size.y * 0.044)
	for column: VBoxContainer in [_main, _settings]:
		column.size = Vector2(138, 0)
		column.position = Vector2(center - column.size.x / 2.0,
				size.y * (0.36 if column == _settings else 0.62))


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
		var cursor: Vector2 = focus.global_position - global_position + Vector2(6, focus.size.y / 2)
		draw_circle(cursor, 5.0 + sin(_time * 4), Color(1, 0.5, 0.1, 0.25))
		draw_circle(cursor, 1.8, GOLD, true, -1.0, true)


func _unhandled_input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back")
	if back and _settings.visible and not _leaving:
		get_viewport().set_input_as_handled()
		_toggle_settings()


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
		if not button.disabled:
			button.grab_focus())
	button.pressed.connect(action)
	return button


func _toggle_settings() -> void:
	_settings.visible = not _settings.visible
	_main.visible = not _settings.visible
	_layout()
	var entry: Node = _settings.get_child(0) if _settings.visible else _main.get_child(2)
	var first: Control = entry as Control
	first.grab_focus()


func _start() -> void:
	if _leaving:
		return
	_leaving = true
	_main.hide()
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
	if has_save and not _leaving:
		_leaving = true
		_main.hide()
		continue_requested.emit()
