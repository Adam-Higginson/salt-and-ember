extends SceneTree
## Drives a running game over the editor's own debugger channel, with no editor
## (#602): it starts the game, then sends it what you write in a file, so one
## launch serves as many changes as you like.
##
## [codeblock]
## godot_console.exe --headless --path . -s tools/live/live.gd -- --commands C:/tmp/live.txt
## [/codeblock]
## Each line of the file is a message and, if it has any, its JSON values; add
## lines while it runs.
## [codeblock]
## start {"moment": "new_game_film"}
## jump_shot {"section": "our_protagonist", "loop": true}
## camera {"shot": "twin_seat_wide", "fov": 40}
## prop {"at": [0.5, 0.7]}
## prop {"node": "Island/JettyCottage/HydrangeaPots", "by": [0.3, 0, 0], "turn": 20}
## save {"node": "Island/JettyCottage/HydrangeaPots"}
## transport {"paused": true}
## transport {"step": 30}
## replay_shot
## picture {"path": "C:/tmp/shot.png"}
## restart
## quit
## [/codeblock]
## Also [code]wait 2.5[/code] (seconds), [code]until shot[/code] (hold the next
## line until the game sends that message; [code]until shot 90[/code] to give it
## longer than 60 seconds before going on without it) and [code]relaunch[/code]
## (close the game and start it again, as a changed script needs), and
## [code]save {"shot": "twin_seat_wide"}[/code], which writes that shot's camera
## changes into its scene file (see [code]shot_save.gd[/code]), and [code]
## reload_scripts ["res://..."][/code], which swaps changed scripts into the
## running game, refusing one that doesn't compile and naming what objects
## already made will miss. What the game
## says is printed, stamped with seconds since launch.
##
## Options: [code]--moment NAME[/code] has the game start on that moment's scene
## with it asked for, as the editor's play button does, which is up in one load
## rather than after the title;
## [code]--port N[/code]; [code]--sound[/code] (the game is silent
## otherwise); [code]--headless-game[/code] (faster to start, but no pictures);
## anything after [code]--game[/code] goes to the game; [code]--idle N[/code]
## closes after N minutes with no new line, so a forgotten game doesn't stay up.
##
## [code]tools/live/live.py[/code] keeps one of these running and sends it a
## command at a time, returning the answer.
##
## This speaks Godot's debugger protocol, which the engine doesn't promise to
## keep; it was written against 4.7.

const PREFIX: String = "salt_ember:"
const ShotSave := preload("res://tools/live/shot_save.gd")
const ReloadCheck := preload("res://tools/live/reload_check.gd")

var _server: TCPServer = TCPServer.new()
var _stream: PacketPeerStream = PacketPeerStream.new()
var _peer: StreamPeerTCP = null
var _commands: String = ""
var _read: int = 0
var _waiting: PackedStringArray = PackedStringArray()
var _wait_until: int = 0
var _wait_for: String = ""
var _give_up: int = 0
## The shot waiting to be saved, until the game says what that takes.
var _saving: String = ""
# Whether it is a prop being saved, not a shot.
var _saving_prop: bool = false
## Which save that is: its camera answer says, so an earlier one's isn't taken.
var _save_id: int = 0
## Each script as the game has it: read as it starts, and as one is swapped in.
var _sources: Dictionary[String, String] = {}
# What the game has said since the last line sent to it, for an "until" read
# after the answer has come.
var _heard: PackedStringArray = PackedStringArray()
var _thread: int = 0
var _listening: bool = false
var _game: int = -1
var _game_args: PackedStringArray = PackedStringArray()
var _moment: String = ""
var _began: int = 0
var _last_now: String = ""
# How long with no new line before closing, or 0 for never.
var _idle_ms: int = 0
var _last_line: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var port: int = 6077
	var sound: bool = false
	var headless: bool = false
	var moment: String = ""
	var extra: PackedStringArray = PackedStringArray()
	var i: int = 0
	while i < args.size():
		match args[i]:
			"--commands":
				i += 1
				_commands = args[i] if i < args.size() else ""
			"--moment":
				i += 1
				moment = args[i] if i < args.size() else ""
			"--port":
				i += 1
				port = args[i].to_int() if i < args.size() else port
			"--sound":
				sound = true
			"--idle":
				i += 1
				_idle_ms = int(args[i].to_float() * 60000.0) if i < args.size() else 0
			"--headless-game":
				headless = true
			"--game":
				extra = args.slice(i + 1)
				break
			_:
				_fail("there is no option %s" % args[i])
				return
		i += 1
	if _commands.is_empty():
		_fail("--commands <file> is needed")
		return
	if _server.listen(port, "127.0.0.1") != OK:
		_fail("can't listen on port %d" % port)
		return
	var game: PackedStringArray = PackedStringArray(["--path",
			ProjectSettings.globalize_path("res://"), "--remote-debug",
			"tcp://127.0.0.1:%d" % port, "--ignore-error-breaks", "--salt-ember-link"])
	if headless:
		game.append("--headless")
	else:
		# Started out of sight (tools/quiet/godot.py), a game needs vsync off.
		game.append_array(OS.get_environment("QUIET_GODOT_FLAGS").split(" ", false))
	if not sound:
		game.append_array(PackedStringArray(["--audio-driver", "Dummy"]))
	if not moment.is_empty():
		var scene: String = _scene_of(moment)
		if scene.is_empty():
			_fail("there is no moment called %s" % moment)
			return
		game.append(scene)
		_moment = moment
	game.append_array(extra)
	_game_args = game


