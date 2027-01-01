class_name GameSettings
extends RefCounted
## Sound, screen and picture settings, in one place so the title screen and
## the pause screen can't disagree. They are kept in [member path] and come
## back the next time the game starts ([method load_saved], from the
## [WindowToggle] autoload) (#669). How much of the world is drawn (shadows,
## draw distance, #714; lamp shadows, grass, effects, #928) is put into the
## world by [PictureDetail]. A [GraphicsPreset] sets the picture in one go.

## The bus every sound ends up on.
const MASTER_BUS: int = 0
## The render scales offered, as shares of the window's size, sharpest first.
## The 3D world is drawn this much bigger or smaller than the window, then
## fitted to it; menus and words are always drawn sharp. Below 1 it is fitted
## with FSR, which sharpens as it enlarges (#928).
const RENDER_SCALES: PackedFloat32Array = [1.5, 1.25, 1.0, 0.77, 0.67, 0.5]
## How gently FSR sharpens, from 0 (hardest) to 2. Any harder and it picks the
## grain out of the plaster and stone as speckles.
const FSR_SOFTNESS: float = 2.0
## The frame-rate caps offered, in frames a second; 0 is no cap.
const FRAME_CAPS: PackedInt32Array = [0, 120, 60, 30]
## The shadow levels offered, fullest first (#714). High reaches as
## far as each scene's sun was made to; the others are [PictureDetail]'s.
const SHADOW_LEVELS: PackedStringArray = ["High", "Medium", "Low", "Off"]
## The draw distances offered, farthest first (#714): how far away small
## pieces of the island stop being drawn ([PictureDetail]).
const DRAW_DISTANCES: PackedStringArray = ["Far", "Medium", "Near"]
## How far off grass still grows, farthest first (#928, [IslandGrass]).
const GRASS_REACHES: PackedStringArray = ["Far", "Medium", "Near"]
## How finely fog, contact shading and far-off models are worked out, finest
## first (#928, [PictureDetail]).
const EFFECT_LEVELS: PackedStringArray = ["Full", "Reduced"]
## Nodes in this group draw a 3D view of their own beside the main one, and have
## [code]refit_view()[/code] called when [method view_scale] may have changed.
const VIEWS: StringName = &"world_views"
## The button names offered. After Automatic they are in the order of
## [enum InputGlyphs.Family], for a controller that says it is something else (Steam and
## some adapters do).
const BUTTON_ICONS: PackedStringArray = ["Automatic", "Xbox", "PlayStation", "Nintendo"]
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
static var _button_icons: int = 0
static var _shadow_level: int = 0
static var _stone_shadows: bool = true
static var _draw_distance: int = 0
static var _lamp_shadows: bool = true
static var _grass: int = 0
static var _effects: int = 0
## The player's own render scale, while DLSS has the say over the real one.
static var _own_scale: float = default_render_scale()
## The height of the resolution chosen for fullscreen, or [constant Resolution.NATIVE].
static var _resolution: int = Resolution.NATIVE
## The window size chosen, or zero for the one the game opens with.
static var _window: Vector2i = Vector2i.ZERO
## The part of the screen's height the resolution now in force comes to.
static var _share: float = 1.0
## DLSS was just turned off, and the addon hasn't let go of the scale yet.
static var _letting_go: bool = false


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
	if not is_fullscreen():
		_put_window()
	save()


## Moves on to the next resolution offered. In fullscreen it does nothing while
## DLSS decides how big the world is drawn.
static func next_resolution() -> void:
	var screen: Vector2i = _screen()
	if screen == Vector2i.ZERO:
		_window = Resolution.next_window(DisplayServer.window_get_size(), _room())
		_put_window()
		save()
	elif not _dlss_decides():
		set_resolution(Resolution.next_height(_resolution, screen))


## Chooses the resolution for fullscreen by its [param height].
static func set_resolution(height: int) -> void:
	_resolution = height if Resolution.HEIGHTS.has(height) else Resolution.NATIVE
	_set_render_scale(render_scale())
	save()


## "Resolution: 1920x1080", or that DLSS decides it.
static func resolution_text() -> String:
	var screen: Vector2i = _screen()
	if screen == Vector2i.ZERO:
		return "Resolution: %s" % Resolution.words(DisplayServer.window_get_size())
	if _dlss_decides():
		return "Resolution: Set by DLSS"
	return "Resolution: %s" % Resolution.words(Resolution.size_for(_resolution, screen))


## Fits the resolution to the screen again, once the game covers a different one
## or none. Leaves the scale alone if nothing about it changes.
static func refit() -> void:
	if _dlss_decides() or _letting_go:
		return
	if not is_equal_approx(_share_now(), _share):
		_set_render_scale(_own_scale)


