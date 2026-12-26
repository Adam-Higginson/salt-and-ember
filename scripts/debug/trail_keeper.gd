extends Node
## Keeps [CrashTrail] up to date while a build runs: the story as it happens, and how much
## memory is in use every so often. [code]Game[/code] makes one in an exported game.

## How often a line says how much memory is in use, in seconds.
const EVERY: float = 10.0

var _wait: float = 0.0
# A new scene or a loaded voyage: the next line gives the whole story so far.
var _new_scene: bool = true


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
	var dialogue: DialogueState = (get_parent() as GameState).dialogue
	dialogue.flag_changed.connect(_flag_changed)
	# Loading sets no flags one by one, and the opening swaps beats without a new scene.
	dialogue.restored.connect(_story_replaced)
	get_tree().scene_changed.connect(_scene_changed)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	CrashTrail.note("memory %s dlss=%s window=%s" % [CrashTrail.memory(),
			Dlss.MODES[Dlss.mode()], get_window().size])
	if _new_scene:
		_new_scene = false
		CrashTrail.note("story %s" % (get_parent() as GameState).dialogue.to_dict())


func _scene_changed() -> void:
	var scene: Node = get_tree().current_scene
	CrashTrail.note("scene %s" % (scene.scene_file_path if scene != null else "none"))
	_story_replaced()


func _story_replaced() -> void:
	_new_scene = true
	_wait = minf(_wait, 2.0)


func _exit_tree() -> void:
	CrashTrail.quit()


func _flag_changed(flag: StringName, value: int) -> void:
	CrashTrail.note("flag %s=%d" % [flag, value])
