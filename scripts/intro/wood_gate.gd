extends Node3D
## The posts follow the ground from the latch round to the hinge. The visible
## rails stay solid when the gate swings back. While shut, the cliff and shore
## complete the boundary, including the drop from the high side of the wood.

const LampErrand = preload("res://scripts/intro/lamp_errand.gd")
const LampLighting = preload("res://scripts/intro/lamp_lighting.gd")
const TALK: StringName = &"wood_gate"
const OPEN_ANGLE: float = -108.0
const SWING_SECONDS: float = 1.38
const RATTLE_SECONDS: float = 0.57

@export var stream: PackedVector3Array
@export var cliff: PackedVector3Array
@export var meadow: PackedVector3Array
@export var shore: PackedVector3Array
@export var field: PackedVector3Array

## Whoever is waiting here with the key, or null. They unlock it once they see
## a lamp (#849).
var keeper: Crewmate = null:
	set(who):
		if who != keeper:
			_give_back_talk()
		keeper = who

var _own_talk: StringName = &""
var _lighting: LampLighting = null
var _outline: PackedVector2Array = PackedVector2Array()
var _opening: bool = false
var _armed: bool = false
var _elapsed: float = 0.0
var _rattle: float = 0.0

@onready var _player: Player3D = get_node_or_null("../../Player") as Player3D
@onready var _approach: Marker3D = $Approach
@onready var _hinge: StaticBody3D = $Hinge
@onready var _leaf: Node3D = $Hinge/Wicket
@onready var _fence: StaticBody3D = $Fence
@onready var _boundary: StaticBody3D = $Boundary
@onready var _reach: Interactable3D = $Reach
@onready var _latch: SoundSpot = $LatchSound
@onready var _creak: SoundSpot = $HingeSound


func _ready() -> void:
	for posts: PackedVector3Array in [stream, meadow, field]:
		for i: int in range(1, posts.size()):
			_span(_fence, posts[i - 1], posts[i], false)
	var ring: PackedVector3Array = stream + cliff + meadow + shore + field
	for i: int in ring.size():
		_outline.append(Vector2(ring[i].x, ring[i].z))
		_span(_boundary, ring[i - 1], ring[i], true)
	_reach.describe_interact = _prompt
	_reach.describe_use = _use_prompt
	_reach.used.connect(_try_key)
	_reach.interacted.connect(_ask_keeper)
	Game.pockets.restored.connect(_restore)
	_stage()


func _physics_process(delta: float) -> void:
	if _opening:
		_elapsed += delta
		var t: float = minf(_elapsed / SWING_SECONDS, 1.0)
		# Lift the free end over the camber, swing wide, then settle back.
		var lift: float = sin(PI * smoothstep(0.0, 0.93, t))
		var turn: float = smoothstep(0.09, 0.84, t) * 1.024 - 0.024 * smoothstep(0.84, 1.0, t)
		_leaf.rotation = Vector3(0.0, deg_to_rad(OPEN_ANGLE) * turn, lift * 0.085)
		_leaf.position.y = lift * 0.055
		if t >= 1.0:
			_stage()
		return
	_offer_light()
	if _player == null:
		return
	var here: Vector3 = to_local(_player.global_position)
	var distance: float = here.distance_to(Vector3(1.25, 0.0, 0.0))
	if distance > 4.0:
		_armed = true
	elif _armed and distance < 2.25 and here.z < 0.0 and _player.controls_enabled:
		_armed = false
		if keeper == null and not _player.toolbar.has_item(Pockets.WOODLAND_KEY):
			_shake()
	if _rattle > 0.0:
		_rattle = maxf(_rattle - delta, 0.0)
		var strength: float = _rattle / RATTLE_SECONDS
		_leaf.rotation.y = 0.035 * sin(strength * TAU * 2.0) * strength


## Whether the keeper is lighting your lamp: nothing else should pose or turn them.
func is_lighting() -> bool:
	return is_instance_valid(_lighting)


## Only let companions through once the moving gate has cleared the path.
func is_clear() -> bool:
	return Game.pockets.wood_unlocked() and not _opening


func _span(body: StaticBody3D, a: Vector3, b: Vector3, guard: bool) -> void:
	var line: Vector3 = b - a
	line.y = 0.0
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(line.length() + 0.16, 64.0 if guard else absf(b.y - a.y) + 1.5, 0.22)
	var span: CollisionShape3D = CollisionShape3D.new()
	span.shape = box
	span.position = (a + b) * 0.5
	span.position.y = 0.0 if guard else span.position.y + 0.37
	span.rotation.y = atan2(-line.z, line.x)
	body.add_child(span)


