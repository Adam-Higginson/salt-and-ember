class_name LivePreview
extends Node
## Works on a film while the game runs (#602): the shot again, another shot, a
## hold and a step, and a camera to move. The scene stays loaded throughout; to
## load it again is the link's restart.
##
## The debug hub adds one beside [WorkspaceLink], only where the link is wanted:
## the runs whose saves go to a copy (see [method protect_saves]).

## How long a jump waits for a film that is still starting.
const FILM_WAIT_TICKS: int = 600
## How long the scene runs on a jump made while held, before it is held again.
const HELD_JUMP_TICKS: int = 20

var link: WorkspaceLink = null

# The section kept playing, or nothing.
var _loop: StringName = &""
# The sections asked for and not yet got to, the one under way first.
var _wanted: Array[StringName] = []
var _steps_left: int = 0
var _stepped: int = 0
var _edits: ShotEdits = ShotEdits.new()
var _props: PropEdits = PropEdits.new()
var _stale: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the scene: a step's last tick is the scene's before it is held.
	process_physics_priority = 1000


func _physics_process(_delta: float) -> void:
	if _steps_left > 0:
		_steps_left -= 1
		if _steps_left == 0:
			_hold(true)
			_send(LinkMessages.TRANSPORT, {"paused": true, "stepped": _stepped})
		return
	if _loop == &"" or not _wanted.is_empty() or get_tree().paused:
		return
	var talk: Conversation = Conversation.find(self)
	if talk != null and (not talk.is_cutscene() or talk.section() != _loop):
		jump(_loop)


## Sends saves to a copy of the player's own, so nothing done in this run can
## reach it. The copy starts as the real one is, so Continue shows the same.
static func protect_saves() -> void:
	if SaveGame.path.ends_with(".preview"):
		return
	var copy: String = SaveGame.path + ".preview"
	if FileAccess.file_exists(SaveGame.path):
		DirAccess.copy_absolute(SaveGame.path, copy)
	elif FileAccess.file_exists(copy):
		DirAccess.remove_absolute(copy)
	SaveGame.path = copy
	print("Previewing: from here on this run saves to %s, not your voyage." % copy.get_file())


## Acts on one of the link's messages for a film.
func handle(message: String, said: Dictionary) -> void:
	protect_saves()
	match message:
		LinkMessages.REPLAY_SHOT:
			var talk: Conversation = Conversation.find(self)
			var section: StringName = talk.section() \
					if talk != null and talk.is_cutscene() else &""
			# The shot playing is the one on its way, if one is.
			if not _wanted.is_empty():
				section = _wanted.back()
			if section == &"":
				_refuse(&"", "No film is playing, so there's no shot to replay: jump to one.")
				return
			_loop = section if said.get("loop", false) else &""
			jump(section)
		LinkMessages.JUMP_SHOT:
			var wanted: StringName = StringName(str(said.get("section", "")))
			_loop = wanted if said.get("loop", false) else &""
			jump(wanted)
		LinkMessages.TRANSPORT:
			var steps: int = int(str(said.get("step", 0)).to_float())
			_steps_left = maxi(steps, 0)
			_stepped = _steps_left
			var asked: bool = str(said.get("paused", false)) == "true"
			_hold(asked and _steps_left == 0)
			# Answered even when nothing changes; a step, once it has run.
			if _steps_left == 0:
				_send(LinkMessages.TRANSPORT, {"paused": get_tree().paused, "stepped": 0})
		LinkMessages.CAMERA:
			var answer: Dictionary = camera(str(said.get("shot", "")), said)
			if not answer.is_empty():
				_send(LinkMessages.CAMERA, answer)
		LinkMessages.PROP:
			_send(LinkMessages.PROP, prop(said))
		LinkMessages.MEASURE:
			_send(LinkMessages.MEASURE, measure(said))
		LinkMessages.SIGHTLINE:
			_send(LinkMessages.SIGHTLINE, sightline(said))


## Measures where something is (see [SpatialMeasure]): [code]node[/code] on its
## own, or with [code]to[/code] for the distance between two of them.
func measure(said: Dictionary) -> Dictionary:
	var scene: Node = get_tree().current_scene
	var ruler: SpatialMeasure = SpatialMeasure.new()
	if said.has("from"):
		var spot: Array = said["from"]
		if spot.size() != 3:
			return {"error": "'from' is a place in the world as [x, y, z]."}
		var skip: Node = null
		var named: String = str(said.get("ignore", ""))
		if not named.is_empty():
			skip = ruler.find(scene, named)
		return ruler.at_point(scene, Vector3(str(spot[0]).to_float(),
				str(spot[1]).to_float(), str(spot[2]).to_float()), skip)
	var what: String = str(said.get("node", ""))
	if what.is_empty():
		return {"error": "'node' names the thing to measure by path or name, "
				+ "or 'from' names a place as [x, y, z]."}
	var other: String = str(said.get("to", ""))
	if not other.is_empty():
		return ruler.between(scene, what, other)
	return ruler.about(scene, what)


