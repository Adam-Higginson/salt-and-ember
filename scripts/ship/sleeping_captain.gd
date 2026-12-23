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
## His eyes at rest in his own model, in metres, and how big his lids are. The bought
## model has its eyes painted on, always open, so the lids are ours.
const EYES: Array[Vector3] = [Vector3(0.0475, 1.716, 0.022), Vector3(-0.0535, 1.716, 0.022)]
const LID: Vector3 = Vector3(0.0055, 0.019, 0.026)
const HEAD: StringName = &"Head"
const HEAD_HEIGHT: float = 1.551
## How far shut his lids are through each movement: seconds, and 0 open to 1 shut.
const STIR_LIDS: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.7, 0.52),
		Vector2(2.7, 0.6), Vector2(3.5, 1.0)]
const WAKE_LIDS: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.45, 1.0), Vector2(0.75, 0.25),
		Vector2(1.1, 0.85), Vector2(1.6, 0.6), Vector2(1.75, 1.0), Vector2(2.1, 0.35),
		Vector2(3.5, 0.2), Vector2(3.65, 1.0), Vector2(3.85, 0.0), Vector2(4.5, 0.0)]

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

## How far shut his eyes are, 0 to 1.
var lids: float = 1.0:
	set(value):
		lids = clampf(value, 0.0, 1.0)
		for lid: Node3D in _lids:
			if not is_instance_valid(lid):
				continue
			lid.visible = lids > 0.02
			# Down from the brow, as a lid goes.
			lid.scale = Vector3(1.0, maxf(lids, 0.02), 1.0)

var _lids: Array[Node3D] = []
var _lids_go: Tween = null
var _blink_in: float = 3.0
var _rime: ShaderMaterial = null

@onready var _animator: CrewAnimator = $Heron/Animator
@onready var _body: ThirdPartyModel = $Heron/Model/Meshy
@onready var _chair: Node3D = $Chair


func _ready() -> void:
	if frost_paint != null:
		_rime = frost_paint.duplicate() as ShaderMaterial
	frost = frost
	_body.dressed.connect(func(_shown: bool) -> void:
		_make_lids()
		_lay_frost())
	if Engine.is_editor_hint():
		return
	crewmate.head.muted = true
	_make_lids()
	asleep()


func _process(delta: float) -> void:
	if not is_awake or _lids_go != null and _lids_go.is_running():
		return
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = 2.4 + 3.6 * randf()
		_move_lids([Vector2(0.0, 0.0), Vector2(0.09, 1.0), Vector2(0.24, 0.0)])


## Sinks him back into his sleep, or starts him there.
func asleep() -> void:
	is_awake = false
	_move_lids([Vector2(0.0, 1.0)])
	_settle(ASLEEP)


## He surfaces for a moment, holds something out to whoever is there, and sinks
## back. Await it; [method hand_out_after] says when his wing is furthest out.
func stir() -> void:
	_move_lids(STIR_LIDS)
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
	_move_lids(WAKE_LIDS)
	await _play(WAKE)
	_settle(AWAKE)


## Puts him awake in his chair with nothing played, for a voyage loaded later.
func awake_already() -> void:
	is_awake = true
	_move_lids([Vector2.ZERO])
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


# Runs his lids through [param keys]: seconds, and how far shut.
func _move_lids(keys: Array[Vector2]) -> void:
	if _lids_go != null:
		_lids_go.kill()
	lids = keys[0].y
	if keys.size() < 2:
		return
	_lids_go = create_tween().set_trans(Tween.TRANS_SINE)
	for i: int in range(1, keys.size()):
		_lids_go.tween_property(self, ^"lids", keys[i].y, maxf(keys[i].x - keys[i - 1].x, 0.01))


# Two lids on his head bone, once there's a head to put them on.
func _make_lids() -> void:
	if _body == null:
		return
	# Dressing him swaps his whole body, bones and all, so the last of them is the one worn.
	var skeleton: Skeleton3D = null
	for bones: Node in _body.find_children("*", "Skeleton3D", true, false):
		if not bones.is_queued_for_deletion():
			skeleton = bones as Skeleton3D
	if skeleton != null and skeleton.has_node(^"Lids"):
		return
	_lids.clear()
	var head: int = skeleton.find_bone(HEAD) if skeleton != null else -1
	if head < 0:
		return
	var rest: Transform3D = skeleton.get_bone_global_rest(head)
	var unit: float = rest.origin.y / HEAD_HEIGHT  # some of these are made in centimetres
	var held: BoneAttachment3D = BoneAttachment3D.new()
	held.name = "Lids"
	skeleton.add_child(held)
	held.bone_name = HEAD
	var skin: StandardMaterial3D = StandardMaterial3D.new()
	skin.albedo_color = Color(0.9, 0.91, 0.95)
	skin.roughness = 0.9
	var lash: StandardMaterial3D = StandardMaterial3D.new()
	lash.albedo_color = Color(0.05, 0.05, 0.1)
	for eye: Vector3 in EYES:
		var brow: Node3D = Node3D.new()
		held.add_child(brow)
		var at: Vector3 = eye + Vector3.UP * LID.y
		brow.transform = rest.affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE * unit), at * unit)
		var lid: Node3D = Node3D.new()
		brow.add_child(lid)
		_lids.append(lid)
		for part: Array in [[LID, Vector3.DOWN * LID.y, skin],
				[LID * Vector3(1.04, 0.16, 0.98), Vector3.DOWN * LID.y * 1.78, lash]]:
			var ball: MeshInstance3D = MeshInstance3D.new()
			var round_: SphereMesh = SphereMesh.new()
			round_.radial_segments = 16
			round_.rings = 8
			ball.mesh = round_
			ball.material_override = part[2]
			ball.position = part[1]
			var size: Vector3 = part[0]
			ball.scale = size * 2.0
			lid.add_child(ball)
	lids = lids


func _lay_frost() -> void:
	if _body == null:
		return
	for node: Node in _body.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = _rime if frost > 0.0 else null
