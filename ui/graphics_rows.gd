class_name GraphicsRows
extends RefCounted
## The picture settings as rows for a menu (#928): the preset, then each setting
## on its own. The pause screen and the title menu both make their buttons from
## these, so the two can't offer different things.
##
## [method fill] makes one button a row with the menu's own maker. Pressing any
## row moves it on, and every row then says what it is now, as the preset changes
## the others and each of them can change the preset's name.


## One row: the button's name, what it says now, and what a press does.
class Row extends RefCounted:
	var name: String = ""
	var says: Callable
	var step: Callable


	func _init(called: String, text: Callable, press: Callable) -> void:
		name = called
		says = text
		step = press


## The preset's row, which both menus also show on their first page.
static func preset() -> Row:
	return Row.new("Graphics", GraphicsPreset.text, GraphicsPreset.next)


## The advanced page's rows, in order. DLSS is there only where it works.
static func all() -> Array[Row]:
	var rows: Array[Row] = [preset(),
		Row.new("Resolution", GameSettings.resolution_text, GameSettings.next_resolution)]
	if Dlss.is_offered():
		rows.append(Row.new("Dlss", GameSettings.dlss_text, GameSettings.next_dlss))
	rows.append_array(_everywhere())
	return rows


static func _everywhere() -> Array[Row]:
	return [
		Row.new("RenderScale", GameSettings.render_scale_text, GameSettings.next_render_scale),
		Row.new("FrameCap", GameSettings.frame_cap_text, GameSettings.next_frame_cap),
		Row.new("Shadows", GameSettings.shadows_text, GameSettings.next_shadow_level),
		Row.new("LampShadows", GameSettings.lamp_shadows_text, GameSettings.toggle_lamp_shadows),
		Row.new("StoneShadows", GameSettings.stone_shadows_text,
				GameSettings.toggle_stone_shadows),
		Row.new("DrawDistance", GameSettings.draw_distance_text, GameSettings.next_draw_distance),
		Row.new("Grass", GameSettings.grass_text, GameSettings.next_grass),
		Row.new("Effects", GameSettings.effects_text, GameSettings.next_effects),
	]


## A button for each of [param rows], made by [param make] (nothing in, a
## [Button] in its place out).
static func fill(rows: Array[Row], make: Callable) -> Array[Button]:
	var buttons: Array[Button] = []
	for row: Row in rows:
		var button: Button = make.call()
		button.name = row.name
		buttons.append(button)
	for i: int in rows.size():
		buttons[i].pressed.connect(func() -> void:
			rows[i].step.call()
			say(rows, buttons))
	say(rows, buttons)
	return buttons


## Has each button say its row's setting as it is now.
static func say(rows: Array[Row], buttons: Array[Button]) -> void:
	for i: int in rows.size():
		buttons[i].text = rows[i].says.call()
