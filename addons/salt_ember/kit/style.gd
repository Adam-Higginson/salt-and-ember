@tool
class_name SeStyle
extends RefCounted
## The workspace's look, built from the editor's own theme (so fonts, sizes
## and colours follow Godot and the user's theme) plus the ember accent for
## our identity and primary actions. [method build_theme] makes one [Theme]
## the dock puts on itself; kit controls ask for their look by
## [code]theme_type_variation[/code], so nothing is styled inside an area.

## The ember accent: the active tab, the selection bar, the primary button.
const EMBER: Color = Color("e98a3c")
## Text on an ember-tinted surface.
const EMBER_TEXT: Color = Color("ffd9b8")
const OK: Color = Color("74c477")
const BAD: Color = Color("e36d6d")
const WARN: Color = Color("e7bd52")

const SPACE_XS: int = 4
const SPACE_S: int = 8
const SPACE_M: int = 12
const SPACE_L: int = 16
const ROW_HEIGHT: int = 28
const RADIUS_CONTROL: int = 4
const RADIUS_CARD: int = 6
## The dock's minimum width.
const DOCK_WIDTH: int = 280

## The editor's display scale: set once by the plugin.
static var scale: float = 1.0


## [param value] design pixels at the editor's scale.
static func px(value: int) -> int:
	return roundi(value * scale)


## The theme for our panels. [param editor_theme] may be empty (tests).
static func build_theme(editor_theme: Theme) -> Theme:
	var theme: Theme = Theme.new()
	var base: Color = _color(editor_theme, &"base_color", Color("20242b"))
	var font: Color = _color(editor_theme, &"font_color", Color("c9d1db"))
	var main_size: int = _font_size(editor_theme, &"main_size", 14)
	var bold: Font = editor_theme.get_font(&"bold", &"EditorFonts") \
			if editor_theme.has_font(&"bold", &"EditorFonts") else null
	var dim: Color = Color(font, 0.62)
	var warm: Color = base.lerp(EMBER, 0.11)
	var row: Color = base.lerp(font, 0.045)
	var row_hover: Color = base.lerp(font, 0.11)
	var edge: Color = base.lerp(font, 0.14)

	# The editor pads its labels: ours line up with the buttons and rows, and
	# have the whole of their width for text.
	theme.set_stylebox(&"normal", &"Label", StyleBoxEmpty.new())
	theme.set_stylebox(&"normal", &"RichTextLabel", StyleBoxEmpty.new())
	theme.set_stylebox(&"focus", &"RichTextLabel", StyleBoxEmpty.new())

	_label(theme, &"SeBrand", EMBER, main_size, bold)
	_label(theme, &"SeTitle", font.lerp(Color.WHITE, 0.4), main_size + px(1), bold)
	_label(theme, &"SeKicker", EMBER.lerp(font, 0.35), main_size - px(2), bold)
	_label(theme, &"SeHeading", dim, main_size - px(2), bold)
	_label(theme, &"SeSecondary", dim, main_size, null)
	_label(theme, &"SeSmall", dim, main_size - px(1), null)
	_label(theme, &"SeOk", OK, main_size - px(1), null)
	_label(theme, &"SeBad", BAD, main_size - px(1), null)
	_label(theme, &"SeUnsaved", EMBER, main_size - px(1), null)
	_label(theme, &"SeWarn", WARN, main_size, null)

	theme.set_type_variation(&"SeMeta", &"RichTextLabel")
	theme.set_color(&"default_color", &"SeMeta", dim)
	theme.set_font_size(&"normal_font_size", &"SeMeta", main_size - px(1))
	theme.set_font_size(&"bold_font_size", &"SeMeta", main_size - px(1))
	if bold != null:
		theme.set_font(&"bold_font", &"SeMeta", bold)

	_panel(theme, &"SeCard", _box(warm, warm.lerp(EMBER, 0.28), RADIUS_CARD, SPACE_M, SPACE_S))
	_panel(theme, &"SeRow", _box(row, Color.TRANSPARENT, RADIUS_CONTROL, SPACE_S, 0))
	_panel(theme, &"SeRowHover", _box(row_hover, Color.TRANSPARENT, RADIUS_CONTROL, SPACE_S, 0))
	var selected: StyleBoxFlat = _box(base.lerp(EMBER, 0.16), Color.TRANSPARENT, RADIUS_CONTROL,
			SPACE_S, 0)
	selected.border_color = EMBER
	selected.border_width_left = px(3)
	_panel(theme, &"SeRowSelected", selected)
	_panel(theme, &"SeBanner", _box(base.lerp(WARN, 0.18), base.lerp(WARN, 0.6), RADIUS_CARD,
			SPACE_M, SPACE_S))
	_panel(theme, &"SeNotice", _box(row, edge, RADIUS_CARD, SPACE_M, SPACE_M))
	var header: StyleBoxFlat = _box(base.lerp(EMBER, 0.09), Color.TRANSPARENT, 0, SPACE_S, SPACE_XS)
	header.border_color = edge
	header.border_width_bottom = px(1)
	_panel(theme, &"SeHeader", header)
	var footer: StyleBoxFlat = _box(base.darkened(0.12), Color.TRANSPARENT, 0, SPACE_S, SPACE_XS)
	footer.border_color = edge
	footer.border_width_top = px(1)
	_panel(theme, &"SeFooter", footer)

	_toggle(theme, font)
	_progress(theme, row_hover)

	_tab(theme, font, dim, main_size)
	_button(theme, &"SePrimary", base.lerp(EMBER, 0.2), base.lerp(EMBER, 0.3), EMBER, EMBER_TEXT)
	_button(theme, &"SeButton", row_hover, base.lerp(font, 0.18), edge, font)
	_button(theme, &"SeChip", row_hover, base.lerp(font, 0.18), edge, font, 12)
	_button(theme, &"SeFlat", Color.TRANSPARENT, row_hover, Color.TRANSPARENT, font)
	_button(theme, &"SeTile", row, row_hover, Color.TRANSPARENT, font)
	_button(theme, &"SeTileSelected", base.lerp(EMBER, 0.16), base.lerp(EMBER, 0.22), EMBER, EMBER_TEXT)
	_button(theme, &"SeTileNew", Color.TRANSPARENT, row_hover, base.lerp(font, 0.3), dim)
	return theme


