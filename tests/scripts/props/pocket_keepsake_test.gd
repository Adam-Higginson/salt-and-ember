extends GameTestSuite
## Tests for PocketKeepsake: the bunk's shell is there only if you took it
## from the rock pool at home (#301).


func before_test() -> void:
	Game.pockets.reset()


func after_test() -> void:
	Game.pockets.reset()


func test_the_bunk_has_no_shell_until_you_find_one() -> void:
	var shell: Node3D = _new_things().get_node("Shell") as Node3D

	assert_bool(shell.visible).is_false()


func test_the_shell_you_took_is_by_your_bunk() -> void:
	Game.pockets.keep(&"shell")

	var shell: Node3D = _new_things().get_node("Shell") as Node3D

	assert_bool(shell.visible).is_true()


func test_it_appears_the_moment_the_shell_goes_in_your_pockets() -> void:
	var shell: Node3D = _new_things().get_node("Shell") as Node3D

	Game.pockets.keep(&"shell")

	assert_bool(shell.visible).is_true()


func _new_things() -> Node3D:
	var scene: PackedScene = load("res://scenes/prototype/dressing/your_things.tscn") \
			as PackedScene
	var things: Node3D = scene.instantiate() as Node3D
	add_child(things)
	auto_free(things)
	return things
