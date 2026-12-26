class_name InputGlyphs
extends RefCounted
## What to call a button, for whatever the player last used: a key, the mouse, or a
## particular controller. Every prompt and menu asks here, so nothing else types a
## button name in. In words that are written down (a script, a scene, a .dlg file) a
## button is named by its action, as [code]{button:lock_on}[/code], and [method fill]
## puts its name in.
##
## A name is usually letters ("RB", "Esc"). Where there is a picture for it
## ([constant PICTURES]) the name is one character that every font of the game draws as
## that picture, so it goes wherever words go: labels, drawn lines, dialogue.
##
## Controller buttons are matched by where they are, as Godot numbers them, not by
## what is printed on them. Nodes in [constant USERS] have [code]refresh_glyphs()[/code]
## called when the device or the controller changes.

enum Device { KEYBOARD_MOUSE, PAD }
## UNKNOWN is shown as Xbox.
enum Family { UNKNOWN, XBOX, PLAYSTATION, NINTENDO }

const USERS: StringName = &"glyph_users"
## How far a stick or trigger must move to count as using the controller, so a resting
## stick's drift doesn't switch the names.
const STICK_THRESHOLD: float = 0.5

## The pictures drawn in place of letters, by family and Godot's button number. A
## painted button replaces one here, or adds one, and no screen changes.
const PICTURES: Dictionary[String, Texture2D] = {
	"playstation_0": preload("res://assets/placeholder/hud/glyphs/ps_cross.svg"),
	"playstation_1": preload("res://assets/placeholder/hud/glyphs/ps_circle.svg"),
	"playstation_2": preload("res://assets/placeholder/hud/glyphs/ps_square.svg"),
	"playstation_3": preload("res://assets/placeholder/hud/glyphs/ps_triangle.svg"),
}

## Names for what takes more than one action: the first is the keyboard's, the second
## the controller's.
const ALIASES: Dictionary[StringName, Array] = {
	# The chain launchers: the right mouse button, or the left trigger.
	&"aim": [&"interact", &"lock_on"],
	&"back": [&"ui_cancel", &"menu_back"],
}
## Walking and looking about: four actions or a whole stick, named as one.
const WALK: StringName = &"walk"
## The D-pad is called this on every controller.
const DPAD: String = "D-pad"
const LOOK: StringName = &"look"

const TOKEN_PATTERN: String = "\\{button:([A-Za-z0-9_]*)\\}"

const _FIRST_PICTURE: int = 0xE000
const _PICTURE_SIZE: int = 64
const _VENDORS: Dictionary[int, Family] = {
	0x045e: Family.XBOX,
	0x054c: Family.PLAYSTATION,
	0x057e: Family.NINTENDO,
}
const _COMMON_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_DPAD_UP: "D-pad Up",
	JOY_BUTTON_DPAD_DOWN: "D-pad Down",
	JOY_BUTTON_DPAD_LEFT: "D-pad Left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad Right",
}
const _XBOX: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
}
const _PLAYSTATION: Dictionary[int, String] = {
	JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle",
	JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
	JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_BACK: "Create", JOY_BUTTON_START: "Options",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
}
const _NINTENDO: Dictionary[int, String] = {
	JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
	JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
	JOY_BUTTON_BACK: "-", JOY_BUTTON_START: "+",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
}
const _XBOX_COLOURS: Dictionary[String, Color] = {
	"A": Color("a6dfa5"), "B": Color("ff947c"), "X": Color("93d1ff"), "Y": Color("ffdc79"),
}
## The fonts words are drawn in, which all need the pictures.
const _FONTS: PackedStringArray = [
	"res://assets/fonts/dialogue_font.tres",
	"res://assets/fonts/book_font.tres",
	"res://assets/fonts/title_font.tres",
	"res://assets/fonts/IMFellEnglish-Regular.ttf",
	"res://assets/fonts/Kalam-Regular.ttf",
]

