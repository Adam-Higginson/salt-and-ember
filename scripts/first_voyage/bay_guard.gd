extends "res://scripts/combat/rockclaw.gd"
## Out by the ribs of the wreck. A landed blow sends you back to the approach.
const CATCH: Animation = preload("res://assets/placeholder/anims/first_voyage/gull_drop.tres")
var _on_sand: Transform3D
signal splintered
signal fish_taken
var armed_day: bool = false
var boards: Vector3
var retry_sand: Vector3
var investigate: float = 0.0
var guarding_timber: bool = false
var washed: Smell
var drop_time := -1.0
var drop_point: Vector3
var _stone: Vector3
var _warned: bool = false


## Restrict the faster, more possessive guard to the lantern rehearsal.
func guard_timber() -> void:
	guarding_timber = true
	notice_seconds = 0.64
	first_slam_delay = 0.32
	sight_arc = 152.0
	sight = 6.45
	attack_reach = 2.28
	windup_seconds = 0.96
	commit_seconds = 0.28
	opening_seconds = 0.83
	cycle.windup_seconds = windup_seconds
	cycle.commit_seconds = commit_seconds
	cycle.opening_seconds = opening_seconds
	chase_speed = 4.55
	search_speed = 3.85
	walk_speed = 4.5
	leash = 7.15
	lose_seconds = 1.2
	distracted = 0.24
	# The real thrown fish stays desirable even after a player has been spotted.
	appetite = appetite.duplicate() as Appetite
	appetite.tempted_in_a_fight = true
	appetite.full_seconds = 0.5


## A wave-flung minnow shows the trick, but is gone in one bite. A meal,
## a clockwork decoy or a skilful stone skip draws the crab away for longer.
func can_salvage() -> bool:
	if is_dead() or not visible:
		return true
	if _flat(boards).length() < 2.2:
		return false
	return (is_eating() and not eating_sample()) or investigate > 0.0 or is_instance_valid(_toy)


func eating_sample() -> bool:
	return is_eating() and is_instance_valid(washed) and _meal == washed


func distract(at: Vector3) -> void:
	if is_dead() or is_eating() or mood == Mood.FIGHTING or not can_hear(at, 12):
		return
	_stone = at
	investigate = 5.6 if guarding_timber else 4.15
	mood = Mood.WARY
	_homing = false
	alarm = STARES_AT + 0.08


func _fight(delta: float) -> void:
	if drop_time >= 0.0:
		if drop_time < 6.0:
			_walk_to(_post, .15, 1.3)
		elif drop_time > 8.6:
			_turn_to(drop_point, delta * .36)
			if drop_time > 11.25:
				_walk_to(drop_point, .82, 2.35)
		return
	var foe: Duellist = _find_duellist()
	if foe == null:
		return
	var feet: Vector3 = foe.position()
	var distance: float = feet.distance_to(_post)
	if distance > 16:
		_warned = false
	elif not _warned and distance < 12:
		_warned = true
		($Sounds as CrabSounds).play(&"Snap" if has_node(^"Sounds/Snap") else CrabSounds.CLICK)
	if investigate > 0:
		var hero: Player3D = foe.get_parent() as Player3D
		var sprint: bool = hero.get_real_velocity().slide(Vector3.UP).length() > hero.speed * 1.1
		_heard = false
		investigate = maxf(0, investigate - delta)
		if _flat(feet).length() <= TOUCH or (sprint and distance < sight):
			investigate = 0
		else:
			if not _walk_to(_stone, 0.65, search_speed):
				_turn_to(_stone, delta)
			return
	if guarding_timber and is_eating():
		_heard = false
		# A watcher gets several chews. Approach the wreck and it gulps the
		# sample down before a sprint can reach the boards. Never rush real bait.
		var pace := 1.0
		if eating_sample():
			var gap := (feet - boards).slide(Vector3.UP).length()
			pace += 4.0 * (1.0 - smoothstep(6.0, 13.0, gap))
		_eat(delta * pace)
		return
	if (distance > leash or feet.y < -0.55) and (guarding_timber or not _heard):
		if not is_eating() and not _is_mid_blow():
			leave_be()
			_heard = false
			# A good throw lands while the twins are still safely out of reach.
			# Let the guard smell it without letting it pursue them out to sea.
			_full = maxf(0.0, _full - delta)
			if not _go_to_food(foe.get_parent() as Player3D):
				_watch_post(delta)
			return
	super(delta)


