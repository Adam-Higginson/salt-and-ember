class_name InputGlyphs
extends RefCounted
## What to call a button, for whatever the player last used: a key, the mouse, or a
## particular controller. Every prompt and menu asks here, so nothing else types a
## button name in. In words that are written down (a script, a scene, a .dlg file) a
## button is named by its action, as [code]{button:lock_on}[/code], and [method fill]
## puts its name in.
##
## A name is a character that every font of the game draws as that button's picture
## ([GlyphArt]), so it goes wherever words go: labels, drawn lines, dialogue.
## [method spoken] turns it back into letters ("RB", "Esc"). A button with no picture
## is named in letters.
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

## Names for what takes more than one action: the first is the keyboard's, the second
## the controller's.
const ALIASES: Dictionary[StringName, Array] = {
	# The chain launchers: the right mouse button, or the left trigger.
	&"aim": [&"interact", &"lock_on"],
	&"back": [&"ui_cancel", &"menu_back"],
}
## Walking and looking about: four actions or a whole stick, named as one.
const WALK: StringName = &"walk"
const LOOK: StringName = &"look"

const TOKEN_PATTERN: String = "\\{(?:button|press):([A-Za-z0-9_]*)\\}"

## Far into a private-use plane: the book's font has letters of its own from U+E000.
const _FIRST_PICTURE: int = 0xF0000
## The pictures are drawn on a square this tall, standing this many of its own units to
## the letter size: a button comes out half as tall again as the letters round it.
const _DRAWN: float = 64.0
const _EM: float = 44.0
## How far the middle of a picture sits above the line the letters stand on, in [constant _EM].
const _LIFT: float = 0.35
const _VENDORS: Dictionary[int, Family] = {
	0x045e: Family.XBOX,
	0x054c: Family.PLAYSTATION,
	0x057e: Family.NINTENDO,
}
const _DPAD: Dictionary[int, String] = {
	JOY_BUTTON_DPAD_UP: "dpad_up",
	JOY_BUTTON_DPAD_DOWN: "dpad_down",
	JOY_BUTTON_DPAD_LEFT: "dpad_left",
	JOY_BUTTON_DPAD_RIGHT: "dpad_right",
}
const _XBOX: Dictionary[int, String] = {
	JOY_BUTTON_A: "xbox_a", JOY_BUTTON_B: "xbox_b",
	JOY_BUTTON_X: "xbox_x", JOY_BUTTON_Y: "xbox_y",
	JOY_BUTTON_LEFT_SHOULDER: "xbox_lb", JOY_BUTTON_RIGHT_SHOULDER: "xbox_rb",
	JOY_BUTTON_BACK: "xbox_view", JOY_BUTTON_START: "xbox_menu",
	JOY_BUTTON_LEFT_STICK: "stick_ls", JOY_BUTTON_RIGHT_STICK: "stick_rs",
}
const _PLAYSTATION: Dictionary[int, String] = {
	JOY_BUTTON_A: "ps_cross", JOY_BUTTON_B: "ps_circle",
	JOY_BUTTON_X: "ps_square", JOY_BUTTON_Y: "ps_triangle",
	JOY_BUTTON_LEFT_SHOULDER: "ps_l1", JOY_BUTTON_RIGHT_SHOULDER: "ps_r1",
	JOY_BUTTON_BACK: "ps_create", JOY_BUTTON_START: "ps_options",
	JOY_BUTTON_LEFT_STICK: "ps_l3", JOY_BUTTON_RIGHT_STICK: "ps_r3",
}
## By where they are: Nintendo's bottom button is its B.
const _NINTENDO: Dictionary[int, String] = {
	JOY_BUTTON_A: "switch_b", JOY_BUTTON_B: "switch_a",
	JOY_BUTTON_X: "switch_y", JOY_BUTTON_Y: "switch_x",
	JOY_BUTTON_LEFT_SHOULDER: "switch_l", JOY_BUTTON_RIGHT_SHOULDER: "switch_r",
	JOY_BUTTON_BACK: "switch_minus", JOY_BUTTON_START: "switch_plus",
	JOY_BUTTON_LEFT_STICK: "stick_ls", JOY_BUTTON_RIGHT_STICK: "stick_rs",
}
## The fonts words are drawn in, which all need the pictures.
const _FONTS: PackedStringArray = [
	"res://assets/fonts/dialogue_font.tres",
	"res://assets/fonts/book_font.tres",
	"res://assets/fonts/title_font.tres",
	"res://assets/fonts/IMFellEnglish-Regular.ttf",
	"res://assets/fonts/Kalam-Regular.ttf",
	# Speech bubbles are lettered from the file itself, not dialogue_font.tres.
	"res://assets/fonts/VarelaRound-Regular.ttf",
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
		return picture("stick_l") if on == Device.PAD else "".join([name_on(&"move_up", on),
				name_on(&"move_left", on), name_on(&"move_down", on),
				name_on(&"move_right", on)])
	if action == LOOK:
		return picture("stick_r" if on == Device.PAD else "mouse_move")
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


## Has [param node] draw its words with the button pictures smoothed: the project
## draws textures unsmoothed, which leaves a shrunken picture's lines ragged. A
## canvas layer has no drawing of its own, so there its children are told.
static func smooth(node: Node) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null:
		item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		return
	for child: Node in node.get_children():
		smooth(child)


## The name of a controller's button, for the family in hand.
static func pad_name(button: JoyButton) -> String:
	var names: Dictionary[int, String] = _XBOX
	match family():
		Family.PLAYSTATION:
			names = _PLAYSTATION
		Family.NINTENDO:
			names = _NINTENDO
	var id: String = _DPAD.get(button, names.get(button, ""))
	return picture(id) if not id.is_empty() else "Button %d" % button


## The name of a controller's left or right trigger.
static func trigger_name(right: bool) -> String:
	match family():
		Family.PLAYSTATION:
			return picture("ps_r2" if right else "ps_l2")
		Family.NINTENDO:
			return picture("switch_zr" if right else "switch_zl")
	return picture("xbox_rt" if right else "xbox_lt")


## The D-pad, the same on every controller.
static func dpad_name() -> String:
	return picture("dpad")


## A stick pushed about.
static func stick_name(right: bool) -> String:
	return picture("stick_r" if right else "stick_l")


## A mouse button, or the wheel.
static func mouse_button_name(index: MouseButton) -> String:
	match index:
		MOUSE_BUTTON_LEFT:
			return picture("mouse_left")
		MOUSE_BUTTON_RIGHT:
			return picture("mouse_right")
		MOUSE_BUTTON_MIDDLE:
			return picture("mouse_middle")
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			return picture("mouse_wheel")
	return "Mouse %d" % index


## The name of a key.
static func key_name(code: Key) -> String:
	var called: String = "Esc" if code == KEY_ESCAPE else OS.get_keycode_string(code)
	var id: String = "key_" + called.to_lower()
	return picture(id) if GlyphArt.PICTURES.has(id) else called


## The character that draws the picture [param id] of [GlyphArt].
static func picture(id: String) -> String:
	_install_pictures()
	var at: int = GlyphArt.PICTURES.keys().find(id)
	return String.chr(_FIRST_PICTURE + at) if at >= 0 else "?"


## [param text] with every button's picture said in letters, as in a log or a test.
static func spoken(text: String) -> String:
	var said: String = ""
	var ids: Array = GlyphArt.PICTURES.keys()
	for letter: String in text:
		if is_picture(letter):
			var id: String = ids[letter.unicode_at(0) - _FIRST_PICTURE]
			said += GlyphArt.WORDS[id]
		else:
			said += letter
	return said


## [param words] with each [code]{button:action}[/code] replaced by the button's name, and each
## [code]{press:action}[/code] by "press" and the name, or "hold" for one that wants holding.
static func fill(words: String, keys_only: bool = false) -> String:
	if not words.contains("{button:") and not words.contains("{press:"):
		return words
	var filled: String = words
	for found: RegExMatch in RegEx.create_from_string(TOKEN_PATTERN).search_all(words):
		var action: StringName = StringName(found.get_string(1))
		var said: String = name_of(action, keys_only)
		if found.get_string().begins_with("{press:"):
			# The pad's View is the journal when tapped, so the map wants it held.
			var held: bool = action == &"local_map" and on_pad() and not keys_only
			said = "%s %s" % ["hold" if held else "press", said]
		filled = filled.replace(found.get_string(), said)
	return filled


## Whether [param text] is one button's picture.
static func is_picture(text: String) -> bool:
	return text.length() == 1 and text.unicode_at(0) >= _FIRST_PICTURE \
			and text.unicode_at(0) < _FIRST_PICTURE + GlyphArt.PICTURES.size()


## Whether there is a button's picture anywhere in [param text].
static func has_picture(text: String) -> bool:
	for letter: String in text:
		if is_picture(letter):
			return true
	return false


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
					return stick_name(false)
				_:
					return stick_name(true)
	return "?"


static func _key_name(event: InputEventKey) -> String:
	var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE \
			else event.keycode
	return key_name(code)


# A small bitmap font of the pictures, which the game's fonts fall back on.
static func _install_pictures() -> void:
	if not _fonts.is_empty():
		return
	var images: Array[Image] = []
	for texture: Texture2D in GlyphArt.PICTURES.values():
		var image: Image = texture.get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		images.append(image)
	# Imported larger than drawn, to stay sharp on a big screen.
	var larger: float = images[0].get_height() / _DRAWN
	var em: int = roundi(_EM * larger)
	var pictures: FontFile = FontFile.new()
	pictures.fixed_size = em
	pictures.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	var size: Vector2i = Vector2i(em, 0)
	pictures.set_cache_ascent(0, em, em * 0.8)
	pictures.set_cache_descent(0, em, em * 0.25)
	for at: int in images.size():
		var drawn: Vector2 = Vector2(images[at].get_size())
		var code: int = _FIRST_PICTURE + at
		pictures.set_texture_image(0, size, at, images[at])
		pictures.set_glyph_advance(0, em, code, Vector2(drawn.x, 0))
		pictures.set_glyph_offset(0, size, code, Vector2(0, -em * _LIFT - drawn.y * 0.5))
		pictures.set_glyph_size(0, size, code, drawn)
		pictures.set_glyph_uv_rect(0, size, code, Rect2(Vector2.ZERO, drawn))
		pictures.set_glyph_texture_idx(0, size, code, at)
	for path: String in _FONTS:
		_fonts.append(load(path) as Font)
	_fonts.append(ThemeDB.fallback_font)
	for font: Font in _fonts:
		var fallbacks: Array[Font] = font.fallbacks
		fallbacks.append(pictures)
		font.fallbacks = fallbacks