static var _device: Device = Device.KEYBOARD_MOUSE
static var _pad: int = 0
# The cursor's mode when the mouse was last seen to move.
static var _cursor: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
static var _families: Dictionary[int, Family] = {}
# Held so the pictures aren't lost when a font is dropped and read again.
static var _fonts: Array[Font] = []


## Starts listening, once, from the [code]Game[/code] autoload. The window hears every
## press before anything in the game can take it for itself.
static func watch(tree: SceneTree) -> void:
	_install_pictures()
	if not tree.root.window_input.is_connected(note):
		tree.root.window_input.connect(note)
		Input.joy_connection_changed.connect(connection_changed)


## Back to the keyboard with no controller known, as at start. For tests.
static func reset() -> void:
	_device = Device.KEYBOARD_MOUSE
	_pad = 0
	_cursor = Input.mouse_mode
	_families.clear()


## The last device used.
static func device() -> Device:
	return _device


static func on_pad() -> bool:
	return _device == Device.PAD


## Takes note of what [param event] was made with. Releases, key repeats, a mouse that
## didn't move (or was only moved by the game) and a drifting stick say nothing.
static func note(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		# Releasing a held key after picking up the pad is still pad play.
		if event.is_pressed() and not event.is_echo():
			_use(Device.KEYBOARD_MOUSE, _pad)
	elif event is InputEventMouseMotion:
		# Freeing or catching the cursor makes a movement nobody made, the first one
		# after the change, which mustn't take a pad's names away.
		var made_up: bool = Input.mouse_mode != _cursor
		_cursor = Input.mouse_mode
		if not made_up and not (event as InputEventMouseMotion).relative.is_zero_approx():
			_use(Device.KEYBOARD_MOUSE, _pad)
	elif event is InputEventJoypadButton:
		if event.is_pressed():
			_use(Device.PAD, event.device)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > STICK_THRESHOLD:
			_use(Device.PAD, event.device)


## A controller was plugged in or pulled out. Losing the one in use goes back to the
## keyboard.
static func connection_changed(id: int, connected: bool) -> void:
	_families.erase(id)
	if not connected and id == _pad and _device == Device.PAD:
		_device = Device.KEYBOARD_MOUSE
	changed()


## Which family a controller is, from what Godot knows of it: the maker's number
## ([method Input.get_joy_info] gives it as a decimal string), then its name.
static func detect(info: Dictionary, pad_name_given: String) -> Family:
	var vendor: int = str(info.get("vendor_id", "0")).to_int()
	if _VENDORS.has(vendor):
		return _VENDORS[vendor]
	var called: String = (pad_name_given + " " + str(info.get("raw_name", ""))).to_lower()
	for word: String in ["xbox", "xinput"]:
		if called.contains(word):
			return Family.XBOX
	for word: String in ["playstation", "dualsense", "dualshock", "sony", "ps3", "ps4", "ps5"]:
		if called.contains(word):
			return Family.PLAYSTATION
	for word: String in ["nintendo", "switch", "joy-con", "joycon"]:
		if called.contains(word):
			return Family.NINTENDO
	return Family.UNKNOWN


## Says what controller number [param id] is, without asking the system.
static func remember(id: int, family_found: Family) -> void:
	_families[id] = family_found
	changed()


## The family whose names are shown: the one chosen in Settings, or the controller's.
static func family() -> Family:
	var chosen: int = GameSettings.button_icons()
	if chosen > 0:
		return chosen as Family
	if not _families.has(_pad):
		# Asking about a controller that isn't there is an error.
		_families[_pad] = detect(Input.get_joy_info(_pad), Input.get_joy_name(_pad)) \
				if Input.get_connected_joypads().has(_pad) else Family.UNKNOWN
	return Family.XBOX if _families[_pad] == Family.UNKNOWN else _families[_pad]


## Has everything showing a button's name write it again.
static func changed() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(USERS, &"refresh_glyphs")


## Whether [param action] can be named: an action of the input map, or one of the
## names made here.
static func knows(action: StringName) -> bool:
	return action == WALK or action == LOOK or ALIASES.has(action) or InputMap.has_action(action)


## The name of [param action]'s button on device [param on]: on keyboard and mouse,
## the mouse button like "RMB" if there is one, otherwise the first key. With
## [param keys_only] a key is named before the mouse, for screens a click doesn't
## work on. "?" if nothing fits.
static func name_on(action: StringName, on: Device, keys_only: bool = false) -> String:
	if action == WALK:
		return "Left stick" if on == Device.PAD else "".join([name_on(&"move_up", on),
				name_on(&"move_left", on), name_on(&"move_down", on),
				name_on(&"move_right", on)])
	if action == LOOK:
		return "Right stick" if on == Device.PAD else "Mouse"
	if ALIASES.has(action):
		return name_on(_meant(action, on), on, keys_only)
	if not InputMap.has_action(action):
		return "?"
	if on == Device.PAD:
		return _pad_binding(action)
	var key: String = ""
	var mouse: String = ""
	var wheel: String = ""
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			var button: MouseButton = (event as InputEventMouseButton).button_index
			# Few think of the wheel as a button (#997): a key is named instead, if there
			# is one.
			if button >= MOUSE_BUTTON_MIDDLE and button <= MOUSE_BUTTON_WHEEL_RIGHT:
				wheel = mouse_button_name(button)
			elif mouse.is_empty():
				mouse = mouse_button_name(button)
		elif event is InputEventKey and key.is_empty():
			key = _key_name(event as InputEventKey)
	var order: Array[String] = [mouse, key, wheel]
	if keys_only:
		order = [key, mouse, wheel]
	for found: String in order:
		if not found.is_empty():
			return found
	return "?"


## The name of [param action]'s button on whatever was last used.
static func name_of(action: StringName, keys_only: bool = false) -> String:
	return name_on(action, _device, keys_only)


## The name of a controller's button, for the family in hand.
static func pad_name(button: JoyButton) -> String:
	var shown: Family = family()
	var picture: String = "%s_%d" % [str(Family.find_key(shown)).to_lower(), button]
	if PICTURES.has(picture):
		_install_pictures()
		return String.chr(_FIRST_PICTURE + PICTURES.keys().find(picture))
	var names: Dictionary[int, String] = _XBOX
	if shown == Family.PLAYSTATION:
		names = _PLAYSTATION
	elif shown == Family.NINTENDO:
		names = _NINTENDO
	return _COMMON_NAMES.get(button, names.get(button, "Button %d" % button))


## The name of a controller's left or right trigger.
static func trigger_name(right: bool) -> String:
	match family():
		Family.PLAYSTATION:
			return "R2" if right else "L2"
		Family.NINTENDO:
			return "ZR" if right else "ZL"
	return "RT" if right else "LT"


## The name of a key, for the few things read straight from the keyboard.
static func key_name(code: Key) -> String:
	return "Esc" if code == KEY_ESCAPE else OS.get_keycode_string(code)


## A stick pushed about, in two letters, where there's no room for more.
static func stick_short(right: bool) -> String:
	return "RS" if right else "LS"


## A short name for a mouse button.
static func mouse_button_name(index: MouseButton) -> String:
	match index:
		MOUSE_BUTTON_LEFT:
			return "LMB"
		MOUSE_BUTTON_RIGHT:
			return "RMB"
		MOUSE_BUTTON_MIDDLE:
			return "MMB"
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			return "Wheel"
	return "Mouse %d" % index


## [param words] with each [code]{button:action}[/code] replaced by the button's name.
static func fill(words: String, keys_only: bool = false) -> String:
	if not words.contains("{button:"):
		return words
	var filled: String = words
	for found: RegExMatch in RegEx.create_from_string(TOKEN_PATTERN).search_all(words):
		filled = filled.replace(found.get_string(),
				name_of(StringName(found.get_string(1)), keys_only))
	return filled


## Whether [param text] is one picture rather than letters.
static func is_picture(text: String) -> bool:
	return text.length() == 1 and text.unicode_at(0) >= _FIRST_PICTURE \
			and text.unicode_at(0) < _FIRST_PICTURE + PICTURES.size()


## Whether [param action] is on one of the four face buttons of the controller in use,
## which are drawn round.
static func is_face(action: StringName) -> bool:
	if not on_pad():
		return false
	var meant: StringName = _meant(action, Device.PAD)
	if not InputMap.has_action(meant):
		return false
	for event: InputEvent in InputMap.action_get_events(meant):
		if event is InputEventJoypadButton:
			return (event as InputEventJoypadButton).button_index <= JOY_BUTTON_Y
	return false


## The colour a keycap's [param text] is written in. Pictures keep their own, and only
## an Xbox pad's letters are coloured.
static func key_colour(text: String) -> Color:
	if is_picture(text):
		return Color.WHITE
	if on_pad() and family() == Family.XBOX:
		return _XBOX_COLOURS.get(text, HearthUI.IVORY)
	return HearthUI.IVORY


# The action [param action] stands for on [param on]: itself, unless it is an alias.
static func _meant(action: StringName, on: Device) -> StringName:
	if not ALIASES.has(action):
		return action
	var meant: Array = ALIASES[action]
	return str(meant[on])


static func _use(on: Device, id: int) -> void:
	if on == _device and id == _pad:
		return
	_device = on
	_pad = id
	changed()


static func _pad_binding(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			return pad_name((event as InputEventJoypadButton).button_index)
		if event is InputEventJoypadMotion:
			match (event as InputEventJoypadMotion).axis:
				JOY_AXIS_TRIGGER_LEFT:
					return trigger_name(false)
				JOY_AXIS_TRIGGER_RIGHT:
					return trigger_name(true)
				JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
					return "Left stick"
				_:
					return "Right stick"
	return "?"


static func _key_name(event: InputEventKey) -> String:
	var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE \
			else event.keycode
	return key_name(code)


# A small bitmap font of the pictures, which the game's fonts fall back on.
static func _install_pictures() -> void:
	if not _fonts.is_empty():
		return
	var pictures: FontFile = FontFile.new()
	pictures.fixed_size = _PICTURE_SIZE
	pictures.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	var size: Vector2i = Vector2i(_PICTURE_SIZE, 0)
	var ascent: float = _PICTURE_SIZE * 0.81
	pictures.set_cache_ascent(0, _PICTURE_SIZE, ascent)
	pictures.set_cache_descent(0, _PICTURE_SIZE, _PICTURE_SIZE - ascent)
	var at: int = 0
	for texture: Texture2D in PICTURES.values():
		var image: Image = texture.get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(_PICTURE_SIZE, _PICTURE_SIZE, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		var code: int = _FIRST_PICTURE + at
		pictures.set_texture_image(0, size, at, image)
		pictures.set_glyph_advance(0, _PICTURE_SIZE, code, Vector2(_PICTURE_SIZE, 0))
		pictures.set_glyph_offset(0, size, code, Vector2(0, -ascent))
		pictures.set_glyph_size(0, size, code, Vector2(_PICTURE_SIZE, _PICTURE_SIZE))
		pictures.set_glyph_uv_rect(0, size, code, Rect2(0, 0, _PICTURE_SIZE, _PICTURE_SIZE))
		pictures.set_glyph_texture_idx(0, size, code, at)
		at += 1
	for path: String in _FONTS:
		_fonts.append(load(path) as Font)
	_fonts.append(ThemeDB.fallback_font)
	for font: Font in _fonts:
		var fallbacks: Array[Font] = font.fallbacks
		fallbacks.append(pictures)
		font.fallbacks = fallbacks
