extends GameTestSuite
## The harbour children's hoop game is already going when the opening film's
## village shot looks at it, not only once the player has control (#761).

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## How close the two children and the hoop are to each other at their game.
const AT_PLAY: float = 3.0


func test_dot_and_otis_are_at_their_hoop_once_the_opening_film_starts() -> void:
	var world: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	hold_islanders_still(world)
	await physics_ticks(runner, 3)
	var dot: Crewmate = world.get_node(^"Islanders/Neighbours/Dot") as Crewmate
	var otis: Crewmate = world.get_node(^"Islanders/Neighbours/Otis") as Crewmate
	var hoop: Node3D = world.get_node(^"PromenadeLife/Hoop") as Node3D
	assert_bool(dot.is_present() and otis.is_present()).is_true()
	assert_float(dot.global_position.distance_to(hoop.global_position)).is_greater(AT_PLAY)
	assert_bool(world.walk.conversation.play(
			HomeWalk.OPENING_FILM, world.walk.player, &"island_life")).is_true()
	await physics_ticks(runner, 3)
	assert_float(dot.global_position.distance_to(hoop.global_position)).is_less(AT_PLAY)
	assert_float(otis.global_position.distance_to(hoop.global_position)).is_less(AT_PLAY)
	assert_float(dot.global_position.distance_to(otis.global_position)).is_less(AT_PLAY)
	assert_bool(dot.is_present() and otis.is_present()).is_true()
