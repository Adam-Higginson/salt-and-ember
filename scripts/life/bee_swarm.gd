class_name BeeSwarm
extends Node3D
## The bees that keep Gran's thyme (#907): a crowd low over the flowers that lifts when
## you come near, hums at you, and then stings. It never follows you off its patch and
## never pushes you. Three things settle it, whoever does them: smoke, something sweet to
## go to instead (its [member appetite]), or keeping your distance.
##
## It only says what the bees do. Being stung is told by [signal stung]; what that costs
## you is up to whoever listens.

signal stung
## They've risen off the flowers at somebody too near, and haven't stung yet.
signal lifted

enum Mood { SETTLED, LIFTED, STINGING, DROWSY, FEEDING }

const SHADER: Shader = preload("res://shaders/bee.gdshader")
const MEAL: Texture2D = preload("res://assets/placeholder/hud/sense_berry.svg")
const BEE: PackedScene = preload("res://assets/placeholder/households/bee.glb")
## Further than this from the camera nobody could see them, so they rest.
const REACH: float = 70.0
## Smoke this near the middle of the patch settles them, in metres.
const SMOKE_REACH: float = 4.2
## How long they stay drowsy once it's gone, in seconds.
const DROWSY_SECONDS: float = 8.0
## How far they'll go for something sweet, in metres.
const SWEET_REACH: float = 12.0
## How far past [member near] you must step for them to let you be, in metres.
const LET_BE: float = 0.2
## Where the crowd hangs while it hums at you: over the patch, in metres.
const HANG: float = 1.7
## Where the dial hangs, over the patch and clear of the crowd, in metres.
const DIAL_HEIGHT: float = 3.3
const AMBER: Color = Color(1.0, 0.74, 0.34)
## How far from the patch's middle it will ever go for you, in metres.
const LEASH: float = 3.2
## How long they take to reach you before the first sting lands, in seconds.
const STRIKE_SECONDS: float = 0.35
## The smoke thins this long before they rouse, in seconds, so you can see it coming.
const CLEARING_SECONDS: float = 2.5
## Mats further than this from the middle are nobody's seat, in metres.
const SEAT_REACH: float = 2.4
## How loud the angry recording is at its height, and when it can't be heard, in decibels.
const ANGRY_DB: Vector2 = Vector2(-40.0, 0.0)

## Whether they mind anybody at all.
@export var guards: bool = true
@export var player: Player3D
## What they'd rather have than you.
@export var appetite: Appetite
## The sound of them, which climbs as they lift.
@export var hum: AudioStreamPlayer3D
## What they sound like with their blood up, over the hum.
@export var angry: AudioStreamPlayer3D
## The smoke that lies over the patch for as long as they're drowsy.
@export var veil: GPUParticles3D
## Whatever holds the mats of thyme: they settle on the flowers when they're drowsy.
@export var flowers: Node3D
## You're too near inside this, in metres.
@export_range(1.0, 8.0, 0.1) var near: float = 2.7
## How long they hum at you before they sting, in seconds.
@export_range(0.2, 5.0, 0.1) var warning_seconds: float = 1.5
## How long from one sting to the next, in seconds.
@export_range(0.2, 5.0, 0.1) var sting_seconds: float = 0.85
@export_range(10, 300) var count: int = 110
## How far over the flowers they wander when they're settled, in metres each way.
@export var spread: Vector3 = Vector3(1.8, 0.4, 0.95)
@export_range(0.02, 0.4, 0.005) var bee_size: float = 0.13

var mood: Mood = Mood.SETTLED
## How near they are to stinging, from 0 to 1.
var alarm: float = 0.0

var _drowsy: float = 0.0
var _until_sting: float = 0.0
var _meal: Smell = null
var _meal_left: float = 0.0
var _meal_seconds: float = 1.0
var _middle: Vector3 = Vector3.ZERO
var _heading: Vector3 = Vector3.FORWARD
var _time: float = 0.0
var _pace: float = 1.0
var _hum_pitch: float = 1.0
var _hum_volume: float = 0.0
var _swarm: MultiMeshInstance3D = null
var _dial: SenseDial = SenseDial.new()
var _at: PackedVector3Array = PackedVector3Array()
var _luck: PackedVector3Array = PackedVector3Array()
# Where each of them sits when it's drowsy. Found the first time, once the mats are laid.
var _seats: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	_middle = global_position
	_dial.called = ""
	_dial.meal = MEAL
	_dial.top_level = true
	add_child(_dial)
	if hum != null:
		_hum_pitch = hum.pitch_scale
		_hum_volume = hum.volume_db
	_build()