## The render scale the player chose (see [constant RENDER_SCALES]). It is what
## the game is drawn at, as a share of the resolution, unless [Dlss] is on: then
## this one waits its turn.
static func render_scale() -> float:
	if Dlss.is_on() or _letting_go or _share < 1.0:
		return _own_scale
	var root: Window = _root()
	return root.scaling_3d_scale if root != null else default_render_scale()


## The render scale set in the project (the sharpest, #449).
static func default_render_scale() -> float:
	return ProjectSettings.get_setting("rendering/scaling_3d/scale", 1.0)


static func set_render_scale(scale: float) -> void:
	_set_render_scale(scale)
	save()


## How big a 3D view of its own (a [StageView], a [PortalWindow]) should be drawn,
## as a share of the window: as big as the main one, but never over 1 (#1019).
## DLSS only works on the main one, so while it is on these copy its size.
static func view_scale() -> float:
	if _dlss_decides():
		return Dlss.share(_drawn())
	return minf(_own_scale * _share, 1.0)


## Has [param view] drawn at [method view_scale] and enlarged as the main one is.
static func fit_view(view: Viewport) -> void:
	_put_scale(view, view_scale())


## Moves on to the next render scale offered, round to the first after the last.
## Does nothing while DLSS decides it.
static func next_render_scale() -> void:
	if _dlss_decides():
		return
	set_render_scale(RENDER_SCALES[(_index_of_scale(render_scale()) + 1) % RENDER_SCALES.size()])


## "Render scale: 150%", "Render scale: 67% (FSR)", or that DLSS decides it.
static func render_scale_text() -> String:
	if _dlss_decides():
		return "Render scale: Set by DLSS"
	return "Render scale: %d%%%s" % [roundi(render_scale() * 100.0),
			" (FSR)" if render_scale() * _share < 1.0 else ""]


## Moves on to the next DLSS mode ([constant Dlss.MODES]), round to Off after the
## last. The presets leave it alone, like the frame-rate cap.
static func next_dlss() -> void:
	set_dlss((Dlss.mode() + 1) % Dlss.MODES.size())


static func set_dlss(mode: int) -> void:
	_set_dlss(mode)
	save()


## "NVIDIA DLSS: Quality", or that Auto is leaving it off in a small window.
static func dlss_text() -> String:
	return "NVIDIA DLSS: %s%s" % [Dlss.MODES[Dlss.mode()],
			" (now off)" if Dlss.is_resting(_drawn()) else ""]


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


## Whether lamps cast shadows. The sun has its own setting, and a light whose
## shadow is part of the story always casts it ([method PictureDetail.shade_lamp]).
static func lamp_shadows() -> bool:
	return _lamp_shadows


static func set_lamp_shadows(on: bool) -> void:
	_lamp_shadows = on
	PictureDetail.apply()
	save()


static func toggle_lamp_shadows() -> void:
	set_lamp_shadows(not _lamp_shadows)


## "Lamp shadows: On".
static func lamp_shadows_text() -> String:
	return "Lamp shadows: %s" % ("On" if _lamp_shadows else "Off")


## Which of [constant GRASS_REACHES] the grass is at now.
static func grass() -> int:
	return _grass


static func set_grass(level: int) -> void:
	_grass = clampi(level, 0, GRASS_REACHES.size() - 1)
	PictureDetail.apply()
	save()


## Moves on to the next grass reach offered, round to the first after the last.
static func next_grass() -> void:
	set_grass((_grass + 1) % GRASS_REACHES.size())


## "Grass: Far".
static func grass_text() -> String:
	return "Grass: %s" % GRASS_REACHES[_grass]


## Which of [constant EFFECT_LEVELS] the effects are at now.
static func effects() -> int:
	return _effects


static func set_effects(level: int) -> void:
	_effects = clampi(level, 0, EFFECT_LEVELS.size() - 1)
	PictureDetail.apply()
	save()


## Moves on to the next effects level offered, round to the first after the last.
static func next_effects() -> void:
	set_effects((_effects + 1) % EFFECT_LEVELS.size())


## "Effects: Full".
static func effects_text() -> String:
	return "Effects: %s" % EFFECT_LEVELS[_effects]


## Puts everything [param preset] covers in force at once, and keeps it.
static func use_preset(preset: GraphicsPreset) -> void:
	_put_preset(preset)
	save()


## Which of [constant BUTTON_ICONS] is chosen; 0 goes by the controller.
static func button_icons() -> int:
	return _button_icons


static func set_button_icons(chosen: int) -> void:
	_button_icons = clampi(chosen, 0, BUTTON_ICONS.size() - 1)
	save()
	InputGlyphs.changed()


static func next_button_icons() -> void:
	set_button_icons((_button_icons + 1) % BUTTON_ICONS.size())


