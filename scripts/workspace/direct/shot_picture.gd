@tool
class_name ShotPicture
extends Node
## Takes a picture of a shot: an offscreen view of an existing 3D world, looking
## from a [ShotPose]. Add it to the tree outside the edited scene (the editor's
## base control, say), so it is never saved into it, then await [method take].
## One at a time: a second call while one is being drawn would change it.

## The layers a picture sees: the game's 20, not the editor's own layers for
## gizmos and the grid.
const GAME_LAYERS: int = (1 << 20) - 1

## Frames to draw the view before reading it back.
var frames_to_wait: int = 1
## The layers it sees (see [constant GAME_LAYERS]).
var layers: int = GAME_LAYERS
## How long reading the last picture back from the graphics card took, in
## microseconds: the part that stalls the editor.
var last_readback_usec: int = 0

var _viewport: SubViewport
var _camera: Camera3D


func _init(size: Vector2i = ShotThumbs.SIZE) -> void:
	_viewport = SubViewport.new()
	_viewport.name = "ShotView"
	_viewport.size = size
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_viewport.add_child(_camera)


## The offscreen view's own RID, for measuring how long it takes to draw.
func view_rid() -> RID:
	return _viewport.get_viewport_rid()


## The picture of [param pose] in [param world], once it has been drawn. Null
## when running headless, where nothing is drawn.
func take(world: World3D, pose: ShotPose) -> Image:
	_viewport.world_3d = world
	pose.apply_to(_camera)
	_camera.cull_mask = layers
	_camera.make_current()
	# Drawn again every frame waited for: UPDATE_ONCE would draw only the first.
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for frame: int in maxi(frames_to_wait, 1):
		await RenderingServer.frame_post_draw
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if DisplayServer.get_name() == "headless":
		return null
	var started: int = Time.get_ticks_usec()
	var picture: Image = _viewport.get_texture().get_image()
	last_readback_usec = Time.get_ticks_usec() - started
	return picture
