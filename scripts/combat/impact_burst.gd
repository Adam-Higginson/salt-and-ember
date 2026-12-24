extends MeshInstance3D
## A curved brushstroke held at contact. Draw all the pointed streaks and flying
## flecks in one camera-facing mesh so the first frozen frame is fully formed.

const GOLD: Color = Color("ffad44")
const FOAM: Color = Color("fffbd4")
const GLASS: Color = Color("58dfca")
const RUST: Color = Color("c55932")
const DULL: Color = Color("85827c")
const LIFETIME: float = 0.45

## Shared by every burst and kept: with a material of its own, each burst made
## the graphics card's programs for it again, a hitch on every blow.
static var _paint: StandardMaterial3D = null

## How far the mark is pulled towards the camera, clear of the body it is on.
var pull: float = 0.42
## The second colour of the flecks a finishing blow throws.
var fleck: Color = RUST
## Laid over every colour: a dark place needs a dimmer mark.
var tone: Color = Color.WHITE
## A blow turned away: a few grey chips, and no stroke.
var dull: bool = false

var _ink: ImmediateMesh = ImmediateMesh.new()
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
			global_position += point.direction_to(camera.global_position) * pull
		var local: Vector3 = camera.global_basis.inverse() * travel
		_angle = Vector2(local.x, local.y).angle() if absf(local.x) > 0.15 else 0.38
	mesh = _ink
	_draw_burst()


## Draws a mark with no size, so nothing shows, wherever the camera looks. The
## first mark drawn in a game stops it for a moment, so this is drawn before
## there's a fight. Whoever calls this frees it.
func rehearse() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _shared_paint())
	_ink.surface_set_color(FOAM)
	for corner: int in 3:
		_ink.surface_add_vertex(Vector3.ZERO)
	_ink.surface_end()
	mesh = _ink


static func _shared_paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.vertex_color_use_as_albedo = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_paint.billboard_keep_scale = true
	return _paint


func _process(delta: float) -> void:
	if _stop == null or _stop.is_frozen():
		return
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	_draw_burst()


func _draw_burst() -> void:
	_ink.clear_surfaces()
	_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _shared_paint())
	if dull:
		_draw_dull()
		_ink.surface_end()
		return
	var flare: float = maxf(0.0, 1.0 - _age / 0.095)
	if flare > 0.0:
		var direction: Vector2 = Vector2.from_angle(_angle)
		# A warm silhouette under the light keeps the strike legible against
		# a pale shell. Leave a sliver of air between the two strokes.
		var shade: Color = Color("257975") if _accent == GLASS else RUST
		_sweep(direction, flare, 0.0, 0.115, shade, -0.006)
		_sweep(direction, flare, 0.012, 0.095, _accent, 0.0)
		_sweep(direction, flare, 0.012, 0.052, FOAM, 0.008)
		_sweep(direction, flare, -0.145, 0.018, _accent, 0.0)
		for i: int in 4:
			var axis: Vector2 = direction.rotated(1.13 + i * 1.51)
			var reach: float = 0.24 if i % 2 == 0 else 0.16
			_shard(Vector2.ZERO, axis, reach * flare, 0.034 * flare, _accent, 0.009)
			_shard(Vector2.ZERO, axis, reach * flare * 0.77, 0.022 * flare, FOAM, 0.01)
	if _major and _accent == GLASS and _age < 0.19:
		_ripple(_age / 0.19)
	elif _major and _age < 0.1:
		_scrape(_age / 0.1)
	# The sparks part in a fan. On a finish, a second arc curls back through it.
	var t: float = _age / LIFETIME
	var out: float = 1.0 - pow(1.0 - t, 3.0)
	for i: int in (19 if _major else 10):
		var axis: Vector2 = Vector2.from_angle(_angle + (i - 4.5) * 0.32 + sin(i * 5.0) * 0.1)
		var distance: float = 0.13 + (0.51 + 0.19 * (i % 4)) * out
		var drift: float = sin(i * 7.0 + 5.0 * t) * t * 0.13
		var pos: Vector2 = axis * distance + axis.orthogonal() * drift
		pos += Vector2.UP * 0.43 * t * t
		var colour: Color = FOAM if i % 3 == 0 else _accent
		if _major and i >= 10:
			colour = GOLD if _accent == GLASS else fleck
		var length: float = lerpf(0.12 + 0.035 * (i % 3), 0.012, out)
		var width: float = 0.024 * (1.0 - t * t)
		_shard(pos, axis.rotated(2.4 * t * sin(i * 8.0)), length, width, colour, 0.02)
	_ink.surface_end()