## "Button icons: Automatic".
static func button_icons_text() -> String:
	return "Button icons: %s" % BUTTON_ICONS[_button_icons]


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
	file.set_value("interface", "button_icons", BUTTON_ICONS[_button_icons])
	file.set_value(_DISPLAY, "fullscreen", is_fullscreen())
	file.set_value(_DISPLAY, "resolution", _resolution)
	file.set_value(_DISPLAY, "window", _window)
	file.set_value(_DISPLAY, "render_scale", render_scale())
	file.set_value(_DISPLAY, "dlss", Dlss.MODES[Dlss.mode()])
	file.set_value(_DISPLAY, "frame_cap", frame_cap())
	file.set_value(_DISPLAY, "shadows", SHADOW_LEVELS[_shadow_level])
	file.set_value(_DISPLAY, "stone_shadows", _stone_shadows)
	file.set_value(_DISPLAY, "draw_distance", DRAW_DISTANCES[_draw_distance])
	file.set_value(_DISPLAY, "lamp_shadows", _lamp_shadows)
	file.set_value(_DISPLAY, "grass", GRASS_REACHES[_grass])
	file.set_value(_DISPLAY, "effects", EFFECT_LEVELS[_effects])
	var error: Error = file.save(path)
	if error != OK:
		push_warning("GameSettings: can't save %s (%s)" % [path, error_string(error)])


## Puts back the settings kept in [member path]. With none kept, a build starts
## on the preset that suits the graphics card (#928). Run from the editor, the
## game keeps the whole picture, so what is built and photographed there is the
## same on every computer, and keeps to its window.
static func load_saved() -> void:
	if path.is_empty():
		return
	if not FileAccess.file_exists(path):
		if not OS.has_feature("editor"):
			_put_preset(GraphicsPreset.to_start_on(RenderingServer.get_video_adapter_type()))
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
	_button_icons = maxi(BUTTON_ICONS.find(str(file.get_value("interface", "button_icons", ""))), 0)
	InputGlyphs.changed()
	_refresh_interface()
	_set_volume(_number(file.get_value(_AUDIO, "volume", 1.0), 1.0))
	AudioServer.set_bus_mute(MASTER_BUS, _flag(file.get_value(_AUDIO, "muted", false)))
	_talking = clampf(_number(file.get_value(_AUDIO, "talking", 1.0), 1.0), 0.0, 1.0)
	var height: int = roundi(_number(file.get_value(_DISPLAY, "resolution", 0), 0.0))
	_resolution = height if Resolution.HEIGHTS.has(height) else Resolution.NATIVE
	var window: Variant = file.get_value(_DISPLAY, "window", Vector2i.ZERO)
	_window = window if window is Vector2i else Vector2i.ZERO
	if not Resolution.WINDOWS.has(_window):
		_window = Vector2i.ZERO
	_set_render_scale(_number(file.get_value(_DISPLAY, "render_scale",
			default_render_scale()), default_render_scale()))
	_set_dlss(Dlss.MODES.find(str(file.get_value(_DISPLAY, "dlss", ""))))
	var cap: int = roundi(_number(file.get_value(_DISPLAY, "frame_cap", 0), 0.0))
	Engine.max_fps = cap if FRAME_CAPS.has(cap) else 0
	_shadow_level = maxi(SHADOW_LEVELS.find(str(file.get_value(_DISPLAY, "shadows", ""))), 0)
	# Only a plain "off" takes them away: anything unreadable is the default.
	var stones: Variant = file.get_value(_DISPLAY, "stone_shadows", true)
	_stone_shadows = _flag(stones) if stones is bool else true
	var lamps: Variant = file.get_value(_DISPLAY, "lamp_shadows", true)
	_lamp_shadows = _flag(lamps) if lamps is bool else true
	_grass = maxi(GRASS_REACHES.find(str(file.get_value(_DISPLAY, "grass", ""))), 0)
	_effects = maxi(EFFECT_LEVELS.find(str(file.get_value(_DISPLAY, "effects", ""))), 0)
	_draw_distance = maxi(DRAW_DISTANCES.find(str(file.get_value(_DISPLAY, "draw_distance",
			""))), 0)
	PictureDetail.apply()
	if not OS.has_feature("editor") and file.has_section_key(_DISPLAY, "fullscreen"):
		var full: bool = _flag(file.get_value(_DISPLAY, "fullscreen"))
		if full != is_fullscreen():
			DisplayServer.window_set_mode(WindowToggle.next_mode(
					DisplayServer.window_get_mode()))
		if not full:
			_put_window()