## Whether someone standing somewhere could be seen from somewhere else (see
## [Sightline]). The eye is [code]from[/code] as [code][x, y, z][/code], or
## [code]shot[/code] naming a camera in the scene, or the camera now looking.
## The spot is [code]at[/code], or [code]around[/code] with [code]span[/code]
## and [code]step[/code] to sweep a square of ground. Feet are put on the
## ground, so the height given is only a hint.
func sightline(said: Dictionary) -> Dictionary:
	var world: World3D = get_viewport().world_3d
	var eye: Vector3 = Vector3.ZERO
	var named: String = str(said.get("shot", ""))
	if said.has("from"):
		if not _is_place(said["from"]):
			return {"error": "'from' is a place in the world as [x, y, z]."}
		eye = _as_place(said["from"])
	elif not named.is_empty():
		var shot: Node3D = ShotCues.shot_in(get_tree(), named)
		if shot == null:
			return {"error": "There's no shot called '%s' here." % named}
		eye = shot.global_position
	else:
		var looking: Camera3D = get_viewport().get_camera_3d()
		if looking == null:
			return {"error": "No camera is looking, so say where to look from as 'from'."}
		eye = looking.global_position
	var tall: float = float(str(said.get("tall", Sightline.TALL)).to_float())
	if tall <= 0.0:
		tall = Sightline.TALL
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var answer: Dictionary = {"from": [eye.x, eye.y, eye.z]}
	if said.has("around"):
		if not _is_place(said["around"]):
			return {"error": "'around' is the middle of the sweep as [x, y, z]."}
		var middle: Vector3 = _as_place(said["around"])
		var span: float = float(str(said.get("span", 4.0)).to_float())
		var step: float = float(str(said.get("step", 0.5)).to_float())
		var swept: Array[Dictionary] = Sightline.sweep(space, eye, middle, span, step, tall)
		if swept.is_empty():
			return {"error": "There's no ground to stand on anywhere around there."}
		answer["spots"] = swept
		return answer
	if not said.has("at") or not _is_place(said["at"]):
		return {"error": "'at' is where someone stands as [x, y, z], or 'around' to sweep."}
	var spot: Vector3 = _as_place(said["at"])
	var found: Array[bool] = []
	var foot: Vector3 = Sightline.ground(space, spot, found)
	if found.is_empty() or not found[0]:
		return {"error": "There's no ground under that spot to stand on."}
	answer["spots"] = [Sightline.look(space, eye, foot, tall)]
	return answer


# A place given as [x, y, z], or zero when it isn't one.
func _as_place(given: Variant) -> Vector3:
	if given is not Array:
		return Vector3.ZERO
	var list: Array = given
	if list.size() < 3:
		return Vector3.ZERO
	return Vector3(str(list[0]).to_float(), str(list[1]).to_float(), str(list[2]).to_float())


# Whether [param given] is a place as [x, y, z].
func _is_place(given: Variant) -> bool:
	if given is not Array:
		return false
	var list: Array = given
	return list.size() >= 3


## Finds or moves a prop in the running scene (see [PropEdits]): [code]at[/code]
## as a fraction of the picture names what is there, [code]node[/code] moves it.
func prop(said: Dictionary) -> Dictionary:
	var scene: Node = get_tree().current_scene
	if said.has("at"):
		var point: Variant = said["at"]
		var eye: Camera3D = get_viewport().get_camera_3d()
		# A stage fills the picture from a world of its own.
		for node: Node in get_tree().get_nodes_in_group(Stage.GROUP):
			var stage: Stage = node as Stage
			if stage == null or not stage.is_open:
				continue
			var views: Array[Node] = stage.find_children("*", "SubViewport", true, false)
			eye = null if views.is_empty() else (views[0] as SubViewport).get_camera_3d()
			if eye == null:
				return {"error": "The stage '%s' covers the picture: nothing there to pick."
						% stage.name}
		var spot: Array = []
		if point is Array:
			spot = point
		if spot.size() != 2 or eye == null:
			return {"error": "'at' is a spot in the picture as [across, down], each 0 to 1."}
		return {"at": spot, "hits": _props.at(scene, eye,
				Vector2(str(spot[0]).to_float(), str(spot[1]).to_float()))}
	if str(said.get("saved", false)) == "true":
		_props.keep(str(said.get("file", "")), str(said.get("inside", "")))
	var answer: Dictionary = _props.move(scene, said)
	# Sent back, so a save can tell its own answer.
	if said.has("save_id"):
		answer["save_id"] = said["save_id"]
	return answer


