@tool
class_name SePerf
extends RefCounted
## Timings for design.md's budgets. The latest of each step is kept (the
## [code]Driver[/code] reports them), and with [code]SALT_EMBER_PERF=1[/code]
## each also prints to Output.

## Each step's latest and longest time, in milliseconds.
static var _latest: Dictionary[String, float] = {}
static var _longest: Dictionary[String, float] = {}


## When a step starts, in microseconds.
static func start() -> int:
	return Time.get_ticks_usec()


## Records how long the step since [param started] took.
static func report(label: String, started: int) -> void:
	var took: float = (Time.get_ticks_usec() - started) / 1000.0
	_latest[label] = took
	var before: float = _longest.get(label, 0.0)
	_longest[label] = maxf(took, before)
	if SeGate.is_on(SeGate.PERF_VARIABLE):
		print("[salt_ember] %s: %.1f ms" % [label, took])


## Each step's latest and longest time so far.
static func timings() -> Dictionary:
	var found: Dictionary = {}
	for label: String in _latest:
		found[label] = {"latest_ms": snappedf(_latest[label], 0.1),
				"longest_ms": snappedf(_longest[label], 0.1)}
	return found
