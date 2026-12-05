@tool
class_name SeEntryStyle
extends RefCounted
## The looks of the entry cards, chips and pills, added to [SeStyle]'s theme by
## whoever shows them. Same rules: the editor's own colours, the ember accent for
## what's selected, and nothing styled inside an area.

## Chip tones: what a chip is about.
const TONES: Dictionary[StringName, Color] = {
	&"SeChipCamera": Color("6f9ccf"), &"SeChipPerformance": Color("a08cd0"),
	&"SeChipMove": Color("6bb8ae"), &"SeChipSound": Color("c9a66b"),
	&"SeChipPlain": Color("8f99a8"),
}


## Adds the variations to [param theme] (one from [method SeStyle.build_theme]).
static func add_to(theme: Theme, editor_theme: Theme) -> void:
	var base: Color = Color("20242b")
	var font: Color = Color("c9d1db")
	if editor_theme.has_color(&"base_color", &"Editor"):
		base = editor_theme.get_color(&"base_color", &"Editor")
	if editor_theme.has_color(&"font_color", &"Editor"):
		font = editor_theme.get_color(&"font_color", &"Editor")
	var fill: Color = base.lerp(font, 0.055)
	var edge: Color = base.lerp(font, 0.14)
	_panel(theme, &"SeEntry", _box(fill, edge, 1))
	_panel(theme, &"SeEntryHover", _box(base.lerp(font, 0.085), base.lerp(font, 0.24), 1))
	_panel(theme, &"SeEntrySelected", _box(base.lerp(SeStyle.EMBER, 0.08), SeStyle.EMBER, 1))
	_panel(theme, &"SeEntryNow", _box(base.lerp(SeStyle.EMBER, 0.2), SeStyle.EMBER, 2))
	for tone: StringName in TONES:
		_chip(theme, tone, base, font, TONES[tone], false)
	# An offer to add something: no fill, dim.
	_chip(theme, &"SeChipGhost", base, font, base.lerp(font, 0.4), true)
	# A section's pill, and the chosen one.
	_pill(theme, &"SePill", base.lerp(font, 0.05), edge, Color(font, 0.7))
	_pill(theme, &"SePillOn", base.lerp(font, 0.18), base.lerp(font, 0.35), Color.WHITE)
	theme.set_type_variation(&"SeWords", &"Label")
	theme.set_color(&"font_color", &"SeWords", font.lerp(Color.WHITE, 0.55))
	theme.set_type_variation(&"SeComment", &"Label")
	theme.set_color(&"font_color", &"SeComment", Color(font, 0.45))
	if editor_theme.has_font_size(&"main_size", &"EditorFonts"):
		var size: int = editor_theme.get_font_size(&"main_size", &"EditorFonts")
		theme.set_font_size(&"font_size", &"SeComment", size - SeStyle.px(2))


static func _box(fill: Color, border: Color, width: int, radius: int = SeStyle.RADIUS_CARD,
		margin_x: int = SeStyle.SPACE_S, margin_y: int = SeStyle.SPACE_XS) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(SeStyle.px(radius))
	box.border_color = border
	box.set_border_width_all(SeStyle.px(width))
	box.content_margin_left = SeStyle.px(margin_x)
	box.content_margin_right = SeStyle.px(margin_x)
	box.content_margin_top = SeStyle.px(margin_y)
	box.content_margin_bottom = SeStyle.px(margin_y)
	return box


static func _panel(theme: Theme, variation: StringName, box: StyleBox) -> void:
	theme.set_type_variation(variation, &"PanelContainer")
	theme.set_stylebox(&"panel", variation, box)


static func _chip(theme: Theme, variation: StringName, base: Color, font: Color, tone: Color,
		ghost: bool) -> void:
	theme.set_type_variation(variation, &"Button")
	var fill: Color = Color.TRANSPARENT if ghost else base.lerp(tone, 0.1)
	var border: Color = base.lerp(tone, 0.55)
	var text: Color = font.lerp(Color.WHITE, 0.1) if ghost else tone.lerp(Color.WHITE, 0.45)
	if ghost:
		text = Color(font, 0.6)
	for state: Array in [[&"normal", fill], [&"hover", base.lerp(tone, 0.22)],
			[&"pressed", base.lerp(tone, 0.3)], [&"disabled", fill]]:
		var key: StringName = state[0]
		var colour: Color = state[1]
		theme.set_stylebox(key, variation, _box(colour, border, 1, 10, SeStyle.SPACE_S, 1))
	theme.set_stylebox(&"focus", variation,
			_box(Color.TRANSPARENT, Color(SeStyle.EMBER, 0.7), 1, 10, SeStyle.SPACE_S, 1))
	for colour_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_focus_color", &"font_hover_pressed_color", &"icon_normal_color",
			&"icon_hover_color", &"icon_pressed_color", &"icon_focus_color"]:
		theme.set_color(colour_name, variation, text)
	theme.set_color(&"font_disabled_color", variation, Color(text, 0.5))
	theme.set_constant(&"h_separation", variation, SeStyle.px(SeStyle.SPACE_XS))
	if theme.default_font_size > 0:
		theme.set_font_size(&"font_size", variation, theme.default_font_size - SeStyle.px(1))


static func _pill(theme: Theme, variation: StringName, fill: Color, border: Color,
		text: Color) -> void:
	theme.set_type_variation(variation, &"Button")
	var box: StyleBoxFlat = _box(fill, border, 1, 11, SeStyle.SPACE_M, 1)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		theme.set_stylebox(state, variation, box)
	theme.set_stylebox(&"focus", variation,
			_box(Color.TRANSPARENT, Color(SeStyle.EMBER, 0.7), 1, 11, SeStyle.SPACE_M, 1))
	for colour_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_focus_color", &"font_hover_pressed_color"]:
		theme.set_color(colour_name, variation, text)
