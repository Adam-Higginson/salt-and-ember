class_name PauseSystemPage
extends Control
## Page two of the [PauseScreen], Settings: how loud the game is and people's
## talking (#864), fullscreen, the render scale and frame-rate cap (#669), how
## much of the world is drawn (shadows, small stones' shadows, draw distance,
## #714), and leaving. It's the painted board of page one with a slate pinned
## over it.
##
## It only asks to leave; [PauseScreen] decides whether and how.

signal title_requested
signal desktop_requested

## The slate, and the board under it (kept in the private art repo). Without
## them placeholder wood and a plain slate are drawn.
const SLATE_PATH: String = "res://assets/third_party/ui/pause_slate.png"
## Where the slate sits, as fractions of the board.
const SLATE_AREA: Rect2 = Rect2(0.1312, 0.0138, 0.7147, 0.6215)
const SLATE: Color = Color(0.16, 0.19, 0.24)
## The gold of the title menu's focus.
const GOLD: Color = Color(1.0, 0.804, 0.447)
## The radius of the bead on the volume rail.
const BEAD: float = 4.0

var _slate: Texture2D = null
@onready var _steady: Button = Button.new()
@onready var _contrast: Button = Button.new()
@onready var _hud_fades: Button = Button.new()

@onready var _board: Panel = %Board
@onready var _volume: HSlider = %Volume
@onready var _volume_label: Label = %VolumeLabel
@onready var _talking: HSlider = %Talking
@onready var _talking_label: Label = %TalkingLabel
@onready var _fullscreen: Button = %Fullscreen
@onready var _render_scale: Button = %RenderScale
@onready var _frame_cap: Button = %FrameCap
@onready var _shadows: Button = %Shadows
@onready var _stone_shadows: Button = %StoneShadows
@onready var _draw_distance: Button = %DrawDistance
@onready var _quit_title: Button = %QuitToTitle
@onready var _quit_desktop: Button = %QuitToDesktop


func _ready() -> void:
	_add_interface_options()
	_dress()
	_board.draw.connect(_draw_board)
	_set_up_slider(_volume, _volume_label)
	_set_up_slider(_talking, _talking_label)
	# As on the title, the mouse takes the focus with it.
	for control: Control in _controls():
		control.mouse_entered.connect(control.grab_focus)
	# The board draws the focus mark, so it redraws as focus moves.
	for control: Control in _controls():
		control.focus_entered.connect(_board.queue_redraw)
		control.focus_exited.connect(_board.queue_redraw)
		# The list is laid out after the first focus.
		control.item_rect_changed.connect(_board.queue_redraw)
	_volume.value_changed.connect(GameSettings.set_volume)
	_talking.value_changed.connect(GameSettings.set_talking)
	_fullscreen.pressed.connect(func() -> void:
		GameSettings.toggle_fullscreen()
		_show_fullscreen())
	_render_scale.pressed.connect(func() -> void:
		GameSettings.next_render_scale()
		_show_picture())
	_frame_cap.pressed.connect(func() -> void:
		GameSettings.next_frame_cap()
		_show_picture())
	_shadows.pressed.connect(func() -> void:
		GameSettings.next_shadow_level()
		_show_picture())
	_stone_shadows.pressed.connect(func() -> void:
		GameSettings.toggle_stone_shadows()
		_show_picture())
	_draw_distance.pressed.connect(func() -> void:
		GameSettings.next_draw_distance()
		_show_picture())
	_quit_title.pressed.connect(func() -> void: title_requested.emit())
	_quit_desktop.pressed.connect(func() -> void: desktop_requested.emit())


## Shows the settings as they are now, with the first of them ready to work.
func bring_out() -> void:
	show()
	_volume.set_value_no_signal(GameSettings.volume())
	_talking.set_value_no_signal(GameSettings.talking())
	_show_fullscreen()
	_show_picture()
	_show_interface()
	_volume.grab_focus()


func _add_interface_options() -> void:
	var lower: VBoxContainer = _quit_title.get_parent() as VBoxContainer
	lower.offset_top = 161
	lower.offset_bottom = 244
	lower.offset_left = 70
	lower.offset_right = 270
	lower.add_theme_constant_override(&"separation", 1)
	_steady.name = "SteadyHUD"
	_contrast.name = "HighContrast"
	_hud_fades.name = "HudFades"
	lower.add_child(_hud_fades)
	lower.add_child(_steady)
	lower.add_child(_contrast)
	lower.move_child(_hud_fades, 0)
	lower.move_child(_steady, 1)
	lower.move_child(_contrast, 2)
	_hud_fades.pressed.connect(func() -> void:
		GameSettings.toggle_hud_fades()
		_show_interface())
	_steady.pressed.connect(func() -> void:
		GameSettings.set_interface(not GameSettings.steady_hud, GameSettings.high_contrast)
		_show_interface())
	_contrast.pressed.connect(func() -> void:
		GameSettings.set_interface(GameSettings.steady_hud, not GameSettings.high_contrast)
		_show_interface())