## Whether you could put your hand among the flowers.
func lets_you_pick() -> bool:
	return not guards or mood == Mood.DROWSY or mood == Mood.FEEDING


## Back among the flowers with nothing on their minds.
func settle() -> void:
	mood = Mood.SETTLED
	alarm = 0.0
	_drowsy = 0.0


## How much of the crowd [param index] of [param of] is into the tail of the comma it
## makes in the air, as a place in its own space: a round head, and a tail curling away.
static func comma(index: int, of: int) -> Vector3:
	var along: float = float(index) / maxf(1.0, of - 1)
	if along < 0.55:
		return Vector3.ZERO
	var tail: float = (along - 0.55) / 0.45
	return Vector3(0.75 * sin(tail * 2.4), -1.35 * tail, 0.55 * tail * tail)


func _physics_process(delta: float) -> void:
	_mind(delta)
	_show_dial()
	if veil != null:
		veil.emitting = mood == Mood.DROWSY and _drowsy > CLEARING_SECONDS
	_sound_angry(delta)
	if hum != null:
		var stirred: float = alarm if mood != Mood.DROWSY else -0.5
		hum.pitch_scale = lerpf(hum.pitch_scale, _hum_pitch * (1.0 + 0.45 * stirred), 6.0 * delta)
		hum.volume_db = lerpf(hum.volume_db, _hum_volume + 9.0 * stirred, 6.0 * delta)


func _sound_angry(delta: float) -> void:
	if angry == null or angry.stream == null:
		return
	angry.volume_db = lerpf(angry.volume_db, lerpf(ANGRY_DB.x, ANGRY_DB.y, sqrt(alarm)), 8.0 * delta)
	var heard: bool = alarm > 0.0 or angry.volume_db > ANGRY_DB.x + 2.0
	if angry.playing != heard:
		angry.playing = heard


func _mind(delta: float) -> void:
	if _is_smoked():
		_drowsy = DROWSY_SECONDS
	_drowsy = maxf(0.0, _drowsy - delta)
	if not guards:
		settle()
		return
	if _feed(delta):
		return
	if _drowsy > 0.0:
		mood = Mood.DROWSY
		alarm = 0.0
		return
	var away: float = global_position.distance_to(player.global_position) if player != null else INF
	var minded: bool = away < near + (LET_BE if alarm > 0.0 else 0.0) \
			and player.controls_enabled
	if not minded:
		alarm = maxf(0.0, alarm - delta)
		mood = Mood.LIFTED if alarm > 0.0 else Mood.SETTLED
		return
	alarm = minf(1.0, alarm + delta / warning_seconds)
	if alarm < 1.0:
		var rose: bool = mood != Mood.LIFTED and mood != Mood.STINGING
		mood = Mood.LIFTED
		_until_sting = STRIKE_SECONDS
		if rose:
			lifted.emit()
		return
	mood = Mood.STINGING
	_until_sting -= delta
	if _until_sting <= 0.0:
		_until_sting = sting_seconds
		stung.emit()


# Whether they're busy with something sweet.
func _feed(delta: float) -> bool:
	if is_instance_valid(_meal) and _meal.is_in_group(Smell.GROUP):
		_meal_left -= delta
		if _meal_left > 0.0:
			return true
		_meal.take()
	_meal = null
	if mood == Mood.FEEDING:
		settle()
	if appetite == null or player == null:
		return false
	var found: Smell = appetite.best(get_tree(), global_position, player.global_position,
			func(smell: Smell) -> bool:
				return smell.lying and smell.flat_distance(global_position) < SWEET_REACH)
	if found == null:
		return false
	_meal = found
	_meal.claimed = true
	_meal_seconds = appetite.seconds_for(found.item.item)
	_meal_left = _meal_seconds
	mood = Mood.FEEDING
	alarm = 0.0
	return true


