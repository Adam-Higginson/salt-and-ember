extends GameTestSuite
## Tests for the legend the game opens with (#851): each picture has its words
## and its sound, nothing of it runs once it's away, the island's own sound
## waits for it, and skipping it leaves the opening film still to be watched.

const LEGEND: PackedScene = preload("res://scenes/prototype/intro/legend_stage.tscn")
const CREDIT: PackedScene = preload("res://scenes/prototype/intro/credit_stage.tscn")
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


func test_the_picture_changes_without_waiting_for_a_redraw() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_stage.open(true)
	var screen: TextureRect = _legend.get_node(^"Frame/Picture/Screen") as TextureRect
	var turn: ShaderMaterial = screen.material as ShaderMaterial
	_legend.time = _legend.starts[0] + 1.0
	var drawn: Texture2D = screen.texture
	assert_object(drawn).is_not_null()
	for i: int in _legend.starts.size():
		# Once it has fully come.
		_legend.time = _legend.starts[i] + Legend.TURN_SECONDS[i] + 0.1
		var page: SubViewport = _legend.get_node(^"Pages").get_child(i) as SubViewport
		assert_object(turn.get_shader_parameter(&"showing")).is_same(page.get_texture())
		# Swapping this one shows nothing new until the next redraw.
		assert_object(screen.texture).is_same(drawn)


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


func test_the_storyteller_reads_each_caption_while_its_up() -> void:
	_build()
	var clip: Animation = _clips.get_animation(CLIP)
	var told: Array[int] = []
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		var asked: Node = _stage.get_node(clip.track_get_path(track))
		for key: int in clip.track_get_key_count(track):
			assert_bool(asked.has_method(clip.method_track_get_name(track, key))).is_true()
			var number: int = clip.method_track_get_params(track, key)[0]
			told.append(number)
			var at: float = clip.track_get_key_time(track, key)
			assert_float(_caption_at(clip, number, at)).is_greater(0.0)
			# With the recordings here, he finishes before the words have gone.
			var line: OptionalSound = _voices()[number - 1]
			if line.has_recording():
				var done: float = at + line.stream.get_length()
				assert_float(_caption_at(clip, number, done)).is_greater(0.0)
	assert_array(told).contains_exactly([1, 2, 3, 4, 5])
	assert_int(_voices().size()).is_equal(_legend.starts.size())


func test_the_storyteller_stops_when_the_legend_does() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	for line: OptionalSound in _voices():
		line.stream = _silence(30.0)
	_stage.open(true)
	_legend.tell(1)
	assert_bool(_voices()[0].playing).is_true()
	_legend.tell(2)
	assert_bool(_voices()[0].playing).is_false()
	assert_bool(_voices()[1].playing).is_true()
	_stage.close(true)
	assert_bool(_voices()[1].playing).is_false()
	# As a skip does: the keys left in the clip go off after it's away.
	_legend.tell(5)
	assert_bool(_voices()[4].playing).is_false()


func test_a_pictures_sound_drops_while_he_speaks_and_comes_back() -> void:
	_build()
	var sound: AudioStreamPlayer = _legend.get_node(^"Sounds").get_child(1) as AudioStreamPlayer
	# A level of its own, set in the editor, is what it drops from and goes back to.
	sound.volume_db = -6.0
	_legend.makes_room_seconds = 0.1
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_voices()[1].stream = _silence(30.0)
	_stage.open(true)
	_legend.tell(2)
	await physics_ticks(runner, 30)
	assert_float(sound.volume_db).is_equal_approx(-6.0 - _legend.makes_room_db, 0.01)
	_stage.close(true)
	assert_float(sound.volume_db).is_equal_approx(-6.0, 0.01)

	# And by itself when he's done, with the picture still up.
	_voices()[1].stream = _silence(0.4)
	_stage.open(true)
	_legend.tell(2)
	await physics_ticks(runner, 15)
	assert_float(sound.volume_db).is_less(-6.0)
	await physics_ticks(runner, 45)
	assert_float(sound.volume_db).is_equal_approx(-6.0, 0.01)


func test_a_missing_recording_leaves_the_pictures_sounds_alone() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_voices()[0].stream = null
	var levels: Array[float] = _sound_levels()
	_stage.open(true)
	_legend.tell(1)
	await physics_ticks(runner, 30)
	assert_bool(_voices()[0].playing).is_false()
	assert_array(_sound_levels()).is_equal(levels)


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


func test_skipping_the_credit_before_it_leaves_the_film_too() -> void:
	_build()
	var credit: Stage = CREDIT.instantiate() as Stage
	_player.get_parent().add_child(credit)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	var reached: Array[StringName] = []
	_conversation.skip_ended.connect(func() -> void: reached.append(_conversation.section()))
	assert_bool(_conversation.play(HomeWalk.OPENING_FILM, _player)).is_true()
	await physics_ticks(runner, 3)
	assert_bool(credit.is_open).is_true()
	assert_bool(_stage.is_open).is_false()

	_conversation.skip()

	assert_array(reached).contains_exactly([&"island_wide"])
	assert_bool(credit.is_open).is_false()
	assert_bool(_stage.is_open).is_false()
	assert_bool(_conversation.is_active()).is_true()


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


# How clearly caption [param number] shows at a second of the clip, from 0 to 1.
func _caption_at(clip: Animation, number: int, at: float) -> float:
	var path: NodePath = NodePath("View/Frame/Picture/Words%d:modulate" % number)
	var shown: Color = clip.value_track_interpolate(
			clip.find_track(path, Animation.TYPE_VALUE), at)
	return shown.a


func _voices() -> Array[OptionalSound]:
	var found: Array[OptionalSound] = []
	for child: Node in _legend.get_node(^"Voice").get_children():
		found.append(child as OptionalSound)
	return found


func _sound_levels() -> Array[float]:
	var levels: Array[float] = []
	for sound: AudioStreamPlayer in _legend.get_node(^"Sounds").get_children():
		levels.append(sound.volume_db)
	return levels


func _silence(seconds: float) -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.mix_rate = 8000
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(int(8000 * seconds))
	sound.data = samples
	return sound


func _drawn() -> int:
	var count: int = 0
	for page: SubViewport in _legend.get_node(^"Pages").get_children():
		if page.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			count += 1
	return count
