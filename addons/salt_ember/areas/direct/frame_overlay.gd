@tool
class_name SeFrameOverlay
extends Control
## The game's 16:9 frame drawn over the 3D view: what's outside it is dimmed,
## with an ember edge, and a line says what you're looking through. It can also
## show a shot's own picture in the frame, for a view that can't hold it:
## Godot's Preview cuts the sides off a view narrower than the game's screen.
## Clicks go through to the view.

## The view being watched (see [method show_shot]) was moved.
signal view_moved

## How dark the part the game won't show is.
const OUTSIDE: Color = Color(0.0, 0.0, 0.0, 0.45)
## And around a shot's picture, where the view behind would only confuse.
const AROUND_PICTURE: Color = Color(0.05, 0.055, 0.065, 0.93)
## How much narrower than the game's shape a view is before it crops a shot.
const SLACK: float = 0.01
## Room kept clear at the top of the view for Godot's own buttons, design pixels.
const BUTTONS: int = 112

var _badge: String = ""
var _hint: String = ""
var _frame: bool = true
## The shot to show in the frame, or null.
var _shot: Node3D = null
var _only_if_cropped: bool = false
## Your view's camera and where it was, if moving it takes the picture away.
var _watched: Camera3D = null
var _from: Transform3D = Transform3D.IDENTITY
## The pose last drawn.
var _drawn: ShotPose = null

var _viewport: SubViewport
var _camera: Camera3D
var _picture: TextureRect
var _words: Control


func _init() -> void:
	name = "SaltEmberGameFrame"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.cull_mask = ShotPicture.GAME_LAYERS
	_viewport.add_child(_camera)
	_picture = TextureRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.texture = _viewport.get_texture()
	_picture.visible = false
	add_child(_picture)
	# The words go over the picture, so they're a child after it.
	_words = Control.new()
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.draw.connect(_draw_words)
	add_child(_words)
	resized.connect(_lay_out)
	set_process(false)


## [param badge] is said above the frame and [param hint] below it ("" for
## neither). Leave out [param draw_frame] while Godot's own Preview draws one.
func say(badge: String, hint: String, draw_frame: bool) -> void:
	_badge = badge
	_hint = hint
	_frame = draw_frame
	queue_redraw()
	_words.queue_redraw()


## Shows what [param shot] sees in the frame, following it as it moves. With
## [param only_if_cropped], only while the view is too narrow to hold it. Moving
## [param until_moved] (your view's camera) takes the picture away.
func show_shot(shot: Node3D, only_if_cropped: bool = false, until_moved: Camera3D = null) -> void:
	_shot = shot
	_only_if_cropped = only_if_cropped
	_watched = until_moved
	if _watched != null:
		_from = _watched.global_transform
	_drawn = null
	set_process(true)
	_lay_out()


func clear_shot() -> void:
	_shot = null
	_watched = null
	set_process(false)
	_lay_out()


func badge() -> String:
	return _badge


func draws_frame() -> bool:
	return _frame or showing_shot()


## Whether a shot's picture is in the frame.
func showing_shot() -> bool:
	return _picture.visible


func _process(_delta: float) -> void:
	if not is_instance_valid(_shot):
		clear_shot()
		return
	if _watched != null and is_instance_valid(_watched) \
			and not _watched.global_transform.is_equal_approx(_from):
		clear_shot()
		view_moved.emit()
		return
	_render()


func _draw() -> void:
	var frame: Rect2 = GameFrame.rect_in(size)
	if not frame.has_area() or not draws_frame():
		return
	var shade: Color = AROUND_PICTURE if showing_shot() else OUTSIDE
	draw_rect(Rect2(0, 0, size.x, frame.position.y), shade)
	draw_rect(Rect2(0, frame.end.y, size.x, size.y - frame.end.y), shade)
	draw_rect(Rect2(0, frame.position.y, frame.position.x, frame.size.y), shade)
	draw_rect(Rect2(frame.end.x, frame.position.y, size.x - frame.end.x, frame.size.y), shade)
	draw_rect(frame.grow(SeStyle.px(1)), SeStyle.EMBER, false, SeStyle.px(2))


# Places the picture in the frame, and shows it if there is a shot to show.
func _lay_out() -> void:
	var frame: Rect2 = GameFrame.rect_in(size)
	var cropped: bool = size.y > 0.0 and size.x / size.y < GameFrame.ASPECT - SLACK
	_picture.visible = _shot != null and frame.has_area() and (cropped or not _only_if_cropped)
	_picture.position = frame.position
	_picture.size = frame.size
	if _picture.visible:
		_viewport.size = Vector2i(frame.size).maxi(2)
		_drawn = null
		_render()
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	queue_redraw()
	_words.queue_redraw()


# Draws the picture again if the shot has moved since the last time.
func _render() -> void:
	if not _picture.visible or not is_instance_valid(_shot) or not _shot.is_inside_tree() \
			or not _camera.is_inside_tree():
		return
	var pose: ShotPose = ShotPose.of(_shot)
	if pose == null or (_drawn != null and _drawn.transform.is_equal_approx(pose.transform)
			and is_equal_approx(_drawn.fov, pose.fov)):
		return
	_drawn = pose
	_viewport.world_3d = _shot.get_world_3d()
	pose.apply_to(_camera)
	_camera.make_current()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_picture.queue_redraw()


# The badge above the frame and the hint below it, inside it where there's no
# room outside.
func _draw_words() -> void:
	var frame: Rect2 = GameFrame.rect_in(size)
	if not frame.has_area():
		return
	var tall: float = get_theme_default_font().get_height(get_theme_default_font_size()) \
			+ SeStyle.px(6)
	var above: float = frame.position.y - tall - SeStyle.px(SeStyle.SPACE_S)
	_label(_badge, frame, above if above >= SeStyle.px(BUTTONS) \
			else frame.position.y + SeStyle.px(40))
	var below: float = frame.end.y + SeStyle.px(SeStyle.SPACE_S)
	_label(_hint, frame, below if below + tall <= size.y else frame.end.y - SeStyle.px(36))


# [param text] in a dark pill, centred across [param frame] at height [param y].
func _label(text: String, frame: Rect2, y: float) -> void:
	if text.is_empty():
		return
	var font: Font = get_theme_default_font()
	var font_size: int = get_theme_default_font_size()
	var wide: float = minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
			frame.size.x - SeStyle.px(SeStyle.SPACE_L) * 2.0)
	var box: Rect2 = Rect2(frame.position.x + (frame.size.x - wide) / 2.0
			- SeStyle.px(SeStyle.SPACE_S), y, wide + SeStyle.px(SeStyle.SPACE_S) * 2.0,
			font.get_height(font_size) + SeStyle.px(6))
	_words.draw_rect(box, Color(0.08, 0.09, 0.11, 0.82))
	_words.draw_string(font, Vector2(box.position.x + SeStyle.px(SeStyle.SPACE_S),
			box.position.y + SeStyle.px(3) + font.get_ascent(font_size)), text,
			HORIZONTAL_ALIGNMENT_LEFT, wide, font_size, SeStyle.EMBER_TEXT)
