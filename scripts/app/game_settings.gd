class_name GameSettings
extends RefCounted
## Sound, screen and picture settings, in one place so the title screen and
## the pause screen can't disagree. They are kept in [member path] and come
## back the next time the game starts ([method load_saved], from the
## [WindowToggle] autoload) (#669). How much of the world is drawn (shadows,
## small stones' shadows, draw distance, #714) is put into the world by
## [PictureDetail].

## The bus every sound ends up on.
const MASTER_BUS: int = 0
## The render scales offered, as shares of the window's size, sharpest first.
## The 3D world is drawn this much bigger or smaller than the window, then
## fitted to it; menus and words are always drawn sharp.
const RENDER_SCALES: PackedFloat32Array = [1.5, 1.25, 1.0]
## The frame-rate caps offered, in frames a second; 0 is no cap.
const FRAME_CAPS: PackedInt32Array = [0, 120, 60]
## The shadow levels offered, fullest first (#714). High is every scene's sun
## as it was made; the others are [PictureDetail]'s.
const SHADOW_LEVELS: PackedStringArray = ["High", "Medium", "Low", "Off"]
## The draw distances offered, farthest first (#714): how far away small
## pieces of the island stop being drawn ([PictureDetail]).
const DRAW_DISTANCES: PackedStringArray = ["Far", "Medium", "Near"]
const _AUDIO: String = "audio"
const _DISPLAY: String = "display"

## Where the settings are kept between runs. Empty keeps nothing: the tests
## set it so, so they never touch the player's own.
static var path: String = "user://settings.cfg"

## The HUD and hit effects read these even in scenes without a player.
static var steady_hud: bool = false
static var high_contrast: bool = false
## What isn't needed on the HUD fades out while you explore ([HudPresence]).
static var hud_fades: bool = true
## The player has used the button that shows it all, so needn't be told of it.
static var knows_show_hud: bool = false

static var _talking: float = 1.0
static var _shadow_level: int = 0
static var _stone_shadows: bool = true
static var _draw_distance: int = 0


## How loud the game is, from 0 to 1. 0 while it's muted.
static func volume() -> float:
	if AudioServer.is_bus_mute(MASTER_BUS):
		return 0.0
	return AudioServer.get_bus_volume_linear(MASTER_BUS)


## Sets how loud the game is, from 0 to 1. 0 mutes it; anything else unmutes.
static func set_volume(value: float) -> void:
	_set_volume(value)
	save()


## Mutes the game, or brings it back.
static func toggle_sound() -> void:
	AudioServer.set_bus_mute(MASTER_BUS, not AudioServer.is_bus_mute(MASTER_BUS))
	save()


## How loud the beeps are when people talk ([TalkingBeeps]), from 0 (off) to 1.
static func talking() -> float:
	return _talking


static func set_talking(value: float) -> void:
	_talking = clampf(value, 0.0, 1.0)
	save()


static func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return WindowToggle.next_mode(mode) == DisplayServer.WINDOW_MODE_WINDOWED


static func toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(WindowToggle.next_mode(DisplayServer.window_get_mode()))
	save()


## The render scale the game is drawn at now (see [constant RENDER_SCALES]).
static func render_scale() -> float:
	var root: Window = _root()
	return root.scaling_3d_scale if root != null else default_render_scale()


## The render scale set in the project (the sharpest, #449).
static func default_render_scale() -> float:
	return ProjectSettings.get_setting("rendering/scaling_3d/scale", 1.0)


static func set_render_scale(scale: float) -> void:
	_set_render_scale(scale)
	save()


## Moves on to the next render scale offered, round to the first after the last.
static func next_render_scale() -> void:
	set_render_scale(RENDER_SCALES[(_index_of_scale(render_scale()) + 1) % RENDER_SCALES.size()])


## "Render scale: 150%".
static func render_scale_text() -> String:
	return "Render scale: %d%%" % roundi(render_scale() * 100.0)


## The frame-rate cap now, in frames a second; 0 is none.
static func frame_cap() -> int:
	return Engine.max_fps


static func set_frame_cap(fps: int) -> void:
	Engine.max_fps = maxi(fps, 0)
	save()


