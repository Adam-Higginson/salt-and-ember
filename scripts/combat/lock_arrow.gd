class_name LockArrow
extends MeshInstance3D
## The arrow over whatever the player is locked on to, and what to do about it.
## Its shape says so as well as its colour: a plain arrow to watch it, two
## pointing aside to step out of the way, a third with them to back right off, and
## a gold pair pumping to strike.
##
## Drawn over everything, always facing the camera, by [LockOn].

const WATCH: Color = Color("efe6d2")
const DODGE: Color = Color("8fc7e8")
const STRIKE: Color = Color("ffbf3d")
const EDGE: Color = Color("1c1520")
## Left out of reflections: it isn't in the world.
const LAYER: int = 18

## What it hangs over, or null to hide.
var over: Node3D = null:
	set(value):
		if value != over:
			_arrive = 0.0
		over = value

var _arrive: float = 0.0
var _time: float = 0.0
## How far the shape has turned into each of the others, from 0 to 1.
var _dodge: float = 0.0
var _clear: float = 0.0
var _strike: float = 0.0
var _drawn: ImmediateMesh = ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	mesh = _drawn
	layers = 1 << (LAYER - 1)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.no_depth_test = true
	paint.disable_fog = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.render_priority = 9
	material_override = paint
	hide()


func _process(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	visible = is_instance_valid(over) and eye != null
	if not visible:
		return
	_time += delta
	_arrive = move_toward(_arrive, 1.0, delta * 6.0)
	var says: LockOn.Sign = LockOn.sign_of(over)
	_dodge = move_toward(_dodge, 1.0 if says in [LockOn.Sign.DODGE, LockOn.Sign.CLEAR] else 0.0,
			delta * 9.0)
	_clear = move_toward(_clear, 1.0 if says == LockOn.Sign.CLEAR else 0.0, delta * 9.0)
	_strike = move_toward(_strike, 1.0 if says == LockOn.Sign.STRIKE else 0.0, delta * 9.0)
	var pump: float = 0.5 + 0.5 * sin(_time * 13.0)
	var lift: float = 0.04 * sin(_time * 2.6) * (1.0 - _strike) - 0.09 * pump * _strike \
			+ 0.7 * (1.0 - smoothstep(0.0, 1.0, _arrive))
	var at: Vector3 = LockOn.point_of(over) + Vector3.UP * lift
	# The same size on screen near and far, within reason.
	var far: float = clampf(eye.global_position.distance_to(at) / 5.0, 0.75, 1.8)
	global_transform = Transform3D(eye.global_basis.orthonormalized().scaled(Vector3.ONE * far), at)
	_draw_shapes(pump)


func _draw_shapes(pump: float) -> void:
	_drawn.clear_surfaces()
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var colour: Color = WATCH.lerp(DODGE, _dodge).lerp(STRIKE, _strike)
	var size: float = 0.17 + 0.05 * _strike
	if _dodge > 0.01:
		# One arrow comes apart into two, pointing away to either side.
		for side: float in [-1.0, 1.0]:
			_arrow(Vector2(side * 0.24 * _dodge, 0.0), size * lerpf(1.0, 0.95, _dodge),
					side * PI * 0.5 * _dodge, colour)
		if _clear > 0.01:
			_arrow(Vector2(0, -0.24 * _clear), size * 0.95 * _clear, 0.0, colour)
	else:
		_arrow(Vector2.ZERO, size, 0.0, colour)
	if _strike > 0.01:
		_arrow(Vector2(0, 0.24 + 0.05 * pump), size * _strike, 0.0,
				Color(colour, 0.35 + 0.65 * pump))
	_drawn.surface_end()


# A broad, slightly hollow arrowhead with a dark edge, its tip at the bottom.
func _arrow(at: Vector2, size: float, turn: float, colour: Color) -> void:
	for layer: int in 2:
		var grow: float = 1.35 if layer == 0 else 1.0
		var paint: Color = Color(EDGE, colour.a * 0.85) if layer == 0 else colour
		var points: Array[Vector2] = [Vector2(0, -0.75), Vector2(0.72, 0.5), Vector2(0, 0.2),
				Vector2(-0.72, 0.5)]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			var flat: Vector2 = at + (points[corner] * size * grow).rotated(turn)
			_drawn.surface_set_color(paint)
			_drawn.surface_add_vertex(Vector3(flat.x, flat.y, 0.001 * layer))
