class_name SpeechBubble3D
extends Node3D
## A speech bubble with a place in the world: it floats beside a speaker's
## head, always turned to face the camera. Walk away and it gets smaller,
## though more gently than other things do, so it can still be read across a
## room. Up close it stops growing, so it never fills the screen. It's drawn
## over whatever is near it, so a low beam never cuts it in half.
##
## The bubble itself is a [SpeechBubble] drawn into a small off-screen
## picture (a [SubViewport]), which is shown on a flat panel in the world.

## How big one of the bubble's pixels is in the world, in metres.
const PIXEL_SIZE: float = 0.017
## The picture is drawn this many times finer than the bubble's pixels, so
## it stays crisp when you're near.
const DETAIL: int = 4
## Nearer than this, in metres, the bubble stops getting bigger on screen.
const NEAR: float = 3.0
## The lens you play through, in degrees up and down. A closer one magnifies
## everything, so words in the world shrink to keep their size on screen.
const ORDINARY_FOV: float = 75.0
## It starts to fade at the first distance, in metres, and is gone by the second.
const FADE_START: float = 9.0
const FADE_END: float = 13.0
## The room kept between a bubble and the edges of the screen, as a share of
## half its height. There's more at the top, where the objective is.
const EDGE: float = 0.04
const TOP_EDGE: float = 0.17
## A speaker's head can be this far above the top of the screen, as a share of
## half its height, and still have their bubble brought into view: up close you
## see the rest of them.
const OVERHEAD: float = 0.7
## What a bubble never covers: anything in this group with a `covered() -> Rect2`
## in canvas units (the objective at the side of the screen).
const KEEP_CLEAR: StringName = &"keeps_bubbles_clear"

## Bubbles are placed after anything with a lower process priority, such as
## the camera rig (0), so they line up with where the camera is this frame.
const PROCESS_PRIORITY: int = 100

## Seconds to fade in and out.
@export var fade_seconds: float = 0.25

## How visible the bubble is, 0 to 1, before distance fades it.
var shown: float = 0.0
## How much of the bubble can be seen past walls, 0 to 1: a [Speaker] lowers
## it when a wall is between you and whoever's speaking.
var sight: float = 1.0
## How many times further off than usual it can still be read: a shout.
var reach: float = 1.0

## The words showing, or the last ones shown.
var text: String:
	get:
		return _face.text

var _anchor: Node3D = null
var _face: SpeechBubble = SpeechBubble.new()
var _viewport: SubViewport = SubViewport.new()
var _panel: MeshInstance3D = MeshInstance3D.new()
var _material: StandardMaterial3D = StandardMaterial3D.new()
var _tween: Tween = null


func _init() -> void:
	top_level = true
	# Placed afresh every frame, so it mustn't be smoothed between physics
	# ticks as well: that drags it behind and makes it shake.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = PROCESS_PRIORITY
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.size_2d_override_stretch = true
	# Drawn only while it shows (#669): an island of quiet speakers each
	# redrawing an empty picture every frame adds up.
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.add_child(_face)
	add_child(_viewport)
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.disable_fog = true
	_material.no_depth_test = true
	_material.albedo_color = Color(1, 1, 1, 0)
	_material.render_priority = 2
	_panel.mesh = QuadMesh.new()
	_panel.material_override = _material
	_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_panel.visible = false
	add_child(_panel)


func _ready() -> void:
	_material.albedo_texture = _viewport.get_texture()


func _process(_delta: float) -> void:
	var showing: bool = shown > 0.0
	if showing != _panel.visible:
		_panel.visible = showing
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if showing \
				else SubViewport.UPDATE_DISABLED
	# [method say] puts it in its place before it shows.
	if showing:
		_follow()


## Shows [param words] beside [param anchor] (a marker at a speaker's head)
## in [param style], fading in.
func say(words: String, anchor: Node3D,
		style: SpeechBubble.Style = SpeechBubble.Style.SPEECH) -> void:
	_anchor = anchor
	_face.show_words(words, style)
	refit()
	_follow()
	_fade_to(1.0)