## Moves on to the next cap offered, round to the first after the last.
static func next_frame_cap() -> void:
	var at: int = FRAME_CAPS.find(frame_cap())
	set_frame_cap(FRAME_CAPS[(at + 1) % FRAME_CAPS.size()])


## "Frame rate cap: Off", or "Frame rate cap: 60".
static func frame_cap_text() -> String:
	return "Frame rate cap: %s" % ("Off" if frame_cap() == 0 else str(frame_cap()))


## Which of [constant SHADOW_LEVELS] the shadows are at now.
static func shadow_level() -> int:
	return _shadow_level


static func set_shadow_level(level: int) -> void:
	_shadow_level = clampi(level, 0, SHADOW_LEVELS.size() - 1)
	PictureDetail.apply()
	save()


## Moves on to the next shadow level offered, round to the first after the last.
static func next_shadow_level() -> void:
	set_shadow_level((_shadow_level + 1) % SHADOW_LEVELS.size())


## "Shadows: High".
static func shadows_text() -> String:
	return "Shadows: %s" % SHADOW_LEVELS[_shadow_level]


## Whether the paths' pebbles and stepping stones cast shadows.
static func stone_shadows() -> bool:
	return _stone_shadows


static func set_stone_shadows(on: bool) -> void:
	_stone_shadows = on
	PictureDetail.apply()
	save()


static func toggle_stone_shadows() -> void:
	set_stone_shadows(not _stone_shadows)


## "Pebble shadows: On".
static func stone_shadows_text() -> String:
	return "Pebble shadows: %s" % ("On" if _stone_shadows else "Off")


## Which of [constant DRAW_DISTANCES] the draw distance is at now.
static func draw_distance() -> int:
	return _draw_distance


static func set_draw_distance(level: int) -> void:
	_draw_distance = clampi(level, 0, DRAW_DISTANCES.size() - 1)
	PictureDetail.apply()
	save()


## Moves on to the next draw distance offered, round to the first after the last.
static func next_draw_distance() -> void:
	set_draw_distance((_draw_distance + 1) % DRAW_DISTANCES.size())


## "Draw distance: Far".
static func draw_distance_text() -> String:
	return "Draw distance: %s" % DRAW_DISTANCES[_draw_distance]


## Apply both preferences together. Controls that normally sleep redraw once.
static func set_interface(steady: bool, contrast: bool) -> void:
	steady_hud = steady
	high_contrast = contrast
	save()
	_refresh_interface()


## Whether to fade what isn't needed now. High contrast wants it all in sight.
static func fades_hud() -> bool:
	return hud_fades and not high_contrast


static func toggle_hud_fades() -> void:
	hud_fades = not hud_fades
	save()


## "HUD: Fades away", or that high contrast is keeping it on.
static func hud_text() -> String:
	if high_contrast:
		return "HUD: Always on (high contrast)"
	return "HUD: %s" % ("Fades away" if hud_fades else "Always on")


static func learn_show_hud() -> void:
	if not knows_show_hud:
		knows_show_hud = true
		save()


static func _refresh_interface() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(&"interface_preferences", &"refresh_interface")


## Writes the settings as they are now to [member path] (nothing if it's empty).
static func save() -> void:
	if path.is_empty():
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value(_AUDIO, "volume", AudioServer.get_bus_volume_linear(MASTER_BUS))
	file.set_value(_AUDIO, "muted", AudioServer.is_bus_mute(MASTER_BUS))
	file.set_value(_AUDIO, "talking", _talking)
	file.set_value("interface", "steady", steady_hud)
	file.set_value("interface", "contrast", high_contrast)
	file.set_value("interface", "hud_fades", hud_fades)
	file.set_value("interface", "knows_show_hud", knows_show_hud)
	file.set_value(_DISPLAY, "fullscreen", is_fullscreen())
	file.set_value(_DISPLAY, "render_scale", render_scale())
	file.set_value(_DISPLAY, "frame_cap", frame_cap())
	file.set_value(_DISPLAY, "shadows", SHADOW_LEVELS[_shadow_level])
	file.set_value(_DISPLAY, "stone_shadows", _stone_shadows)
	file.set_value(_DISPLAY, "draw_distance", DRAW_DISTANCES[_draw_distance])
	var error: Error = file.save(path)
	if error != OK:
		push_warning("GameSettings: can't save %s (%s)" % [path, error_string(error)])


