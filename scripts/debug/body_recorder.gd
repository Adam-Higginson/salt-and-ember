class_name BodyRecorder
extends Node
## Writes down how everybody on screen really moves while the game runs (#1006): the bones as
## drawn, in the world, after the blends, grips and foot planting that no clip has in it.
## `tools/anim/motion.py played FOLDER` then says who glitched, when, and during which clip.
## [LivePreview] starts one when asked over the link ([constant LinkMessages.BODIES]). A
## folder for each person, in [MotionSampler]'s form, with the time of each frame and the
## clip playing.

## Never longer than this, in seconds: every bone of everybody is a lot of numbers.
const LONGEST: float = 60.0


## One person being written down.
class Track:
	var person: CharacterModel
	var numbers: PackedFloat32Array = PackedFloat32Array()
	var times: PackedFloat32Array = PackedFloat32Array()
	var playing: PackedStringArray = PackedStringArray()

	func _init(who: CharacterModel) -> void:
		person = who


var folder: String = ""
var left: float = 0.0

var _tracks: Array[Track] = []
var _now: float = 0.0


## Starts on everybody under [param root] who has a body on screen; how many there are.
func start(root: Node, into: String, seconds: float) -> int:
	folder = into
	left = clampf(seconds, 0.1, LONGEST)
	for found: Node in root.find_children("*", "Node3D", true, false):
		var person: CharacterModel = found as CharacterModel
		if person == null or person.skeleton == null or not person.is_visible_in_tree():
			continue
		var track: Track = Track.new(person)
		_tracks.append(track)
		person.skeleton.skeleton_updated.connect(_write.bind(track))
	return _tracks.size()


func _process(delta: float) -> void:
	_now += delta
	left -= delta
	if left <= 0.0:
		finish()


## Saves what was seen and goes.
func finish() -> void:
	for at: int in _tracks.size():
		_save(_tracks[at], at)
	_tracks.clear()
	queue_free()


func _write(track: Track) -> void:
	# Once a frame, however often the skeleton is brought up to date in it.
	if left <= 0.0 or (not track.times.is_empty() and track.times[-1] >= _now):
		return
	track.times.append(_now)
	track.playing.append(String(track.person.current_clip()))
	track.numbers.append_array(MotionSampler.pose_of(track.person.skeleton, true))


func _save(track: Track, at: int) -> void:
	if not is_instance_valid(track.person) or track.times.size() < 2:
		return
	var called: String = "%02d_%s" % [at, String(track.person.owner.name if track.person.owner != null
			else track.person.name).validate_filename()]
	var into: String = folder.path_join(called)
	DirAccess.make_dir_recursive_absolute(into)
	var words: FileAccess = FileAccess.open(into.path_join("motion.json"), FileAccess.WRITE)
	var data: FileAccess = FileAccess.open(into.path_join("motion.bin"), FileAccess.WRITE)
	if words == null or data == null:
		push_warning("BodyRecorder: can't write in %s" % into)
		return
	words.store_string(JSON.stringify({"fps": MotionSampler.FPS, "times": track.times,
			"playing": track.playing, "who": str(track.person.get_path()),
			"bones": MotionSampler.bones_of(track.person.skeleton),
			"clips": [{"clip": called, "found": true, "frames": track.times.size(), "start": 0,
					"loops": false}]}))
	data.store_buffer(track.numbers.to_byte_array())
