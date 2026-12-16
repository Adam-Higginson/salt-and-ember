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

var link: WorkspaceLink = null

# The section kept playing, or nothing.
var _loop: StringName = &""
# The sections asked for and not yet got to, the one under way first.
var _wanted: Array[StringName] = []
var _steps_left: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the scene: a step's last tick is the scene's before it is held.
	process_physics_priority = 1000


func _physics_process(_delta: float) -> void:
	if _steps_left > 0:
		_steps_left -= 1
		if _steps_left == 0:
			_hold(true)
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
			var section: StringName = talk.section() if talk != null else &""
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
			var asked: bool = str(said.get("paused", false)) == "true"
			_hold(asked and _steps_left == 0)
		LinkMessages.CAMERA:
			var answer: Dictionary = camera(str(said.get("shot", "")), said)
			if not answer.is_empty():
				_send(LinkMessages.CAMERA, answer)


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
	var ms: float = (Time.get_ticks_usec() - began) / 1000.0
	var answer: Dictionary = {"section": String(section), "music": timeline.music_time, "ms": ms}
	# What the music and the drift are behind real play by, if anything.
	if not timeline.untimed.is_empty():
		answer["untimed"] = Array(timeline.untimed)
	_send(LinkMessages.SHOT, answer)
	if was_held:
		_hold(true)


## Moves the camera of the shot called [param shot_name], if [param values]
## names a position, rotation (degrees) or fov, and returns where it is. A clip
## moving it is stopped first. Returns nothing if there's no such shot.
func camera(shot_name: String, values: Dictionary) -> Dictionary:
	var shot: Node3D = ShotCues.shot_in(get_tree(), shot_name)
	if shot == null:
		_report("There's no shot called '%s' here." % shot_name)
		return {}
	var lens: Camera3D = shot as Camera3D
	if values.has("position") or values.has("rotation") or values.has("fov"):
		_still(shot)
		if values.has("position"):
			shot.position = _vector(values["position"], shot.position)
		if values.has("rotation"):
			shot.rotation_degrees = _vector(values["rotation"], shot.rotation_degrees)
		if values.has("fov") and lens != null:
			lens.fov = clampf(str(values["fov"]).to_float(), 1.0, 179.0)
		shot.reset_physics_interpolation()
		_reframe()
	# As lists, so what's read can be sent straight back.
	return {"shot": shot_name, "position": _list(shot.position),
			"rotation": _list(shot.rotation_degrees),
			"fov": lens.fov if lens != null else 0.0, "node": str(shot.get_path())}


# The rig copies its shot as each frame is drawn, and not while held: after a
# step or a camera edit it has to be told.
func _reframe() -> void:
	var seen: Camera3D = get_viewport().get_camera_3d()
	var rig: CameraRig = seen.get_parent() as CameraRig if seen != null else null
	if rig != null:
		rig.reframe()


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


func _still(shot: Node3D) -> void:
	for node: Node in get_tree().get_nodes_in_group(ClipCues.GROUP):
		var player: AnimationPlayer = node as AnimationPlayer
		if player != null and player.is_playing() and _keys(player, shot):
			player.pause()


# Whether the clip playing keys anything of [param shot]'s: where it is, or its
# lens.
func _keys(player: AnimationPlayer, shot: Node3D) -> bool:
	var base: Node = player.get_node_or_null(player.root_node)
	var clip: Animation = player.get_animation(player.current_animation)
	if base == null or clip == null:
		return false
	for track: int in clip.get_track_count():
		var path: NodePath = clip.track_get_path(track)
		if base.get_node_or_null(NodePath(path.get_concatenated_names())) == shot:
			return true
	return false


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
