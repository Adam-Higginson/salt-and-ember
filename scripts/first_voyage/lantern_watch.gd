extends "res://scripts/first_voyage/supper_watch.gd"
## The previous supper rehearsal remains available to its own saves.
const Morning = preload("res://scripts/first_voyage/lantern_walk.gd")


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
	departure.dialogue = &"stranded_lantern"
	await super()


func _sight(cutter: Vector2) -> StringName:
	var subject: StringName = super(cutter)
	if subject in [&"cutter", &""]:
		return &"hills" if absf(_angle.x) > 5.0 else &""
	return subject
