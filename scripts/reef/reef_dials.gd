class_name ReefDials
extends CanvasLayer
## F6 while the reef runs (#1143): the hour, where you are, the water, the swimming and how much is
## drawn, each on a dial that works at once. For trying things; nothing is saved. To keep a number,
## put it in data/reef/feel.tres or in the hour's file under data/reef/looks/.

const KEY: Key = KEY_F6
## The water's numbers, how far each goes, and what they are called here.
const WATER: Array[Array] = [
	["murk", 0.0, 0.12, "Murk"], ["daylight", 0.0, 2.0, "Daylight under water"],
	["caustics", 0.0, 3.0, "Net of light"], ["shafts", 0.0, 3.0, "Shafts of light"],
	["eyes_open", 0.0, 3.0, "Eyes open in the deep"], ["reef_shows", 0.0, 1.0, "Reef from the air"],
	["swell", 0.0, 2.5, "Swell"],
]
const SWIM: Array[Array] = [
	["paddle_speed", 0.5, 6.0, "Paddle"], ["crawl_speed", 0.5, 8.0, "Crawl"],
	["swim_speed", 0.5, 6.0, "Stroke"], ["kick_speed", 0.5, 9.0, "Kick"],
	["turn_rate", 60.0, 540.0, "Turning"], ["carve", 1.0, 20.0, "Carve"],
	["glide_drag", 0.1, 4.0, "Drag, gliding"], ["stop_drag", 0.1, 6.0, "Drag, stopping"],
	["plunge_keeps", 0.0, 1.0, "Kept going in"], ["breach_speed", 2.0, 9.0, "Breach"],
	["breath_seconds", 10.0, 180.0, "Breath (seconds)"],
	["kick_seconds", 3.0, 60.0, "Breath, kicking"], ["crawl_seconds", 3.0, 60.0, "Breath, crawling"],
	["paddle_rest", 0.0, 1.0, "Breath back, paddling"],
	["gear_breath", 1.0, 5.0, "Breath, with the gear"],
]

var reef: ReefWaters

var _panel: PanelContainer
var _list: VBoxContainer
var _dials: Array[Callable] = []


func _ready() -> void:
	layer = 90
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_panel.custom_minimum_size = Vector2(170.0, 0.0)
	_panel.visible = false
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 0)
	scroll.add_child(_list)
	_panel.add_child(scroll)
	add_child(_panel)
	_choice("Hour", ReefWaters.Hour.keys(), reef.hour, _pick_hour)
	_choice("Go to", ReefWaters.Start.keys(), reef.start_at, _pick_start)
	_choice("Breath", ReefFeel.Breath.keys(), reef.swimmer.feel.breath, _pick_breath)
	var gear: CheckBox = _switch("Diving gear", reef.swimmer.feel.diving_gear, _wear_gear)
	_dials.append(func() -> void: gear.set_pressed_no_signal(reef.swimmer.feel.diving_gear))
	_title("The water")
	for dial: Array in WATER:
		_dial(dial, func() -> Resource: return reef.optics.look, _look_changed)
	_title("Swimming")
	for dial: Array in SWIM:
		_dial(dial, func() -> Resource: return reef.swimmer.feel, Callable())
	_title("How much is drawn")
	_choice("Shafts", ["Off", "Low", "Good", "Best"], 2, _pick_shafts)
	_choice("Specks", ["Off", "Few", "Good", "Many"], 2, _pick_specks)
	_choice("Shade and caustics", ["Off", "Low", "Best"], 2, _pick_shade)
	_choice("Coral and weed", ["Few", "Half", "All"], 2, _pick_growth)
	_switch("Fish", true, _show_fish)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY:
		_panel.visible = not _panel.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel.visible else Input.MOUSE_MODE_CAPTURED
		_reread()
		get_viewport().set_input_as_handled()


func _reread() -> void:
	for dial: Callable in _dials:
		dial.call()


func _pick_hour(which: int) -> void:
	reef.hour = which as ReefWaters.Hour
	_reread()


func _pick_start(which: int) -> void:
	reef.go_to(which as ReefWaters.Start)
	_reread()


func _pick_breath(which: int) -> void:
	reef.swimmer.feel.breath = which as ReefFeel.Breath


func _wear_gear(on: bool) -> void:
	reef.swimmer.feel.diving_gear = on


func _pick_shafts(which: int) -> void:
	reef.optics.look.shaft_steps = [0, 7, 12, 22][which]
	reef.optics.refresh()


func _pick_specks(which: int) -> void:
	reef.spray.specks = [0, 500, 1500, 3500][which]


func _pick_shade(which: int) -> void:
	reef.optics.look.shade_steps = [0, 2, 5][which]
	reef.optics.look.caustics = 0.0 if which == 0 else 1.1
	reef.optics.refresh()


func _pick_growth(which: int) -> void:
	for node: Node in reef.get_node(^"Garden").find_children("*", "Node3D", true, false):
		if node is ReefPatch:
			(node as ReefPatch).share = [0.25, 0.5, 1.0][which]


func _show_fish(on: bool) -> void:
	reef.life.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for school: ReefSchool in reef.life.schools:
		school.visible = on


func _look_changed() -> void:
	reef.optics.refresh()
	reef.show_swell()


func _title(words: String) -> void:
	var label: Label = Label.new()
	label.text = words
	label.modulate = Color(1.0, 0.85, 0.55)
	_list.add_child(label)


func _row(words: String, what: Control) -> void:
	var label: Label = Label.new()
	label.text = words
	label.add_theme_font_size_override(&"font_size", 7)
	_list.add_child(label)
	what.focus_mode = Control.FOCUS_NONE
	_list.add_child(what)


func _choice(words: String, names: Array, now: int, picked: Callable) -> void:
	var box: OptionButton = OptionButton.new()
	box.add_theme_font_size_override(&"font_size", 7)
	for each: String in names:
		box.add_item(each.capitalize())
	box.selected = now
	box.item_selected.connect(picked)
	_row(words, box)


func _switch(words: String, now: bool, set_to: Callable) -> CheckBox:
	var box: CheckBox = CheckBox.new()
	box.button_pressed = now
	box.toggled.connect(set_to)
	_row(words, box)
	return box


# [param dial] is the property, its least and most, and its words; [param whose] says which
# resource has it now, as the hour can change under it.
func _dial(dial: Array, whose: Callable, after: Callable) -> void:
	var property: StringName = StringName(str(dial[0]))
	var slider: HSlider = HSlider.new()
	slider.min_value = str(dial[1]).to_float()
	slider.max_value = str(dial[2]).to_float()
	slider.step = (slider.max_value - slider.min_value) / 200.0
	var read: Callable = func() -> void:
		var from: Resource = whose.call()
		slider.set_value_no_signal(str(from.get(property)).to_float())
		slider.tooltip_text = "%s %.3f" % [property, slider.value]
	slider.value_changed.connect(func(value: float) -> void:
		var to: Resource = whose.call()
		to.set(property, value)
		slider.tooltip_text = "%s %.3f" % [property, value]
		if after.is_valid():
			after.call())
	_dials.append(read)
	read.call()
	_row(str(dial[3]), slider)
