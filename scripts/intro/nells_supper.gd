extends Node
## Nell tends the stock until the player speaks to her. Clem brings the
## bread to the table while Nell goes between the leeks and the range.

enum Task { WAITING, SHELF, PICK_UP, CARRY, SET_DOWN, READY }
const Bedtime = preload("res://scripts/intro/twins_bedtime.gd")
const Shopping = preload("res://scripts/intro/shopping.gd")
const SpoonGrip = preload("res://scripts/intro/spoon_grip.gd")
const Serving = preload("res://scripts/visuals/stew_serving.gd")
## How long a hand takes to leave its work, or go back to it, in seconds.
const HAND_SECONDS: float = 0.25
var _fingers: SpoonGrip

var _task: Task = Task.WAITING
var _elapsed: float = 0.0
var _at_board: bool = false
var _work_time: float = 0.0
var _shelf_position: Vector3
var _held_position: Vector3
# Whether Nell has turned from her work to something that startled her, and how
# far her hand is on it: it goes to the pot and comes away, never in one frame.
var _startled: bool = false
var _hand_in: float = 1.0
var _inside: bool = false
var _phase: float = 0.0
var _target: Marker3D
var _steam: MeshInstance3D
var _spoon: MeshInstance3D
var _talk: Conversation

@onready var _nell: Crewmate = $"../Neighbours/Nell"
@onready var _twin: Crewmate = $"../Twin"
@onready var _cook: CharacterModel = $"../Neighbours/Nell/Model/Character"
@onready var _pot: Node3D = get_node_or_null(
		^"../../NellsCottage/Dressing/Hearth/BlueStewPot") as Node3D
@onready var _kitchen: Node3D = get_node_or_null(^"../../NellsCottage") as Node3D
@onready var _bread: Node3D = get_node_or_null(
		^"../../NellsCottage/Dressing/Worktop/BreadBasket") as Node3D
@onready var _helper: CharacterModel = $"../Twin/Model/Character"
@onready var _player: CharacterModel = get_node_or_null(^"../../Player/Model/Character") as CharacterModel
@onready var _clem_walk: GroundWalker = $"../Twin/Walker"
@onready var _nell_walk: GroundWalker = $"../Neighbours/Nell/Walker"


func _ready() -> void:
	set_process(false)
	_talk = Conversation.find(self)
	if _pot == null or _talk == null or _bread == null:
		return
	if _kitchen.has_node(^"Upstairs/Twins"):
		var bedtime: Bedtime = Bedtime.new()
		bedtime.name = "Bedtime"
		_kitchen.add_child(bedtime)
	_shelf_position = _bread.global_position
	_talk.started.connect(_started)
	_talk.ended.connect(_ended)
	Game.dialogue.flag_changed.connect(func(flag: StringName, _value: int) -> void:
		if flag in [&"home_bedtime", &"home_twins_asleep"] and _inside and _evening_is_over():
			_leave())
	_target = Marker3D.new()
	_pot.add_child(_target)
	_steam = Serving.wisps(Vector2(0.3, 0.34))
	_steam.position.y = 0.3
	_steam.hide()
	_pot.add_child(_steam)
	_spoon = MeshInstance3D.new()
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color("975025")
	var handle: CylinderMesh = CylinderMesh.new()
	handle.top_radius = 0.013
	handle.bottom_radius = 0.009
	handle.height = 1.0
	handle.material = wood
	_spoon.mesh = handle
	_spoon.visible = false
	_pot.add_child(_spoon)


## A voyage loaded inside Nell's: they do and say what they would if you'd just
## come in at her door.
func carry_on_inside() -> void:
	_ended(&"into_nells")


