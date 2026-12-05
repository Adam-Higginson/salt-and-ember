extends GameTestSuite
## Tests for the ship finding you (#231), in the real scene
## (scenes/prototype/sea.tscn), opened straight on it: the stage hidden until
## it begins, the beats in order (surface, look, bell, title, ladder, aboard),
## the title and the lantern's one line once each, the ship heaving to
## beside you, and the hand-off to the dark deck (#249).

const SEA: String = "res://scenes/prototype/sea.tscn"
# The most game time to wait, in physics ticks at four times the pace, well
# past what each takes (about 440 and 700). The game's own clock times both,
# so a busy machine runs the same ticks, only more slowly.
const HEAVE_TO_TICKS: int = 1800
const WHOLE_TICKS: int = 2400

var _sea: Node
var _finds_you: ShipFindsYou
var _awakening: ShipAwakening
var _player: Player3D
var _ship: Ship
var _conversation: Conversation
var _spirit: LanternSpirit
var _weather: Weather
var _beats: Array[ShipFindsYou.Beat] = []


func before_test() -> void:
	Game.dialogue.reset()
	SaveGame.erase()
	WindModel.reset_shared()
	_beats.clear()


func after_test() -> void:
	Engine.time_scale = 1.0
	Game.dialogue.reset()
	SaveGame.erase()
	WindModel.reset_shared()


func test_the_stage_is_hidden_until_it_begins() -> void:
	var runner: GdUnitSceneRunner = _build(false)
	await physics_ticks(runner, 5)
	var surfacing: Node3D = _finds_you.get_node("Surfacing") as Node3D
	var ladder: RopeLadder = _ladder()
	assert_int(_finds_you.beat).is_equal(ShipFindsYou.Beat.WAITING)
	assert_bool(surfacing.visible).is_false()
	assert_int(surfacing.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(ladder.is_visible_in_tree()).is_false()
	assert_bool(_finds_you.title_was_dropped()).is_false()
	# The ladder rides on the ship, in her own space.
	assert_object(ladder.get_parent().get_parent()).is_same(_ship)

	assert_bool(_finds_you.begin()).is_true()
	await physics_ticks(runner, 3)
	assert_bool(surfacing.visible).is_true()
	assert_bool(ladder.is_visible_in_tree()).is_true()
	# Once only.
	assert_bool(_finds_you.begin()).is_false()


func test_the_opening_stands_aside_and_it_begins_on_white() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 3)
	var opening: Opening = _sea.get_node("Opening") as Opening
	assert_bool(opening.is_playing).is_false()
	assert_int(_finds_you.beat).is_equal(ShipFindsYou.Beat.SURFACE)
	assert_bool(_conversation.is_cutscene()).is_true()
	assert_str(_conversation.talking).is_equal(ShipFindsYou.LINES)
	# You can't walk off: your stand-in on the stage plays you.
	assert_bool(_player.controls_enabled).is_false()


func test_the_storm_rises_dark_and_unlit_and_its_wind_drops_once_aboard() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 3)
	var lights: ShipLights = _awakening.get_node("Lights") as ShipLights
	var lightning: Lightning = _weather.get_node("Lightning") as Lightning
	assert_float(_weather.intensity).is_equal_approx(_finds_you.storm, 0.001)
	assert_float(WindModel.shared.target_strength).is_equal_approx(_finds_you.wind, 0.001)
	assert_bool(lights.is_dark).is_true()
	# The storm's own lightning waits for the script's.
	assert_float(lightning.min_intensity).is_greater(1.0)

	await _skip_to_the_end(runner)
	assert_float(WindModel.shared.target_strength) \
			.is_equal_approx(WindModel.DEFAULT_STRENGTH, 0.001)
	assert_float(lightning.min_intensity).is_less_equal(1.0)


