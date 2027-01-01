extends CanvasLayer
## Only this rehearsal takes over the last page. Keep the narration and clip clock.

signal brass_heard
## Emitted a moment before the iris lets the island through, which has been resting.
signal island_needed

const IRIS: Shader = preload("res://shaders/beacon_iris.gdshader")
const FIELD: float = 10.15
const EYE := Vector3(8.7, 4.2, -46.0)
const END: float = 54.85
## When the island is woken: as late as it can be, as drawing it costs the page its
## smoothness. The iris first lets something through at 49.85.
const WAKE: float = 49.6
const RIM := Vector2(482.0, 220.0)

var matched: bool = false
var _legend: Legend
var _page: Node2D
var _ink: ShaderMaterial = ShaderMaterial.new()
var _glass: Camera3D
var _world: ReefWaters
var _start_yaw: float
var _closing: bool = false
var _woken: bool = false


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


func set_up(cards: Overture, glass: Camera3D, world: ReefWaters,
		eye: Vector3 = EYE) -> void:
	layer = Overture.LAYER + 2
	process_priority = 1
	_world = world
	_glass = glass

	_legend = cards.get_node("Legend/View") as Legend
	# The island's drawing is turned off and on by whoever rests it.
	for part: String in ["Credit", "Legend"]:
		(cards.get_node(part) as Stage).covers_world = false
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
	glass.global_position = eye
	if eye == EYE:
		glass.look_at(Vector3(world.buoy.global_position.x, EYE.y, world.buoy.global_position.z))
	else:
		glass.look_at(world.buoy.global_position + Vector3.UP * 4.6)
	_start_yaw = glass.rotation.y
	glass.fov = FIELD
	if eye != EYE:
		# Match the flame's angular size in the original illustration from farther away.
		var flame: Vector3 = world.buoy.global_position + Vector3.UP * 4.6
		var ratio: float = EYE.distance_to(flame) / eye.distance_to(flame)
		glass.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FIELD * 0.5)) * ratio))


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
	if t >= WAKE and not _woken:
		_woken = true
		island_needed.emit()
	if t < 46.72:
		return
	if not _closing:
		_closing = true
		_legend.hide()
		show()
		brass_heard.emit()
	_ink.set_shader_parameter(&"closing", smoothstep(46.72, 51.2, t))
	_ink.set_shader_parameter(&"change", smoothstep(51.55, 54.55, t))
	var glow: float = smoothstep(51.05, 52.89, t) * (1.0 - smoothstep(52.89, 54.7, t))
	_ink.set_shader_parameter(&"flare", glow)
	# Let the real surf arrive as the gold spreads out over the paper.
	if t >= 50.2:
		var bed: SoundBed = _world.get_node("SoundBed") as SoundBed
		bed.hush = 1.0 - smoothstep(50.2, 54.8, t)
	matched = t >= 54.55


func follow_brig(stay_on_beacon: bool = false) -> void:
	set_process(false)
	hide()
	if stay_on_beacon:
		if matched:
			var widen: Tween = create_tween()
			widen.tween_interval(1.8)
			widen.tween_property(_glass, "fov", FIELD, 4.2).set_trans(Tween.TRANS_SINE) \
					.set_ease(Tween.EASE_IN_OUT)
			await widen.finished
		else:
			_glass.fov = FIELD
		return
	if matched:
		var move: Tween = create_tween()
		move.tween_interval(3.65)
		move.tween_method(_pan, 0.0, 1.0, 4.65)
		await move.finished
	else:
		_pan(1.0)


func _pan(t: float) -> void:
	# The glass swings about its tripod. Only the bearing changes, even when
	# the drifting ship changes course during the hold.
	var brig: FarShip = _world.get_node("FarWorld/Ships/ShipLeft") as FarShip
	var offset: Vector3 = brig.global_position - _glass.global_position
	var bearing: float = atan2(-offset.x, -offset.z)
	_glass.rotation.y = lerp_angle(_start_yaw, bearing, smoothstep(0.0, 1.0, t))
