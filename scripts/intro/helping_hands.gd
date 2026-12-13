extends CanvasLayer
## A small piece of work at each door. No borrowed tools or inventory changes.
## Only the finished job counts. On restore, an interrupted task starts afresh.

enum Job { NONE, FLAGS, GARLAND, TABLE, FLOUR, SHUTTERS }

const PEOPLE: Array[StringName] = [&"", &"kit", &"fern", &"may", &"tess", &"mara"]
const DONE: Array[StringName] = [
	&"", &"home_help_kit", &"home_help_fern", &"home_help_may", &"home_help_tess", &"home_help_mara",
]
const KEYS: Array[StringName] = [
	&"move_left", &"move_up", &"move_right", &"move_down", &"interact",
]
const STROKES: Array[int] = [0, 3, 2, 3, 0]
const LATCH_TIME: float = 0.85

var _player: Player3D
var _job: int = Job.NONE
var _step: int = 0
var _hold: float = 0.0
var _pressing: bool = false
var _stick: bool = false
var _settle: float = 0.0

@onready var _board: Control = $Board


func _ready() -> void:
	Game.dialogue.flag_changed.connect(_changed)
	Game.dialogue.restored.connect(_restore)
	_restore()


func _exit_tree() -> void:
	_close()


func _changed(flag: StringName, _amount: int) -> void:
	if flag == &"home_hands":
		_restore()


func _restore() -> void:
	_close()
	set_process(Game.dialogue.is_set(&"home_hands"))


func _process(delta: float) -> void:
	if not visible:
		_begin()
	elif _settle > 0.0:
		_settle -= delta
		if _settle <= 0.0:
			_finish()
	elif _pressing:
		if not Input.is_action_pressed(&"interact"):
			_pressing = false
			return
		_hold = minf(1.0, _hold + delta / LATCH_TIME)
		if _hold == 1.0:
			_settle = 0.5
		_refresh()


func _begin() -> void:
	var state: DialogueState = Game.dialogue
	var request: int = state.value(&"home_hands")
	if request <= 0 or request >= DONE.size() or state.is_set(DONE[request]) \
			or state.is_set(&"home_reported") or not state.is_set(&"home_notice"):
		state.clear(&"home_hands")
		return
	var talk: Conversation = Conversation.find(self)
	if talk != null and talk.is_active():
		return
	_player = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if _player == null or not _player.controls_enabled or not _player.can_process():
		return
	_job = request
	_player.controls_enabled = false
	set_process_input(true)
	show()
	_refresh()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var back: bool = event is InputEventJoypadButton and event.is_pressed() and (
			event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if back or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Game.dialogue.clear(&"home_hands")
		return
	var axis: bool = event is InputEventJoypadMotion
	if axis:
		var strength: float = Input.get_vector(KEYS[0], KEYS[2], KEYS[1], KEYS[3]).length()
		if strength < 0.3:
			_stick = false
		if _stick or strength < 0.65:
			return
	if event.is_pressed():
		get_viewport().set_input_as_handled()
	if _settle > 0.0:
		return
	for key: int in KEYS.size():
		if event.is_action_pressed(KEYS[key], false, axis):
			_stick = axis
			_move(key)
			_refresh()
			return


func _move(key: int) -> void:
	match _job:
		Job.FLAGS:
			# You can tie either end first. Leave the middle for the coat.
			if key == 0 or key == 2:
				_step |= 1 if key == 0 else 2
			if _step == 3:
				_settle = 0.6
		Job.GARLAND:
			if key == (1 if _step % 2 == 0 else 3):
				_step += 1
			if _step == 6:
				_settle = 0.6
		Job.TABLE:
			if key == 1 and _step == 0:
				_step = 1
			elif key == 2 and _step in [1, 2, 3]:
				_step += 1
			elif key == 0 and _step in [2, 3, 4]:
				_step -= 1
			elif key == 3 and _step == 4:
				_step = 5
				_settle = 0.6
		Job.FLOUR:
			if key == STROKES[_step % STROKES.size()]:
				_step += 1
			if _step == 2 * STROKES.size():
				_settle = 0.6
		Job.SHUTTERS:
			if key == 4:
				_pressing = true


func _refresh() -> void:
	_board.call("display", _job, _step, _hold)


func _finish() -> void:
	var state: DialogueState = Game.dialogue
	var job: int = _job
	var player: Player3D = _player
	state.clear(&"home_hands")
	if state.is_set(DONE[job]) or state.is_set(&"home_reported"):
		return
	state.set_flag(DONE[job])
	if state.is_set(&"home_helped"):
		state.set_flag(&"home_welcome")
	state.set_flag(&"home_helped")
	var talk: Conversation = Conversation.find(self)
	if talk != null:
		talk.begin(PEOPLE[job], player, null, &"finished")


func _close() -> void:
	if _job != Job.NONE and is_instance_valid(_player):
		_player.controls_enabled = true
	hide()
	set_process_input(false)
	_job = Job.NONE
	_step = 0
	_hold = 0.0
	_settle = 0.0
	_pressing = false
	_stick = false
