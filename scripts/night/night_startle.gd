extends Node3D
## The door goes, and three people jump out of their skins (#834). The hands fly
## open and the mugs go over. Then each of them turns, in the order a body can:
## the head, the shoulders after it, and last the hips round on the stool. No
## neck goes further than a neck does.

const NightStage = preload("res://scripts/night/night_stage.gd")
const Props = preload("res://scripts/night/night_props.gd")
const Recoil = preload("res://scripts/night/recoil.gd")
const KNOCK: AudioStream = preload("res://assets/audio/combat/impactWood_light_000.ogg")
const CLINK: AudioStream = preload("res://assets/audio/combat/glass_001.ogg")

## Nobody jumps at quite the same moment.
const LATE: Array[float] = [0.0, 0.07, 0.13]
## When each part starts to turn and how long it takes, in seconds.
const HEAD: Vector2 = Vector2(0.16, 0.3)
const CHEST: Vector2 = Vector2(0.26, 0.5)
const HIPS: Vector2 = Vector2(0.42, 0.8)
## How far each goes, in degrees: the head and chest from the hips, the hips from
## the table. The eyes do what is left.
const HEAD_TURN: float = 66.0
const CHEST_TURN: float = 26.0
const HIPS_TURN: float = 84.0
## What is left of it once they have looked.
const AFTER: float = 0.3
## Where each mug ends up, and which way its mouth points.
const LANDS: Array[Vector3] = [Vector3(-0.2, 0, -0.02), Vector3(0.36, 0, 0.0), Vector3(1.05, 0, 0.01)]
const POINTS: Array[float] = [-0.5, 0.35, 0.75]
const FALL_SECONDS: float = 0.36
const GIRTH: float = 0.046

var stage: NightStage
var _people: Array[Node3D] = []
var _models: Array[CharacterModel] = []
var _stood: Array[float] = []
var _recoils: Array[Recoil] = []
var _mugs: Array[Node3D] = []
var _from: Array[Transform3D] = []
var _landed: Array[bool] = [false, false, false]
var _pools: Array[MeshInstance3D] = []
var _height: float = 0.0
var _gone: float = 0.0
var _eased: float = 0.0
var _easing: bool = false
# What each of them has turned to look at since, in the house, and how far they have got.
var _seen: Dictionary[int, Vector3] = {}
var _eyes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


## Everything at once: [param people] let go of [param mugs], which
## [param holds] had them holding, over a table [param height] high.
func begin(people: Array[Node3D], mugs: Array[Node3D], holds: Array[HandHold],
		height: float) -> void:
	_people = people
	_mugs = mugs
	_height = height
	for i: int in people.size():
		var model: CharacterModel = people[i].get_node(^"Model/Character") as CharacterModel
		_models.append(model)
		_stood.append(model.rotation.y)
		_from.append(mugs[i].transform)
		(mugs[i].get_node(^"Drink") as Node3D).hide()
		stage.mood(people[i], &"surprised", 1.0)
		if model.skeleton != null:
			var recoil: Recoil = Recoil.new()
			recoil.join(model)
			_recoils.append(recoil)
	for hold: HandHold in holds:
		if is_instance_valid(hold):
			_throw_open(hold)


# The hand jerks up and out, open, and only then drops.
func _throw_open(hold: HandHold) -> void:
	var rig: Skeleton3D = hold.get_skeleton()
	var where: Node3D = hold.at
	var who: Node3D = rig.get_parent_node_3d()
	where.reparent(who)
	# In front of the ribs, on its own side of them, and never over the face. They
	# sit facing +Z, so their left is +X.
	var out: float = 1.0 if hold.side == "_l" else -1.0
	var was: Vector3 = stage.house.to_local(where.global_position)
	var ribs: Vector3 = Vector3(stage.house.to_local(who.global_position).x + 0.2 * out,
			clampf(was.y, 0.86, 0.93), was.z)
	var to: Vector3 = who.to_local(stage.house.to_global(ribs))
	var jump: Tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	jump.set_parallel()
	jump.tween_property(where, "position", to, 0.13)
	jump.tween_property(hold, "curl", Vector3(3, 7, 5), 0.1)
	jump.tween_property(hold, "thumb", Vector3(-12, 2, 2), 0.1)
	jump.chain().tween_interval(0.55)
	jump.chain().tween_property(hold, "amount", 0.0, 0.7).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN_OUT)
	jump.parallel().tween_property(hold, "curl", Vector3(16, 22, 16), 0.7)
	jump.chain().tween_callback(func() -> void:
		where.queue_free()
		hold.queue_free())


## They come back round to one another, part of the way.
func ease_back() -> void:
	_easing = true


## Once the fright is over, [param seat] looks at [param at], a place in the house.
func look(seat: int, at: Vector3) -> void:
	_seen[seat] = at