func _is_smoked() -> bool:
	for node: Node in get_tree().get_nodes_in_group(HeatherSmoke.GROUP):
		var smoke: HeatherSmoke = node as HeatherSmoke
		if smoke.is_smoking() and smoke.at().distance_to(global_position) < SMOKE_REACH:
			return true
	return false


func _show_dial() -> void:
	_dial.global_position = global_position + Vector3.UP * DIAL_HEIGHT
	if mood == Mood.FEEDING and is_instance_valid(_meal):
		_dial.global_position = _meal.global_position + Vector3.UP * 1.4
	match mood:
		Mood.LIFTED:
			_dial.tell(SenseDial.Sign.UNSURE, alarm)
		Mood.STINGING:
			_dial.tell(SenseDial.Sign.ALERT, 1.0)
		Mood.FEEDING:
			_dial.tell(SenseDial.Sign.MEAL, _meal_left / _meal_seconds, _meal_left < 4.0)
		_:
			_dial.hide()


func _process(delta: float) -> void:
	var viewer: Camera3D = get_viewport().get_camera_3d()
	if not is_visible_in_tree() or (viewer != null
			and viewer.global_position.distance_to(global_position) > REACH):
		return
	_pace = move_toward(_pace, _pace_now(), 2.0 * delta)
	_time += delta * _pace
	var wanted: Vector3 = _middle_now()
	var way: Vector3 = wanted - _middle
	if mood == Mood.STINGING:
		# Always headed for you, even on the way out of a dart.
		way = _chest()
	if way.length() > 0.3:
		var turned: Vector3 = _heading.lerp(way.normalized(), 1.0 - exp(-5.0 * delta))
		if turned.length() > 0.05:
			_heading = turned.normalized()
	_middle = _middle.lerp(wanted, 1.0 - exp(-(9.0 if mood == Mood.STINGING else 2.2) * delta))
	var made: MultiMesh = _swarm.multimesh
	var home: Transform3D = global_transform.affine_inverse()
	for i: int in count:
		var to: Vector3 = _place_for(i)
		var luck: Vector3 = _luck[i]
		var before: Vector3 = _at[i]
		var keen: float = (2.0 + 3.5 * luck.x) * _keenness()
		_at[i] = before.lerp(to, 1.0 - exp(-keen * delta))
		var move: Vector3 = _at[i] - before
		var flat: Vector3 = Vector3(move.x, move.y * 0.45, move.z)
		var faced: Basis = Basis.looking_at(flat) if flat.slide(Vector3.UP).length() > 0.0004 \
				else Basis(Vector3.UP, luck.y * TAU + 0.4 * sin(_time + luck.z * 9.0))
		made.set_instance_transform(i, home * Transform3D(
				faced.scaled(Vector3.ONE * bee_size * (0.8 + 0.4 * luck.z)), _at[i]))


func _keenness() -> float:
	match mood:
		Mood.DROWSY:
			return 0.45
		Mood.STINGING:
			return 2.0
	return 1.0


# The way from the patch to the middle of whoever they're cross with.
func _chest() -> Vector3:
	return player.global_position + Vector3.UP * 1.1 - global_position


func _pace_now() -> float:
	match mood:
		Mood.DROWSY:
			return 0.3
		Mood.LIFTED:
			return 1.7
		Mood.STINGING:
			return 2.4
	return 1.0


# Where the crowd as a whole wants to be.
func _middle_now() -> Vector3:
	match mood:
		Mood.LIFTED:
			return global_position + Vector3.UP * lerpf(0.6, HANG, alarm)
		Mood.STINGING:
			# In and out: they dart, they don't cling, and they're on you as each sting lands.
			var dart: float = 0.88 + 0.12 * cos(TAU * _until_sting / sting_seconds)
			return global_position + (_chest() * dart).limit_length(LEASH)
		Mood.FEEDING:
			if is_instance_valid(_meal):
				return _meal.global_position + Vector3.UP * 0.12
	return global_position