func _started(tree_id: StringName) -> void:
	if not _inside:
		return
	if _twin.head.said.is_connected(_answer):
		_twin.head.said.disconnect(_answer)
		_end_greeting()
	_twin.head.hush()
	_nell.head.hush()
	if tree_id == &"out_of_nells":
		_leave()
	elif tree_id == &"nells_journal" or tree_id == &"clem_kitchen":
		_helper.watch = null
		_helper.head_turn = 0.0
		if tree_id == &"nells_journal":
			_cooking(false)
		elif _task == Task.WAITING:
			_cook.watch = _twin
			_cook.turn_head(0.9, 0.42)


# Nell's kitchen stops being worked in: you've gone out, or it's bedtime.
func _leave() -> void:
	_inside = false
	_twin.head.keeps_out_of_chatter = false
	_nell.head.keeps_out_of_chatter = false
	_twin.hands_full = false
	_nell.looks_up = false
	_twin.looks_up = false
	_clem_walk.stop()
	if _task != Task.WAITING:
		_nell_walk.stop()
		_helper.reach = 0.0
		_helper.reach_for = null
		_helper.watch = null
		_helper.head_turn = 0.0
		_bread.global_position = _mark("BreadPlace").global_position
		_task = Task.READY
		_at_board = false
		_work_time = 0.0
	_twin.talk = &"twin"
	# Outside her kitchen Nell is out of sight, with nothing to say (#761).
	_nell.talk = &""
	_steam.hide()
	_cooking(false)


# Nell is still down at the quay, and later asleep or gone out into the storm. Every line
# said that night ends a talk here: without this, each one sent her walking to the kitchen,
# down through the bedroom floor and off to the right of her own front door (#995).
func _evening_is_over() -> bool:
	return Game.dialogue.is_set(&"home_bedtime") or Game.dialogue.is_set(&"home_twins_asleep")


func _ended(tree_id: StringName) -> void:
	if tree_id == &"family_table" or _evening_is_over():
		return
	if tree_id == &"into_nells" and Game.dialogue.is_set(&"home_first_watch") \
			and not Game.dialogue.is_set(&"home_asked"):
		_inside = true
		_nell.head.keeps_out_of_chatter = true
		_twin.head.keeps_out_of_chatter = true
		_nell.looks_up = true
		_twin.looks_up = true
		_nell.talk = &"nells_journal"
		_steam.show()
		if Game.dialogue.is_set(&"home_journal_asked"):
			_task = Task.READY
			_bread.global_position = _mark("BreadPlace").global_position
		elif not Game.dialogue.is_set(&"home_cottage_visit"):
			Game.dialogue.set_flag(&"home_cottage_visit")
			_twin.head.say_now("Hi Nell!")
			_twin.head.said.connect(_answer, CONNECT_ONE_SHOT)
	if _inside:
		_twin.talk = &"clem_kitchen"
		if _task == Task.WAITING and Game.dialogue.is_set(&"home_journal_asked"):
			_begin_supper()
		var teaching: bool = Game.dialogue.is_set(&"home_family_supper") \
				and Game.dialogue.is_set(&"home_supper_thyme") \
				and Shopping.is_done(Game.dialogue)
		_cooking(not teaching)
		if teaching:
			# By the armchair, where she can see both the table and the range. On
			# the near side of the range she stood between you and the camera.
			_nell_walk.walk_to_point(_kitchen.to_global(Vector3(2.9, 0, 0.9)),
					_kitchen.global_basis * Vector3(-0.9, 0, 0.45))
		if _twin.head.said.is_connected(_answer):
			for listener: CharacterModel in [_player, _cook]:
				if listener != null:
					listener.watch = _twin
					listener.turn_head(0.85, 0.38)


func _end_greeting() -> void:
	if _player != null and _player.watch == _twin:
		_player.watch = null
		_player.turn_head(0.0, 0.35)
	_cook.watch = _pot
	_cook.turn_head(0.65, 0.5)


func _answer(_line: String) -> void:
	_end_greeting()
	if _inside and not _talk.is_active():
		_nell.head.say_now("There you are, loves. Come and see me when you're ready.")


