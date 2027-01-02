@tool
class_name BeeLine
extends Path3D
## The bees of one hive, flying a line between their door and the flowers they
## visit (#792). Draw the line as this path's curve: the first point is the
## hive's door, the last is the flowers. Half the bees go out and half come
## home, in loose strings, and a few always wander over the flowers, so you can
## follow either way and find what's at the other end.
##
## It draws itself: one MultiMesh of a modelled bee (tools/props/forage_props.py)
## whose wings [code]shaders/bee.gdshader[/code] beats, rebuilt
## from the settings below and never saved with the scene.

const SHADER: Shader = preload("res://shaders/bee.gdshader")
const BEE: PackedScene = preload("res://assets/placeholder/households/bee.glb")
## Further than this from the camera nobody could see them, so they rest.
const REACH: float = 90.0
## The bees a [method send_off] lets go, and how far apart they leave, in metres.
const SENT: int = 8
const SENT_GAP: float = 0.7
## How much of the traffic there is on a quiet evening, and how fast it changes.
const QUIET: float = 0.2
const STIR: float = 0.4
## How far ahead to look for which way a bee is going, in seconds.
const STEP: float = 0.05

## Whose bees they are: the [member Beehive.hive] of the hive they come from.
@export var hive: StringName = &""
## How many fly the line.
@export_range(0, 200) var flying: int = 14:
	set(value):
		flying = value
		_build()
## How many wander over the flowers at the far end.
@export_range(0, 100) var foraging: int = 5:
	set(value):
		foraging = value
		_build()
## How far over the flowers they wander, in metres each way.
@export var forage_area: Vector3 = Vector3(1.4, 0.3, 1.0)
## Metres a second.
@export_range(0.2, 10.0, 0.1) var speed: float = 2.6
## How far off the line each bee keeps, in metres.
@export_range(0.0, 2.0, 0.01) var spread: float = 0.28
## How long a bee is, in metres. Larger than life, or you'd never see one.
@export_range(0.02, 0.4, 0.005) var bee_size: float = 0.1
## The pollen the ones coming home carry.
@export var pollen: Color = Color(0.93, 0.86, 0.62):
	set(value):
		pollen = value
		if _swarm != null:
			(_swarm.material_override as ShaderMaterial).set_shader_parameter(&"pollen", pollen)
## The same line of bees from run to run.
@export var seed_value: int = 792:
	set(value):
		seed_value = value
		_build()

## How much of [member flying] is out, from 0 to 1. A hive that's been asked
## sends them all, so there's one clear string to follow.
var bustle: float = QUIET

var _busy: float = QUIET
var _swarm: MultiMeshInstance3D = null
var _time: float = 0.0
# The ball of air they keep to, in this node's own space, and how long since they were drawn.
var _middle: Vector3 = Vector3.ZERO
var _across: float = 1.0
var _unplaced: float = 0.0
## Where each flying bee started along the line (0 to 1), her side of it and
## her rhythm.
var _starts: PackedFloat32Array = PackedFloat32Array()
var _sides: PackedVector2Array = PackedVector2Array()
var _beats: PackedFloat32Array = PackedFloat32Array()
## Seconds since the last [method send_off], or below 0 for none on the wing.
var _sent_for: float = -1.0


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	_time += delta
	if _swarm == null or not is_visible_in_tree():
		return
	_busy = move_toward(_busy, bustle, STIR * delta)
	if _sent_for >= 0.0:
		_sent_for += delta
		if _sent_for * speed * 1.25 > length() + SENT * SENT_GAP:
			_sent_for = -1.0
	var viewer: Camera3D = get_viewport().get_camera_3d()
	if viewer != null and not Engine.is_editor_hint() \
			and viewer.global_position.distance_to(global_position) > REACH + length():
		return
	# Drawn in whole lines: a little late where they are specks, and not at all out of sight.
	var seen: float = InSight.share(self, global_transform * _middle, _across, 0.0)
	_unplaced += delta
	if seen <= 0.0 or (is_finite(seen) and _unplaced < InSight.SMALL_GAP):
		return
	_unplaced = 0.0
	_place()


