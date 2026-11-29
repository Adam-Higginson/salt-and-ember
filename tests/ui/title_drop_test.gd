extends GameTestSuite
## Tests for TitleDrop (#231): the game's title, dropped once over the
## picture in a flash, settling, held and faded away.

const TITLE_DROP: String = "res://ui/title_drop.tscn"


func test_it_starts_hidden() -> void:
	var title: TitleDrop = _new_title()
	assert_bool(title.visible).is_false()
	assert_bool(title.is_showing).is_false()
	assert_bool(title.has_dropped).is_false()


func test_it_shows_the_games_name() -> void:
	var title: TitleDrop = _new_title()
	assert_str((title.get_node("Letters/Name") as Label).text).is_equal("SALT AND EMBER")


func test_it_flashes_in_at_once_then_settles_and_fades_away() -> void:
	var title: TitleDrop = _new_title()
	var letters: Control = title.get_node("Letters") as Control
	var seen: Array[String] = []
	title.dropped.connect(func() -> void: seen.append("dropped"))
	title.gone.connect(func() -> void: seen.append("gone"))
	var shown: Array[bool] = [false]

	var drop: Callable = func() -> void:
		shown[0] = await title.drop(0.3, 0.2)
	drop.call()
	# There at once, white-hot.
	assert_bool(title.is_showing).is_true()
	assert_float(letters.modulate.r).is_greater(1.0)
	assert_array(seen).contains_exactly(["dropped"])
	await get_tree().create_timer(0.25, true, true).timeout
	# Settled towards gold, still up.
	assert_bool(title.is_showing).is_true()
	assert_float(letters.modulate.r).is_less(1.2)
	assert_bool(await wait_for_signal(title.gone, 2.0)).is_true()
	assert_bool(title.is_showing).is_false()
	assert_bool(title.visible).is_false()
	assert_bool(shown[0]).is_true()
	assert_array(seen).contains_exactly(["dropped", "gone"])


func test_it_drops_only_once() -> void:
	var title: TitleDrop = _new_title()
	var drops: Array[int] = [0]
	title.dropped.connect(func() -> void: drops[0] += 1)
	assert_bool(await finishes_within(func() -> void: await title.drop(0.05, 0.05))).is_true()
	assert_bool(await title.drop(0.05, 0.05)).is_false()
	assert_bool(title.is_showing).is_false()
	assert_int(drops[0]).is_equal(1)


func test_clearing_takes_it_away_at_once() -> void:
	var title: TitleDrop = _new_title()
	var finished: Array[bool] = [false]
	var drop: Callable = func() -> void:
		await title.drop(5.0, 5.0)
		finished[0] = true
	drop.call()
	assert_bool(title.is_showing).is_true()
	title.clear()
	assert_bool(title.is_showing).is_false()
	assert_bool(title.visible).is_false()
	# Whoever was waiting for it carries on.
	await get_tree().process_frame
	assert_bool(finished[0]).is_true()
	assert_bool(title.has_dropped).is_true()


func _new_title() -> TitleDrop:
	var title: TitleDrop = (load(TITLE_DROP) as PackedScene).instantiate() as TitleDrop
	auto_free(title)
	add_child(title)
	return title
