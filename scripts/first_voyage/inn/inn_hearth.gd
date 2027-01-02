extends Node3D
## The fire at the Needle & Net at night: where Bea's hens sleep, the lantern Nell leaves for
## them, and the chair beside it. Somebody who sits there and keeps still has company.

const Cooking = preload("res://scripts/first_voyage/days/hearth_cooking.gd")
const MorningFind = preload("res://scripts/first_voyage/days/morning_find.gd")
const SCENE: String = "res://scenes/prototype/first_voyage/inn/inn_hearth.tscn"
## With somebody sat here, one looks up after this long, and comes down after this, in seconds.
const LOOKS_UP: float = 5.0
const COMES_DOWN: float = 9.0
## After being got up on, she doesn't come again for this long, in seconds.
const OFFENDED: float = 40.0

## What makes the chair solid, which lets whoever sits into it.
const CHAIR: NodePath = ^"../Fittings/ChairBox"

var hens: Array[Hen] = []

var _sat_for: float = -1.0
var _offended: float = 0.0
var _has_looked: bool = false
var _visitor: Hen = null
var _sitter: Player3D = null

@onready var lantern: LeanedLantern = $Lantern
@onready var seat: Sit = $Chair
@onready var cooking: Cooking = $Cooking
@onready var egg: MorningFind = $Egg
@onready var _chair: CSGShape3D = get_node(CHAIR)
@onready var _stand: Marker3D = $StandUp
@onready var _by_the_boots: Marker3D = $ByTheBoots


func _ready() -> void:
	seat.sat.connect(_sat_down)
	seat.stood.connect(_got_up)
	lantern.slipped.connect(_wake_the_leaner)


## Who sleeps here, in the order of the places on the stone, and who may sit by them.
func take_in(those: Array[Hen], player: Player3D) -> void:
	_sitter = player
	hens = those
	hens[-1].leans = true


func roost(i: int) -> Transform3D:
	return ($Roosts.get_child(i) as Node3D).global_transform


## The floor in front of a place on the stone.
func below(i: int) -> Vector3:
	var place: Transform3D = roost(i)
	var spot: Vector3 = place.origin + global_basis.x * 0.46
	spot.y = global_position.y
	return spot


func _physics_process(delta: float) -> void:
	if hens.is_empty():
		return
	var leaner: Hen = hens[-1]
	if leaner.is_asleep() and not lantern.leaned_on and absf(lantern.tipped()) < 0.5:
		lantern.leaned_on = true
	elif lantern.leaned_on and leaner.mood != Hen.Mood.ROOSTING:
		lantern.shove()
	_offended = maxf(_offended - delta, 0.0)
	if _sat_for < 0.0 or _offended > 0.0 or _visitor != null:
		return
	var nearest: Hen = hens[0]
	if nearest.mood != Hen.Mood.ROOSTING:
		_sat_for = 0.0
		return
	_sat_for += delta
	if _sat_for > LOOKS_UP and not _has_looked:
		_has_looked = true
		nearest.look_up(seat.global_position + Vector3.UP)
	if _sat_for > COMES_DOWN:
		_visitor = nearest
		nearest.move_to(below(0), _by_the_boots.global_position, _by_the_boots.global_transform)


# The chair is solid, and would push them off its cushion.
func _sat_down() -> void:
	_sat_for = 0.0
	_chair.use_collision = false


func _got_up() -> void:
	_sat_for = -1.0
	_sitter.global_position = _stand.global_position
	_sitter.reset_physics_interpolation()
	_chair.use_collision = true
	_has_looked = false
	if _visitor == null:
		return
	var back: Hen = _visitor
	_visitor = null
	_offended = OFFENDED
	back.complain()
	back.move_to(back.global_position, below(0), roost(0))


func _wake_the_leaner() -> void:
	var leaner: Hen = hens[-1]
	if not leaner.is_asleep():
		lantern.shove()
		return
	leaner.glare()
	await get_tree().create_timer(Hen.SHOVES, false, true).timeout
	lantern.shove()