func _process(delta: float) -> void:
	if stage == null:
		return
	_gone += delta
	if _easing:
		_eased = minf(1.0, _eased + delta / 1.3)
	var left: float = lerpf(1.0, AFTER, smoothstep(0.0, 1.0, _eased))
	for i: int in _people.size():
		if not is_instance_valid(_people[i]):
			continue
		var t: float = _gone - LATE[i]
		var hips: float = HIPS_TURN * reached(t, HIPS) * left
		var chest: float = CHEST_TURN * reached(t, CHEST) * left
		_models[i].rotation.y = _stood[i] + deg_to_rad(hips)
		if i < _recoils.size():
			_recoils[i].twist = deg_to_rad(chest)
			_recoils[i].flinch = smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.35, 1.1, t))
		var sees: float = hips + HEAD_TURN * reached(t, HEAD) * left
		var here: Vector3 = stage.house.to_local(_people[i].global_position)
		var ahead: Vector3 = Vector3(here.x, 1.2, here.z) \
				+ Vector3.BACK.rotated(Vector3.UP, deg_to_rad(sees)) * 2.4
		if _seen.has(i):
			_eyes[i] = _eyes[i].lerp(_seen[i], 1.0 - exp(-7.0 * delta))
		else:
			_eyes[i] = ahead
		stage.glance(_people[i], _eyes[i])
		_fall(i, t)


## How far through its turn a part of the body is, from 0 to 1, when its start
## and length are [param span].
static func reached(t: float, span: Vector2) -> float:
	return smoothstep(0.0, 1.0, (t - span.x) / span.y)


## Where a mug is, [param t] seconds after it was let go from [param from]: up a
## little, over on its side, one small bounce, and a rock that dies away.
static func tumble(t: float, from: Transform3D, to: Vector3, points: float) -> Transform3D:
	var fall: float = clampf(t / FALL_SECONDS, 0.0, 1.0)
	var at: Vector3 = from.origin.lerp(to, fall) + Vector3.UP * 0.26 * fall * (1.0 - fall)
	var after: float = maxf(t - FALL_SECONDS, 0.0)
	var hop: float = clampf(after / 0.17, 0.0, 1.0)
	at.y += 0.075 * hop * (1.0 - hop)
	var rock: float = 0.45 + 0.5 * exp(-3.2 * after) * sin(after * 11.0)
	var lies: Basis = Basis(Vector3.UP, points) * Basis(Vector3.RIGHT, PI * 0.5) \
			* Basis(Vector3.UP, rock)
	var turned: Quaternion = from.basis.get_rotation_quaternion().slerp(
			lies.get_rotation_quaternion(), smoothstep(0.0, 1.0, fall))
	return Transform3D(Basis(turned), at)


func _fall(i: int, t: float) -> void:
	if not is_instance_valid(_mugs[i]) or t < 0.0:
		return
	var to: Vector3 = LANDS[i] + Vector3.UP * (_height + GIRTH)
	_mugs[i].transform = tumble(t, _from[i], to, POINTS[i])
	if t >= FALL_SECONDS and not _landed[i]:
		_landed[i] = true
		stage.sound_at(KNOCK, to, 0.0, 0.9 + 0.12 * i)
		stage.sound_at(CLINK, to, -9.0, 0.62 + 0.1 * i)
		_spill(i)


# What was in it, spreading from the mouth.
func _spill(i: int) -> void:
	var pool: MeshInstance3D = MeshInstance3D.new()
	pool.mesh = _pool_shape(i * 2.1)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.house.add_child(pool)
	_pools.append(pool)
	var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, POINTS[i])
	pool.position = LANDS[i] + Vector3.UP * (_height + 0.003) + way * 0.075
	pool.rotation.y = POINTS[i]
	pool.scale = Vector3(0.15, 1, 0.1)
	create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).tween_property(
			pool, "scale", Vector3.ONE, 2.6)


func _pool_shape(phase: float) -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: PackedVector3Array = PackedVector3Array()
	for k: int in 40:
		var a: float = TAU * k / 40.0
		var far: float = 1.0 + 0.16 * sin(a * 3.0 + phase) + 0.09 * sin(a * 5.0 - phase * 2.0)
		rim.append(Vector3(sin(a) * 0.075 * far, 0, 0.055 + cos(a) * 0.1 * far))
	for k: int in 40:
		for corner: Vector3 in [Vector3(0, 0, 0.055), rim[(k + 1) % 40], rim[k]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(corner)
	var wet: StandardMaterial3D = NightStage.paint(Color("7d4526"), 0.12)
	wet.roughness = 0.3
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(wet)
	return st.commit()


## Everyone upright and facing the way their feet do. The mugs stay as they fell.
func finish() -> void:
	set_process(false)
	for i: int in _models.size():
		if is_instance_valid(_models[i]):
			_models[i].rotation.y = _stood[i]
	for recoil: Recoil in _recoils:
		if is_instance_valid(recoil):
			recoil.queue_free()
	_recoils.clear()


func _exit_tree() -> void:
	finish()
	for pool: MeshInstance3D in _pools:
		if is_instance_valid(pool):
			pool.queue_free()
