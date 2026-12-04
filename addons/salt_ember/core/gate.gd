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
