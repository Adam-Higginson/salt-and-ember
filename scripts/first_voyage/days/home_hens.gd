extends Node
## Bea's hens by the clock (#1239). By day they're in her garden. When she walks down for
## supper they go too, in a line, the last one late. They sleep at the inn's fire, and go
## home by themselves in the morning.
##
## Where they are is never saved: it's the clock's to say ([method place]).

const Hearth = preload("res://scripts/first_voyage/inn/inn_hearth.gd")
const WHO: StringName = &"Bea"
## Up and off home, out with Bea, in to the fire, and in by now whatever has kept her, in minutes.
const UP: float = 6.5 * 60.0
const SUPPER: StringName = &"Supper"
const WALK: StringName = &"QuayWalk"
const IN_BY: float = 18.0 * 60.0 + 40.0
## One after another, in seconds.
const IN_TURN: PackedFloat32Array = [0.0, 1.6, 6.0]

enum Where { YARD, WALKING_DOWN, ON_THE_QUAY, AT_THE_FIRE, WALKING_HOME }

var where: Where = Where.YARD
var hens: Array[Hen] = []

var _village: VillageDay
var _hearth: Hearth
var _flock: Flock
var _yard: Node3D
var _turn: int = 0


func setup(world: ReefWaters, village: VillageDay, hearth: Hearth) -> void:
	_village = village
	_hearth = hearth
	var home: Node = world.get_node(^"Wildlife/BeasHens")
	_flock = home.get_node(^"Flock") as Flock
	_yard = home.get_node(^"Yard") as Node3D
	for member: WalkingAnimal in _flock.members:
		hens.append(member as Hen)
	hearth.take_in(hens, world.walk.player)
	village.moved_on.connect(_on_moved_on)
	village.settled.connect(place)
	place()


## Puts them where the clock says at once.
func place() -> void:
	_flock.stop()
	_turn += 1
	var now: float = _village.clock.now()
	var bea: DayBlock = _village.doing(WHO)
	_use_yard(_yard)
	if now < UP or now >= IN_BY or (bea != null and bea.name == SUPPER):
		where = Where.AT_THE_FIRE
		for i: int in hens.size():
			hens[i].sleep_at(_hearth.roost(i))
	elif bea != null and bea.name == WALK:
		_peck_about_the_quay()
		for hen: Hen in hens:
			hen.potter_at_once()
	else:
		where = Where.YARD
		for hen: Hen in hens:
			hen.potter_at_once()


func _process(_delta: float) -> void:
	if _village == null:
		return
	var now: float = _village.clock.now()
	match where:
		Where.YARD:
			if now >= IN_BY:
				_go_in()
		Where.WALKING_DOWN:
			if now >= IN_BY:
				_go_in()
			elif _village.is_at_work(WHO) or _has_stopped():
				_peck_about_the_quay()
		Where.ON_THE_QUAY:
			if now >= IN_BY:
				_go_in()
		Where.AT_THE_FIRE:
			if now >= UP and now < 12.0 * 60.0:
				_go_home()
		Where.WALKING_HOME:
			if hens[0].global_position.distance_to(_home_gate()) < 1.5:
				_flock.stop()
				where = Where.YARD
				for hen: Hen in hens:
					hen.potter()


func _on_moved_on(who: StringName, block: DayBlock) -> void:
	if who != WHO:
		return
	if block.name == WALK and where == Where.YARD:
		where = Where.WALKING_DOWN
		for hen: Hen in hens:
			hen.be_led()
		_flock.follow(_village.residents[WHO].body)
	elif block.name == SUPPER and where in [Where.WALKING_DOWN, Where.ON_THE_QUAY]:
		_go_in()


# Bea has got to where she was going and stands there.
func _has_stopped() -> bool:
	return not _village.is_walking(WHO) and _village.doing(WHO).name == WALK \
			and _village.residents[WHO].body.global_position.distance_to(
			_village.doing(WHO).global_position) < 2.0


func _peck_about_the_quay() -> void:
	where = Where.ON_THE_QUAY
	_flock.stop()
	_use_yard(_yard.get_node(^"../Quay") as Node3D)
	for hen: Hen in hens:
		hen.potter()


func _go_in() -> void:
	where = Where.AT_THE_FIRE
	_flock.stop()
	_turn += 1
	_use_yard(_yard)
	for i: int in hens.size():
		_send_in(i, _turn)


func _send_in(i: int, turn: int) -> void:
	if IN_TURN[i] > 0.0:
		await get_tree().create_timer(IN_TURN[i], false, true).timeout
	# Put somewhere else since, by a sleep or a loaded voyage.
	if turn != _turn:
		return
	var hen: Hen = hens[i]
	var way: PackedVector3Array = _village.paths.route_in_world(hen.global_position, _hearth.below(i))
	way.append(_hearth.below(i))
	hen.roost(way, _hearth.roost(i), hen.hurry_pace * (1.25 if i == hens.size() - 1 else 0.85))


func _go_home() -> void:
	where = Where.WALKING_HOME
	_turn += 1
	var first: Hen = hens[0]
	for i: int in hens.size():
		if hens[i] != first:
			hens[i].be_led(_hearth.below(i))
	first.be_led(_hearth.below(0), _lead_home)
	first.leads = _lead_home


func _lead_home() -> void:
	var first: Hen = hens[0]
	var way: PackedVector3Array = _village.paths.route_in_world(
			first.global_position, _home_gate())
	way.append(_home_gate())
	first.walk_via(way, Vector3.ZERO, first.hurry_pace * 0.75)
	if not _flock.is_following():
		_flock.follow(first)


func _home_gate() -> Vector3:
	return (_yard.get_child(0) as Node3D).global_position


func _use_yard(yard: Node3D) -> void:
	for hen: Hen in hens:
		hen.yard = yard