static func _color(from: Theme, color_name: StringName, fallback: Color) -> Color:
	if from.has_color(color_name, &"Editor"):
		return from.get_color(color_name, &"Editor")
	return fallback


static func _font_size(from: Theme, size_name: StringName, fallback: int) -> int:
	if from.has_font_size(size_name, &"EditorFonts"):
		return from.get_font_size(size_name, &"EditorFonts")
	return px(fallback)


static func _box(fill: Color, border: Color, radius: int, margin_x: int, margin_y: int) \
		-> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(px(radius))
	box.content_margin_left = px(margin_x)
	box.content_margin_right = px(margin_x)
	box.content_margin_top = px(margin_y)
	box.content_margin_bottom = px(margin_y)
	if border.a > 0.0:
		box.border_color = border
		box.set_border_width_all(px(1))
	return box


static func _label(theme: Theme, variation: StringName, color: Color, size: int,
		font: Font) -> void:
	theme.set_type_variation(variation, &"Label")
	theme.set_color(&"font_color", variation, color)
	theme.set_font_size(&"font_size", variation, size)
	if font != null:
		theme.set_font(&"font", variation, font)


static func _panel(theme: Theme, variation: StringName, box: StyleBox) -> void:
	theme.set_type_variation(variation, &"PanelContainer")
	theme.set_stylebox(&"panel", variation, box)


# A tick box that lines up with the buttons beside it.
static func _toggle(theme: Theme, font: Color) -> void:
	theme.set_type_variation(&"SeToggle", &"CheckBox")
	theme.set_color(&"font_color", &"SeToggle", font)
	theme.set_constant(&"h_separation", &"SeToggle", px(SPACE_XS))
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		theme.set_stylebox(state, &"SeToggle", _box(Color.TRANSPARENT, Color.TRANSPARENT,
				RADIUS_CONTROL, SPACE_XS, SPACE_XS))


static func _progress(theme: Theme, track: Color) -> void:
	theme.set_type_variation(&"SeProgress", &"ProgressBar")
	theme.set_stylebox(&"background", &"SeProgress", _box(track, Color.TRANSPARENT, 2, 0, 0))
	theme.set_stylebox(&"fill", &"SeProgress", _box(EMBER, Color.TRANSPARENT, 2, 0, 0))


static func _button(theme: Theme, variation: StringName, fill: Color, hover: Color,
		border: Color, text: Color, radius: int = RADIUS_CONTROL) -> void:
	theme.set_type_variation(variation, &"Button")
	theme.set_stylebox(&"normal", variation, _box(fill, border, radius, SPACE_S, SPACE_XS))
	theme.set_stylebox(&"hover", variation, _box(hover, border, radius, SPACE_S, SPACE_XS))
	theme.set_stylebox(&"pressed", variation, _box(hover, EMBER, radius, SPACE_S, SPACE_XS))
	var off: StyleBoxFlat = _box(Color(fill, fill.a * 0.5), Color(border, border.a * 0.4), radius,
			SPACE_S, SPACE_XS)
	theme.set_stylebox(&"disabled", variation, off)
	var focus: StyleBoxFlat = _box(Color.TRANSPARENT, Color(EMBER, 0.7), radius, SPACE_S, SPACE_XS)
	theme.set_stylebox(&"focus", variation, focus)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_focus_color", &"font_hover_pressed_color"]:
		theme.set_color(state, variation, text)
	theme.set_color(&"font_disabled_color", variation, Color(text, 0.4))
	theme.set_constant(&"h_separation", variation, px(SPACE_XS))


# The area tabs: an icon over a short word, with an ember bar under the one shown.
static func _tab(theme: Theme, font: Color, dim: Color, main_size: int) -> void:
	theme.set_type_variation(&"SeTab", &"Button")
	var plain: StyleBoxFlat = _box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 1, SPACE_XS)
	var hover: StyleBoxFlat = _box(Color(font, 0.07), Color.TRANSPARENT, RADIUS_CONTROL, 1, SPACE_XS)
	var current: StyleBoxFlat = _box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 1, SPACE_XS)
	current.border_color = EMBER
	current.border_width_bottom = px(2)
	for state: StringName in [&"normal", &"disabled"]:
		theme.set_stylebox(state, &"SeTab", plain)
	theme.set_stylebox(&"hover", &"SeTab", hover)
	theme.set_stylebox(&"pressed", &"SeTab", current)
	theme.set_stylebox(&"hover_pressed", &"SeTab", current)
	theme.set_stylebox(&"focus", &"SeTab", StyleBoxEmpty.new())
	theme.set_color(&"font_color", &"SeTab", dim)
	theme.set_color(&"font_hover_color", &"SeTab", font)
	theme.set_color(&"font_pressed_color", &"SeTab", font.lerp(Color.WHITE, 0.4))
	theme.set_color(&"font_hover_pressed_color", &"SeTab", font.lerp(Color.WHITE, 0.4))
	theme.set_color(&"font_focus_color", &"SeTab", dim)
	theme.set_font_size(&"font_size", &"SeTab", main_size - px(2))
	theme.set_constant(&"h_separation", &"SeTab", 0)
