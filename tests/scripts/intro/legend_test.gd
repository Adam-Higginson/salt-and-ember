extends GameTestSuite
## Tests for the legend the game opens with (#851): each picture has its words
## and its sound, nothing of it runs once it's away, the island's own sound
## waits for it, and skipping it leaves the opening film still to be watched.

const LEGEND: PackedScene = preload("res://scenes/prototype/intro/legend_stage.tscn")
const CLIP: StringName = &"legend"

var _player: Player3D
var _conversation: Conversation
var _stage: Stage
var _legend: Legend
var _clips: AnimationPlayer


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()
	get_viewport().disable_3d = false


func test_every_picture_has_its_own_words_and_only_its_own() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_stage.open(true)
	_clips.play(CLIP)
	var words: Array[Label] = _words()
	assert_int(words.size()).is_equal(_legend.starts.size())
	var read: Array[bool] = []
	read.resize(words.size())
	var at: float = 0.0
	while at < _clips.get_animation(CLIP).length:
		_clips.seek(at, true)
		for i: int in words.size():
			if words[i].modulate.a > 0.01:
				assert_int(i).override_failure_message("caption %d is up at %.2f" % [i + 1, at]) \
						.is_equal(_legend.picture_at(at))
			read[i] = read[i] or (words[i].modulate.a > 0.99 and not words[i].text.is_empty())
		at += 0.1
	assert_array(read).not_contains([false])


func test_every_picture_starts_its_own_sound_as_it_comes() -> void:
	_build()
	var clip: Animation = _clips.get_animation(CLIP)
	var from: Array[float] = []
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_AUDIO:
			continue
		for key: int in clip.track_get_key_count(track):
			assert_object(clip.audio_track_get_key_stream(track, key)).is_not_null()
			from.append(clip.track_get_key_time(track, key))
	from.sort()
	assert_int(from.size()).is_equal(_legend.starts.size())
	for i: int in from.size():
		# A key is stored a hair short of the second it was put at.
		assert_int(_legend.picture_at(from[i] + 0.01)).is_equal(i)


func test_nothing_is_drawn_once_its_away() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	assert_int(_drawn()).is_equal(0)
	_stage.open(true)
	assert_int(_drawn()).is_greater(0)
	_stage.close(true)
	assert_int(_drawn()).is_equal(0)


func test_the_islands_own_sound_waits_for_it() -> void:
	_build()
	var bed: SoundBed = SoundBed.new()
	_player.get_parent().add_child(bed)
	_legend.sea_returns_seconds = 0.1
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	assert_float(AmbienceZone.quiet_factor(get_tree())).is_equal(1.0)
	_stage.open(true)
	assert_float(AmbienceZone.quiet_factor(get_tree())).is_equal(0.0)
	_stage.close(true)
	await physics_ticks(runner, 30)
	assert_float(AmbienceZone.quiet_factor(get_tree())).is_equal(1.0)


func test_starting_it_again_keeps_the_islands_own_sound_away() -> void:
	_build()
	var bed: SoundBed = SoundBed.new()
	_player.get_parent().add_child(bed)
	_legend.sea_returns_seconds = 0.1
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_stage.open(true)
	_stage.close(true)
	_stage.open(true)
	await physics_ticks(runner, 30)
	assert_float(AmbienceZone.quiet_factor(get_tree())).is_equal(0.0)


func test_skipping_it_leaves_the_film_to_be_watched() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	var reached: Array[StringName] = []
	_conversation.skip_ended.connect(func() -> void: reached.append(_conversation.section()))
	assert_bool(_conversation.play(HomeWalk.OPENING_FILM, _player)).is_true()
	await physics_ticks(runner, 3)
	assert_bool(_stage.is_open).is_true()
	assert_bool(_clips.is_playing()).is_true()

	_conversation.skip()

	assert_array(reached).contains_exactly([&"island_wide"])
	assert_bool(_stage.is_open).is_false()
	assert_bool(_conversation.is_active()).is_true()

	_conversation.skip()
	assert_bool(_conversation.is_active()).is_false()


func _build() -> void:
	_player = new_player_3d_on_floor()
	var world: Node = _player.get_parent()
	_conversation = new_conversation(_player)
	world.add_child(StageCues.new())
	world.add_child(ClipCues.new())
	world.add_child(WaitCues.new())
	_stage = LEGEND.instantiate() as Stage
	world.add_child(_stage)
	_legend = _stage.get_node(^"View") as Legend
	_clips = _stage.get_node(^"Clips") as AnimationPlayer


func _words() -> Array[Label]:
	var found: Array[Label] = []
	for child: Node in _legend.get_node(^"Frame/Picture").get_children():
		if child is Label:
			found.append(child as Label)
	return found


func _drawn() -> int:
	var count: int = 0
	for page: SubViewport in _legend.get_node(^"Pages").get_children():
		if page.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			count += 1
	return count
