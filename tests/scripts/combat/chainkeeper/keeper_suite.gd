extends GameTestSuite

var trial: Node3D
var player: Player3D
var runner: GdUnitSceneRunner


func open_trial() -> void:
	trial = preload("res://scenes/prototype/chainkeeper_trial.tscn").instantiate() as Node3D
	auto_free(trial)
	runner = scene_runner(trial)
	await physics_ticks(runner, 4)
	player = trial.get_node(^"Player") as Player3D


func until(ready: Callable, what: String, ticks: int = 900) -> bool:
	for i: int in ticks:
		if ready.call():
			return true
		await physics_ticks(runner, 1)
	fail("It never happened: %s. Player at %s" % [what, player.global_position])
	return false


func _halves() -> int:
	return (player.get_node(^"Duellist") as Duellist).hearts.halves


## Earn a stuck hook. Keep the starting position for the next exchange.
func evade_opening_hook(keeper: Chainkeeper) -> bool:
	if not await until(func() -> bool: return keeper.phase == &"cast", "opening throw"):
		return false
	var start: Vector3 = player.global_position
	var health: int = _halves()
	if not player.dodge(preload("res://data/combat/sidehop.tres"), Vector3.LEFT):
		fail("Could not dodge the opening throw")
		return false
	if not await until(func() -> bool: return keeper.phase == &"miss", "evaded hook"):
		return false
	assert_int(_halves()).is_equal(health)
	if not await until(func() -> bool: return keeper.is_open(), "hook stuck"):
		return false
	player.global_position = start
	player.velocity = Vector3.ZERO
	return true


## Evade committed attacks and close on the openings using the knife alone.
func beat_keeper(keeper: Chainkeeper) -> bool:
	if not await until(func() -> bool: return keeper.phase == &"windup", "opening wind-up"):
		return false
	if not await fight_chainkeeper(runner, player, keeper):
		return false
	return await until(func() -> bool: return not trial.has_node(^"Chainkeeper"), "collapse ends")
