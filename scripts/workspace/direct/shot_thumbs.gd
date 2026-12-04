@tool
class_name ShotThumbs
extends RefCounted
## The pictures of shots, cached on disk: which file holds each one, and the
## out-of-date ones to throw away. They live under res://.godot/, so they are
## per project folder, never in git and safe to delete.
##
## A file is [code]<shot>-<look>.webp[/code]. The first part says which shot
## (its scene and node), the second how it looks (where it stands and how wide
## it sees), so moving a camera asks for a new picture and the old one goes.
## The scene's own contents aren't in the key: after moving a wall, refresh.

## Where the pictures are kept.
const FOLDER: String = "res://.godot/salt_ember/thumbs"
## A picture's size in pixels, the game's shape.
const SIZE: Vector2i = Vector2i(192, 108)
## The file type: lossless WebP, a little smaller than PNG at this size.
const ENDING: String = ".webp"
## How close two cameras must be to share a picture.
const STEP: float = 0.001


## The part of the file name that says which shot.
static func shot_id(scene_path: String, node_path: String) -> String:
	return ("%s|%s" % [scene_path, node_path]).md5_text().left(12)


## The part that says how it looks, rounded so float noise asks for no new
## picture.
static func look_id(pose: ShotPose) -> String:
	var numbers: PackedStringArray = PackedStringArray()
	var columns: Array[Vector3] = [pose.transform.basis.x, pose.transform.basis.y,
			pose.transform.basis.z, pose.transform.origin]
	for column: Vector3 in columns:
		for axis: int in 3:
			numbers.append(str(snappedf(column[axis], STEP)))
	numbers.append(str(snappedf(pose.fov, STEP)))
	return ",".join(numbers).md5_text().left(12)


## The name of the picture of a shot as it stands.
static func file_name(scene_path: String, node_path: String, pose: ShotPose) -> String:
	return "%s-%s%s" % [shot_id(scene_path, node_path), look_id(pose), ENDING]


## The files in [param names] showing the same shot as [param current] but not
## [param current]: out of date.
static func stale(names: PackedStringArray, current: String) -> PackedStringArray:
	var old: PackedStringArray = PackedStringArray()
	var prefix: String = current.get_slice("-", 0) + "-"
	for name: String in names:
		if name != current and name.begins_with(prefix):
			old.append(name)
	return old


## Saves [param picture] as [param name] in [param folder] and removes the
## shot's older pictures. Returns whether it saved.
static func store(picture: Image, name: String, folder: String = FOLDER) -> Error:
	var made: Error = DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		return made
	var saved: Error = picture.save_webp(folder.path_join(name))
	if saved != OK:
		return saved
	for old: String in stale(DirAccess.get_files_at(folder), name):
		DirAccess.remove_absolute(folder.path_join(old))
	return OK


## The picture called [param name] in [param folder], or null if there isn't one.
## Read with [Image], because res://.godot/ is not imported.
static func load_picture(name: String, folder: String = FOLDER) -> Image:
	var path: String = folder.path_join(name)
	if not FileAccess.file_exists(path):
		return null
	return Image.load_from_file(ProjectSettings.globalize_path(path))
