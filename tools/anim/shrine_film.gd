extends SceneTree
## Takes the recorded shots of the night at the old stone (data/art/night/shrine_pull.res and
## shrine_kneel.res) apart for tools/anim/shrine_clips.py, and puts what it makes back.
##
##     godot_console.exe --headless --path . -s res://tools/anim/shrine_film.gd -- read OUT.json POSES.json
##     godot_console.exe --headless --path . -s res://tools/anim/shrine_film.gd -- write IN.json
##     godot_console.exe --headless --path . -s res://tools/anim/shrine_film.gd -- grip FOLDER
##
## `grip` makes shrine_grip.res from the made_boy.json and made_girl.json that
## tools/anim/shrine_grip.py wrote into FOLDER.
##
## POSES.json is a twin's, from tools/anim/sample_poses.tscn: its rest pose is what is wanted.
## A shot is thirty frames a second. Each actor in it has the hips' place and turn, measured from
## the foot of the stone, and every other bone's turn in its parent.

const FILMS: Dictionary[String, String] = {
	"pull": "res://data/art/night/shrine_pull.res",
	"kneel": "res://data/art/night/shrine_kneel.res",
}
const GRIP: String = "res://data/art/night/shrine_grip.res"
const ACTORS: PackedStringArray = ["Hero", "Clem"]
const FPS: float = 30.0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args[0] == "grip":
		_grip(args[1])
	elif args[0] == "read":
		_read(args[1], args[2])
	else:
		_write(args[1])
	quit()


func _grip(folder: String) -> void:
	var library: AnimationLibrary = AnimationLibrary.new()
	for twin: String in ["boy", "girl"]:
		var made: Dictionary = JSON.parse_string(
				FileAccess.get_file_as_string("%s/made_%s.json" % [folder, twin]))
		for shot: String in made:
			var said: Dictionary = made[shot]
			var take: Animation = Animation.new()
			take.length = said["length"]
			var tracks: Dictionary = said["tracks"]
			for path: String in tracks:
				var track: int = take.add_track(Animation.TYPE_ROTATION_3D)
				take.track_set_path(track, NodePath(path))
				var keys: Array = tracks[path]
				for frame: int in keys.size():
					var key: Array = keys[frame]
					var w: float = key[0]
					var x: float = key[1]
					var y: float = key[2]
					var z: float = key[3]
					take.rotation_track_insert_key(track, minf(frame / FPS, take.length),
							Quaternion(x, y, z, w).normalized())
			library.add_animation("%s_%s" % [shot, twin], take)
			print("WROTE ", shot, "_", twin)
	ResourceSaver.save(library, GRIP, ResourceSaver.FLAG_COMPRESS)


func _read(to: String, poses: String) -> void:
	var twin: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(poses))
	var said: Dictionary = {"bones": twin["bones"], "shots": {}}
	for film: String in FILMS:
		var library: AnimationLibrary = load(FILMS[film])
		for called: StringName in library.get_animation_list():
			var take: Animation = library.get_animation(called)
			var shot: Dictionary = {"film": film, "length": take.length, "tracks": {}, "meta": {}}
			for word: StringName in take.get_meta_list():
				shot["meta"][word] = take.get_meta(word)
			for track: int in take.get_track_count():
				var kind: Animation.TrackType = take.track_get_type(track)
				var keys: Array = []
				for frame: int in roundi(take.length * FPS) + 1:
					var at: float = minf(frame / FPS, take.length)
					if kind == Animation.TYPE_ROTATION_3D:
						var turn: Quaternion = take.rotation_track_interpolate(track, at)
						keys.append([turn.w, turn.x, turn.y, turn.z])
					elif kind == Animation.TYPE_POSITION_3D:
						var spot: Vector3 = take.position_track_interpolate(track, at)
						keys.append([spot.x, spot.y, spot.z])
					else:
						keys.append([take.value_track_interpolate(track, at)])
				shot["tracks"]["%s|%d" % [take.track_get_path(track), kind]] = keys
			said["shots"][called] = shot
	var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	file.store_string(JSON.stringify(said))
	file.close()


func _write(from: String) -> void:
	var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from))
	for film: String in FILMS:
		var library: AnimationLibrary = load(FILMS[film])
		for called: String in made:
			var shot: Dictionary = made[called]
			if shot["film"] != film:
				continue
			if library.has_animation(called):
				library.remove_animation(called)
			library.add_animation(called, _take(shot))
			print("WROTE ", film, "/", called)
		ResourceSaver.save(library, FILMS[film], ResourceSaver.FLAG_COMPRESS)


func _take(shot: Dictionary) -> Animation:
	var take: Animation = Animation.new()
	take.length = shot["length"]
	var words: Dictionary = shot["meta"]
	for word: String in words:
		take.set_meta(word, StringName(str(words[word])) if words[word] is String else words[word])
	var tracks: Dictionary = shot["tracks"]
	for said: String in tracks:
		var kind: Animation.TrackType = said.get_slice("|", 1).to_int() as Animation.TrackType
		var track: int = take.add_track(kind)
		take.track_set_path(track, NodePath(said.get_slice("|", 0)))
		var keys: Array = tracks[said]
		for frame: int in keys.size():
			var key: Array = keys[frame]
			var at: float = minf(frame / FPS, take.length)
			# A key the same as those on both sides of it says nothing.
			if frame > 0 and frame < keys.size() - 1 and key == keys[frame - 1] and key == keys[frame + 1]:
				continue
			if frame > 0 and frame == keys.size() - 1 and key == keys[0] and take.track_get_key_count(track) == 1:
				continue
			if kind == Animation.TYPE_ROTATION_3D:
				var w: float = key[0]
				var x: float = key[1]
				var y: float = key[2]
				var z: float = key[3]
				take.rotation_track_insert_key(track, at, Quaternion(x, y, z, w).normalized())
			elif kind == Animation.TYPE_POSITION_3D:
				var a: float = key[0]
				var b: float = key[1]
				var c: float = key[2]
				take.position_track_insert_key(track, at, Vector3(a, b, c))
			else:
				var level: float = key[0]
				take.track_insert_key(track, at, level)
	return take
