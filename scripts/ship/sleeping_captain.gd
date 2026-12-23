@tool
class_name SleepingCaptain
extends Node3D
## The ship's captain, cold and asleep in the chair behind the chart table. The
## scene that plays him says when he stirs and when he wakes; who he is and what
## he says are the [Crewmate]'s, as for anyone aboard.
##
## His seated movements are made by tools/anim/heron_clips.py and fit this chair.
## Without the bought model (CI, a fresh clone) the greybox stands in, and
## [method stir] and [method wake] are over at once.

const ASLEEP: StringName = &"Sit_Asleep"
const STIR: StringName = &"Sit_Stir"
const WAKE: StringName = &"Sit_Wake"
const AWAKE: StringName = &"Sit_Awake"
## The ship's paint takes this, or more, as her light having reached everywhere.
const _WHOLE: float = 1000.0

## How much frost lies on him, 0 to 1.
@export_range(0.0, 1.0) var frost: float = 1.0:
	set(value):
		frost = value
		if _rime != null:
			_rime.set_shader_parameter(&"amount", value)
			_lay_frost()
## The frost itself: its colour and grain.
@export var frost_paint: ShaderMaterial = null

## The captain himself, to talk to and to stand in dialogue.
var crewmate: Crewmate:
	get:
		return get_node_or_null(^"Heron") as Crewmate
## Whether he is sitting up with his eyes open.
var is_awake: bool = false

var _rime: ShaderMaterial = null

@onready var _animator: CrewAnimator = $Heron/Animator
@onready var _body: ThirdPartyModel = $Heron/Model/Meshy
@onready var _chair: Node3D = $Chair


func _ready() -> void:
	if frost_paint != null:
		_rime = frost_paint.duplicate() as ShaderMaterial
	frost = frost
	_body.dressed.connect(func(_shown: bool) -> void: _lay_frost())
	if Engine.is_editor_hint():
		return
	crewmate.head.muted = true
	asleep()


## Sinks him back into his sleep, or starts him there.
func asleep() -> void:
	is_awake = false
	_settle(ASLEEP)


## He surfaces for a moment, holds something out to whoever is there, and sinks
## back. Await it; [method hand_out_after] says when his wing is furthest out.
func stir() -> void:
	await _play(STIR)
	_settle(AWAKE if is_awake else ASLEEP)


## Seconds into [method stir] when what he holds is there to be taken.
func hand_out_after() -> float:
	return 1.75


## Wakes him, once: he starts, shades his eyes, sees the light and then who has
## brought it, and stays sitting up. Await it.
func wake() -> void:
	if is_awake:
		return
	is_awake = true
	await _play(WAKE)
	_settle(AWAKE)


## Puts him awake in his chair with nothing played, for a voyage loaded later.
func awake_already() -> void:
	is_awake = true
	_settle(AWAKE)


## Shows his chair with the ship's light having run [param reach] metres from
## [param source], or all through her if [param whole] (see [ShipState]).
func light_from(source: Vector3, reach: float, whole: bool) -> void:
	for node: Node in _chair.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		part.set_instance_shader_parameter(&"source", source)
		part.set_instance_shader_parameter(&"reach", _WHOLE if whole else reach)


func _play(clip: StringName) -> void:
	if not _animator.direct(clip, &"hold"):
		return
	var length: float = _length_of(clip)
	await get_tree().create_timer(length, false).timeout


func _settle(clip: StringName) -> void:
	_animator.set_idle(clip)
	_animator.release_pose()


func _length_of(clip: StringName) -> float:
	var found: Array[Node] = _body.find_children("*", "AnimationPlayer", true, false)
	var player: AnimationPlayer = found[0] as AnimationPlayer if not found.is_empty() else null
	if player == null or not player.has_animation(clip):
		return 0.0
	return player.get_animation(clip).length


func _lay_frost() -> void:
	if _body == null:
		return
	for node: Node in _body.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = _rime if frost > 0.0 else null
