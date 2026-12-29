class_name ReefVent
extends Node3D
## A breathing hole in the sea bed (#1143): swim in and it gathers itself, then throws you up
## out of the sea to [member lands_at], a long way up the hill. It bubbles all the time, and
## rings the water above it, so it can be found from the shore as well as from the sea.
## It only throws somebody who has come up to it through the passage under the falls: anyone
## sinking in from above goes down through it and finds the sea cave.

signal gathered
signal thrown(speed: Vector3)

const GATHERS: float = 0.75
## Down in the passage is at least this deep in the world.
const ROOFED: float = -3.3
## Come up this near the top and the passage has to be swum again, in metres of depth.
const SURFACED: float = 1.0

## Where it throws you, in the world.
@export var lands_at: Vector3 = Vector3(4.2, 9.6, 17.6)
## How far above that you fly, in metres.
@export var over: float = 3.2
@export var round: float = 1.35
## The middle of the passage, in the world (only x and z count), and how far round it reaches.
@export var passage: Vector3 = Vector3(4.6, -5.4, -3.4)
@export var passage_round: float = 4.2

var swimmer: ReefSwimmer
var optics: ReefOptics
var spray: ReefSpray

var _from_below: bool = false
var _in_for: float = 0.0
var _throwing: bool = false
var _puff: float = 0.0
var _ring: float = 0.0


func _ready() -> void:
	process_physics_priority = 15


func _physics_process(delta: float) -> void:
	_puff -= delta
	_ring -= delta
	if _puff <= 0.0 and spray != null:
		_puff = 0.04 if _throwing or _in_for > 0.0 else 0.22
		spray.bubble(global_position + Vector3.UP * 0.4, 12 if _throwing else 3, 0.5,
				Vector3.UP * (9.0 if _throwing else 1.6))
	if _ring <= 0.0 and optics != null:
		_ring = 0.9
		optics.ring(global_position + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4)),
				0.55)
	if swimmer == null or not swimmer.is_swimming():
		_in_for = 0.0
		_throwing = false
		_from_below = false
		return
	var way: Vector3 = swimmer.middle() - global_position
	if not _throwing:
		_from_below = came_from_below(_from_below, swimmer.middle(), swimmer.depth())
	var inside: bool = _from_below and way.slide(Vector3.UP).length() < round and way.y > -0.5
	if _throwing:
		_throw(way)
	elif inside and way.y < 2.6:
		if _in_for <= 0.0:
			gathered.emit()
		_in_for += delta
		# It draws you down to its middle first.
		swimmer.current += (Vector3(0.0, 0.7, 0.0) - way) * 1.6
		_throwing = _in_for > GATHERS
	else:
		_in_for = 0.0


## Whether somebody now at [param at], [param deep] under the top, has come by way of the
## passage, given that they [param had] a moment ago.
func came_from_below(had: bool, at: Vector3, deep: float) -> bool:
	if deep < SURFACED:
		return false
	var off: Vector2 = Vector2(at.x - passage.x, at.z - passage.z)
	return had or (at.y < ROOFED and off.length() < passage_round)


func _throw(way: Vector3) -> void:
	swimmer.current = Vector3(-way.x * 3.0, 13.0, -way.z * 3.0)
	if swimmer.depth() > 0.9 and swimmer.is_under():
		return
	_throwing = false
	_in_for = 0.0
	_from_below = false
	var speed: Vector3 = throw_speed(swimmer.player.global_position,
			swimmer.player.get_gravity().length())
	swimmer.throw_out(speed)
	thrown.emit(speed)


## How fast to leave [param from] to come down at [member lands_at].
func throw_speed(from: Vector3, gravity: float) -> Vector3:
	var top: float = maxf(lands_at.y - from.y, 0.0) + over
	var up: float = sqrt(2.0 * gravity * top)
	var seconds: float = up / gravity + sqrt(2.0 * over / gravity)
	var flat: Vector3 = (lands_at - from).slide(Vector3.UP) / seconds
	return flat + Vector3.UP * up
