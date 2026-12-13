extends GameTestSuite
## The hand-over from the title to the opening film (#573).
##
## While the title is up you are already standing on the jetty with your model
## hidden, and the film opens on black and places you itself. So the screen
## must be black before the model is shown and before the camera changes:
## otherwise a frame of the jetty is drawn between the two.

var _saved: Dictionary


func before_test() -> void:
	_saved = Game.dialogue.to_dict()
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.restore(_saved)


func test_the_screen_is_black_before_the_film_takes_the_player() -> void:
	var opening: FlowBeat = OpeningFlow.default_beats()[0]
	var world: HomeWaters = opening.scene.instantiate() as HomeWaters
	auto_free(world)
	opening.prepare.call(world)
	world.title.settle_seconds = 0.05
	world.title.lettering_fade = 0.05
	world.title.pullback_seconds = 0.1
	var runner: GdUnitSceneRunner = scene_runner(world)
	var fade: ScreenFade = world.get_node(^"StewFade") as ScreenFade
	assert_object(fade).is_not_null()
	# The film's own @fade cues drive this node, so the title must bow out
	# through the same one for @fade in 3.0 to lift it.
	assert_object(world.walk.film_fade).is_same(fade)
	assert_object(world.title.exit_fade).is_same(fade)
	var model: Node3D = world.walk.player.get_node_or_null("Model") as Node3D
	assert_object(model).is_not_null()
	assert_bool(model.visible).is_false()
	# A Dictionary, because a lambda gets a copy of a plain bool.
	var state: Dictionary[String, bool] = {"exposed": false}
	var watch: Callable = func() -> void:
		state["exposed"] = state["exposed"] or not fade.is_covering()
	# Both hand-overs: the model is shown on pulling_back and the camera
	# changes on started. HomeWalk is connected first, so these see the state
	# it left behind.
	world.title.pulling_back.connect(watch)
	world.title.started.connect(watch)
	world.title.press()
	world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(runner, 150)
	assert_bool(world.title.phase == HomeTitle.Phase.DONE).is_true()
	assert_bool(model.visible).is_true()
	assert_bool(state["exposed"]).is_false()
	assert_bool(fade.is_covering()).is_true()
	world.walk.conversation.stop()


func test_the_held_view_keeps_its_unbroken_shot() -> void:
	var opening: FlowBeat = OpeningFlow.default_beats()[0]
	var world: HomeWaters = opening.scene.instantiate() as HomeWaters
	auto_free(world)
	world.title.enabled = true
	world.title.settle_seconds = 0.05
	world.title.lettering_fade = 0.05
	world.title.pullback_seconds = 0.1
	world.walk.view_talk = HomeWalk.VIEW_TALK
	var runner: GdUnitSceneRunner = scene_runner(world)
	var fade: ScreenFade = world.get_node(^"StewFade") as ScreenFade
	assert_object(world.title.exit_fade).is_null()
	world.title.press()
	world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(runner, 90)
	# Only the film bows out to black: the lantern's flight carries the camera
	# over without a cut, so nothing may cover it.
	assert_bool(fade.is_covering()).is_false()
	world.walk.conversation.stop()