func _use_prompt(who: Player3D) -> String:
	var held: ItemInstance = who.toolbar.top()
	return "Unlock with Old Woodland Key" if held != null and held.item.id == Pockets.WOODLAND_KEY else ""


# With Clem here, show them the lamp. Without one, Clem says why not.
func _ask_keeper(who: Player3D) -> void:
	if who != _player or _opening or Game.pockets.wood_unlocked():
		return
	if keeper == null:
		if _use_prompt(who).is_empty():
			_shake()
		return
	_offer_light()
	keeper.start_talking(who)


# Once you own a lamp, going up to the keeper lights it, the same as going up
# to the gate.
func _offer_light() -> void:
	if keeper == null or keeper.talk == TALK or not LampErrand.has_lamp(Game.dialogue):
		return
	var talk: Conversation = Conversation.find(self)
	if talk == null:
		return
	if not talk.started.is_connected(_light_lamp):
		talk.started.connect(_light_lamp)
	if not talk.ended.is_connected(_lamp_shown):
		talk.ended.connect(_lamp_shown)
	_own_talk = keeper.talk
	keeper.talk = TALK


func _give_back_talk() -> void:
	if keeper != null and _own_talk != &"":
		keeper.talk = _own_talk
	_own_talk = &""


func _light_lamp(talk: StringName) -> void:
	if talk != TALK or keeper == null or _player == null:
		return
	_lighting = LampLighting.new()
	add_child(_lighting)
	_lighting.begin(_player, keeper)


func _lamp_shown(talk: StringName) -> void:
	if talk == TALK and is_instance_valid(_lighting):
		if Game.dialogue.is_set(LampErrand.LIT):
			# The gate waits for the lit lamp to be seen.
			await _lighting.finish()
			_lighting = null
		else:
			_drop_lighting()
	# Loading a voyage cuts the talk short, and nobody has lit it then.
	if talk != TALK or keeper == null or not LampErrand.has_lamp(Game.dialogue) \
			or not Game.dialogue.is_set(LampErrand.LIT):
		return
	_give_back_talk()
	if Game.pockets.open_wood():
		_open()


func _prompt(who: Player3D) -> String:
	if keeper != null:
		return "Show the lamp" if LampErrand.has_lamp(Game.dialogue) \
				else "Locked · Ask Clem"
	if not _use_prompt(who).is_empty():
		return ""
	if who.toolbar.has_item(Pockets.WOODLAND_KEY):
		return "Locked · Equip the Old Woodland Key"
	if Game.dialogue.is_set(&"home_wood_trip"):
		return "Locked · Clem has the key"
	return "Locked · Needs the Old Woodland Key"


func _shake() -> void:
	if _rattle > 0.0 or _latch.playing:
		return
	_rattle = RATTLE_SECONDS
	_latch.play_now()


func _try_key(who: Player3D) -> void:
	if who != _player or _opening or Game.pockets.wood_unlocked():
		return
	if Game.pockets.unlock_wood(who.toolbar.top()):
		_open()


func _open() -> void:
	if LampErrand.has_lamp(Game.dialogue):
		Game.dialogue.set_flag(LampErrand.LIT)
	_reach.enabled = false
	_latch.stop()
	_creak.play_now()
	_opening = true
	Game.quests.recheck()
	_elapsed = 0.0


func _drop_lighting() -> void:
	if is_instance_valid(_lighting):
		_lighting.drop()
	_lighting = null


func _restore() -> void:
	# Nothing of the voyage being left goes on: not its camera, nor its hold on you.
	_drop_lighting()
	# The voyage loaded may be from before the lamp was bought.
	_give_back_talk()
	_latch.stop()
	_creak.stop()
	_stage()


func _stage() -> void:
	var opened: bool = Game.pockets.wood_unlocked()
	_reach.enabled = not opened
	_opening = false
	_armed = false
	_rattle = 0.0
	_leaf.transform = Transform3D.IDENTITY
	set_physics_process(not opened)
	# Only the visual leaf moves. Keep the barrier until the gate is clear.
	_boundary.collision_layer = 0 if opened else IslandPiece.SOLID_LAYER
	_hinge.rotation.y = deg_to_rad(OPEN_ANGLE) if opened else 0.0
	# A restored earlier story state must never shut the player inside.
	if opened or _player == null or not _player.is_node_ready():
		return
	var here: Vector3 = to_local(_player.global_position)
	if Geometry2D.is_point_in_polygon(Vector2(here.x, here.z), _outline):
		_player.global_position = _approach.global_position
		_player.reset_motion()
		_player.reset_physics_interpolation()
