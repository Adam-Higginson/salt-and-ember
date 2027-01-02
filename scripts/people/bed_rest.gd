class_name BedRest
extends Node
## Somebody in a bed you can see (the watch house's bunks): down onto it, asleep, and up again.
## Their [Islander] makes one when they come to a stop with an [member IslanderStop.bed], and it
## goes when they're on their feet.
##
## The clips are made on the spot ([code]Sleep_Down[/code], [code]Sleep[/code],
## [code]Sleep_Up[/code]): this carries the body from beside the bed onto it while the middle of
## the clip plays, and back. Without the clips they're carried over more simply.

## They're standing beside the bed again.
signal got_up

enum Part { GETTING_IN, ASLEEP, GETTING_UP }

const SLEEP: StringName = &"Sleep"
const GET_IN: StringName = &"Sleep_Down"
const GET_UP: StringName = &"Sleep_Up"
## Seconds to get in or out with no clip for it.
const PLAINLY: float = 1.8
## The share of [constant GET_IN] in which the body goes from the floor to the mattress: they sit
## on the edge before it, and settle after it. Getting up is the same backwards.
const SWING: Vector2 = Vector2(0.35, 0.8)
## Seconds to turn from how they came up to the bed to how they sit down on it.
const TURNS: float = 0.45

var part: Part = Part.GETTING_IN

var _who: Crewmate
var _walker: GroundWalker
var _animator: CrewAnimator
var _came: Transform3D
var _beside: Transform3D
var _bed: Transform3D
var _wakes_to: StringName
var _seconds: float = PLAINLY
var _gone: float = 0.0
## The blanket on it, if it's one that moves.
var _blanket: BunkBlanket


## Puts [param who] to bed on [param mattress] (its -Z towards the feet), having stood beside it at
## [param beside]. [param at_once] has them asleep there already.
static func lie_down(who: Crewmate, walker: GroundWalker, animator: CrewAnimator,
		beside: Transform3D, mattress: Node3D, at_once: bool) -> BedRest:
	var rest: BedRest = BedRest.new()
	rest.name = "BedRest"
	rest._who = who
	rest._walker = walker
	rest._animator = animator
	rest._came = who.global_transform
	rest._beside = _level(beside)
	rest._bed = _level(mattress.global_transform)
	rest._blanket = BunkBlanket.on(mattress)
	who.add_child(rest)
	walker.follow_ground = false
	who.keeps_seat = true
	who.asleep = true
	who.rest()
	if at_once:
		animator.set_idle(SLEEP)
		animator.skip_getting_down()
		who.snap_turn()
		rest._sleep()
		rest._cover(BunkBlanket.Lies.DRAWN_UP, true)
		who.reset_physics_interpolation()
	else:
		rest._begin(Part.GETTING_IN, GET_IN)
		animator.set_idle(SLEEP)
	return rest


func _physics_process(delta: float) -> void:
	if part == Part.ASLEEP:
		return
	_gone = minf(_gone + delta, _seconds)
	var share: float = _gone / _seconds
	if part == Part.GETTING_UP:
		share = 1.0 - share
	var over: float = smoothstep(SWING.x, SWING.y, share)
	var from: Transform3D = _beside
	if part == Part.GETTING_IN and _gone < TURNS:
		from = _between(_came, _beside, smoothstep(0.0, TURNS, _gone))
	_who.global_transform = _between(from, _bed, over)
	_over_floor(_who.global_position.y - _beside.origin.y)
	if _gone < _seconds:
		return
	if part == Part.GETTING_IN:
		_sleep()
	else:
		leave_at_once()


## However it ends, half in or not, they stand on their own floor again.
func _exit_tree() -> void:
	if is_instance_valid(_animator) and is_instance_valid(_animator.character):
		_animator.character.floor_below = 0.0


## Starts them getting up, to idle in [param clip] once they're standing.
func get_up(clip: StringName) -> void:
	if part == Part.GETTING_UP:
		return
	_wakes_to = clip
	# Turned back half in, they've only as far to go as they came.
	var still: float = 1.0 if part == Part.ASLEEP else _gone / _seconds
	_begin(Part.GETTING_UP, GET_UP)
	_gone = (1.0 - still) * _seconds
	_who.asleep = false
	_animator.set_idle(clip)


## On their feet beside the bed now: a story wants them, or somebody has just moved them.
func leave_at_once() -> void:
	_who.keeps_seat = false
	_who.asleep = false
	_who.global_transform = _beside
	_over_floor(0.0)
	_walker.follow_ground = true
	if part != Part.GETTING_UP:
		_animator.start_standing(&"Idle")
		_animator.set_idle(&"Idle")
	_cover(BunkBlanket.Lies.MADE)
	_shut_eyes(false)
	got_up.emit()
	queue_free()


func _begin(what: Part, clip: StringName) -> void:
	part = what
	_gone = 0.0
	_cover(BunkBlanket.Lies.TURNED_BACK)
	_shut_eyes(false)
	var length: float = 0.0
	if _animator.character != null:
		length = _animator.character.clip_length(clip)
	_seconds = length if length > 0.0 else PLAINLY


func _sleep() -> void:
	part = Part.ASLEEP
	_who.global_transform = _bed
	_over_floor(0.0)
	_cover(BunkBlanket.Lies.DRAWN_UP)
	_shut_eyes(true)


## Their boots belong on the floor, [param height] metres under them, and not where the body is.
func _over_floor(height: float) -> void:
	if _animator.character != null:
		_animator.character.floor_below = maxf(height, 0.0)


func _shut_eyes(shut: bool) -> void:
	if _animator.character == null:
		return
	var face: ShapeFace = _animator.character.get_node_or_null(^"Face") as ShapeFace
	if face != null:
		face.eyes_closed = shut
	else:
		_animator.character.eyes_shut = shut


func _cover(how: BunkBlanket.Lies, at_once: bool = false) -> void:
	if is_instance_valid(_blanket):
		_blanket.lay(how, at_once)


static func _between(from: Transform3D, to: Transform3D, share: float) -> Transform3D:
	return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(
			to.basis.get_rotation_quaternion(), share)), from.origin.lerp(to.origin, share))


static func _level(at: Transform3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
