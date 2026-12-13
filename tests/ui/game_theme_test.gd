extends GameTestSuite
## Tests that the project theme (ui/game_theme.tres) gives every control a face
## of our own, and that the short titles are set in capitals.

const BODY_FONT: Font = preload("res://assets/fonts/book_font.tres")
const TITLE_FONT: Font = preload("res://assets/fonts/title_font.tres")


func test_a_label_that_names_no_font_gets_the_book_face() -> void:
	var label: Label = _added(Label.new()) as Label
	assert_object(label.get_theme_font(&"font")).is_same(BODY_FONT)
	assert_int(label.get_theme_font_size(&"font_size")).is_equal(9)


func test_a_button_that_names_no_font_gets_the_book_face() -> void:
	var button: Button = _added(Button.new()) as Button
	assert_object(button.get_theme_font(&"font")).is_same(BODY_FONT)


func test_hud_labels_are_outlined() -> void:
	var hud: Node = (load("res://ui/hud_3d.tscn") as PackedScene).instantiate()
	auto_free(hud)
	for path: String in ["HeldItem", "ActionPrompt/InteractLine", "ActionPrompt/ToolLine"]:
		var label: Label = hud.get_node(path) as Label
		assert_str(String(label.theme_type_variation)).is_equal("HudLabel")


func test_the_pantry_title_and_close_are_capitals() -> void:
	var panel: Node = _added((load("res://ui/container_panel.tscn") as PackedScene).instantiate())
	for path: String in ["Panel/VBox/Title", "Panel/VBox/CloseButton"]:
		var control: Control = panel.get_node(path) as Control
		assert_object(control.get_theme_font(&"font")).is_same(TITLE_FONT)


func test_the_fade_title_is_capitals() -> void:
	var fade: Node = _added((load("res://ui/screen_fade.tscn") as PackedScene).instantiate())
	var title: Label = fade.get_node("Title") as Label
	assert_object(title.get_theme_font(&"font")).is_same(TITLE_FONT)


func _added(node: Node) -> Node:
	add_child(node)
	auto_free(node)
	return node