func _process(_delta: float) -> bool:
	if _game < 0:
		return _game_args.is_empty() or not _start_game()
	if _idle_ms > 0 and Time.get_ticks_msec() - _last_line > _idle_ms:
		_say("closing: no command for %.1f minutes" % (_idle_ms / 60000.0))
		return true
	if _peer == null:
		if _server.is_connection_available():
			_peer = _server.take_connection()
			_stream.stream_peer = _peer
			_stream.input_buffer_max_size = 1 << 23
			_say("connected")
		elif not OS.is_process_running(_game):
			_say("the game closed before connecting")
			return true
		return false
	_peer.poll()
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_say("the game has gone")
		return true
	while _stream.get_available_packet_count() > 0:
		_hear(_stream.get_var())
	return _send_next()


func _finalize() -> void:
	if _game >= 0 and OS.is_process_running(_game):
		OS.kill(_game)


func _hear(packet: Variant) -> void:
	if not packet is Array:
		return
	var parts: Array = packet
	if parts.size() != 3:
		return
	var message: String = str(parts[0])
	_thread = str(parts[1]).to_int()
	if not message.begins_with(PREFIX):
		return
	var short: String = message.trim_prefix(PREFIX)
	if short == "ready":
		_listening = true
	var data: Array = parts[2]
	var content: Dictionary = data[0] if not data.is_empty() and data[0] is Dictionary else {}
	if short == _wait_for:
		_wait_for = ""
		# A restart is waited for unasked, and may be asked for too.
		if short in ["restart", "talk"]:
			_heard.append(short)
	elif not _heard.has(short):
		_heard.append(short)
	if short == "now":
		# It comes several times a second: say only when the shot moves.
		var key: String = "%s %s paused=%s" % [content.get("section", ""),
				content.get("shot", ""), content.get("paused", false)]
		if str(content.get("text", "")) != "":
			key += " %s: %s" % [content.get("speaker", ""), content["text"]]
		if content.has("edited"):
			var names: Array = content["edited"]
			key += " edited=%s" % ",".join(PackedStringArray(names))
		if key != _last_now:
			_last_now = key
			var music: Dictionary = content.get("music", {})
			_say("now %s music=%s" % [key, music.get("position", "-")])
		return
	# A shot that isn't there is answered with an error, not a camera.
	if short == "error" and not _saving.is_empty() \
			and "no shot called '%s'" % _saving in str(content.get("text")):
		_wait_for = ""
		_give_up_saving()
	if short == ("prop" if _saving_prop else "camera") and not _saving.is_empty() \
			and ShotSave.answers(content, _save_id):
		_wait_for = ""
		if _saving_prop:
			_save_prop(content)
		else:
			_save(content)
	var said: Dictionary = content.duplicate()
	for long: String in ["source", "was", "becomes", "inside"]:
		said.erase(long)
	_say("%s %s" % [short, JSON.stringify(said)])
	if content.has("changed_for_real"):
		_say("THE REAL STORY CHANGED during a preview: %s" % [content["changed_for_real"]])
	if content.has("errors"):
		var wrong: Array = content["errors"]
		_say("THE SCRIPT HAS MISTAKES, an older one may be playing: %s" % "; ".join(PackedStringArray(wrong)))
	if short == "restart" and not content.get("refreshed", false):
		_say("RESTART NOT CLEAN: restarted=%s, may be old: %s, scripts needing relaunch: %s"
				% [content.get("restarted"), content.get("stale_files"),
				content.get("stale_scripts")])