## Back to how the game was made: full volume, talking included, the project's
## render scale, no cap and the whole picture (#714). Fullscreen is left as
## it is.
static func restore_defaults() -> void:
	AudioServer.set_bus_mute(MASTER_BUS, false)
	AudioServer.set_bus_volume_linear(MASTER_BUS, 1.0)
	_talking = 1.0
	_set_dlss(Dlss.OFF)
	_resolution = Resolution.NATIVE
	_window = Vector2i.ZERO
	_set_render_scale(default_render_scale())
	Engine.max_fps = 0
	steady_hud = false
	high_contrast = false
	hud_fades = true
	knows_show_hud = false
	_button_icons = 0
	InputGlyphs.changed()
	_refresh_interface()
	_shadow_level = 0
	_stone_shadows = true
	_draw_distance = 0
	_lamp_shadows = true
	_grass = 0
	_effects = 0
	PictureDetail.apply()


static func _put_preset(preset: GraphicsPreset) -> void:
	_set_render_scale(preset.render_scale)
	_shadow_level = SHADOW_LEVELS.find(preset.shadows)
	_lamp_shadows = preset.lamp_shadows
	_stone_shadows = preset.stone_shadows
	_draw_distance = DRAW_DISTANCES.find(preset.draw_distance)
	_grass = GRASS_REACHES.find(preset.grass)
	_effects = EFFECT_LEVELS.find(preset.effects)
	PictureDetail.apply()


static func _set_volume(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(MASTER_BUS, is_zero_approx(clamped))
	# The level is kept under a mute, so unmuting comes back to it.
	if not is_zero_approx(clamped):
		AudioServer.set_bus_volume_linear(MASTER_BUS, clamped)


# Whether DLSS, and not the player's own scale, says how big the world is drawn.
static func _dlss_decides() -> bool:
	return Dlss.is_on() and not Dlss.is_resting(_drawn())


# The screen the game covers, or zero in a window.
static func _screen() -> Vector2i:
	if Resolution.stand_in != Vector2i.ZERO:
		return Resolution.stand_in
	var root: Window = _root()
	return root.size if root != null and is_fullscreen() else Vector2i.ZERO


static func _share_now() -> float:
	var screen: Vector2i = _screen()
	return 1.0 if screen == Vector2i.ZERO else Resolution.share(_resolution, screen)


# The biggest a window's inside can be with its frame still on the screen.
static func _room() -> Vector2i:
	return DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size \
			- _frame()


static func _frame() -> Vector2i:
	return DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()


# Makes the window the size chosen, in the middle of its screen. A size kept from
# a bigger screen that doesn't fit this one waits.
static func _put_window() -> void:
	var room: Vector2i = _room()
	if _window == Vector2i.ZERO or _window.x > room.x or _window.y > room.y:
		return
	# A maximised window has no size of its own.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_window)
	var area: Rect2i = DisplayServer.screen_get_usable_rect(
			DisplayServer.window_get_current_screen())
	var border: Vector2i = DisplayServer.window_get_position() \
			- DisplayServer.window_get_position_with_decorations()
	@warning_ignore("integer_division")
	DisplayServer.window_set_position(area.position + border + (room - _window) / 2)


# How big the finished picture is.
static func _drawn() -> Vector2i:
	var root: Window = _root()
	return Vector2i(root.get_texture().get_size()) if root != null else Vector2i.ZERO


# The player's own scale is put to the window again after a change, so turning
# DLSS off brings it back.
static func _set_dlss(mode: int) -> void:
	var own: float = render_scale()
	var was_on: bool = Dlss.is_on()
	Dlss.put(mode)
	_set_render_scale(own)
	if was_on and not Dlss.is_on() and not _letting_go:
		_take_scale_back()


# As it lets go, the addon puts back the scale it last noticed, and it doesn't
# notice one the same as its own (100% under DLAA). It does so at the end of the
# frame, so the player's own goes in again after that.
static func _take_scale_back() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_letting_go = true
	await tree.process_frame
	await tree.process_frame
	_letting_go = false
	_set_render_scale(_own_scale)


# Only the scales offered: anything else (an old file, a hand edit) is the
# nearest of them.
static func _set_render_scale(scale: float) -> void:
	_own_scale = RENDER_SCALES[_index_of_scale(scale)]
	var root: Window = _root()
	if root == null:
		return
	_share = _share_now()
	_put_scale(root, _own_scale * _share)
	root.get_tree().call_group(VIEWS, &"refit_view")


static func _put_scale(view: Viewport, scale: float) -> void:
	# FSR only enlarges, so it is off before the scale can go above 1.
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale
	# FSR 1 and not 2, which took half as much graphics time again (#928) and
	# can't tell how anything a shader moves, like the grass, has moved.
	view.fsr_sharpness = FSR_SOFTNESS
	if scale < 1.0:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR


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
