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
## How long the rewind's skip is given to arrive before the jump counts as
## having missed.
const LAND_TICKS: int = 240

var link: WorkspaceLink = null

# The section kept playing, or nothing.
var _loop: StringName = &""
# The sections asked for and not yet got to, the one under way first.
var _wanted: Array[StringName] = []
## The answers each queued jump gives at the film's questions, if any.
var _answers: Array[PackedInt32Array] = []
## The answers the looping jump gives, so every loop takes the same branch.
## The replies the last jump was given. A replay and a loop take the same way
## back, or neither could reach a shot that lies past a question.
var _last_answers: PackedInt32Array = PackedInt32Array()
## Why the last jump was refused, for a caller with no link to hear the answer
## on (tools/live/cut.gd). Empty once a jump lands.
var last_refusal: String = ""
var _steps_left: int = 0
var _stepped: int = 0
var _edits: ShotEdits = ShotEdits.new()
var _props: PropEdits = PropEdits.new()
var _stale: Array[String] = []
# The director's own camera ([method look]), and the one it took over from.
var _eye: Camera3D = null
var _eye_was: Camera3D = null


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
		jump(_loop, _last_answers)


## Sends saves to copies of the player's own voyages, so nothing done in this run
## can reach them. The copies start as the real ones are, so Continue shows the
## same.
static func protect_saves() -> void:
	if VoyageSlots.use_copies():
		print("Previewing: from here on this run saves to %s, not your voyage."
				% SaveGame.path.get_file())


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
			# The way back to this shot is the way it was reached, unless this
			# replay names its own replies.
			var again: PackedInt32Array = _answers_in(said)
			if again.is_empty():
				again = _last_answers
			_last_answers = again
			jump(section, again)
		LinkMessages.JUMP_SHOT:
			var wanted: StringName = StringName(str(said.get("section", "")))
			_loop = wanted if said.get("loop", false) else &""
			_last_answers = _answers_in(said)
			jump(wanted, _last_answers)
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
			var named: String = str(said.get("shot", ""))
			var answer: Dictionary = camera(named, said)
			if answer.is_empty():
				# Going quiet leaves whoever asked waiting for an answer that
				# never comes, and a late one is then read as the next
				# command's. Say what was wrong instead.
				answer = {"shot": named, "error": "There's no shot called '%s' here." % named}
			_send(LinkMessages.CAMERA, answer)
		LinkMessages.PROP:
			_send(LinkMessages.PROP, prop(said))
		LinkMessages.MEASURE:
			_send(LinkMessages.MEASURE, measure(said))
		LinkMessages.SIGHTLINE:
			_send(LinkMessages.SIGHTLINE, sightline(said))
		LinkMessages.STORM:
			_send(LinkMessages.STORM, storm(said))
		LinkMessages.LOOK:
			_send(LinkMessages.LOOK, look(said))
		LinkMessages.BODIES:
			_send(LinkMessages.BODIES, bodies(said))


## Writes down how everybody on screen moves for the next while (see [BodyRecorder]).
func bodies(said: Dictionary) -> Dictionary:
	var path: String = str(said.get("path", ""))
	if not path.is_absolute_path():
		return {"error": "'path' is the folder to write in, in full."}
	var seconds: float = str(said.get("seconds", 5)).to_float()
	var recorder: BodyRecorder = BodyRecorder.new()
	add_child(recorder)
	var people: int = recorder.start(get_tree().current_scene, path, seconds)
	if people == 0:
		recorder.queue_free()
		return {"error": "There's nobody on screen to write down."}
	return {"people": people, "seconds": recorder.left, "path": path}


## Eases the island's night, rain and fog (see [IslandStorm]), or puts the
## beacon out; with nothing said, only answers where the dials are.
## [code]soaked[/code] drenches (1) or dries (0) everyone at once ([Soaking]).
func storm(said: Dictionary) -> Dictionary:
	# Anyone can be drenched or dried at once, storm or not.
	if said.has("soaked"):
		for node: Node in get_tree().get_nodes_in_group(Soaking.GROUP):
			(node as Soaking).soaked = str(said["soaked"]).to_float()
	var found: IslandStorm = get_tree().get_first_node_in_group(IslandStorm.GROUP) as IslandStorm
	if found == null and said.has("soaked") and said.size() == 1:
		return {"soaked": str(said["soaked"]).to_float()}
	if found == null:
		return {"error": "There's no island storm in this scene: it is on home waters."}
	var seconds: float = str(said.get("seconds", 0)).to_float()
	var beacon: String = str(said.get("beacon", ""))
	if beacon == "out":
		found.beacon_out(seconds if said.has("seconds") else -1.0)
	elif beacon == "lit":
		found.beacon_lit()
	for dial: StringName in IslandStorm.DIALS:
		if said.has(String(dial)):
			found.ease_dial(dial, str(said[String(dial)]).to_float(), seconds)
	return {"night": found.night, "rain": found.rain, "fog": found.fog,
			"easing": found.is_easing()}


