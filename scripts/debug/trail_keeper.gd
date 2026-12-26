extends Node
## Keeps [CrashTrail] up to date while a build runs: the story as it happens, and how much
## memory is in use every so often. [code]Game[/code] makes one in an exported game.

## How often a line says how much memory is in use, in seconds.
const EVERY: float = 10.0

var _wait: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ram: int = OS.get_memory_info().get("physical", 0)
	var died: bool = CrashTrail.start("start build=%s os=%s %s gpu=%s driver=%s ram=%dMB" % [
			BuildInfo.label(), OS.get_name(), OS.get_version(),
			RenderingServer.get_video_adapter_name(),
			RenderingServer.get_current_rendering_driver_name(),
			ram >> 20])
	if died:
		print("The last run didn't quit properly: what it was doing is in trail.crash.log.")
	(get_parent() as GameState).dialogue.flag_changed.connect(_flag_changed)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	CrashTrail.note("memory %s dlss=%s window=%s" % [CrashTrail.memory(),
			Dlss.MODES[Dlss.mode()], get_window().size])


func _exit_tree() -> void:
	CrashTrail.quit()


func _flag_changed(flag: StringName, value: int) -> void:
	CrashTrail.note("flag %s=%d" % [flag, value])