## How long the line is, in metres.
func length() -> float:
	return curve.get_baked_length() if curve != null else 0.0


## Where the flowers are, in the world.
func flowers() -> Vector3:
	return to_global(curve.sample_baked(length())) if curve != null else global_position


## Lets a string of bees go from the hive together, one after another: what
## they do instead of answering when you ask them something.
func send_off() -> void:
	_sent_for = 0.0


## Whether a string that was sent off is still on the wing.
func is_sending() -> bool:
	return _sent_for >= 0.0


## Where bee [param index] of the ones on the line is [param time] seconds in,
## in this node's own space. Even ones go out, odd ones come home.
func bee_at(index: int, time: float) -> Vector3:
	var far: float = length()
	if far <= 0.0:
		return Vector3.ZERO
	var along: float = fposmod(_starts[index] + time * speed / far, 1.0)
	if not is_outward(index):
		along = 1.0 - along
	return _on_line(along, far, _sides[index], _beats[index], time, speed)[0]


## Whether bee [param index] is on her way out, rather than home.
func is_outward(index: int) -> bool:
	return index % 2 == 0


# Where a bee [param along] a line [param far] metres long is, and how far and which way she goes
# in [constant STEP] seconds, both in this node's own space. [param pace] is below 0 coming home.
func _on_line(along: float, far: float, side: Vector2, beat: float, time: float,
		pace: float) -> PackedVector3Array:
	var at: Vector3 = curve.sample_baked(along * far, true)
	# At the hive's door they all squeeze through the same slot.
	var loose: float = smoothstep(0.0, 1.2, along * far)
	var ahead: Vector3 = curve.sample_baked(minf(along * far + 0.2, far), true) \
			- curve.sample_baked(maxf(along * far - 0.2, 0.0), true)
	var across: Vector3 = ahead.cross(Vector3.UP).normalized()
	var sway: Vector2 = side * spread + Vector2(
			0.16 * sin(time * 2.3 + beat), 0.12 * sin(time * 3.7 + beat * 1.7))
	var swaying: Vector2 = Vector2(0.16 * 2.3 * cos(time * 2.3 + beat),
			0.12 * 3.7 * cos(time * 3.7 + beat * 1.7))
	return [at + (across * sway.x + Vector3.UP * sway.y) * loose,
			(ahead.normalized() * pace
			+ (across * swaying.x + Vector3.UP * swaying.y) * loose) * STEP]


# How many are flying: all of them in the editor, where you're drawing the line.
func _out_now() -> float:
	return float(flying) * (1.0 if Engine.is_editor_hint() else _busy)


func _wander(beat: float, time: float) -> Vector3:
	var drift: Vector3 = Vector3(sin(time * 0.62 + beat * 5.0) + 0.35 * sin(time * 2.1 + beat),
			0.8 * absf(sin(time * 0.9 + beat * 3.0)),
			cos(time * 0.53 + beat * 7.0) + 0.35 * cos(time * 1.7 + beat * 2.0))
	return curve.sample_baked(length()) + drift * forage_area * 0.74


