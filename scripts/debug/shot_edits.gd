class_name ShotEdits
extends RefCounted
## Camera changes tried on a film's shots while the game runs (#602). Nothing
## is written to any file.
##
## Where a clip moves what is changed, the whole of its path is shifted by as
## much, so the camera goes on moving and is where it was asked to be. What has
## been changed is remembered, so that it can be said and taken back: the
## running game then shows a view that is in no file, and says so.

## What else a clip can key that would put a change to each property straight
## back.
const ALSO_MOVED_BY: Dictionary[String, Array] = {
	"position": ["transform", "global_position", "global_transform"],
	"rotation_degrees": ["rotation", "quaternion", "basis", "transform", "global_rotation",
			"global_rotation_degrees", "global_basis", "global_transform"],
	"fov": [],
}

# Each shot changed, by its name, and by how much each property of it is.
var _shots: Dictionary[String, Node3D] = {}
var _by: Dictionary[String, Dictionary] = {}


## Sets [param property] of [param shot], called [param shot_name], to
## [param wanted] (its [code]position[/code], [code]rotation_degrees[/code] or
## [code]fov[/code]), shifting whatever of [param players]' clips moves it.
## Returns why it couldn't, or nothing.
func change(shot_name: String, shot: Node3D, property: String, wanted: Variant,
		players: Array[AnimationPlayer]) -> String:
	var unmovable: String = _unmovable(shot, property, players)
	if not unmovable.is_empty():
		return unmovable
	var by: Variant = wanted - shot.get(property)
	_shift(shot, property, by, players)
	shot.set(property, wanted)
	if not _shots.has(shot_name):
		_shots[shot_name] = shot
		_by[shot_name] = {}
		# A scene that goes takes its changes with it, but its clips are kept
		# and would be played by the next one.
		var leaving: Callable = _take_back.bind(shot_name, players, false)
		if not shot.tree_exiting.is_connected(leaving):
			shot.tree_exiting.connect(leaving, CONNECT_ONE_SHOT)
	var so_far: Dictionary = _by[shot_name]
	so_far[property] = so_far[property] + by if so_far.has(property) else by
	return ""


## Takes back every change to the shot called [param shot_name], or to every
## shot if it names none.
func reset(shot_name: String, players: Array[AnimationPlayer]) -> void:
	for changed_name: String in _shots.keys():
		if shot_name.is_empty() or changed_name == shot_name:
			_take_back(changed_name, players, true)


## Forgets every change without taking it back: for when the scene and its
## clips are read afresh from their files.
func forget() -> void:
	_shots.clear()
	_by.clear()


## The names of the shots changed from their files.
func changed() -> PackedStringArray:
	return PackedStringArray(_shots.keys())


## By how much each property of the shot called [param shot_name] is changed,
## with vectors as lists, ready to be sent.
func changes(shot_name: String) -> Dictionary:
	var found: Dictionary = {}
	var so_far: Dictionary = _by.get(shot_name, {})
	for property: String in so_far:
		var by: Variant = so_far[property]
		if by is Vector3:
			var vector: Vector3 = by
			found[property] = [vector.x, vector.y, vector.z]
		else:
			found[property] = by
	return found


## What saving the changes to the shot called [param shot_name] would have to
## rewrite, or nothing if it has none or its scene was made in code: the scene
## file that has it, its path there, which properties a clip moves, and each
## track shifted as [code][clip, track, keyed, keys as they are now][/code].
func source(shot_name: String, players: Array[AnimationPlayer]) -> Dictionary:
	if not _shots.has(shot_name):
		return {}
	var shot: Node3D = _shots[shot_name]
	var scene: Node = shot.owner
	if scene == null or scene.scene_file_path.is_empty():
		return {}
	var tracks: Array = []
	var keyed_by_clips: Array = []
	for found: Array in _tracks(shot, players):
		var clip: Animation = found[0]
		var track: int = found[1]
		var keyed: String = found[2]
		var property: String = "rotation_degrees" if keyed == "rotation" else keyed
		if not _by[shot_name].has(property):
			continue
		var keys: Array = []
		for key: int in clip.track_get_key_count(track):
			keys.append(clip.track_get_key_value(track, key))
		tracks.append([clip.resource_path, track, keyed, keys, str(clip.track_get_path(track))])
		keyed_by_clips.append(property)
	return {"file": scene.scene_file_path, "node": str(scene.get_path_to(shot)),
			"keyed": keyed_by_clips, "tracks": tracks}


## Stops counting the changes to the shot called [param shot_name]: its files
## hold them now.
func keep(shot_name: String) -> void:
	_shots.erase(shot_name)
	_by.erase(shot_name)


func _take_back(shot_name: String, players: Array[AnimationPlayer], move_node: bool) -> void:
	if not _shots.has(shot_name):
		return
	var shot: Node3D = _shots[shot_name]
	var so_far: Dictionary = _by[shot_name]
	var still: Array[AnimationPlayer] = []
	for player: Variant in players:
		if is_instance_valid(player):
			still.append(player)
	for property: String in so_far:
		_shift(shot, property, -so_far[property], still)
		if move_node:
			shot.set(property, shot.get(property) - so_far[property])
	_shots.erase(shot_name)
	_by.erase(shot_name)


# Each track that keys something of the shot, as [clip, track, what it keys],
# each clip once however many players have it.
func _tracks(shot: Node3D, players: Array[AnimationPlayer]) -> Array[Array]:
	var found: Array[Array] = []
	var seen: Array[Animation] = []
	for player: AnimationPlayer in players:
		var base: Node = player.get_node_or_null(player.root_node)
		if base == null:
			continue
		for clip_name: StringName in player.get_animation_list():
			var clip: Animation = player.get_animation(clip_name)
			if seen.has(clip):
				continue
			seen.append(clip)
			for track: int in clip.get_track_count():
				var path: NodePath = clip.track_get_path(track)
				if base.get_node_or_null(NodePath(path.get_concatenated_names())) != shot:
					continue
				var keyed: String = path.get_concatenated_subnames()
				# A 3D track names the node alone.
				match clip.track_get_type(track):
					Animation.TYPE_POSITION_3D:
						keyed = "position"
					Animation.TYPE_ROTATION_3D:
						keyed = "quaternion"
				found.append([clip, track, keyed])
	return found


# A clip that keys the property some way this can't shift would put the change
# straight back.
func _unmovable(shot: Node3D, property: String, players: Array[AnimationPlayer]) -> String:
	for found: Array in _tracks(shot, players):
		var clip: Animation = found[0]
		var track: int = found[1]
		var keyed: String = found[2]
		var named: String = keyed.get_slice(":", 0)
		if named != property and not ALSO_MOVED_BY[property].has(named):
			continue
		var whole: bool = keyed == property \
				or keyed == "rotation" and property == "rotation_degrees"
		var type: Animation.TrackType = clip.track_get_type(track)
		if not whole or type != Animation.TYPE_VALUE and type != Animation.TYPE_POSITION_3D:
			return "A clip keys '%s' of this shot in a way that can't be shifted." % keyed
	return ""


func _shift(shot: Node3D, property: String, by: Variant,
		players: Array[AnimationPlayer]) -> void:
	for found: Array in _tracks(shot, players):
		var clip: Animation = found[0]
		var track: int = found[1]
		var keyed: String = found[2]
		var amount: Variant = by
		if keyed == "rotation" and property == "rotation_degrees":
			amount = by * (PI / 180.0)
		elif keyed != property:
			continue
		for key: int in clip.track_get_key_count(track):
			clip.track_set_key_value(track, key, clip.track_get_key_value(track, key) + amount)
