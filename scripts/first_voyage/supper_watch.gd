extends "res://scripts/first_voyage/seventh_ship.gd"
## The same illustrated opening, seen through the glass over the twins’ den.

const NestDeparture = preload("res://scripts/first_voyage/nest_departure.gd")
const SupperRun = preload("res://scripts/first_voyage/supper_walk.gd")


func _init() -> void:
	at_nest = true
	watch_state.at_nest = true
	departure = NestDeparture.new()
	voyage = SupperRun.new()


func _prepare(world: ReefWaters) -> void:
	super._prepare(world)
	# Keep the passing sail clear of the flame during the match cut.
	var traffic: Node3D = world.get_node(^"FarWorld/Traffic/TrafficMid") as Node3D
	traffic.position.x = 220.0
	# Give a player who counts along six other sails, and one unambiguous cutter.
	var outer: FarShip = world.get_node(^"FarWorld/Traffic/TrafficFarRight") as FarShip
	outer.masts = 2
	var brig: FarShip = FarShip.new()
	brig.name = "WestwardBrig"
	brig.position = Vector3(-465, 0.2, -562)
	brig.heading_degrees = 265
	brig.speed = 0.18
	brig.masts = 2
	brig.through_fog = true
	traffic.get_parent().add_child(brig)
	voyage.book.prefix = "user://first_voyage_supper"


func _lower() -> void:
	(voyage as SupperRun).spotted = watch_state.found
	await super()


func _pan(amount: Vector2) -> void:
	_target = (_target + amount / _zoom).clamp(Vector2(-36, -3), Vector2(28, 9))


func _sight(cutter: Vector2) -> StringName:
	var subject: StringName = super._sight(cutter)
	if subject in [&"cutter", &"beacon", &"flagship"]:
		return subject
	# From the oak the peaks sit behind the cutter. The chain rises to the right.
	if _angle.x > 16.0 and absf(_angle.y - (6.1 - (_angle.x - 16.0) * 0.32)) < 1.2:
		return &"chain"
	if _angle.y < 1.3 and absf(_angle.x) > 5.0:
		return &"fog"
	return &""
