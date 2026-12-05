extends GameTestSuite
## Opening places, with a stand-in editor.

const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"
const BOOT: String = "res://scenes/boot.tscn"

var _editor: SeFakeEditor
var _services: SeServices
var _said: Array[String] = []


func before_test() -> void:
	_said.clear()
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.status_message.connect(func(text: String, _bad: bool) -> void: _said.append(text))


func after_test() -> void:
	_services.shutdown()


# Opening a scene while Godot is still reopening its own crashes the editor.
func test_a_location_asked_for_while_godot_is_opening_waits_for_it() -> void:
	_services.editor_is_opening()

	assert_bool(_services.open_location(BOOT)).is_true()
	assert_bool(_services.open_location(WORKSHOP, "Marks")).is_true()
	assert_array(_editor.opened).is_empty()

	_services.editor_has_opened()

	# Only the last one asked for.
	assert_array(_editor.opened).contains_exactly([WORKSHOP])


func test_a_move_asked_for_while_godot_is_opening_is_shown_afterwards() -> void:
	var root: Node = auto_free(Node.new())
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Clips"
	root.add_child(player)
	_services.editor_is_opening()
	_services.show_timeline(WORKSHOP, "Clips", &"bell_swings", "Bell swings")
	# Godot reopens a scene of its own meanwhile.
	_services.location_opened(BOOT)

	_services.editor_has_opened()
	_editor.root = root
	_editor.root_path = WORKSHOP
	_services.location_opened(WORKSHOP)

	assert_array(_editor.animations_shown).contains_exactly([&"bell_swings"])
	assert_array(_said).contains(["Showing the move “Bell swings” in the Animation panel."])


# It's only said once it is true.
func test_a_waiting_move_is_not_said_to_be_showing() -> void:
	_services.editor_is_opening()

	_services.show_timeline(WORKSHOP, "Clips", &"bell_swings", "Bell swings")

	assert_array(_said).contains_exactly(
			["Godot is still opening. It will go there as soon as it's ready."])


func test_with_nothing_asked_for_it_opens_nothing_once_godot_is_ready() -> void:
	_services.editor_is_opening()

	_services.editor_has_opened()

	assert_array(_editor.opened).is_empty()


# Godot puts back what it last saved with each scene, which can be older.
func test_what_godot_selects_while_opening_is_not_where_you_left_off() -> void:
	_services.location_opened(WORKSHOP)
	_select("Marks/Bench")
	_services.editor_is_opening()

	_select("Marks/Door")

	assert_str(_services.memory.selection()).is_equal("Marks/Bench")

	_services.editor_has_opened()
	_select("Marks/Window")

	assert_str(_services.memory.selection()).is_equal("Marks/Window")


func _select(node_path: String) -> void:
	_services.workspace.set_selection(
			WorkspaceThing.make(WorkspaceThing.MARK, node_path, node_path, node_path))


# Godot's Animation panel follows the selected player, however it was opened.
func test_the_move_of_a_selected_animation_player_is_remembered() -> void:
	var player: AnimationPlayer = _open_workshop_with_moves()
	player.assigned_animation = &"bell_swings"
	_editor.selected = player

	_services.workspace.set_selection(WorkspaceThing.from_node(player, _editor.root))

	assert_str(_services.memory.timeline()).is_equal("bell_swings")

	# Chosen in Godot's own dropdown, which says nothing: saving asks again.
	player.assigned_animation = &"lamp_glows"
	_services.note_timeline()

	assert_str(_services.memory.timeline()).is_equal("lamp_glows")


func test_showing_another_move_of_the_selected_player_is_remembered() -> void:
	var player: AnimationPlayer = _open_workshop_with_moves()
	player.assigned_animation = &"bell_swings"
	_editor.selected = player
	_services.workspace.set_selection(WorkspaceThing.from_node(player, _editor.root))

	# The selection doesn't change, so nothing else would notice.
	_services.show_timeline(WORKSHOP, "Clips", &"lamp_glows", "Lamp glows")

	assert_str(_services.memory.timeline()).is_equal("lamp_glows")


# An open workshop with a player called Clips that has two moves.
func _open_workshop_with_moves() -> AnimationPlayer:
	var root: Node = auto_free(Node.new())
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Clips"
	root.add_child(player)
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"bell_swings", Animation.new())
	library.add_animation(&"lamp_glows", Animation.new())
	player.add_animation_library(&"", library)
	_editor.root = root
	_editor.root_path = WORKSHOP
	_services.location_opened(WORKSHOP)
	return player