# A curved, tapered mark held through the pause, then pulled out along the cut.
func _sweep(axis: Vector2, strength: float, offset: float, width: float,
		colour: Color, depth: float) -> void:
	var normal: Vector2 = axis.orthogonal()
	var a: Vector2 = Vector2.ZERO
	var b: Vector2 = Vector2.ZERO
	_ink.surface_set_color(colour * tone)
	for i: int in 13:
		var t: float = i / 12.0
		var bow: float = 4.0 * t * (1.0 - t)
		var centre: Vector2 = axis * (t - 0.37 + 0.22 * (1.0 - strength))
		centre += normal * (offset + 0.12 * (1.0 - bow))
		var edge: Vector2 = normal * width * bow * (1.45 - t)
		var c: Vector2 = (centre - edge) * strength
		var d: Vector2 = (centre + edge) * strength
		if i > 0:
			for v: Vector2 in [a, b, c, c, b, d]:
				_ink.surface_add_vertex(Vector3(v.x, v.y, depth))
		a = c
		b = d


# One dry brush mark dragged round with the finishing cut, broken once where
# the bristles lift. A whole ring here looked like a target marker (#875).
func _scrape(t: float) -> void:
	var radius: float = 0.48 + 0.16 * t
	for i: int in 22:
		if i == 15:
			continue
		var u: float = i / 22.0
		var angle: float = _angle + 0.1 + 1.15 * u
		var thickness: float = 0.085 * pow(sin(PI * sqrt(u)), 1.5) * (1.0 - t)
		thickness *= 0.75 + 0.25 * sin(i * 4.1)
		var a: Vector2 = Vector2.from_angle(angle) * (radius + 0.09 * u)
		var b: Vector2 = Vector2.from_angle(angle + 0.053) * (radius + 0.09 * (u + 0.045))
		_ink.surface_set_color(_accent * tone)
		var c: Vector2 = a - a.normalized() * thickness
		var d: Vector2 = b - b.normalized() * thickness
		for v: Vector2 in [a, b, c, c, b, d]:
			_ink.surface_add_vertex(Vector3(v.x, v.y, -0.01))


func _draw_dull() -> void:
	var t: float = _age / LIFETIME
	for i: int in 4:
		var axis: Vector2 = Vector2.from_angle(_angle + PI + (i - 1.5) * 0.62)
		var pos: Vector2 = axis * (0.05 + 0.34 * t * (2.0 - t)) + Vector2.DOWN * 0.5 * t * t
		_shard(pos, axis, 0.1 * (1.0 - t), 0.018 * (1.0 - t), DULL, 0.0)


# Two tapered crescents open out from a perfect parry.
func _ripple(t: float) -> void:
	var radius: float = 0.21 + 0.44 * t * (2.0 - t)
	for side: int in 2:
		for i: int in 15:
			var angle: float = _angle + side * PI + 0.15 * i + t * 0.45
			var a: Vector2 = Vector2.from_angle(angle)
			var b: Vector2 = Vector2.from_angle(angle + 0.15)
			var thickness: float = (1.0 - t) * (1.0 - i / 15.0) * 0.035
			_ink.surface_set_color((_accent if i < 6 else FOAM) * tone)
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
	_ink.surface_set_color(colour * tone)
	for v: Vector2 in [pos - side, pos + axis * length, pos + side,
			pos + side, pos - axis * length * 0.28, pos - side]:
		_ink.surface_add_vertex(Vector3(v.x, v.y, depth))