## Puts the last film at [param section] in the running scene, with the music
## and every clip still running where the film would have them. Answers with
## [constant LinkMessages.SHOT], with an [code]error[/code] if it couldn't.
func jump(section: StringName) -> void:
	_wanted.append(section)
	if _wanted.size() > 1:
		# The jump under way goes on to it.
		return
	while not _wanted.is_empty():
		await _jump(_wanted[0])
		_wanted.pop_front()


func _jump(section: StringName) -> void:
	var talk: Conversation = Conversation.find(self)
	# Straight after a start or a restart the film is still on its way.
	for tick: int in FILM_WAIT_TICKS:
		if talk != null and talk.last_film() != null:
			break
		await get_tree().physics_frame
		talk = Conversation.find(self)
	var film: DialogueTree = talk.last_film() if talk != null else null
	if film == null or not film.has_section(section):
		_refuse(section, "There's no '%s' to go to: start a film with that section first." % section)
		return
	if _walks().any(func(walk: HomeWalk) -> bool: return walk.has_moved_on_from(film.id)):
		_refuse(section, "The film ended and the game has gone on from it: restart, then jump.")
		return
	var timeline: FilmTimeline = FilmTimeline.read(film, section, talk.flags_at_start())
	if not timeline.found:
		_refuse(section, "The film doesn't get to '%s'." % section)
		return
	var began: int = Time.get_ticks_usec()
	var was_held: bool = get_tree().paused
	if was_held:
		# A seek made while the score is held is dropped.
		_hold(false)
		await get_tree().process_frame
	# A walk handing the player back the camera would take it from the shot.
	while _handing_over():
		await get_tree().physics_frame
	# Before the film is rewound: a @sync reached with the music past its time
	# doesn't wait.
	_seek_music(timeline)
	talk.rewind_to(section)
	# Far ships and balloons drift from when the film began. After the rewind:
	# putting the story back moors the far ships again.
	get_tree().call_group(FarShip.DRIFTING, &"seek_film", timeline.clock)
	_place_clips(timeline)
	for actors: Node in get_tree().get_nodes_in_group(ActorCues.HANDLERS):
		(actors as ActorCues).settle_poses(timeline.poses)
	await get_tree().physics_frame
	if was_held:
		# A pose or a clip the section starts shows only once the scene has run.
		for tick: int in HELD_JUMP_TICKS:
			await get_tree().physics_frame
	var ms: float = (Time.get_ticks_usec() - began) / 1000.0
	var answer: Dictionary = {"section": String(section), "music": timeline.music_time, "ms": ms}
	# What the music and the drift are behind real play by, if anything.
	if not timeline.untimed.is_empty():
		answer["untimed"] = Array(timeline.untimed)
	if not edited().is_empty():
		answer["edited"] = Array(edited())
	var wrong: PackedStringArray = DialogueLibrary.mistakes(talk.talking)
	if not wrong.is_empty():
		answer["errors"] = Array(wrong)
	_send(LinkMessages.SHOT, answer)
	if was_held:
		_hold(true)


## Changes the camera of the shot called [param shot_name], if [param values]
## names a position, rotation (degrees) or fov, and returns where it is. A clip
## moving it goes on moving it, its path shifted (see [ShotEdits]). With
## [code]reset[/code], takes back what was changed: of that shot, or of every
## shot if none is named. Returns nothing if there's no such shot.
func camera(shot_name: String, values: Dictionary) -> Dictionary:
	var reset: bool = str(values.get("reset", false)) == "true"
	if reset and shot_name.is_empty():
		_edits.reset("", _clip_players())
		_show_edits()
		_reframe()
		return {"reset": true, "edited": Array(edited())}
	if str(values.get("saved", false)) == "true":
		_edits.keep(shot_name)
		_show_edits()
	var shot: Node3D = ShotCues.shot_in(get_tree(), shot_name)
	if shot == null:
		_report("There's no shot called '%s' here." % shot_name)
		return {}
	var lens: Camera3D = shot as Camera3D
	var wanted: Dictionary[String, Variant] = {}
	if values.has("position"):
		wanted["position"] = _vector(values["position"], shot.position)
	if values.has("rotation"):
		wanted["rotation_degrees"] = _vector(values["rotation"], shot.rotation_degrees)
	if values.has("fov") and lens != null:
		wanted["fov"] = clampf(str(values["fov"]).to_float(), 1.0, 179.0)
	if reset:
		_edits.reset(shot_name, _clip_players())
	for property: String in wanted:
		var why: String = _edits.change(shot_name, shot, property, wanted[property],
				_clip_players())
		if not why.is_empty():
			_report(why)
	if reset or not wanted.is_empty():
		shot.reset_physics_interpolation()
		_show_edits()
		_reframe()
	# As lists, so what's read can be sent straight back.
	var answer: Dictionary = {"shot": shot_name, "position": _list(shot.position),
			"rotation": _list(shot.rotation_degrees),
			"fov": lens.fov if lens != null else 0.0, "node": str(shot.get_path())}
	var by: Dictionary = _edits.changes(shot_name)
	if not by.is_empty():
		answer["edited"] = by
		answer["source"] = _edits.source(shot_name, _clip_players())
	# Sent back, so a save can tell its own answer.
	if values.has("save_id"):
		answer["save_id"] = values["save_id"]
	return answer


