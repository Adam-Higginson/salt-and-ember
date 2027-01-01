class_name OfficersCap
extends Node
## Sarr's cap: on its peg by the door at home, and under their arm when they go out on duty. A child
## of Sarr. They take it down and hang it up with clips of their own (Cap_Take and Cap_Hang, parts of
## the day at the [code]CapHook[/code] mark), and with it under their arm they stand, walk and talk
## one-handed.
##
## Which it is comes from the part of the day alone, so there's nothing to save.

const MODEL: String = "res://assets/third_party/tripo/watch_cap/model.glb"
const TAKE: StringName = &"Cap_Take"
const HANG: StringName = &"Cap_Hang"
const STAND: StringName = &"Idle_Cap"
const WALK: StringName = &"Walk_Cap"
## When it's in which hand, in seconds into each clip: off the peg and in the left from the first,
## in the right from the second. Hanging it up, it goes to the left at the first and is on the peg
## from the second.
const TAKES: Vector2 = Vector2(1.25, 2.14)
const HANGS: Vector2 = Vector2(0.84, 1.82)
## Missed at its peg (somebody kept them talking), it's under their arm once they're this far off.
const OUT_OF_SIGHT: float = 4.0
## How much bigger it's worn than it was modelled, in the hand and on the peg alike.
const SIZE: float = 1.12
## Where it is in each hand, as its clips have it, in metres.
const IN_RIGHT: Transform3D = Transform3D(Vector3(-0.746, 0.658, 0.103), Vector3(0.3, 0.194, 0.934),
		Vector3(0.595, 0.727, -0.343), Vector3(-0.051, 0.049, 0.059))
const IN_LEFT: Transform3D = Transform3D(Vector3(0.966, -0.202, 0.165), Vector3(-0.049, 0.481, 0.875),
		Vector3(-0.256, -0.853, 0.455), Vector3(0.085, 0.194, -0.037))

enum At { PEG, LEFT, RIGHT }

## The parts of Sarr's day they have it with them for.
@export var out_with_it: Array[StringName] = [&"GreatChain", &"Entries", &"Home"]

var at: At = At.PEG

var _village: VillageDay
## The cap on the peg, hidden while it's out.
var _peg: Node3D
var _hands: Dictionary[At, Node3D] = {}
var _talks: Array[StringName] = []
var _listens: StringName
var _carried: bool = false

@onready var _who: Crewmate = get_parent() as Crewmate
@onready var _character: CharacterModel = get_node_or_null(^"../Model/Character") as CharacterModel
@onready var _animator: CrewAnimator = get_node_or_null(^"../Animator") as CrewAnimator


func _ready() -> void:
	# After the body has moved, so a clip that has just begun is known.
	process_priority = 1
	set_process(false)


## Goes by [param village]'s timetable from now on, with [param peg] the one that hangs in the house.
func setup(village: VillageDay, peg: Node3D) -> void:
	_village = village
	_peg = peg
	if _peg != null:
		_peg.scale = Vector3.ONE * SIZE
	if _character == null or _animator == null:
		return
	_talks = _animator.talk_animations
	_listens = _animator.listen_animation
	_character.dressed.connect(func(_shown: bool) -> void: _hands.clear())
	set_process(true)


## Whether they have it with them.
func is_carried() -> bool:
	return at != At.PEG


func _process(_delta: float) -> void:
	var now: At = _where()
	_keep_the_arm(now == At.RIGHT)
	_once_is_enough(now)
	if now == at and not _hands.is_empty():
		return
	at = now
	_hold(now)


func _where() -> At:
	var clip: StringName = _character.current_clip()
	var seconds: float = _character.clip_time()
	if clip == TAKE:
		return At.RIGHT if seconds >= TAKES.y else At.LEFT if seconds >= TAKES.x else At.PEG
	if clip == HANG:
		return At.RIGHT if seconds < HANGS.x else At.LEFT if seconds < HANGS.y else At.PEG
	var block: DayBlock = _village.doing(&"Sarr")
	if block == null:
		return At.PEG
	# A moment after either clip, and for anyone who has just been put somewhere else.
	if block.clip == TAKE:
		return At.RIGHT if at != At.PEG else At.PEG
	if block.clip == HANG:
		return At.PEG if at == At.PEG or at == At.LEFT else At.RIGHT
	if not StringName(block.name) in out_with_it:
		return At.PEG
	var near: bool = _peg != null \
			and _peg.global_position.distance_to(_who.global_position) < OUT_OF_SIGHT
	return At.PEG if at == At.PEG and near else At.RIGHT


# A part of the day goes on with its clip for as long as it lasts. Once the cap is where it's going
# they only stand there.
func _once_is_enough(now: At) -> void:
	var block: DayBlock = _village.doing(&"Sarr")
	if block == null or not (block.clip == TAKE and now == At.RIGHT
			or block.clip == HANG and now == At.PEG):
		return
	var after: StringName = STAND if now == At.RIGHT else &"Idle"
	var clip: StringName = _character.current_clip()
	var over: bool = not clip in [TAKE, HANG] \
			or _character.clip_time() > _character.clip_length(clip) - 0.1
	if over and _animator.idle_animation in [TAKE, HANG]:
		_animator.set_idle(after)


# With it under that arm they stand, walk and talk with the other.
func _keep_the_arm(carried: bool) -> void:
	if _character.clip_length(STAND) <= 0.0:
		return
	if carried != _carried:
		_carried = carried
		_character.walk_animation = WALK if carried else &"Walk"
		_animator.talk_animations = [STAND] as Array[StringName] if carried else _talks
		_animator.listen_animation = STAND if carried else _listens
	var plainly: StringName = &"Idle" if carried else STAND
	var instead: StringName = STAND if carried else &"Idle"
	if _animator.idle_animation == plainly:
		_animator.set_idle(instead)
	# A line of talk goes back to the ordinary stance between gestures.
	if _character.idle_animation == plainly:
		_character.idle_animation = instead


func _hold(now: At) -> void:
	if _peg != null:
		_peg.visible = now == At.PEG
	if _hands.is_empty():
		_make(At.RIGHT, &"RightHand", IN_RIGHT)
		_make(At.LEFT, &"LeftHand", IN_LEFT)
	for hand: At in _hands:
		_hands[hand].visible = hand == now


func _make(hand: At, bone: StringName, seat: Transform3D) -> void:
	var bones: Skeleton3D = _character.skeleton
	if bones == null or not ResourceLoader.exists(MODEL):
		return
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	bones.add_child(holder)
	holder.bone_name = bone
	var cap: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	holder.add_child(cap)
	var size: float = bones.global_basis.get_scale().x
	cap.transform = Transform3D(seat.basis.scaled(Vector3.ONE * SIZE / size), seat.origin / size)
	_hands[hand] = cap