# Sends the file's next line, once whatever it is waiting for has happened.
# Returns whether that was quit.
func _send_next() -> bool:
	if _wait_for != "" and Time.get_ticks_msec() > _give_up:
		_say("gave up waiting for %s" % _wait_for)
		_wait_for = ""
		_give_up_saving()
	if _wait_for != "" or Time.get_ticks_msec() < _wait_until or not _listening:
		return false
	if _waiting.is_empty():
		var file: FileAccess = FileAccess.open(_commands, FileAccess.READ)
		if file == null:
			return false
		var lines: PackedStringArray = file.get_as_text().split("\n")
		# The last piece is a line still being written, or nothing.
		while _read < lines.size() - 1:
			_waiting.append(lines[_read].strip_edges())
			_read += 1
		return false
	var line: String = _waiting[0]
	_waiting.remove_at(0)
	_last_line = Time.get_ticks_msec()
	if line.is_empty() or line.begins_with("#"):
		return false
	var message: String = line.get_slice(" ", 0)
	var rest: String = line.substr(message.length()).strip_edges()
	match message:
		"quit":
			return true
		"wait":
			_wait_until = Time.get_ticks_msec() + int(rest.to_float() * 1000.0)
		"until":
			var awaited: String = rest.get_slice(" ", 0)
			var patience: String = rest.substr(awaited.length()).strip_edges()
			if _heard.has(awaited):
				_heard.remove_at(_heard.find(awaited))
			else:
				_wait_for = awaited
				_give_up = Time.get_ticks_msec() \
						+ int((patience.to_float() if patience else 60.0) * 1000.0)
		"relaunch":
			_relaunch()
		"reload_scripts":
			_reload_scripts(rest)
		"save":
			var asked: Variant = JSON.parse_string(rest)
			if not asked is Dictionary:
				_say("not saved, its values aren't JSON: %s" % line)
				return false
			var wanted: Dictionary = asked
			_saving_prop = wanted.has("node")
			var named: String = "node" if _saving_prop else "shot"
			_saving = str(wanted.get(named, ""))
			_save_id += 1
			_wait_for = "save"
			_give_up = Time.get_ticks_msec() + 60000
			_stream.put_var([PREFIX + ("prop" if _saving_prop else "camera"), _thread,
					[{named: _saving, "save_id": _save_id}]])
		_:
			var content: Variant = {} if rest.is_empty() else JSON.parse_string(rest)
			if not content is Dictionary:
				_say("not sent, its values aren't JSON: %s" % line)
				return false
			var values: Array = []
			if not rest.is_empty():
				values.append(content)
			_say("sent %s" % line)
			_heard.clear()
			_stream.put_var([PREFIX + message, _thread, values])
			# These answer once what was asked is on screen: nothing should act
			# before then.
			if message in ["restart", "talk", "replay"]:
				_wait_for = "restart" if message == "restart" else "talk"
				_give_up = Time.get_ticks_msec() + 60000
	return false


