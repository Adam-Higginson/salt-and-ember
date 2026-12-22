extends GameTestSuite
## Tests for PlayerVoice: what makes the chain-tender cry out, whose voice it
## is, and what may interrupt it. The recordings are private, so these use
## stand-in sounds. (What they sound like isn't tested.)

const HURT: PlayerVoice.Cue = PlayerVoice.Cue.HURT
const SHOUT: PlayerVoice.Cue = PlayerVoice.Cue.SHOUT
const EFFORT: PlayerVoice.Cue = PlayerVoice.Cue.EFFORT

var _look: PlayerLook.Body


func before_test() -> void:
	_look = Game.look


func after_test() -> void:
	Game.set_look(_look)


func test_each_child_uses_their_own_voice() -> void:
	var voice: PlayerVoice = _voice(_new_player())
	for body: PlayerLook.Body in [PlayerLook.Body.GIRL, PlayerLook.Body.BOY] \
			as Array[PlayerLook.Body]:
		Game.set_look(body)
		voice.say(SHOUT)
		assert_object(voice.stream).is_same(voice.takes_for(body)[SHOUT])
	assert_object(voice.boy_takes[SHOUT]).is_not_same(voice.girl_takes[SHOUT])


func test_nothing_talks_over_being_hurt() -> void:
	var voice: PlayerVoice = _voice(_new_player())
	voice.say(SHOUT)
	voice.say(HURT)
	assert_int(voice.times_said(HURT)).is_equal(1)

	voice.say(SHOUT)
	voice.say(EFFORT)

	assert_int(voice.times_said(SHOUT)).is_equal(1)
	assert_int(voice.times_said(EFFORT)).is_equal(0)
	assert_object(voice.stream).is_same(voice.takes_for(Game.look)[HURT])


func test_heavy_cuts_always_shout_and_quick_ones_by_chance() -> void:
	var player: Player3D = _new_player()
	var voice: PlayerVoice = _voice(player)
	var chop: KnifeCut = load("res://data/combat/chop.tres") as KnifeCut
	var cleave: KnifeCut = load("res://data/combat/cleave.tres") as KnifeCut

	voice.quick_cut_chance = 0.0
	duellist_of(player).cut_started.emit(chop)
	assert_int(voice.times_said(SHOUT)).is_equal(0)
	duellist_of(player).cut_started.emit(cleave)
	duellist_of(player).cut_started.emit(Duellist.FILLET)
	assert_int(voice.times_said(SHOUT)).is_equal(2)


func test_a_blow_makes_them_cry_out() -> void:
	var player: Player3D = _new_player()
	duellist_of(player).hurt.emit(1)
	assert_int(_voice(player).times_said(HURT)).is_equal(1)


func test_one_effort_for_each_jump() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	await press(runner, "jump")
	await physics_ticks(runner, 10)

	assert_bool(player.jumping).is_true()
	assert_int(_voice(player).times_said(EFFORT)).is_equal(1)


func test_without_recordings_they_are_silent() -> void:
	var voice: PlayerVoice = _voice(_new_player())
	voice.boy_takes.clear()
	voice.girl_takes.clear()

	voice.say(HURT)

	assert_bool(voice.playing).is_false()
	assert_object(voice.stream).is_null()


# A player in a running scene, with a second of silence for every sound.
func _new_player() -> Player3D:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	var voice: PlayerVoice = _voice(player)
	for cue: PlayerVoice.Cue in [SHOUT, EFFORT, HURT] as Array[PlayerVoice.Cue]:
		voice.boy_takes[cue] = _silence()
		voice.girl_takes[cue] = _silence()
	return player


func _voice(player: Player3D) -> PlayerVoice:
	return player.get_node("Voice") as PlayerVoice


func _silence() -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.mix_rate = 8000
	var data: PackedByteArray = []
	data.resize(8000)
	sound.data = data
	return sound
