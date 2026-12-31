extends "res://scripts/first_voyage/supper_watch.gd"
## The previous supper rehearsal remains available to its own saves.
const Morning = preload("res://scripts/first_voyage/lantern_walk.gd")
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


func _lower() -> void:
	if not looking:
		return
	if voyage.book.campaign:
		# Catch the breaker before leaving the eyepiece. The trial still
		# rehearses a second visit after putting up the chart.
		looking = false
		_words.close()
		refresh_glyphs()
		departure.dialogue = &"balcony"
		var run := voyage as Morning
		run.shoal.horn()
		_fade_to(1.0, 0.26)
		await _fade.finished
		run.shoal.begin(run.hut.lookout_eye(), false)
		_fade_to(0.0, 0.38)
		_following_glint = true
		while _following_glint and run.shoal.elapsed < Morning.Shoal.LENGTH:
			await get_tree().process_frame
			run.shoal.advance(get_process_delta_time())
		_following_glint = false
		# A skipped breaker mustn't drift unseen while the twins talk.
		# Keep the last image until the iris shuts. begin_walk settles it.
		run.shoal.lantern.freeze = true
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


func _sight(cutter: Vector2) -> StringName:
	var subject: StringName = super(cutter)
	if subject in [&"cutter", &""]:
		return &"hills" if absf(_angle.x) > 5.0 else &""
	return subject
