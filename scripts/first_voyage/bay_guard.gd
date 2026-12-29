extends "res://scripts/combat/rockclaw.gd"
## Out by the ribs of the wreck. The first afternoon is safe even at half a heart.
signal splintered
signal fish_taken
var armed_day: bool = false
var boards: Vector3
var investigate: float = 0.0
var _stone: Vector3
var _warned: bool = false


func distract(at: Vector3) -> void:
	if is_dead() or is_eating() or mood == Mood.FIGHTING or not can_hear(at, 12):
		return
	_stone = at
	investigate = 4.15
	mood = Mood.WARY
	_homing = false
	alarm = STARES_AT + 0.08


func _fight(delta: float) -> void:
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
	if (distance > leash or feet.y < -0.55) and not _heard:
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


func _reachable_food(food: Smell) -> bool:
	return food.global_position.distance_to(_post) <= leash and food.global_position.y >= -0.55


func _go_to_food(who: Player3D) -> bool:
	var tempted: bool = super(who)
	if is_eating() and _meal.item.item == NetFishing.HERRING:
		fish_taken.emit()
	return tempted


func _walk_to(goal: Vector3, close: float, pace: float = walk_speed) -> bool:
	if goal.distance_to(_post) > leash or goal.y < -0.55:
		return true
	return super(goal, close, pace)


func _on_attacked() -> void:
	if lunge_reaches(boards):
		splintered.emit()
	if armed_day:
		super()
	elif _can_hit():
		var who: Player3D = _find_duellist().get_parent() as Player3D
		var body := who.get_node(^"Model/Character") as CharacterModel
		body.act(&"React_Hit", 0.0, 0.0, 1.73, CharacterModel.Pose.HURT, 0.26)
		who.knock_back(Vector3.ZERO, 0.31)