func test_she_heaves_to_alongside_with_the_ladder_by_your_boat() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	Engine.time_scale = 4.0
	assert_bool(await signal_within_ticks(runner, _ship.hove_to, HEAVE_TO_TICKS)).is_true()
	Engine.time_scale = 1.0
	var boat: Rowboat = _finds_you.get_node("Surfacing/Rowboat") as Rowboat
	var ladder: RopeLadder = _ladder()
	# She stopped where the stage was put for her.
	var surfacing: Node3D = _finds_you.get_node("Surfacing") as Node3D
	assert_vector(surfacing.global_position) \
			.is_equal_approx(_ship.global_position, Vector3(0.4, 0.01, 0.4))
	# The ladder's foot is a few strokes from the boat, and the boat is clear
	# of her hull.
	var foot: Vector3 = ladder.climb_point(0.0)
	var flat: Vector3 = (boat.global_position - foot) * Vector3(1.0, 0.0, 1.0)
	assert_float(flat.length()).is_between(1.0, 4.0)
	# She came in along her own length past it: the boat is further out than
	# her widest anywhere, so she can't have run it down.
	var outline: HullOutline = ladder.outline
	var widest: float = 0.0
	for sample: int in outline.samples():
		var z: float = outline.start_z + outline.step * sample
		for y: float in PackedFloat32Array([0.0, 1.0, 2.0, 3.0]):
			widest = maxf(widest, outline.half_width_at(z, y))
	var in_ship: Vector3 = _ship.to_local(boat.global_position)
	assert_float(absf(in_ship.x) - boat.half_size.x).is_greater(widest + 0.4)
	await physics_ticks(runner, 2)


func test_the_beats_come_in_order_once_each_and_hand_over_to_the_dark_deck() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	var title: TitleDrop = _finds_you.get_node("TitleDrop") as TitleDrop
	var drops: Array[int] = [0]
	title.dropped.connect(func() -> void: drops[0] += 1)
	var his_lines: Array[String] = []
	_conversation.cue.connect(func(cue: StringName, args: PackedStringArray) -> void:
		if cue == &"say" and args[0] == "lantern":
			his_lines.append(" ".join(args.slice(2))))
	var tolls: Array[int] = [0]
	_finds_you.bell_tolled.connect(func() -> void: tolls[0] += 1)
	var done: Array[int] = [0]
	_finds_you.finished.connect(func() -> void: done[0] += 1)
	# Her carved name keeps an ember glow after the flash, then settles.
	var ember_before: float = _finds_you.name_glow()
	var ember_at_flash: Array[float] = [0.0]
	_finds_you.beat_changed.connect(func(beat: ShipFindsYou.Beat) -> void:
		if beat == ShipFindsYou.Beat.TITLE:
			ember_at_flash[0] = _finds_you.name_glow())

	# The whole thing, played at four times the pace.
	Engine.time_scale = 4.0
	assert_bool(await signal_within_ticks(runner, _finds_you.finished, WHOLE_TICKS)).is_true()
	Engine.time_scale = 1.0
	await physics_ticks(runner, 5)

	assert_array(_beats).is_equal([ShipFindsYou.Beat.SURFACE, ShipFindsYou.Beat.LOOK,
			ShipFindsYou.Beat.BELL, ShipFindsYou.Beat.TITLE, ShipFindsYou.Beat.LADDER,
			ShipFindsYou.Beat.ABOARD])
	assert_int(drops[0]).is_equal(1)
	assert_bool(_finds_you.title_was_dropped()).is_true()
	assert_int(his_lines.size()).is_equal(1)
	assert_int(tolls[0]).is_equal(_finds_you.tolls)
	assert_int(done[0]).is_equal(1)
	assert_float(ember_at_flash[0]).is_equal_approx(_finds_you.ember_after_flash, 0.001)
	assert_float(ember_at_flash[0]).is_greater(ember_before)
	assert_float(_finds_you.name_glow()).is_equal_approx(ember_before, 0.001)
	_assert_on_the_dark_deck()


