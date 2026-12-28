extends CanvasLayer
## Only this rehearsal takes over the last page. Keep the narration and clip clock.

signal brass_heard

const IRIS: Shader = preload("res://shaders/beacon_iris.gdshader")
const EYE := Vector3(8.7, 7.0, -46.0)
const END: float = 54.0
const RIM := Vector2(482.0, 220.0)

var matched: bool = false
var _legend: Legend
var _page: Node2D
var _ink: ShaderMaterial = ShaderMaterial.new()
var _glass: Camera3D
var _world: ReefWaters
var _summit: Vector3
var _closing: bool = false


## Extend the page clock on this instance only. The voice, captions and earlier
## pictures keep their original timings, and the woodcut flame keeps moving.
static func extend_last_card(cards: Overture) -> void:
	var clips: AnimationPlayer = cards.get_node("Legend/Clips") as AnimationPlayer
	var legend: Animation = clips.get_animation(&"legend").duplicate() as Animation
	var clock: int = legend.find_track(^"View:time", Animation.TYPE_VALUE)
	legend.length = END
	legend.track_insert_key(clock, END, END)
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"legend", legend)
	clips.remove_animation_library(&"")
	clips.add_animation_library(&"", library)


func set_up(cards: Overture, glass: Camera3D, world: ReefWaters) -> void:
	layer = Overture.LAYER + 2
	process_priority = 1
	_world = world
	_glass = glass
	_summit = glass.global_position
	_legend = cards.get_node("Legend/View") as Legend
	(cards.get_node("Legend") as Stage).covers_world = false
	var spring: SubViewport = _legend.get_node("Pages/Spring") as SubViewport
	_page = spring.get_node("Page") as Node2D
	_ink.shader = IRIS
	_ink.set_shader_parameter(&"paper", spring.get_texture())
	var iris: ColorRect = ColorRect.new()
	iris.material = _ink
	iris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iris.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(iris)
	hide()
	var lamp: BuoyLamp = world.get_node("Buoy/Lamp") as BuoyLamp
	lamp.light_up()
	glass.global_position = EYE
	glass.look_at(world.buoy.global_position + Vector3.UP * 4.2)
	glass.fov = 10.15


func _process(_delta: float) -> void:
	var t: float = _legend.time
	if t < 42.0:
		return
	# Replace the normal punch-in before it gets going. Keep the caption readable.
	var close: float = smoothstep(47.05, 51.4, t)
	var zoom: float = smoothstep(42.0, 51.65, t)
	var scale_at: float = lerpf(Legend.UNEDGED * Legend.FIT, 0.93, zoom)
	_page.scale = Vector2.ONE * scale_at
	var rim: Vector2 = Vector2(369, 169).lerp(Vector2(640, 204), close)
	_page.position = rim - RIM * scale_at
	_page.position.y = minf(_page.position.y, 0.0)
	if t < 46.72:
		return
	if not _closing:
		_closing = true
		_legend.hide()
		show()
		brass_heard.emit()
	_ink.set_shader_parameter(&"closing", smoothstep(46.72, 51.2, t))
	_ink.set_shader_parameter(&"change", smoothstep(51.55, 53.7, t))
	var glow: float = smoothstep(51.05, 52.42, t) * (1.0 - smoothstep(52.42, 53.85, t))
	_ink.set_shader_parameter(&"flare", glow)
	# Let the real surf arrive as the gold spreads out over the paper.
	if t >= 50.2:
		var bed: SoundBed = _world.get_node("SoundBed") as SoundBed
		bed.hush = 1.0 - smoothstep(50.2, 53.95, t)
	matched = t >= 53.7


func follow_brig() -> void:
	set_process(false)
	hide()
	if matched:
		var move: Tween = create_tween()
		move.tween_interval(3.65)
		move.tween_method(_pan, 0.0, 1.0, 4.65)
		await move.finished
	_glass.global_position = _summit
	_glass.fov = 10.0


func _pan(t: float) -> void:
	var brig: FarShip = _world.get_node("FarWorld/Ships/ShipLeft") as FarShip
	# Start the turn at the beacon. Keep the brig on the same arc as the eye
	# moves inland, irrespective of its changing distance from the camera.
	var aim: Vector3 = brig.global_position + Vector3.UP * 9.0
	var start: Vector3 = (_world.buoy.global_position + Vector3.UP * 4.2 - EYE).normalized()
	var offset: Quaternion = Quaternion((aim - EYE).normalized(), start)
	var away: float = smoothstep(0.32, 1.0, t)
	_glass.global_position = EYE.lerp(_summit, away)
	var course: Vector3 = (aim - _glass.global_position).normalized()
	var line: Vector3 = offset.slerp(Quaternion.IDENTITY, smoothstep(0.0, 0.87, t)) * course
	_glass.look_at(_glass.global_position + line)
	# Exclude the near links and chimney while the viewpoint crosses the chain.
	_glass.near = 60.0 if t < 1.0 else 0.05
	_glass.fov = lerpf(10.15, 10.0, away)