## Puts back the settings kept in [member path], if there are any. Fullscreen
## only in a build: run from the editor, the game keeps to its window.
static func load_saved() -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var file: ConfigFile = ConfigFile.new()
	if file.load(path) != OK:
		return
	steady_hud = _flag(file.get_value("interface", "steady", false))
	high_contrast = _flag(file.get_value("interface", "contrast", false))
	# As it is by default unless it plainly says otherwise.
	var fades: Variant = file.get_value("interface", "hud_fades", true)
	hud_fades = _flag(fades) if fades is bool else true
	knows_show_hud = _flag(file.get_value("interface", "knows_show_hud", false))
	_refresh_interface()
	_set_volume(_number(file.get_value(_AUDIO, "volume", 1.0), 1.0))
	AudioServer.set_bus_mute(MASTER_BUS, _flag(file.get_value(_AUDIO, "muted", false)))
	_talking = clampf(_number(file.get_value(_AUDIO, "talking", 1.0), 1.0), 0.0, 1.0)
	_set_render_scale(_number(file.get_value(_DISPLAY, "render_scale",
			default_render_scale()), default_render_scale()))
	var cap: int = roundi(_number(file.get_value(_DISPLAY, "frame_cap", 0), 0.0))
	Engine.max_fps = cap if FRAME_CAPS.has(cap) else 0
	_shadow_level = maxi(SHADOW_LEVELS.find(str(file.get_value(_DISPLAY, "shadows", ""))), 0)
	# Only a plain "off" takes them away: anything unreadable is the default.
	var stones: Variant = file.get_value(_DISPLAY, "stone_shadows", true)
	_stone_shadows = _flag(stones) if stones is bool else true
	_draw_distance = maxi(DRAW_DISTANCES.find(str(file.get_value(_DISPLAY, "draw_distance",
			""))), 0)
	PictureDetail.apply()
	if not OS.has_feature("editor") and file.has_section_key(_DISPLAY, "fullscreen"):
		var full: bool = _flag(file.get_value(_DISPLAY, "fullscreen"))
		if full != is_fullscreen():
			DisplayServer.window_set_mode(WindowToggle.next_mode(
					DisplayServer.window_get_mode()))


## Back to how the game starts with nothing saved: full volume, talking included, the project's
## render scale, no cap and the whole picture (#714). Fullscreen is left as
## it is.
static func restore_defaults() -> void:
	AudioServer.set_bus_mute(MASTER_BUS, false)
	AudioServer.set_bus_volume_linear(MASTER_BUS, 1.0)
	_talking = 1.0
	_set_render_scale(default_render_scale())
	Engine.max_fps = 0
	steady_hud = false
	high_contrast = false
	hud_fades = true
	knows_show_hud = false
	_refresh_interface()
	_shadow_level = 0
	_stone_shadows = true
	_draw_distance = 0
	PictureDetail.apply()


static func _set_volume(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(MASTER_BUS, is_zero_approx(clamped))
	# The level is kept under a mute, so unmuting comes back to it.
	if not is_zero_approx(clamped):
		AudioServer.set_bus_volume_linear(MASTER_BUS, clamped)


# Only the scales offered: anything else (an old file, a hand edit) is the
# nearest of them.
static func _set_render_scale(scale: float) -> void:
	var root: Window = _root()
	if root != null:
		root.scaling_3d_scale = RENDER_SCALES[_index_of_scale(scale)]


static func _index_of_scale(scale: float) -> int:
	var best: int = 0
	for i: int in RENDER_SCALES.size():
		if absf(RENDER_SCALES[i] - scale) < absf(RENDER_SCALES[best] - scale):
			best = i
	return best


# A number from the file, or [param fallback] if it holds something else.
static func _number(value: Variant, fallback: float) -> float:
	if value is float:
		var real: float = value
		return real
	if value is int:
		var whole: int = value
		return float(whole)
	return fallback


# A yes or no from the file; anything else is no.
static func _flag(value: Variant) -> bool:
	if value is bool:
		var flag: bool = value
		return flag
	return false


static func _root() -> Window:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root if tree != null else null
