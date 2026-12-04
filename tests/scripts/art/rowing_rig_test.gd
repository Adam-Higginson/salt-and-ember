extends GameTestSuite
## Tests for RowingRig, which holds a rower's hands on the oars.


func test_the_forearms_are_left_alone_once_the_rower_has_left_the_tree() -> void:
	# A skeleton can still be posed after its scene has been taken out of the
	# tree (starting a moment from the running game does this, #350), and
	# asking where a node outside the tree is prints an error.
	var rower: CharacterModel = auto_free(CharacterModel.new())
	var skeleton: Skeleton3D = auto_free(Skeleton3D.new())
	rower.skeleton = skeleton
	var rig: RowingRig = auto_free(RowingRig.new())
	rig.character = rower

	await assert_error(rig._remember_forearms).is_success()