func _cooking(active: bool) -> void:
	set_process(_inside)
	_startled = false
	_hand_in = 1.0
	_cook.reach_for = _target if active else null
	_cook.watch = _pot if active else null
	_cook.turn_head(0.65 if active else 0.0, 0.42 if active else 0.0)
	_cook.reach = 1.0 if active else 0.0
	_cook.hand_grip = 0.85 if active else 0.0
	if not active:
		_spoon.hide()
		if is_instance_valid(_fingers):
			_fingers.amount = 0.0


func _mark(label: String) -> Marker3D:
	return _kitchen.get_node("Marks/" + label) as Marker3D


func _begin_supper() -> void:
	_task = Task.SHELF
	var shelf: Marker3D = _mark("BreadShelf")
	_clem_walk.walk_via(PackedVector3Array([
		_kitchen.to_global(Vector3(1.9, 0, -1.57)), shelf.global_position
	]), -shelf.global_basis.z)
	_to_board(true)


func _to_board(board: bool) -> void:
	_at_board = board
	_work_time = 0.0
	_cook.reach = 0.0
	_cook.hand_grip = 0.0
	if is_instance_valid(_fingers):
		_fingers.amount = 0.0
	_spoon.hide()
	_nell_walk.walk_to(_mark("LeekBoard" if board else "kitchen_nell"))


func _help(delta: float) -> void:
	# The bread only follows where Clem stands, not which way they turn.
	_twin.hands_full = _task in [Task.PICK_UP, Task.CARRY, Task.SET_DOWN]
	if Game.dialogue.is_set(&"home_supper_served"):
		return
	if _task == Task.READY:
		if Onlooker.is_busy_reacting(_twin):
			# Startled, their head is the start's until it's over.
			_helper.reach = move_toward(_helper.reach, 0.0, delta / HAND_SECONDS)
			if _helper.watch == _bread:
				_helper.watch = null
			_elapsed = 0.0
			return
		# Posed, as at the pot, Clem's arm and head are the pose's alone.
		if _talk.is_active() or _helper.is_directed():
			_helper.reach = 0.0
			# In a talk the head is the conversation's, turning to who speaks.
			if _helper.is_directed():
				_helper.head_turn = 0.0
			return
		_elapsed += delta
		_helper.watch = _bread
		_helper.head_turn = 0.55
		_helper.reach_for = _bread
		_helper.reach = smoothstep(0.2, 0.95, sin(_elapsed * 1.4))
		return
	if _clem_walk.is_walking:
		_elapsed = 0.0
	else:
		_elapsed += delta
	var hand: Vector3 = _twin.to_global(Vector3(-0.15, 1.03, -0.46))
	match _task:
		Task.SHELF:
			# Turned to something that hit them, they'd reach away from the bread.
			if Onlooker.is_busy_reacting(_twin) or _twin.is_turned_away():
				_elapsed = 0.0
			if not _clem_walk.is_walking and _elapsed > 0.4:
				_task = Task.PICK_UP
				_helper.reach_for = _bread
				_elapsed = 0.0
		Task.PICK_UP:
			_helper.reach = smoothstep(0.0, 0.42, _elapsed)
			_bread.global_position = _shelf_position.lerp(hand, smoothstep(0.42, 0.93, _elapsed))
			if _elapsed >= 0.95:
				_task = Task.CARRY
				_elapsed = 0.0
				var end: Marker3D = _mark("BreadEnd")
				_clem_walk.walk_via(PackedVector3Array([
					_kitchen.to_global(Vector3(2.05, 0, -1.52)), end.global_position
				]), -end.global_basis.z)
		Task.CARRY:
			_bread.global_position = hand
			if not _clem_walk.is_walking and _elapsed > 0.48:
				_task = Task.SET_DOWN
				_held_position = hand
				_elapsed = 0.0
		Task.SET_DOWN:
			_bread.global_position = _held_position.lerp(_mark("BreadPlace").global_position,
					smoothstep(0.0, 0.55, _elapsed))
			_helper.reach = 1.0 - smoothstep(0.55, 1.0, _elapsed)
			if _elapsed >= 1.0:
				_task = Task.READY
				_helper.reach_for = null