func _show_interface() -> void:
	_hud_fades.text = GameSettings.hud_text()
	_steady.text = "Steady HUD & camera: %s" % ("On" if GameSettings.steady_hud else "Off")
	_contrast.text = "High contrast HUD: %s" % ("On" if GameSettings.high_contrast else "Off")


func _set_up_slider(slider: HSlider, label: Label) -> void:
	slider.draw.connect(_draw_slider.bind(slider))
	slider.focus_entered.connect(_light.bind(label, GOLD))
	slider.focus_exited.connect(_light.bind(label, InventoryScreen.CREAM))


func _light(label: Label, ink: Color) -> void:
	label.add_theme_color_override(&"font_color", ink)


func _show_fullscreen() -> void:
	_fullscreen.text = "Fullscreen: %s" % ("On" if GameSettings.is_fullscreen() else "Off")


func _show_picture() -> void:
	_render_scale.text = GameSettings.render_scale_text()
	_frame_cap.text = GameSettings.frame_cap_text()
	_shadows.text = GameSettings.shadows_text()
	_stone_shadows.text = GameSettings.stone_shadows_text()
	_draw_distance.text = GameSettings.draw_distance_text()


func _controls() -> Array[Control]:
	return [_volume, _talking, _fullscreen, _render_scale, _frame_cap, _shadows, _stone_shadows,
			_draw_distance, _hud_fades, _steady, _contrast, _quit_title, _quit_desktop]


func _dress() -> void:
	var back: StyleBoxTexture = StyleBoxTexture.new()
	if ResourceLoader.exists(InventoryScreen.ART_PATH):
		back.texture = load(InventoryScreen.ART_PATH) as Texture2D
		_board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		back.texture = InventoryScreen.WOOD
		back.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.modulate_color = InventoryScreen.WOOD_TINT
	_board.add_theme_stylebox_override(&"panel", back)
	if ResourceLoader.exists(SLATE_PATH):
		_slate = load(SLATE_PATH) as Texture2D


func _draw_board() -> void:
	if not ResourceLoader.exists(InventoryScreen.ART_PATH):
		InventoryScreen.draw_trim(_board)
	var area: Rect2 = Rect2(SLATE_AREA.position * _board.size, SLATE_AREA.size * _board.size)
	if _slate != null:
		_board.draw_texture_rect(_slate, area, false)
	else:
		_board.draw_rect(area, SLATE)
		_board.draw_rect(area, InventoryScreen.EDGE, false, 3.0)
		_board.draw_rect(area.grow(-2.5), InventoryScreen.BRASS.darkened(0.35), false, 1.0)
	_draw_focus()


# The title menu's lamp-gold dot, beside whatever the D-pad is on.
func _draw_focus() -> void:
	for control: Control in _controls():
		if control.has_focus():
			var at: Vector2 = control.global_position - _board.global_position \
					+ Vector2(_left_of(control) - 8.0, control.size.y / 2.0)
			_board.draw_circle(at, 4.5, Color(1.0, 0.5, 0.1, 0.3), true, -1.0, true)
			_board.draw_circle(at, 1.8, GOLD, true, -1.0, true)


# Where what you see of [param control] starts: a button's words, not the
# whole row, and a slider's label beside it.
func _left_of(control: Control) -> float:
	var button: Button = control as Button
	if button == null:
		return -control.position.x
	var words: Vector2 = button.get_theme_font(&"font").get_string_size(button.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size"))
	return (button.size.x - words.x) / 2.0


# A brass rail with a tick at each step and a bead where the slider stands.
func _draw_slider(slider: HSlider) -> void:
	var mid: float = slider.size.y / 2.0
	var left: float = BEAD
	var right: float = slider.size.x - BEAD
	var at: float = lerpf(left, right, slider.value)
	for i: int in 11:
		var x: float = lerpf(left, right, i / 10.0)
		slider.draw_line(Vector2(x, mid + 3.0), Vector2(x, mid + 5.0),
				Color(InventoryScreen.CREAM, 0.45), 1.0)
	slider.draw_line(Vector2(left, mid), Vector2(right, mid), InventoryScreen.EDGE, 4.0)
	slider.draw_line(Vector2(left, mid), Vector2(right, mid),
			InventoryScreen.BRASS.darkened(0.55), 2.0)
	slider.draw_line(Vector2(left, mid), Vector2(at, mid), InventoryScreen.BRASS, 2.0)
	slider.draw_circle(Vector2(at, mid), BEAD, InventoryScreen.EDGE, true, -1.0, true)
	slider.draw_circle(Vector2(at, mid), BEAD - 1.0,
			GOLD if slider.has_focus() else InventoryScreen.BRASS, true, -1.0, true)