## Swaps the bubble's face for another kind of bubble: a [CookBubble] over
## a pan. Before it's shown.
func use_face(new_face: SpeechBubble) -> void:
	_viewport.remove_child(_face)
	_face.queue_free()
	_face = new_face
	_viewport.add_child(_face)


## The bubble's face, to change what it shows (then [method refit]).
func face() -> SpeechBubble:
	return _face


## Keeps it out of still water, like the arrow over a foe: words have no reflection.
func leave_no_reflection() -> void:
	_panel.layers = 1 << (LockArrow.LAYER - 1)


## Shows the face as it is now beside [param anchor], fading in.
func show_beside(anchor: Node3D) -> void:
	_anchor = anchor
	refit()
	_follow()
	_fade_to(1.0)


## Resizes the picture to the face, after the face has changed size.
func refit() -> void:
	_viewport.size_2d_override = Vector2i(_face.size)
	_viewport.size = Vector2i(_face.size) * DETAIL


## Whether its picture is being drawn: only while it shows.
func is_drawing() -> bool:
	return _viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS


## Fades the bubble away.
func hush(at_once: bool = false) -> void:
	_fade_to(0.0)
	if at_once:
		# The picture has cut away from whoever was talking.
		_tween.kill()
		shown = 0.0


## How much bigger or smaller than its true size the bubble is drawn when the
## camera is [param distance] metres away. Nearer than [constant NEAR] it
## shrinks in step with the distance, so it looks the same size on screen.
## Further away it grows a little, so it shrinks on screen only half as fast
## as everything else.
static func scale_at(distance: float) -> float:
	var ratio: float = maxf(distance, 0.0) / NEAR
	return ratio if ratio < 1.0 else sqrt(ratio)


## How much smaller than usual to make words that sit in the world, seen
## through a lens [param degrees] up and down: 1 through [constant ORDINARY_FOV]
## or a wider one, less the closer the lens is.
static func lens_scale(degrees: float) -> float:
	return minf(1.0, tan(deg_to_rad(degrees) / 2.0) / tan(deg_to_rad(ORDINARY_FOV) / 2.0))


## [method lens_scale] of [param camera], on a screen shaped like [param screen].
static func scale_through(camera: Camera3D, screen: Vector2) -> float:
	if camera == null or camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 1.0
	return lens_scale(CameraRig.vertical_fov(camera, screen.x / screen.y))


## How much distance fades the bubble at [param distance] metres, 1 to 0.
static func fade_at(distance: float) -> float:
	return 1.0 - smoothstep(FADE_START, FADE_END, distance)


## How far to slide a bubble so all of it is on screen. It's [param extent]
## big, and its middle is [param offset] from the speaker's head, which is at
## [param tip] from the middle of a view [param half] wide and tall each way.
## Once the speaker leaves the view the bubble goes with them, at the same
## distance: it never sticks to the edge.
static func nudge(tip: Vector2, offset: Vector2, extent: Vector2, half: Vector2) -> Vector2:
	var seen: Vector2 = Vector2(clampf(tip.x, -half.x, half.x),
			clampf(tip.y, -half.y, half.y * (1.0 + OVERHEAD)))
	var middle: Vector2 = seen + offset
	var least: Vector2 = -half + extent / 2.0 + Vector2.ONE * half.y * EDGE
	var most: Vector2 = half - extent / 2.0 - Vector2(EDGE, TOP_EDGE) * half.y
	if least.x > most.x or least.y > most.y:
		return Vector2.ZERO
	return middle.clamp(least, most) - middle


