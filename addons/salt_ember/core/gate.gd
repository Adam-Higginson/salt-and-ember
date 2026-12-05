@tool
class_name SeGate
extends RefCounted
## The switches that decide what the workspace does, as plain functions of
## what they depend on, so tests can say what would happen.

## Set to 1 to run the test Driver (see [SeDriver]).
const DRIVE_VARIABLE: String = "SALT_EMBER_DRIVE"
## Set to 1 to print timings (see [SePerf]).
const PERF_VARIABLE: String = "SALT_EMBER_PERF"


## Whether the plugin should build anything at all. Headless runs (tests, CI,
## [code]studio get-updates[/code]) get nothing: [param display_name] is what
## [method DisplayServer.get_name] says.
static func should_run(display_name: String) -> bool:
	return display_name != "headless"


static func is_on(variable: String) -> bool:
	return OS.get_environment(variable) == "1"


## Whether Godot may still be reopening its scenes when the plugin starts:
## it's scanning, or it has barely begun (rather than the plugin having been
## turned on in an editor that has been running a while).
static func is_still_opening(scanning: bool, frames_drawn: int) -> bool:
	return scanning or frames_drawn < 60
