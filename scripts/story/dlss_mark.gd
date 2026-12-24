class_name DlssMark
extends CanvasLayer
## NVIDIA's logo as the game starts, which their licence asks of a game that
## carries DLSS (#962, docs/dlss.md). It shows only in a build with NVIDIA's
## files beside it: the logo travels with them, so a published build, which has
## neither, starts as it always did. Any key or button passes it by.

## The folder beside the game that holds NVIDIA's files.
const FOLDER: String = "nvidia"
const LOGO: String = "geforce_rtx_logo.png"
const LIBRARY: String = "nvngx_dlss.dll"
const CREDIT: String = "This game uses NVIDIA DLSS.\n" \
		+ "© NVIDIA Corporation. NVIDIA, GeForce RTX and DLSS are trademarks or registered " \
		+ "trademarks of NVIDIA Corporation in the U.S. and other countries."
const FADE: float = 0.4
const HOLD: float = 2.0
## How much of the screen's width the logo's picture takes. It has a white
## border of its own, so the screen behind it is white too.
const SHARE: float = 0.5
## The credit's letters, as a share of the screen's height.
const LETTERS: float = 0.022

var _passed: bool = false


## The folder NVIDIA's files would be in for this build.
static func folder() -> String:
	return OS.get_executable_path().get_base_dir().path_join(FOLDER)


## Whether [param where] has both DLSS and the logo to show for it.
static func is_carried(where: String) -> bool:
	return FileAccess.file_exists(where.path_join(LIBRARY)) \
			and FileAccess.file_exists(where.path_join(LOGO))


## Shows the logo from [param where] over [param parent], and comes back when it
## has gone. Does nothing if this build doesn't carry DLSS.
static func show_over(parent: Node, where: String = folder()) -> void:
	if not is_carried(where):
		return
	var picture: Image = Image.load_from_file(where.path_join(LOGO))
	if picture == null:
		return
	picture.generate_mipmaps()
	var mark: DlssMark = DlssMark.new()
	parent.add_child(mark)
	await mark._play(ImageTexture.create_from_image(picture))
	mark.queue_free()


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		_passed = true
		get_viewport().set_input_as_handled()


func _play(logo: Texture2D) -> void:
	layer = 100
	var back: ColorRect = ColorRect.new()
	back.color = Color.WHITE
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var shown: Control = Control.new()
	shown.set_anchors_preset(Control.PRESET_FULL_RECT)
	shown.modulate.a = 0.0
	back.add_child(shown)
	var badge: TextureRect = TextureRect.new()
	badge.texture = logo
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.anchor_left = 0.5 - SHARE / 2.0
	badge.anchor_right = 0.5 + SHARE / 2.0
	badge.anchor_top = 0.2
	badge.anchor_bottom = 0.7
	shown.add_child(badge)
	var words: Label = Label.new()
	words.text = CREDIT
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_font_override(&"font", ThemeDB.fallback_font)
	words.add_theme_font_size_override(&"font_size",
			maxi(roundi(get_viewport().get_visible_rect().size.y * LETTERS), 6))
	words.add_theme_color_override(&"font_color", Color(0.25, 0.25, 0.25))
	words.anchor_left = 0.15
	words.anchor_right = 0.85
	words.anchor_top = 0.78
	words.anchor_bottom = 0.95
	shown.add_child(words)
	await _fade(shown, 1.0)
	var left: float = HOLD
	while left > 0.0 and not _passed:
		await get_tree().process_frame
		left -= get_process_delta_time()
	await _fade(shown, 0.0)


func _fade(what: Control, to: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(what, ^"modulate:a", to, 0.05 if _passed else FADE)
	await tween.finished
