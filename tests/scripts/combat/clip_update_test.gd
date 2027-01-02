extends GameTestSuite
## Newer clips go over a creature's own, and leave everyone else's alone.

const NEWER: String = "res://assets/placeholder/chainkeeper/chainkeeper.glb"


func test_only_clips_with_a_newer_version_change() -> void:
	var own: AnimationLibrary = AnimationLibrary.new()
	var old_spin: Animation = Animation.new()
	var mine: Animation = Animation.new()
	own.add_animation(&"spin", old_spin)
	own.add_animation(&"only_mine", mine)
	var player: AnimationPlayer = auto_free(AnimationPlayer.new())
	player.add_animation_library(&"", own)

	ClipUpdate.over(player, NEWER)

	assert_object(player.get_animation(&"spin")).is_not_same(old_spin)
	assert_object(player.get_animation(&"only_mine")).is_same(mine)
	assert_int(player.get_animation_list().size()).is_equal(2)
	# Another creature that loaded the same model still has what it had.
	assert_object(own.get_animation(&"spin")).is_same(old_spin)


func test_a_creature_keeps_its_clips_when_the_private_art_is_missing() -> void:
	var own: AnimationLibrary = AnimationLibrary.new()
	var spin: Animation = Animation.new()
	own.add_animation(&"spin", spin)
	var player: AnimationPlayer = auto_free(AnimationPlayer.new())
	player.add_animation_library(&"", own)

	ClipUpdate.over(player, "res://assets/third_party/no_such_clips.glb")

	assert_object(player.get_animation(&"spin")).is_same(spin)
