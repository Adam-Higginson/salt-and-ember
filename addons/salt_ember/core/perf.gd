@tool
class_name SePerf
extends RefCounted
## Timings for design.md's budgets. With [code]SALT_EMBER_PERF=1[/code] each
## measured step prints to Output; otherwise nothing is measured or printed.


## When a step starts, in microseconds.
static func start() -> int:
	return Time.get_ticks_usec()


## Prints how long the step since [param started] took, if asked to.
static func report(label: String, started: int) -> void:
	if SeGate.is_on(SeGate.PERF_VARIABLE):
		print("[salt_ember] %s: %.1f ms" % [label, (Time.get_ticks_usec() - started) / 1000.0])