func spoon_grip() -> SpoonGrip:
	if not is_instance_valid(_fingers):
		_fingers = SpoonGrip.new()
		_cook.skeleton.add_child(_fingers)
	return _fingers


# Nell lets go of her work while something has startled her, and goes back to it.
func _is_startled(delta: float) -> bool:
	if Onlooker.is_busy_reacting(_nell):
		if not _startled:
			_startled = true
			# Her head is free to turn to it, if it hasn't already.
			if _cook.watch == _pot or _cook.watch == _target:
				_cook.watch = null
			_spoon.hide()
			if is_instance_valid(_fingers):
				_fingers.amount = 0.0
		_hand_in = move_toward(_hand_in, 0.0, delta / HAND_SECONDS)
		_cook.reach = minf(_cook.reach, _hand_in)
		_cook.hand_grip = minf(_cook.hand_grip, _hand_in)
		return true
	# Once she has turned back.
	if _nell.is_turned_away() and _hand_in <= 0.0:
		return true
	if _startled:
		_startled = false
		_cook.watch = _pot
		_cook.turn_head(0.65, 0.42)
	_hand_in = move_toward(_hand_in, 1.0, delta / HAND_SECONDS)
	return false


func _process(delta: float) -> void:
	if _task != Task.WAITING:
		_help(delta)
	if _cook.reach_for != _target or _is_startled(delta):
		return
	if _task != Task.WAITING:
		if _nell_walk.is_walking:
			_cook.reach = 0.0
			_cook.head_turn = 0.0
			_spoon.hide()
			return
		_work_time += delta
		if _work_time > (4.5 if _at_board else 11.0):
			_to_board(not _at_board)
			return
		_cook.reach = smoothstep(0.35, 0.8, _work_time) * _hand_in
		_cook.head_turn = _cook.reach * 0.65
		if _at_board:
			_cook.watch = _target
			_target.global_position = _kitchen.to_global(Vector3(
					0.46 + 0.12 * sin(_work_time * 3.0), 0.82, 0.24))
			_cook.hand_grip = 0.28
			_spoon.hide()
			return
		_cook.watch = _pot
		_cook.hand_grip = _cook.reach * 0.85
	else:
		_cook.reach = _hand_in
		_cook.hand_grip = _hand_in * 0.85
	# A slow sweep along the rim, slowing to scrape the near side.
	_phase += delta * (2.7 + 0.85 * cos(_phase))
	var circle: Vector3 = Vector3(cos(_phase), 0, sin(_phase))
	var bottom: Vector3 = _pot.global_position + Vector3.UP * 0.101 + circle * 0.052
	_target.global_position = bottom + Vector3.UP * (0.28 + 0.024 * sin(_phase))
	if not is_instance_valid(_cook.left_hand) or _cook.skeleton == null:
		return
	spoon_grip().amount = _cook.reach
	_fingers.tip = bottom
	var palm: Vector3 = _fingers.contact
	if palm.is_zero_approx():
		palm = _cook.left_hand.to_global(_cook.palm_contact(true))
	var grip: Vector3 = palm - bottom
	# Leave the spoon out of view while Nell turns back from a visitor.
	_spoon.visible = grip.length() < 0.65 and grip.length() > 0.05
	if not _spoon.visible:
		return
	var shaft: Vector3 = grip + grip.normalized() * 0.075
	var angle: Basis = Basis(Quaternion(Vector3.UP, shaft.normalized()))
	_spoon.global_transform = Transform3D(angle.scaled_local(Vector3(1, shaft.length(), 1)),
			bottom + shaft * 0.5)
