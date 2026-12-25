extends GameTestSuite
## From the last spoonful to the telescope (#838). In a new game the talk at the
## table is what sends you up the hill, so the evening stops dead without it:
## played, cut short, or loaded from a voyage that finished supper before there
## was a talk, Clem must end up waiting at the summit.

const Supper = preload("res://scripts/intro/family_table.gd")
const Watch = preload("res://scripts/intro/first_watch.gd")
const SONG_KEYS: Array[StringName] = MusicBox.NOTES

var _runner: GdUnitSceneRunner
var _world: HomeWaters


func after_test() -> void:
	Game.pockets.reset()
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_the_talk_at_the_table_leads_to_clem_at_the_summit() -> void:
	await _sit_down_to_supper()
	var talk: Conversation = _world.walk.conversation
	assert_bool(await _until(func() -> bool: return talk.is_active(), 1200)).is_true()
	var lamp: Node3D = _world.get_node(
			^"NellsCottage/Dressing/Supper/HangingLantern/Glass") as Node3D
	var light: Node3D = lamp.get_node(^"../Light") as Node3D
	assert_float(light.global_position.distance_to(lamp.global_position)) \
			.override_failure_message("The lamp came down to the table without its light.") \
			.is_less(0.2)
	assert_bool(await _hear_it_out(talk)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_grans_song")).is_true()
	await _leave_and_find_clem()


func test_a_talk_cut_short_still_leads_to_clem_at_the_summit() -> void:
	await _sit_down_to_supper()
	var talk: Conversation = _world.walk.conversation
	assert_bool(await _until(func() -> bool: return talk.is_active(), 1200)).is_true()
	var knife: Duellist = _world.walk.player.get_node(^"Duellist") as Duellist
	knife.hearts.hurt(3)
	# The stew came out just right, which is worth a heart (#1036).
	Game.dialogue.set_flag(&"home_stew_stars", WarmStew.STARS)
	var most: int = knife.hearts.max_halves
	assert_bool(knife.knife_put_by).is_true()
	talk.stop()
	# A line says so, before you can move.
	assert_bool(await _until(func() -> bool: return talk.is_active(), 400)).is_true()
	assert_bool(await _hear_it_out(talk)).is_true()
	assert_bool(await _until(func() -> bool:
		return _world.walk.player.controls_enabled, 400)).is_true()
	# Supper mends you by the time you can move, even with the talk cut short (#1007).
	assert_bool(knife.hearts.is_full()).is_true()
	assert_int(knife.hearts.max_halves).is_equal(most + Hearts.HALVES_PER_HEART)
	await _leave_and_find_clem()
	assert_bool(knife.knife_put_by).is_false()


func test_a_voyage_saved_after_the_older_supper_finds_clem_at_the_summit() -> void:
	await _open()
	var saved: Dictionary = Game.dialogue.to_dict()
	assert_bool(Game.quests.is_started(&"home_sail")).is_false()
	Game.dialogue.restore(saved)
	await physics_ticks(_runner, 5)
	assert_bool(Game.quests.is_active(&"home_sail")).is_true()
	assert_float(_clem().global_position.distance_to(_glass().global_position)).is_less(6.0)


func _open() -> void:
	_world = OpeningFlow.default_beats()[0].scene.instantiate() as HomeWaters
	auto_free(_world)
	OpeningFlow.default_beats()[0].prepare.call(_world)
	_world.walk.view_talk = HomeWalk.VIEW_TALK
	_world.walk.hand_over_seconds = 0.1
	_world.walk.hold_seconds = 0.0
	_world.title.settle_seconds = 0.05
	_world.title.pullback_seconds = 0.1
	_world.title.lettering_fade = 0.05
	_runner = scene_runner(_world)
	hold_islanders_still(_world)
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(_runner, 45)
	_world.walk.conversation.stop()
	await physics_ticks(_runner, 45)
	for flag: StringName in [&"home_journal", &"home_journal_asked", &"home_journal_shared",
			&"home_island_map", &"home_cottage_visit", &"home_family_supper", &"home_supper_thyme",
			&"home_bees_told", &"has_cleaning_bag", &"home_clean_kitchen", &"home_clean_door",
			&"home_supper_herring", &"home_supper_spice",
			&"home_supper_cut", &"home_supper_fish_in", &"home_supper_thyme_in",
			&"home_supper_ready", &"home_supper_served"]:
		Game.dialogue.set_flag(flag)


func _sit_down_to_supper() -> void:
	await _open()
	var talk: Conversation = _world.walk.conversation
	assert_bool(talk.play(&"into_nells", _world.walk.player)).is_true()
	assert_bool(await _until(func() -> bool: return not talk.is_active(), 400)).is_true()
	var table: Supper = Supper.new()
	var room: Node3D = _world.get_node(^"NellsCottage") as Node3D
	room.get_node(^"FamilySupper").add_child(table)
	table.serve(room, _world.walk.player)


# Read every line, and hum the three notes when they are asked for.
func _hear_it_out(talk: Conversation) -> bool:
	for tick: int in 700:
		if not talk.is_active():
			return true
		if talk.is_waiting_for_player():
			talk.press()
		for note: StringName in SONG_KEYS:
			var push: InputEventAction = InputEventAction.new()
			push.action = note
			push.pressed = true
			for song: Node in _world.find_children("*", "Control", true, false):
				if song.get_script() == Supper.Song and song.is_processing_input():
					song.call(&"_input", push)
		await physics_ticks(_runner, 6)
	return false


func _leave_and_find_clem() -> void:
	var player: Player3D = _world.walk.player
	assert_bool(await _until(func() -> bool: return player.controls_enabled, 400)).is_true()
	# The note at the top of the screen says where to go next.
	assert_str(String(Watch.next_quest(Game.quests).id)).is_equal("home_sail")
	var talk: Conversation = _world.walk.conversation
	assert_bool(talk.play(&"out_of_nells", player)).is_true()
	assert_bool(await _until(func() -> bool: return not talk.is_active(), 400)).is_true()
	await physics_ticks(_runner, 5)
	assert_bool(_clem().visible).is_true()
	assert_float(_clem().global_position.distance_to(_glass().global_position)).is_less(6.0)


func _until(done: Callable, ticks: int) -> bool:
	for tick: int in ticks:
		if done.call():
			return true
		await physics_ticks(_runner, 1)
	return done.call()


func _clem() -> Crewmate:
	return _world.get_node(^"Islanders/Twin") as Crewmate


func _glass() -> Node3D:
	return _world.get_node(^"SummitLookout/Spyglass") as Node3D
