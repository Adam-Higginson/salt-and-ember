@tool
class_name WorldAssetPicture
extends Node
## Pictures of props and models for the World area's library. Godot's own
## previewer draws materials, but has a picture of a scene or a model only
## once it has been saved in this editor, so these are drawn here: in a small
## world of their own, one a frame at most, and kept on disk under
## res://.godot/ (never in git, safe to delete).

const FOLDER: String = "res://.godot/salt_ember/asset_thumbs"
## A picture's width and height in pixels.
const SIZE: int = 128
## Where the camera looks from: in front, a little to one side and above.
const FROM: Vector3 = Vector3(0.6, 0.55, 1.0)
## Room left round the thing.
const MARGIN: float = 1.1
## Frames drawn before reading the picture back: the first only loads it.
const FRAMES: int = 2

## Returns whether pictures may be drawn now. Not set means always.
var allowed: Callable
var folder: String = FOLDER

var _waiting: Array[Dictionary] = []
var _working: bool = false
var _viewport: SubViewport
var _camera: Camera3D
var _stage: Node3D


func _init() -> void:
	name = "AssetPictures"
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(SIZE, SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_viewport.add_child(_camera)
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.rotation = Vector3(-0.8, 0.5, 0.0)
	_viewport.add_child(key)
	var air: WorldEnvironment = WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	_viewport.add_child(air)
	_stage = Node3D.new()
	_viewport.add_child(_stage)


## Hands [param done] the picture of the scene at [param path]: at once if one
## is kept, otherwise when its turn comes. Nothing arrives for a scene with
## nothing to see. [param prepare] is given the instance before it is drawn;
## [param key] then tells that picture from the plain one.
func request(path: String, done: Callable, key: String = "",
		prepare: Callable = Callable()) -> void:
	var file: String = file_for(path, key)
	var kept: Texture2D = _kept(file)
	if kept != null:
		done.call(kept)
		return
	_waiting.append({"path": path, "done": done, "file": file, "prepare": prepare})
	resume()


## How many pictures are still to be drawn.
func waiting() -> int:
	return _waiting.size()


## Carries on with the pictures asked for, if they may be drawn now.
func resume() -> void:
	if _working or _waiting.is_empty() or not _may_draw():
		return
	_working = true
	_work()


## Where the camera stands to see all of [param box].
static func camera_for(box: AABB) -> Transform3D:
	var centre: Vector3 = box.get_center()
	var eye: Vector3 = centre + FROM.normalized() * (box.size.length() * 2.0 + 1.0)
	return Transform3D(Basis.looking_at(centre - eye), eye)


## How tall a view from [param camera] has to be to hold [param box].
static func view_size(box: AABB, camera: Transform3D) -> float:
	var inverse: Transform3D = camera.affine_inverse()
	var half: float = 0.0
	for corner: int in 8:
		var seen: Vector3 = inverse * box.get_endpoint(corner)
		half = maxf(half, maxf(absf(seen.x), absf(seen.y)))
	return maxf(half * 2.0 * MARGIN, 0.05)


## The box round everything solid to be seen under [param root]; empty if
## there is nothing.
static func bounds_of(root: Node) -> AABB:
	var found: AABB = AABB()
	var any: bool = false
	var waiting_nodes: Array[Node] = [root]
	var at: int = 0
	while at < waiting_nodes.size():
		var node: Node = waiting_nodes[at]
		at += 1
		var spatial: Node3D = node as Node3D
		if spatial != null and not spatial.visible:
			continue
		waiting_nodes.append_array(node.get_children())
		# Particles claim far more room than they draw in.
		if not node is MeshInstance3D and not node is CSGShape3D and not node is Sprite3D:
			continue
		var shape: VisualInstance3D = node
		var box: AABB = WorldPlacement.global_of(shape) * shape.get_aabb()
		found = found.merge(box) if any else box
		any = true
	return found


## The file the picture of [param path] is kept in: a changed file gets a new
## one.
func file_for(path: String, key: String = "") -> String:
	return folder.path_join("%s-%d.webp" % [
		(path + key).md5_text().left(12), FileAccess.get_modified_time(path)])


func _may_draw() -> bool:
	# Nothing is drawn headless.
	return (is_inside_tree() and DisplayServer.get_name() != "headless"
			and (not allowed.is_valid() or allowed.call() == true))


func _kept(file: String) -> Texture2D:
	if not FileAccess.file_exists(file):
		return null
	var picture: Image = Image.new()
	if picture.load_webp_from_buffer(FileAccess.get_file_as_bytes(file)) != OK:
		return null
	return ImageTexture.create_from_image(picture)


func _work() -> void:
	while not _waiting.is_empty() and _may_draw():
		var job: Dictionary = _waiting.pop_front()
		var path: String = job["path"]
		var done: Callable = job["done"]
		var file: String = job["file"]
		var prepare: Callable = job["prepare"]
		var picture: Image = await _draw_picture(path, prepare)
		if picture != null:
			DirAccess.make_dir_recursive_absolute(folder)
			picture.save_webp(file)
			if done.is_valid():
				done.call(ImageTexture.create_from_image(picture))
		if not is_inside_tree():
			break
		# One a frame, so the editor stays free.
		await get_tree().process_frame
	_working = false


func _draw_picture(path: String, prepare: Callable) -> Image:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var thing: Node = scene.instantiate()
	if prepare.is_valid():
		prepare.call(thing)
	_stage.add_child(thing)
	var box: AABB = bounds_of(thing)
	var picture: Image = null
	if box.size != Vector3.ZERO:
		var view: Transform3D = camera_for(box)
		_camera.transform = view
		_camera.size = view_size(box, view)
		_camera.far = box.size.length() * 4.0 + 10.0
		_camera.make_current()
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for frame: int in FRAMES:
			await RenderingServer.frame_post_draw
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		picture = _viewport.get_texture().get_image()
	_stage.remove_child(thing)
	thing.queue_free()
	return picture
