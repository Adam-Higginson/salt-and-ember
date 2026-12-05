@tool
class_name SeShotPictures
extends Node
## The pictures of shots in a list: one kept on disk is read at once, and a new
## or moved shot's is taken, one a frame, while [member wanted] says the list
## is on screen (see [ShotPicture] and [ShotThumbs]).

## The picture called [param name] is ready.
signal taken(name: String, picture: Texture2D)

## Whether pictures may be taken now. Not set means always.
var wanted: Callable
## Where they're kept.
var folder: String = ShotThumbs.FOLDER

var _camera: ShotPicture
var _pictures: Dictionary[String, Texture2D] = {}
# What waits to be taken, by name: the shot node.
var _waiting: Dictionary[String, Node3D] = {}
var _busy: bool = false


func _init() -> void:
	_camera = ShotPicture.new()
	add_child(_camera)


## The name of [param shot]'s picture as it stands.
static func name_of(location: String, shot_path: String, shot: Node3D) -> String:
	return ShotThumbs.file_name(location, shot_path, ShotPose.of(shot))


## The picture called [param name] (see [method name_of]) if there is one.
## Otherwise null, and [param shot]'s will be taken: [signal taken] follows.
func picture(name: String, shot: Node3D) -> Texture2D:
	if _pictures.has(name):
		return _pictures[name]
	var kept: Image = ShotThumbs.load_picture(name, folder)
	if kept != null:
		_pictures[name] = ImageTexture.create_from_image(kept)
		return _pictures[name]
	_waiting[name] = shot
	take_waiting()
	return null


## Takes the picture called [param name] again, though one is kept: the scene
## around the shot may have changed.
func retake(name: String, shot: Node3D) -> void:
	_pictures.erase(name)
	_waiting[name] = shot
	take_waiting()


## How many still wait to be taken.
func waiting() -> int:
	return _waiting.size()


## Takes what is waiting, one a frame, while it's wanted. Safe to call again.
func take_waiting() -> void:
	if _busy or _waiting.is_empty() or not is_inside_tree():
		return
	_busy = true
	await get_tree().process_frame
	while not _waiting.is_empty() and is_inside_tree() \
			and (not wanted.is_valid() or wanted.call() == true):
		var name: String = _waiting.keys()[0]
		var held: Variant = _waiting[name]
		_waiting.erase(name)
		# The shot may have been deleted, or its location closed, while waiting.
		if not is_instance_valid(held):
			continue
		var shot: Node3D = held
		if not shot.is_inside_tree():
			continue
		var started: int = SePerf.start()
		var image: Image = await _camera.take(shot.get_world_3d(), ShotPose.of(shot))
		if image != null:
			ShotThumbs.store(image, name, folder)
			_pictures[name] = ImageTexture.create_from_image(image)
			taken.emit(name, _pictures[name])
		SePerf.report("shot picture", started)
	_busy = false