## Looks through a camera of the director's own, wherever it's put (see
## [constant LinkMessages.LOOK]), until told [code]off[/code].
func look(said: Dictionary) -> Dictionary:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return {"error": "There's no scene to look at."}
	if said.get("off", false):
		if is_instance_valid(_eye):
			_eye.queue_free()
		if is_instance_valid(_eye_was):
			_eye_was.make_current()
		return {"off": true}
	var at: Vector3 = Vector3.ZERO
	var from: Vector3 = Vector3.ZERO
	if said.has("player"):
		var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
		if player == null:
			return {"error": "There's no player here to look at."}
		var height: float = str(said.get("height", 1.15)).to_float()
		var side: float = str(said.get("side", 0.0)).to_float()
		var facing: Vector3 = -player.global_basis.z
		at = player.global_position + Vector3.UP * height
		from = at + facing * str(said["player"]).to_float() \
				+ player.global_basis.x * side + Vector3.UP * 0.1
	elif said.has("from") and said.has("at"):
		from = _vector(said["from"], Vector3.ZERO)
		at = _vector(said["at"], Vector3.ZERO)
	else:
		return {"error": "'from' and 'at' as [x, y, z], or 'player' as metres in front."}
	if not is_instance_valid(_eye):
		_eye_was = get_viewport().get_camera_3d()
		_eye = Camera3D.new()
		_eye.name = "DirectorsEye"
		scene.add_child(_eye)
	_eye.fov = str(said.get("fov", 40)).to_float()
	_eye.global_position = from
	_eye.look_at(at)
	_eye.make_current()
	return {"from": _list(from), "at": _list(at), "fov": _eye.fov}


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
	# Whoever is already standing there is not what hides them: without this
	# the ground ray lands on their own head and the sight rays stop at their
	# own body, so a spot behind a wall can come back clear.
	var scene: Node = get_tree().current_scene
	var ignore: Node = null
	var leave_out: String = str(said.get("ignore", ""))
	if not leave_out.is_empty():
		ignore = SpatialMeasure.new().find(scene, leave_out)
		if ignore == null:
			return {"error": "There's nothing called '%s' here to leave out." % leave_out}
	var skip: Array[RID] = Sightline.bodies_under(ignore)
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var answer: Dictionary = {"from": [eye.x, eye.y, eye.z]}
	if said.has("around"):
		if not _is_place(said["around"]):
			return {"error": "'around' is the middle of the sweep as [x, y, z]."}
		var middle: Vector3 = _as_place(said["around"])
		var span: float = float(str(said.get("span", 4.0)).to_float())
		var step: float = float(str(said.get("step", 0.5)).to_float())
		var swept: Array[Dictionary] = Sightline.sweep(space, eye, middle, span, step, tall,
				skip)
		if swept.is_empty():
			return {"error": "There's no ground to stand on anywhere around there."}
		answer["spots"] = swept
		return answer
	if not said.has("at") or not _is_place(said["at"]):
		return {"error": "'at' is where someone stands as [x, y, z], or 'around' to sweep."}
	var spot: Vector3 = _as_place(said["at"])
	var found: Array[bool] = []
	var foot: Vector3 = Sightline.ground(space, spot, found, skip)
	if found.is_empty() or not found[0]:
		return {"error": "There's no ground under that spot to stand on."}
	var one: Dictionary = Sightline.look(space, eye, foot, tall, skip)
	# What a ray cannot feel. Named even when every height is clear: that is
	# exactly when it matters.
	var dressing: Array[String] = Sightline.dressing_across(scene, eye, foot, tall, ignore)
	if not dressing.is_empty():
		one["dressing"] = dressing
	answer["spots"] = [one]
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
func jump(section: StringName, answers: PackedInt32Array = PackedInt32Array()) -> void:
	_wanted.append(section)
	_answers.append(answers)
	if _wanted.size() > 1:
		# The jump under way goes on to it.
		return
	while not _wanted.is_empty():
		await _jump(_wanted[0], _answers[0])
		_wanted.pop_front()
		_answers.pop_front()


## Which reply a jump gives at each question on the way, from its message.
func _answers_in(said: Dictionary) -> PackedInt32Array:
	var answers: PackedInt32Array = PackedInt32Array()
	var given: Variant = said.get("choices", null)
	if given == null:
		return answers
	if given is Array:
		var list: Array = given
		for one: Variant in list:
			answers.append(int(str(one).to_float()))
	else:
		answers.append(int(str(given).to_float()))
	return answers


func _jump(section: StringName, answers: PackedInt32Array) -> void:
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
	var timeline: FilmTimeline = FilmTimeline.read(
			film, section, talk.flags_at_start(), answers)
	if not timeline.found:
		if timeline.stopped_at == &"":
			_refuse(section, "The film doesn't get to '%s'." % section)
		else:
			_refuse(section, ("The film stops at the question in '%s' on the way to '%s':"
					+ " say which answer to take, 0 to %d, as choices.")
					% [timeline.stopped_at, section, timeline.stopped_choices - 1])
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
	talk.rewind_to(section, answers)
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
	# The rewind gets there by skipping, which stops at a question it has no
	# answer for. Say so, rather than answering as though the jump had landed.
	for tick: int in LAND_TICKS:
		if not talk.is_skipping():
			break
		await get_tree().physics_frame
	if not talk.is_cutscene() or talk.section() != section:
		_refuse(section, ("The jump to '%s' did not land: the film is at '%s'. A question"
				+ " on the way needs its answer, as choices.")
				% [section, talk.section() if talk.is_cutscene() else &"play"])
		# The jump let the game run to get here, so a refusal has to hold it
		# again. Leaving it running would quietly undo the pause the author
		# set, and a short section can end before the check even looks.
		if was_held:
			_hold(true)
		return
	last_refusal = ""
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
	last_refusal = why
	_report(why)
	_send(LinkMessages.SHOT, {"section": String(section), "error": why})


func _report(text: String) -> void:
	if link != null:
		link.report(text)