# On the first frame rather than in _initialize: this process loads the game's
# autoloads too, and its DebugTools takes (and removes) any request waiting.
func _start_game() -> bool:
	if not _moment.is_empty() \
			and LaunchRequest.make(StringName(_moment)).write() != OK:
		_say("can't write the request for %s" % _moment)
		return false
	_began = Time.get_ticks_msec()
	_last_line = _began
	_read_sources()
	_game = OS.create_process(OS.get_executable_path(), _game_args)
	if _game >= 0:
		# The rendered game is this script's child, so its id is nowhere the
		# client can see. Say it, so `live.py release` can stop the game
		# itself and not just the script driving it (#616). A relaunch comes
		# back through here, so the last one said is the one that is up.
		_say("game process %d" % _game)
	return _game >= 0


func _read_sources() -> void:
	_sources.clear()
	for folder: String in ["res://scripts", "res://ui", "res://addons"]:
		_read_folder(folder)


func _read_folder(folder: String) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			var path: String = folder.path_join(file)
			_sources[path] = FileAccess.get_file_as_string(path)
	for inner: String in DirAccess.get_directories_at(folder):
		_read_folder(folder.path_join(inner))


# Swaps changed scripts into the running game with the editor's own message,
# having compiled them here first: a script that won't compile would leave the
# game's objects with no functions at all.
func _reload_scripts(rest: String) -> void:
	var asked: Variant = JSON.parse_string(rest)
	if not asked is Array:
		_say("not sent, give the scripts as a JSON list")
		return
	var paths: Array = asked
	for path: String in paths:
		var fresh: GDScript = ResourceLoader.load(path, "",
				ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		if fresh == null or not fresh.can_instantiate():
			_say("not swapped: %s doesn't compile. The game still runs what it had" % path)
			return
	_stream.put_var(["core:reload_scripts", _thread, paths])
	for path: String in paths:
		var after: String = FileAccess.get_file_as_string(path)
		var before: String = _sources.get(path, after)
		var missed: PackedStringArray = ReloadCheck.missed(before, after)
		_sources[path] = after
		_say("swapped %s" % path)
		for what: String in missed:
			_say("  NOT in objects already made: %s. restart remakes the scene's; "
					% what + "relaunch for an autoload's")


# The game never said what a save takes: a misspelt shot, or it has gone quiet.
func _give_up_saving() -> void:
	if not _saving.is_empty():
		_say("not saved: the game didn't answer for '%s'" % _saving)
		_saving = ""


func _save(answer: Dictionary) -> void:
	var shot: String = _saving
	_saving = ""
	var failed: String = ShotSave.save(answer)
	if failed.is_empty():
		var source: Dictionary = answer["source"]
		_say("saved %s to %s" % [shot, source["file"]])
		_stream.put_var([PREFIX + "camera", _thread, [{"shot": shot, "saved": true}]])
	else:
		_say("not saved: %s" % failed)


func _save_prop(answer: Dictionary) -> void:
	var node: String = _saving
	_saving = ""
	var failed: String = str(answer["error"]) if answer.has("error") \
			else ShotSave.save_prop(answer)
	if failed.is_empty():
		_say("saved %s to %s" % [node, answer["file"]])
		_stream.put_var([PREFIX + "prop", _thread, [{"node": node, "saved": true,
				"file": answer["file"], "inside": answer["inside"]}]])
	else:
		_say("not saved: %s" % failed)


# Close the game; the next frame starts it afresh, and it connects again.
func _relaunch() -> void:
	_say("relaunching")
	if _game >= 0 and OS.is_process_running(_game):
		OS.kill(_game)
	_game = -1
	_peer = null
	_stream = PacketPeerStream.new()
	_listening = false
	_heard.clear()
	_last_now = ""


# Read from the moment's file as text: its script needs the game's autoloads,
# which a tool run this way hasn't got.
func _scene_of(moment: String) -> String:
	var text: String = FileAccess.get_file_as_string("res://data/beats/%s.tres" % moment)
	for line: String in text.split("\n"):
		if line.begins_with("scene = "):
			return line.get_slice("\"", 1)
	return ""


func _say(text: String) -> void:
	print("%7.2f %s" % [(Time.get_ticks_msec() - _began) / 1000.0, text])


func _fail(why: String) -> void:
	printerr("live.gd: %s" % why)
	quit(2)