## The shots whose cameras differ from their files.
func edited() -> PackedStringArray:
	return _edits.changed() + _props.edited()


## Says in the window's title that [param files] couldn't be read again.
func mark_stale(files: Array[String]) -> void:
	_stale.assign(files)
	_show_edits()


## The scene is about to be read afresh: what was tried on it goes with it.
func forget() -> void:
	_edits.forget()
	_loop = &""
	_steps_left = 0
	_show_edits()


# The rig copies its shot as each frame is drawn, and not while held: after a
# step or a camera edit it has to be told.
func _reframe() -> void:
	var seen: Camera3D = get_viewport().get_camera_3d()
	var rig: CameraRig = seen.get_parent() as CameraRig if seen != null else null
	if rig != null:
		rig.reframe()


# In the window's title, where whoever is watching sees it and no picture does.
func _show_edits() -> void:
	var title: String = str(ProjectSettings.get_setting("application/config/name"))
	if not edited().is_empty():
		title += " (unsaved changes: %s)" % ", ".join(edited())
	if not _stale.is_empty():
		title += " (NOT read again: %s)" % ", ".join(_stale)
	DisplayServer.window_set_title(title)


func _clip_players() -> Array[AnimationPlayer]:
	var found: Array[AnimationPlayer] = []
	found.assign(get_tree().get_nodes_in_group(ClipCues.GROUP))
	return found


func _hold(held: bool) -> void:
	if held:
		_reframe()
	get_tree().paused = held
	Audio.hold_music(held)


func _seek_music(timeline: FilmTimeline) -> void:
	if timeline.music == &"":
		Audio.stop_music(0.0)
		return
	Audio.play_music(timeline.music, 0.0)
	var player: AudioStreamPlayer = Audio.music.player_of(timeline.music)
	if player == null:
		return
	if player.playing:
		player.seek(timeline.music_time)
	else:
		player.play(timeline.music_time)


func _handing_over() -> bool:
	return _walks().any(func(walk: HomeWalk) -> bool: return walk.is_handing_over())


func _walks() -> Array[HomeWalk]:
	var found: Array[HomeWalk] = []
	found.assign(get_tree().get_nodes_in_group(HomeWalk.GROUP))
	return found


# Puts back each clip that would still be running: the last started on each
# player, unless the section has started one of its own there.
func _place_clips(timeline: FilmTimeline) -> void:
	var latest: Dictionary[AnimationPlayer, StringName] = {}
	for clip: StringName in timeline.clips:
		var player: AnimationPlayer = _player_with(clip)
		if player != null:
			latest[player] = clip
	for player: AnimationPlayer in latest:
		if not player.is_playing():
			ClipCues.place(player, latest[player], timeline.clips[latest[player]])


func _player_with(clip: StringName) -> AnimationPlayer:
	for node: Node in get_tree().get_nodes_in_group(ClipCues.GROUP):
		var player: AnimationPlayer = node as AnimationPlayer
		if player != null and player.has_animation(clip):
			return player
	return null


func _vector(value: Variant, otherwise: Vector3) -> Vector3:
	if value is Vector3:
		return value
	if value is Array:
		var parts: Array = value
		if parts.size() == 3:
			return Vector3(str(parts[0]).to_float(), str(parts[1]).to_float(),
					str(parts[2]).to_float())
	return otherwise


func _list(vector: Vector3) -> Array[float]:
	return [vector.x, vector.y, vector.z]


func _send(message: String, content: Dictionary) -> void:
	if link != null:
		link.send.call(message, [content])


# A jump that can't be made ends a loop, says why, and is still answered, so
# whoever asked isn't left waiting.
func _refuse(section: StringName, why: String) -> void:
	if _loop == section:
		_loop = &""
	_report(why)
	_send(LinkMessages.SHOT, {"section": String(section), "error": why})


func _report(text: String) -> void:
	if link != null:
		link.report(text)
