class_name PressSchedule
extends RefCounted
## Actions held over ranges of physics ticks, written
## "action:from-to,action:from-to", tick 0 being the one [method start] is
## called in (#599). An action is down from "from" and up again at "to".

## Why the text can't be played, or nothing if it can.
var error: String = ""

var _presses: Array[Press] = []
var _tick: int = 0


## One action held over some ticks.
class Press:
	var action: StringName
	var from: int = 0
	var to: int = 0


## The presses written in [param text]. Anything that couldn't be played as
## written is put in [member error]: a tool that quietly played something else
## would be worse than one that stopped.
static func read(text: String) -> PressSchedule:
	var schedule: PressSchedule = PressSchedule.new()
	for piece: String in text.split(",", false):
		var written: String = piece.strip_edges()
		var parts: PackedStringArray = written.split(":")
		var span: PackedStringArray = parts[1].split("-") if parts.size() == 2 \
				else PackedStringArray()
		if span.size() != 2 or not span[0].is_valid_int() or not span[1].is_valid_int():
			schedule.error = "'%s' isn't action:from-to" % written
			return schedule
		var press: Press = Press.new()
		press.action = StringName(parts[0])
		press.from = span[0].to_int()
		press.to = span[1].to_int()
		schedule.error = schedule._problem_with(press, written)
		if not schedule.error.is_empty():
			return schedule
		schedule._presses.append(press)
	return schedule


## Call on a tick boundary (after [code]await tree.physics_frame[/code]), before
## this tick's [code]_physics_process[/code] has run. Tick 0's presses are sent
## at once: a signal connected now isn't heard until the tick after.
func start(tree: SceneTree) -> void:
	_send_due()
	tree.physics_frame.connect(_send_due)


# Releases go first, so one press can end and the next begin on the same tick.
func _send_due() -> void:
	for press: Press in _presses:
		if press.to == _tick:
			ScriptedInput.send(press.action, false)
	for press: Press in _presses:
		if press.from == _tick:
			ScriptedInput.send(press.action, true)
	_tick += 1


func _problem_with(press: Press, written: String) -> String:
	if not InputMap.has_action(press.action):
		return "'%s': there is no action called %s" % [written, press.action]
	if press.to <= press.from:
		return "'%s': it has to end after it starts" % written
	for other: Press in _presses:
		if other.action == press.action and press.from < other.to and other.from < press.to:
			return "'%s' overlaps another press of %s" % [written, press.action]
	return ""
