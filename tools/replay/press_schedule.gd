class_name PressSchedule
extends RefCounted
## Actions held over ranges of physics ticks, written
## "action:from-to,action:from-to", tick 0 being the one [method start] is
## called in (#599).

var _presses: Array[Press] = []
var _tick: int = 0


## One action held over some ticks.
class Press:
	var action: StringName
	var from: int = 0
	var to: int = 0


## The presses written in [param text]. Ones that don't read that way are left
## out.
static func read(text: String) -> PressSchedule:
	var schedule: PressSchedule = PressSchedule.new()
	for piece: String in text.split(",", false):
		var parts: PackedStringArray = piece.strip_edges().split(":")
		var span: PackedStringArray = parts[1].split("-") if parts.size() == 2 \
				else PackedStringArray()
		if span.size() != 2 or not span[0].is_valid_int() or not span[1].is_valid_int():
			push_warning("PressSchedule: '%s' isn't action:from-to" % piece)
			continue
		var press: Press = Press.new()
		press.action = StringName(parts[0])
		press.from = span[0].to_int()
		press.to = span[1].to_int()
		schedule._presses.append(press)
	return schedule


## Call on a tick boundary (after [code]await tree.physics_frame[/code]), before
## this tick's [code]_physics_process[/code] has run. Tick 0's presses are sent
## at once: a signal connected now isn't heard until the tick after.
func start(tree: SceneTree) -> void:
	_send_due()
	tree.physics_frame.connect(_send_due)


func _send_due() -> void:
	for press: Press in _presses:
		if press.from == _tick:
			ScriptedInput.send(press.action, true)
		elif press.to == _tick:
			ScriptedInput.send(press.action, false)
	_tick += 1
