extends "res://scripts/first_voyage/supper_watch.gd"
## The previous supper rehearsal remains available to its own saves.
const Morning = preload("res://scripts/first_voyage/lantern_walk.gd")
var _sails: Array[FarShip] = []
var _following_glint: bool = false


func _init() -> void:
	watch_state.quiet_morning = true
	at_nest = true
	watch_state.at_nest = true
	departure = NestDeparture.new()
	voyage = Morning.new()


func start_campaign(resuming: bool) -> void:
	resume_walk = resuming
	voyage.book.campaign = true


func _prepare(world: ReefWaters) -> void:
	super(world)
	if voyage.book.campaign:
		voyage.book.prefix = VoyageSlots.prefix
		voyage.add_to_group(HomeKeeper.GROUP)
	else:
		voyage.book.prefix = "user://first_voyage_lantern"
	(world.get_node(^"FarWorld/Ships/ShipTiny") as FarShip).hide()
	for fleet: String in ["FarWorld/Ships", "FarWorld/Traffic"]:
		for ship: Node in world.get_node(fleet).get_children():
			if ship is FarShip:
				_sails.append(ship as FarShip)


func _lower() -> void:
	if not looking:
		return
	if voyage.book.campaign:
		departure.dialogue = &"balcony"
		var run := voyage as Morning
		run.shoal.horn()
		await _close_lens()
		run.shoal.begin(run.hut.lookout_eye(), false)
		_fade_to(0.0, 0.38)
		_following_glint = true
		while _following_glint and run.shoal.elapsed < Morning.Shoal.LENGTH:
			await get_tree().process_frame
			run.shoal.advance(get_process_delta_time())
		_following_glint = false
		# A skipped breaker mustn't drift unseen while the twins talk.
		run.shoal.lantern.freeze = true
		await _reveal_twins()
		return
	else:
		departure.dialogue = &"stranded_lantern"
	await super()


func _input(event: InputEvent) -> void:
	if _following_glint and (event.is_action_pressed(&"skip_cutscene") or
			event.is_action_pressed(&"menu_back") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_following_glint = false
		return
	super(event)


func _pan(amount: Vector2) -> void:
	_target = (_target + amount / _zoom).clamp(Vector2(-36, -3), Vector2(28, 13))


func _sight(_cutter_offset: Vector2) -> StringName:
	var tower := _offset(_beacon, 4.6)
	if absf(tower.x) < 0.19 and absf(tower.y) < 0.47:
		return &"beacon"
	if _offset_at(Morning.Shoal.REST + Vector3.UP * 3.0).length() < 0.32:
		return &"gull"
	for ship: FarShip in _sails:
		if ship.is_visible_in_tree() and _offset(ship, 9.0).length() < 0.28:
			return &"flagship"
	if _angle.x > 16.0 and absf(_angle.y - (6.1 - (_angle.x - 16.0) * 0.32)) < 1.2:
		return &"chain"
	return &"fog" if absf(_angle.y) < 1.5 else &""
