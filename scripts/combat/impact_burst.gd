extends MeshInstance3D
## A cut-paper flash held at contact. Draw all the pointed streaks and flying
## flecks in one camera-facing mesh so the first frozen frame is fully formed.

const GOLD: Color = Color("ff8521")
const FOAM: Color = Color("fffbd4")
const GLASS: Color = Color("23f6df")
const LIFETIME: float = 0.34

var _ink: ImmediateMesh = ImmediateMesh.new()
var _paint: StandardMaterial3D = StandardMaterial3D.new()
var _age: float = 0.0
var _angle: float = 0.0
var _accent: Color = GOLD
var _major: bool = false
var _stop: HitStop


func start(stop: HitStop, point: Vector3, travel: Vector3, size: float, major: bool,
		parry: bool) -> void:
	_stop = stop
	_major = major
	_accent = GLASS if parry else GOLD
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	global_position = point
	scale = Vector3.ONE * size
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		# Pull the mark onto the near surface of the shell, including when
		# the crab is upside down. Keep depth testing against scenery.
		if not parry:
			global_position += point.direction_to(camera.global_position) * 0.42
		var local: Vector3 = camera.global_basis.inverse() * travel
		_angle = Vector2(local.x, local.y).angle() if absf(local.x) > 0.15 else 0.38
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.vertex_color_use_as_albedo = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_paint.billboard_keep_scale = true
	mesh = _ink
	_draw_burst()


func _process(delta: float) -> void:
	if _stop.is_frozen():
		return
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	_draw_burst()


func _draw_burst() -> void:
	_ink.clear_surfaces()
	_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
	var flare: float = maxf(0.0, 1.0 - _age / 0.095)
	if flare > 0.0:
		for i: int in 7:
			var axis: Vector2 = Vector2.from_angle(_angle + i * TAU / 7.0)
			var reach: float = 0.55 if i == 0 else 0.16 + 0.08 * (i % 3)
			_shard(Vector2.ZERO, axis, reach * flare, 0.06 * flare, _accent, 0.0)
			_shard(Vector2.ZERO, axis, reach * flare * 0.72, 0.037 * flare, FOAM, 0.01)
	if _major and _age < 0.19:
		_ripple(_age / 0.19)
	# The sparks part in a fan. On a finish, a second arc curls back through it.
	var t: float = _age / LIFETIME
	var out: float = t * (2.0 - t)
	for i: int in (19 if _major else 10):
		var axis: Vector2 = Vector2.from_angle(_angle + (i - 4.5) * 0.32 + sin(i * 5.0) * 0.1)
		var distance: float = 0.13 + (0.51 + 0.19 * (i % 4)) * out
		var pos: Vector2 = axis * distance + Vector2.UP * 0.32 * t * t
		var colour: Color = FOAM if i % 3 == 0 else _accent
		if _major and i >= 10:
			colour = GOLD if _accent == GLASS else GLASS
		_shard(pos, axis, (0.09 + 0.03 * (i % 3)) * (1.0 - t), 0.021 * (1.0 - t),
				colour, 0.02)
	_ink.surface_end()


# Two tapered crescents open out from decisive hits.
func _ripple(t: float) -> void:
	var radius: float = 0.21 + 0.44 * t * (2.0 - t)
	for side: int in 2:
		for i: int in 15:
			var angle: float = _angle + side * PI + 0.15 * i + t * 0.45
			var a: Vector2 = Vector2.from_angle(angle)
			var b: Vector2 = Vector2.from_angle(angle + 0.15)
			var thickness: float = (1.0 - t) * (1.0 - i / 15.0) * 0.035
			_ink.surface_set_color(_accent if i < 6 else FOAM)
			var outer: Vector2 = a * radius
			var tip: Vector2 = b * radius
			var inner: Vector2 = a * (radius - thickness)
			var end: Vector2 = b * (radius - thickness)
			for v: Vector2 in [outer, tip, inner, inner, tip, end]:
				_ink.surface_add_vertex(Vector3(v.x, v.y, -0.01))


# Each brush mark is a long point with a much shorter tail.
func _shard(pos: Vector2, axis: Vector2, length: float, width: float, colour: Color,
		depth: float) -> void:
	var side: Vector2 = axis.orthogonal() * width
	_ink.surface_set_color(colour)
	for v: Vector2 in [pos - side, pos + axis * length, pos + side,
			pos + side, pos - axis * length * 0.28, pos - side]:
		_ink.surface_add_vertex(Vector3(v.x, v.y, depth))