func test_skipping_lands_you_on_the_dark_deck_without_the_title() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 20)
	await _skip_to_the_end(runner)

	assert_int(_finds_you.beat).is_equal(ShipFindsYou.Beat.ABOARD)
	# Every beat is still passed through, in order.
	assert_array(_beats).is_equal([ShipFindsYou.Beat.SURFACE, ShipFindsYou.Beat.LOOK,
			ShipFindsYou.Beat.BELL, ShipFindsYou.Beat.TITLE, ShipFindsYou.Beat.LADDER,
			ShipFindsYou.Beat.ABOARD])
	assert_bool(_finds_you.title_was_dropped()).is_false()
	_assert_on_the_dark_deck()
	# You stay standing where you came aboard: on her deck, not down the hatch
	# beside it.
	await physics_ticks(runner, 60)
	var standing: Vector3 = _ship.to_local(_player.global_position)
	var aboard: Vector3 = _ship.to_local(_finds_you.come_aboard_point())
	assert_float(standing.y).is_equal_approx(aboard.y - 0.05, 0.1)
	# She sails on with you aboard.
	assert_bool(_ship.is_sailing).is_true()
	assert_bool(_ship.is_heaving_to).is_false()


func test_you_come_aboard_on_her_deck_by_the_ladder() -> void:
	var runner: GdUnitSceneRunner = _build(false)
	await physics_ticks(runner, 3)
	var ladder: RopeLadder = _ladder()
	var aboard: Vector3 = _ship.to_local(_finds_you.come_aboard_point())
	var top: Vector3 = _ship.to_local(ladder.top_point())
	var outline: HullOutline = ladder.outline
	# On her deck (the quarterdeck, by the ladder), inside her sides, on the
	# same side and abreast of the ladder's top.
	assert_float(aboard.y).is_greater(5.0)
	assert_float(absf(aboard.x)).is_less(outline.half_width_at(aboard.z, aboard.y) - 0.3)
	assert_float(signf(aboard.x)).is_equal(signf(top.x))
	assert_float(absf(aboard.z - top.z)).is_less(1.5)
	assert_float(top.y).is_greater(aboard.y)


func _assert_on_the_dark_deck() -> void:
	var surfacing: Node3D = _finds_you.get_node("Surfacing") as Node3D
	assert_bool(surfacing.visible).is_false()
	assert_bool(_conversation.is_active()).is_false()
	assert_int(_awakening.stage).is_equal(ShipAwakening.Step.DARK)
	assert_bool(_player.controls_enabled).is_true()
	var on_deck: Vector3 = _ship.to_local(_player.global_position)
	var aboard: Vector3 = _ship.to_local(_finds_you.come_aboard_point())
	assert_float(on_deck.y).is_greater(4.5)
	assert_float(Vector2(on_deck.x - aboard.x, on_deck.z - aboard.z).length()).is_less(0.6)
	assert_bool(_spirit.is_low()).is_true()
	assert_object(_spirit.held).is_null()
	assert_bool(_ladder().is_visible_in_tree()).is_true()


# Skips the cutscene under way and waits until you're aboard.
func _skip_to_the_end(runner: GdUnitSceneRunner) -> void:
	await physics_ticks(runner, 2)
	_conversation.skip()
	for tick: int in 120:
		if _finds_you.beat == ShipFindsYou.Beat.ABOARD:
			break
		await physics_ticks(runner, 1)
	await physics_ticks(runner, 3)


func _ladder() -> RopeLadder:
	for node: Node in _ship.get_children():
		var ladder: RopeLadder = node.get_node_or_null("RopeLadder") as RopeLadder
		if ladder != null:
			return ladder
	return _finds_you.get_node("OnTheShip/RopeLadder") as RopeLadder


func _build(begin: bool) -> GdUnitSceneRunner:
	_sea = (load(SEA) as PackedScene).instantiate()
	auto_free(_sea)
	_finds_you = _sea.get_node("ShipFindsYou") as ShipFindsYou
	_finds_you.start_here = begin
	_finds_you.beat_changed.connect(func(beat: ShipFindsYou.Beat) -> void: _beats.append(beat))
	# Not beginning yet: the opening mustn't play either.
	(_sea.get_node("Opening") as Opening).skip = not begin
	_awakening = _sea.get_node("Awakening") as ShipAwakening
	_ship = _sea.get_node("Ship") as Ship
	_player = _sea.get_node("Player") as Player3D
	_weather = _sea.get_node("Weather") as Weather
	_conversation = _sea.get_node("Story/Conversation") as Conversation
	_spirit = _player.get_node("LanternSpirit") as LanternSpirit
	return scene_runner(_sea)