## How far to slide a bubble off [param keep], after [method nudge]. It is
## [param extent] big with its middle at [param middle], in a view [param half]
## wide and tall each way; [param keep] is in the same units, its position the
## lower left corner. It goes whichever way is shortest and stays on screen.
static func keep_clear_of(middle: Vector2, extent: Vector2, keep: Rect2,
		half: Vector2) -> Vector2:
	var mine: Rect2 = Rect2(middle - extent / 2.0, extent)
	if not mine.intersects(keep):
		return Vector2.ZERO
	var best: Vector2 = Vector2.ZERO
	for way: Vector2 in [Vector2(keep.position.x - mine.end.x, 0.0),
			Vector2(keep.end.x - mine.position.x, 0.0),
			Vector2(0.0, keep.position.y - mine.end.y),
			Vector2(0.0, keep.end.y - mine.position.y)]:
		var there: Rect2 = Rect2(mine.position + way, extent)
		if there.position.x < -half.x or there.end.x > half.x \
				or there.position.y < -half.y or there.end.y > half.y:
			continue
		if best == Vector2.ZERO or way.length() < best.length():
			best = way
	return best


# Sits beside the anchor, where it's drawn this frame, turned to the camera,
# with the tail's tip at the anchor.
func _follow() -> void:
	if not is_instance_valid(_anchor) or not is_inside_tree():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var tip: Vector3 = _anchor.get_global_transform_interpolated().origin
	# After a cutscene moves a hidden actor, Godot can still return the
	# marker's pre-cut transform. Keep interpolation for ordinary movement.
	if tip.distance_squared_to(_anchor.global_position) > 1.0:
		tip = _anchor.global_position
	var distance: float = camera.global_position.distance_to(tip)
	var unit: float = PIXEL_SIZE * scale_at(distance) \
			* scale_through(camera, get_viewport().get_visible_rect().size)
	var wide: float = _face.size.x * unit
	var tall: float = _face.size.y * unit
	var view: Basis = camera.global_basis
	var centre: Vector3 = tip + view.x * (wide / 2.0 - SpeechBubble.TAIL_X * unit) \
			+ view.y * (tall / 2.0)
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var here: Vector3 = camera.global_transform.affine_inverse() * tip
		if here.z < 0.0:
			var tip_at: Vector2 = Vector2(here.x, here.y)
			var offset: Vector2 = Vector2(wide / 2.0 - SpeechBubble.TAIL_X * unit, tall / 2.0)
			var half: Vector2 = _half_view(camera, -here.z)
			var shift: Vector2 = nudge(tip_at, offset, Vector2(wide, tall), half)
			shift += _clear_of_words(tip_at + offset + shift, Vector2(wide, tall), half)
			centre += view.x * shift.x + view.y * shift.y
	_panel.global_transform = Transform3D(view.scaled_local(Vector3(wide, tall, 1.0)), centre)
	_material.albedo_color.a = shown * sight * fade_at(distance / reach)


# Off whatever is written on the screen.
func _clear_of_words(middle: Vector2, extent: Vector2, half: Vector2) -> Vector2:
	var shift: Vector2 = Vector2.ZERO
	var screen: Vector2 = get_viewport().get_visible_rect().size
	for node: Node in get_tree().get_nodes_in_group(KEEP_CLEAR):
		var words: Rect2 = node.call(&"covered")
		if not words.has_area():
			continue
		# Canvas units run down the screen, the view's up from its middle.
		var keep: Rect2 = Rect2(
				Vector2(words.position.x / screen.x * 2.0 - 1.0,
						1.0 - words.end.y / screen.y * 2.0) * half,
				words.size / screen * 2.0 * half)
		shift += keep_clear_of(middle + shift, extent, keep, half)
	return shift


# Half the width and height of what [param camera] sees, [param depth] metres
# in front of it.
func _half_view(camera: Camera3D, depth: float) -> Vector2:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var reach: float = depth * tan(deg_to_rad(camera.fov) / 2.0)
	if camera.keep_aspect == Camera3D.KEEP_WIDTH:
		return Vector2(reach, reach * screen.y / screen.x)
	return Vector2(reach * screen.x / screen.y, reach)


func _fade_to(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "shown", alpha, fade_seconds)
