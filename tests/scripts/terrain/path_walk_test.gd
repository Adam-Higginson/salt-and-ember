extends GameTestSuite
## You can walk every path of the home island from end to end, both ways
## (#316): a body the player's size, moving as the player does, is steered
## along each walked line ([method IslandPaths.lines]) over the terrain's
## own collision and has to arrive. It catches a flight too steep to climb,
## a bank or a rock across the way, and a hole in the ground.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
## The player's jog, metres a second.
const SPEED: float = 3.5
## A walker that makes no headway for this many ticks is stuck.
const STUCK_TICKS: int = 180


## A body the player's shape, walked along a line of points.
class Walker extends CharacterBody3D:
	var way: PackedVector3Array = PackedVector3Array()
	var next: int = 1
	var stuck: int = 0
	var best: float = INF

	func _physics_process(delta: float) -> void:
		if next >= way.size():
			return
		var to: Vector3 = way[next] - global_position
		to.y = 0.0
		if to.length() < 0.5:
			next += 1
			best = INF
			stuck = 0
			return
		# Headway is getting nearer the next point than ever before.
		if to.length() < best - 0.02:
			best = to.length()
			stuck = 0
		else:
			stuck += 1
		var direction: Vector3 = to.normalized()
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
		velocity.y -= 20.0 * delta
		move_and_slide()


func test_every_path_can_be_walked_up_and_down() -> void:
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate() as Node3D
	auto_free(island)
	var runner: GdUnitSceneRunner = scene_runner(island)
	await physics_ticks(runner, 5)
	var lines: Array[PathLine] = IslandPaths.lines(get_tree())
	for index: int in lines.size():
		for downhill: bool in [false, true]:
			var way: PackedVector3Array = lines[index].points.duplicate()
			if downhill:
				way.reverse()
			var walker: Walker = _walker(island, way)
			var ticks: int = 0
			while walker.next < way.size() and walker.stuck < STUCK_TICKS and ticks < 6000:
				await physics_ticks(runner, 20)
				ticks += 20
			var reached: Vector3 = walker.global_position
			var arrived: bool = walker.next >= way.size()
			walker.free()
			assert_bool(arrived).override_failure_message(
					"Path %d %s: stuck at (%.1f, %.1f, %.1f), %d of %d points along" % [
					index, "going down" if downhill else "going up", reached.x, reached.y,
					reached.z, walker_progress(way, reached), way.size()]).is_true()


## Which of [param way]'s points is nearest [param at].
func walker_progress(way: PackedVector3Array, at: Vector3) -> int:
	var nearest: int = 0
	for i: int in way.size():
		if way[i].distance_squared_to(at) < way[nearest].distance_squared_to(at):
			nearest = i
	return nearest


func _walker(island: Node3D, way: PackedVector3Array) -> Walker:
	var walker: Walker = Walker.new()
	walker.floor_constant_speed = true
	walker.floor_snap_length = 0.2
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	walker.add_child(shape)
	walker.way = way
	island.add_child(walker)
	walker.global_position = way[0] + Vector3(0.0, 0.3, 0.0)
	return walker