# Where bee [param index] wants to be.
func _place_for(index: int) -> Vector3:
	var luck: Vector3 = _luck[index]
	var beat: float = luck.x * TAU
	var drift: Vector3 = Vector3(sin(_time * 1.1 + beat * 5.0) + 0.35 * sin(_time * 3.1 + beat),
			sin(_time * 1.7 + beat * 3.0), cos(_time * 0.9 + beat * 7.0)
			+ 0.35 * cos(_time * 2.7 + beat * 2.0)) * 0.74
	match mood:
		Mood.SETTLED:
			return global_position + (drift + luck * 0.6 - Vector3(0.3, -0.5, 0.3)) * spread
		Mood.DROWSY:
			# Down onto the flowers, but for one here and there that hasn't dropped off yet.
			if index % 10 == 0:
				return _seat(index) + Vector3.UP * 0.4 + drift * 0.25
			return _seat(index) + Vector3.UP * 0.008 * sin(_time + beat)
	var out: Vector3 = (luck * 2.0 - Vector3.ONE).limit_length(1.0)
	var circling: Vector3 = out.rotated(Vector3.UP, _time * (1.4 + luck.z) + beat)
	if mood == Mood.FEEDING:
		return _middle + circling * Vector3(0.8, 0.12, 0.8) + drift * 0.03
	var tail: Vector3 = comma(index, count)
	var thick: float = 0.62 if tail == Vector3.ZERO else lerpf(0.42, 0.1, -tail.y / 1.35)
	if mood == Mood.STINGING:
		# The comma stretches into a dart along the way they're going.
		tail = _heading * tail.y * 1.4
		thick *= 0.5
	return _middle + tail + circling * thick + drift * 0.1


func _seat(index: int) -> Vector3:
	if _seats.is_empty():
		_find_seats()
	return _seats[index]


# On top of a tuft of thyme for each of them. The bank slopes, so it goes by the mats.
func _find_seats() -> void:
	var mats: Array[MeshInstance3D] = []
	if flowers != null:
		for mat: Node in flowers.find_children("Mat*", "Node3D", false):
			for part: Node in mat.find_children("*", "MeshInstance3D", true, false):
				var mesh: MeshInstance3D = part as MeshInstance3D
				if mesh.global_position.distance_to(global_position) < SEAT_REACH:
					mats.append(mesh)
	var points: Dictionary[Mesh, PackedVector3Array] = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 908
	for i: int in count:
		var seat: Vector3 = global_position + (_luck[i] * 2.0 - Vector3.ONE) * spread
		if not mats.is_empty():
			var on: MeshInstance3D = mats[i % mats.size()]
			if not points.has(on.mesh):
				points[on.mesh] = on.mesh.get_faces()
			var tops: PackedVector3Array = points[on.mesh]
			if not tops.is_empty():
				# The highest of a handful: a flower, not a root.
				var best: Vector3 = tops[rng.randi() % tops.size()]
				for _try: int in 7:
					var other: Vector3 = tops[rng.randi() % tops.size()]
					if other.y > best.y:
						best = other
				seat = on.global_transform * best + Vector3.UP * 0.02
		_seats.append(seat)


func _build() -> void:
	_swarm = MultiMeshInstance3D.new()
	_swarm.name = "Bees"
	_swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swarm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_swarm.custom_aabb = AABB(Vector3(-14, -6, -14), Vector3(28, 14, 28))
	add_child(_swarm)
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = SHADER
	# The crowd reads as a crowd close to, where a line of bees has to be followed.
	look.set_shader_parameter(&"glow", 0.6)
	look.set_shader_parameter(&"glow_tint", AMBER)
	look.set_shader_parameter(&"glow_from", 2.5)
	look.set_shader_parameter(&"glow_full", 9.0)
	_swarm.material_override = look
	var made: MultiMesh = MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	var model: Node = BEE.instantiate()
	made.mesh = (model.find_children("*", "MeshInstance3D")[0] as MeshInstance3D).mesh
	model.free()
	made.instance_count = count
	_swarm.multimesh = made
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 907
	for i: int in count:
		_luck.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
		_at.append(global_position)
		_at[i] = _place_for(i)
		made.set_instance_custom_data(i, Color(1.0 if i % 3 == 0 else 0.0, 0.0, 0.0, rng.randf()))
