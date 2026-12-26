class_name CrashTrail
extends RefCounted
## What the game was doing, written to disk line by line, so a crash leaves something to
## go on (#1063). A release build's own log says next to nothing: what it prints is
## buffered and lost with the game, and a script mistake kills it without a word.
##
## Only a build keeps one (see [code]game_state.gd[/code]). Each line is flushed as it is
## written. A run that quits properly ends with [constant QUIT]; the trail of one that
## didn't is kept as [code]trail.crash.log[/code] until another run dies.

const QUIT: String = "quit"

## Where the trail is written. Tests point it somewhere else.
static var folder: String = "user://"

static var _file: FileAccess = null


## Begins this run's trail with [param heading], and puts aside the last one if that run
## never quit. Returns whether there was such a run.
static func start(heading: String) -> bool:
	stop()
	var now: String = folder.path_join("trail.log")
	var died: bool = false
	if FileAccess.file_exists(now):
		var last: String = FileAccess.get_file_as_string(now)
		died = not last.strip_edges().ends_with(QUIT)
		if died:
			DirAccess.copy_absolute(now, folder.path_join("trail.crash.log"))
	_file = FileAccess.open(now, FileAccess.WRITE)
	note(heading)
	return died


## Adds a line saying [param what], with the time. Nothing unless a trail was started.
static func note(what: String) -> void:
	if _file == null:
		return
	_file.store_line("%s %s" % [Time.get_datetime_string_from_system(false, true), what])
	_file.flush()


## Whether a trail is being kept.
static func is_kept() -> bool:
	return _file != null


## Ends the trail without saying the run quit.
static func stop() -> void:
	if _file != null:
		_file.close()
		_file = null


## Ends the trail of a run that is quitting properly.
static func quit() -> void:
	if _file != null:
		_file.store_line(QUIT)
		stop()


## How much memory is in use, for a line of the trail.
static func memory() -> String:
	return "video=%dMB textures=%dMB buffers=%dMB ram=%dMB objects=%d" % [
			RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20,
			RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) >> 20,
			RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) >> 20,
			OS.get_static_memory_usage() >> 20,
			int(Performance.get_monitor(Performance.OBJECT_COUNT))]
