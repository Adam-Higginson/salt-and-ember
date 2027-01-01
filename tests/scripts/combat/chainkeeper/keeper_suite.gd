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
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	if not await until(func() -> bool: return keeper.phase == &"windup", "opening wind-up"):
		return false
	var last: StringName
	var evaded: bool = false
	var dodge_at: Dictionary[StringName, float] = {
		&"sweep": 0.91, &"punch": 0.46, &"backhand": 0.39, &"drag": 0.77,
		&"smash": 1.31, &"charge": 0.23, &"spin": 0.28, &"shove": 0.31, &"cast": 0.33,
		&"stomp": 0.53, &"belly_slam": 1.19, &"knee": 0.23,
	}
	# Budget the same number of exchanges per point of armour as the fight grows.
	for beat: int in 6 * Chainkeeper.HEALTH:
		if keeper.life == 0:
			break
		if last != keeper.phase:
			last = keeper.phase
			evaded = false
		var target: Vector3 = keeper.global_position
		var gap: float = player.global_position.distance_to(target)
		player.face_towards(target)
		if dodge_at.has(last) and not evaded and keeper.elapsed >= dodge_at[last]:
			var away: Vector3 = Duellist.flat_direction(target, player.global_position)
			if last in [&"spin", &"stomp", &"belly_slam"]:
				evaded = player.dodge(preload("res://data/combat/backflip.tres"), away)
			else:
				var side: Vector3 = away.cross(Vector3.UP)
				if side.dot(keeper.anchor + keeper.retry_offset - player.global_position) < 0.0:
					side = -side
				if last in [&"cast", &"smash", &"punch", &"shove", &"knee"]:
					side = (side - away * 0.72).normalized()
				evaded = player.dodge(preload("res://data/combat/sidehop.tres"), side)
		# At a sliver of life even a glancing cut can finish the fight.
		var press: bool = keeper.takes_full_damage() or keeper.life <= Chainkeeper.HEALTH / 20
		if press or last in [&"idle", &"rage", &"recovery", &"pursue"]:
			if gap > 1.7:
				await walk_to_3d(runner, player, target, 8, 1.45)
			elif press:
				fighter.strike()
		await physics_ticks(runner, 4)
	if keeper.life > 0:
		fail("Could not beat the keeper, life %s, phase %s, player %s" % [
				keeper.life, keeper.phase, player.global_position])
		return false
	return await until(func() -> bool: return not trial.has_node(^"Chainkeeper"), "collapse ends")
