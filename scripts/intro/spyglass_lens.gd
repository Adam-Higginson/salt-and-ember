extends Control
## Full-screen eyepiece. Only the reflections and shadow follow the eye.

const GLASS: Shader = preload("res://shaders/spyglass.gdshader")
const HINT_FONT: Font = preload("res://assets/fonts/book_font.tres")

var focus: float = 0.0:
	set(value):
		focus = clampf(value, 0.0, 1.0)
		_optics.set_shader_parameter(&"focus", focus)

var _optics: ShaderMaterial = ShaderMaterial.new()
var _eye: Vector2 = Vector2.ZERO
var _last_view: Basis
var _hint: Label = Label.new()

@onready var _camera: Camera3D = get_viewport().get_camera_3d()


func _ready() -> void:
	InputGlyphs.smooth(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_last_view = _camera.global_basis
	_optics.shader = GLASS
	material = _optics
	_optics.set_shader_parameter(&"settling", 1.0)
	var settle: Tween = create_tween()
	settle.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	settle.tween_property(_optics, "shader_parameter/settling", 0.0, 0.23)
	_setup_hint()


func _setup_hint() -> void:
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.add_theme_font_override(&"font", HINT_FONT)
	_hint.add_theme_color_override(&"font_color", Color("ffe1ae"))
	_hint.add_theme_color_override(&"font_outline_color", Color("160f0b"))
	_hint.add_theme_constant_override(&"outline_size", 4)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_to_group(InputGlyphs.USERS)
	refresh_glyphs()
	resized.connect(_fit_hint)
	_fit_hint()
	var fade: Tween = create_tween()
	fade.tween_interval(4.0)
	fade.tween_property(_hint, "modulate:a", 0.0, 0.6)


func refresh_glyphs() -> void:
	var zoom: String = InputGlyphs.name_of(&"zoom_in")
	if InputGlyphs.on_pad():
		zoom = "%s–%s" % [InputGlyphs.trigger_name(false), InputGlyphs.trigger_name(true)]
	_hint.text = "Aim at the flag   •   %s to zoom   •   %s to steady   •   %s to lower" % [
			zoom, InputGlyphs.name_of(&"interact", true), InputGlyphs.name_of(&"back")]


## The ship is found: nothing more to be told.
func hide_hint() -> void:
	_hint.hide()


func _process(delta: float) -> void:
	var view: Basis = _camera.global_basis
	var turn: Vector3 = _last_view.transposed() * -view.z
	_last_view = view
	# Let the eyepiece shadow lag behind a pan, then return to centre.
	_eye = (_eye * exp(-9.0 * delta) + Vector2(turn.x, -turn.y) * 1.6).limit_length(0.065)
	_optics.set_shader_parameter(&"eye", _eye)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _fit_hint() -> void:
	_hint.add_theme_font_size_override(&"font_size", clampi(int(size.x / 85.0), 11, 19))
	_hint.offset_bottom = -size.y * 0.025