func _animate(delta: float) -> void:
	if drop_time >= 8.6 and drop_time < 11.25 and _player != null:
		_pose(&"Alert", smoothstep(8.6, 10.25, drop_time), delta)
	else:
		super(delta)


func _eat(delta: float) -> void:
	if not eating_sample():
		super(delta)
		return
	var fish := _meal.get_parent() as Node3D
	if _eaten == 0.0:
		_on_sand = fish.global_transform
	super(delta)
	if not eating_sample():
		return
	# The sand mark varies with the slope. Fit the Blender kick to both
	# contacts, then follow the head bob as the fish disappears into the jaw.
	var kick := CATCH.position_track_interpolate(4, _eaten)
	var spin := Basis(CATCH.rotation_track_interpolate(5, _eaten))
	var mouth := to_global(Vector3(0, .39, -.47 + .10 * smoothstep(.72, 1.38, _eaten)))
	var at := _on_sand.origin.lerp(mouth, kick.x) + Vector3.UP * kick.y + global_basis.x * kick.z
	fish.visible = _eaten < 1.4
	var size := 1.0 - .93 * smoothstep(.42, 1.38, _eaten)
	fish.global_transform = Transform3D(_on_sand.basis * spin * size, at)


func _approach(delta: float, distance: float, seen: bool) -> void:
	if not guarding_timber or not seen or cycle.state != CrabCycle.State.IDLE:
		super(delta, distance, seen)
		return
	# Step across a runner's line to the plank, then commit to the usual
	# telegraphed slam. No tracking or steering once the tell locks in.
	if distance > attack_reach * 0.88:
		var hero := _find_duellist().get_parent() as Player3D
		var lead := hero.get_real_velocity().slide(Vector3.UP).limit_length(5.5) * 0.22
		var cut := _heed + lead
		if cut.distance_to(_post) > leash:
			cut = _heed
		var step := _flat(cut).normalized() * chase_speed
		_turn_to(_heed, delta)
		velocity.x = step.x
		velocity.z = step.z
		return
	_circle = minf(_circle, 0.15)
	super(delta, distance, seen)


func _reachable_food(food: Smell) -> bool:
	return food.global_position.distance_to(_post) <= leash and food.global_position.y >= -0.55


func _go_to_food(who: Player3D) -> bool:
	var tempted: bool = super(who)
	if is_eating() and _meal.item.item == NetFishing.HERRING:
		if guarding_timber:
			# Keep the eating loop readable after the camera settles behind the player.
			_meal_seconds = 5.0 if eating_sample() else 9.0
		if not eating_sample():
			fish_taken.emit()
	return tempted


func _walk_to(goal: Vector3, close: float, pace: float = walk_speed) -> bool:
	if goal.distance_to(_post) > leash or goal.y < -0.55:
		return true
	return super(goal, close, pace)


func _on_attacked() -> void:
	if not guarding_timber and lunge_reaches(boards):
		splintered.emit()
	if guarding_timber:
		if _can_hit():
			_strike_runner(_find_duellist())
	elif armed_day:
		super()
	elif _can_hit():
		var who: Player3D = _find_duellist().get_parent() as Player3D
		var body := who.get_node(^"Model/Character") as CharacterModel
		body.act(&"React_Hit", 0.0, 0.0, 1.73, CharacterModel.Pose.HURT, 0.26)
		who.knock_back(Vector3.ZERO, 0.31)


func _strike_runner(foe: Duellist) -> void:
	match foe.receive_hit(1, global_position):
		Duellist.Hit.PARRIED:
			cycle.parry()
		Duellist.Hit.PARRIED_PERFECTLY:
			cycle.parry(true)
		Duellist.Hit.LANDED:
			if not foe.is_down:
				var recovery := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
				recovery.tween_interval(foe.stumble_seconds)
				recovery.tween_callback(_return_to_sand.bind(foe))


func _return_to_sand(foe: Duellist) -> void:
	if not is_instance_valid(foe) or foe.is_down:
		return
	var who := foe.get_parent() as Player3D
	who.global_position = retry_sand
	who.reset_motion()
	who.reset_physics_interpolation()
	who.face_towards(boards)
	who.camera_rig.look_along((boards - retry_sand).slide(Vector3.UP))
	who.camera_rig.reframe()
	leave_be()
