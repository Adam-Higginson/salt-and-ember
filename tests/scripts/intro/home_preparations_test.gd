extends GameTestSuite
## Household choices must persist independently, including when the save predates the Fleet.

const PREPARATIONS: PackedScene = preload("res://scenes/prototype/intro/home_preparations.tscn")
const Changes: GDScript = preload("res://scripts/intro/home_preparations.gd")


func test_readiness_follows_the_five_independent_jobs_and_reloads() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_help_kit")
	var changes: Changes = PREPARATIONS.instantiate() as Changes
	changes.dialogue = state
	auto_free(changes)
	scene_runner(changes)
	var kit: Node3D = changes.get_node("Kit") as Node3D
	var may: Node3D = changes.get_node("May") as Node3D
	var fern: Node3D = changes.get_node("Fern") as Node3D
	var tess: Node3D = changes.get_node("Tess") as Node3D
	var mara: Node3D = changes.get_node("Mara") as Node3D
	assert_bool(kit.visible).is_true()
	assert_bool(may.visible or fern.visible or tess.visible or mara.visible).is_false()
	state.set_flag(&"home_help_fern")
	state.set_flag(&"home_help_mara")
	state.set_flag(&"home_reported")
	assert_bool(kit.visible and fern.visible and mara.visible).is_true()
	assert_bool(tess.visible or may.visible).is_false()
	state.restore({&"home_help_tess": 1, &"home_help_may": 1})
	assert_bool(may.visible and tess.visible).is_true()
	assert_bool(kit.visible or fern.visible or mara.visible).is_false()
	state.reset()
	assert_bool(may.visible or tess.visible).is_false()