func _build() -> void:
	if not is_node_ready():
		return
	if _swarm == null:
		_swarm = MultiMeshInstance3D.new()
		_swarm.name = "Swarm"
		_swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_swarm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_swarm)
		var look: ShaderMaterial = ShaderMaterial.new()
		look.shader = SHADER
		look.set_shader_parameter(&"pollen", pollen)
		var made: MultiMesh = MultiMesh.new()
		made.transform_format = MultiMesh.TRANSFORM_3D
		made.use_custom_data = true
		var model: Node = BEE.instantiate()
		made.mesh = (model.find_children("*", "MeshInstance3D")[0] as MeshInstance3D).mesh
		model.free()
		_swarm.material_override = look
		# From across the field the shader draws her larger than her own box.
		_swarm.extra_cull_margin = 4.0
		_swarm.multimesh = made
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	_starts = PackedFloat32Array()
	_sides = PackedVector2Array()
	_beats = PackedFloat32Array()
	var string_from: float = 0.0
	for i: int in flying:
		# Strings of three or four each way, with a gap between them.
		if i % 8 < 2:
			string_from = rng.randf()
		_starts.append(fposmod(string_from + float(i % 8) * 0.018 + rng.randf() * 0.01, 1.0))
		_sides.append(Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.7, 0.7)))
		_beats.append(rng.randf() * TAU)
	for i: int in foraging + SENT:
		_beats.append(rng.randf() * TAU)
	_swarm.multimesh.instance_count = flying + foraging + SENT
	if curve != null and curve.get_baked_points().size() > 1:
		var room: AABB = AABB(curve.get_baked_points()[0], Vector3.ZERO)
		for point: Vector3 in curve.get_baked_points():
			room = room.expand(point)
		_middle = room.get_center()
		_across = room.size.length() + 2.0 * (spread + forage_area.length())
	_place()


func _place() -> void:
	var far: float = length()
	if far <= 0.1:
		_swarm.multimesh.visible_instance_count = 0
		return
	# The flying ones are drawn last, so the ones still at home cost nothing.
	var out: int = mini(ceili(_out_now()), flying)
	_swarm.multimesh.visible_instance_count = foraging + SENT + out
	for i: int in out:
		var gone: float = fposmod(_starts[i] + _time * speed / far, 1.0)
		var outward: bool = is_outward(i)
		var flight: PackedVector3Array = _on_line(gone if outward else 1.0 - gone, far,
				_sides[i], _beats[i], _time, speed if outward else -speed)
		# Small at the door and at the flowers, where she turns round.
		var along: float = gone * far
		var shown: float = smoothstep(0.0, 0.35, along) * smoothstep(0.0, 0.35, far - along)
		shown *= clampf(_out_now() - float(i), 0.0, 1.0)
		_draw_bee(foraging + SENT + i, flight[0], flight[1], shown, _beats[i], not outward)
	for i: int in foraging:
		var beat: float = _beats[flying + i]
		var at: Vector3 = _wander(beat, _time)
		_draw_bee(i, at, (_wander(beat, _time + STEP) - at) * 0.4, 1.0, beat, false)
	for i: int in SENT:
		var gone: float = _sent_for * speed * 1.25 - i * SENT_GAP
		var index: int = foraging + i
		if _sent_for < 0.0 or gone <= 0.0 or gone >= far:
			_draw_bee(index, Vector3.ZERO, Vector3.RIGHT, 0.0, 0.0, false)
			continue
		var beat: float = _beats[flying + index]
		var side: Vector2 = Vector2(sin(beat), cos(beat)) * 0.6
		var flight: PackedVector3Array = _on_line(gone / far, far, side, beat, _time, speed)
		_draw_bee(index, flight[0], flight[1].normalized() * speed * STEP,
				1.4 * smoothstep(0.0, 0.3, gone), beat, false)


func _draw_bee(index: int, at: Vector3, way: Vector3, shown: float, beat: float,
		laden: bool) -> void:
	var made: MultiMesh = _swarm.multimesh
	# Nose first, but never on her nose: a bee climbs and drops nearly level.
	var level: Vector3 = Vector3(way.x, way.y * 0.45, way.z)
	var faced: Basis = Basis.looking_at(level) if level.slide(Vector3.UP).length() > 0.0001 \
			else Basis(Vector3.UP, beat)
	made.set_instance_transform(index, Transform3D(
			faced.scaled(Vector3.ONE * maxf(bee_size * shown, 0.0001)), at))
	made.set_instance_custom_data(index, Color(1.0 if laden else 0.0, 0.0, 0.0, beat / TAU))
