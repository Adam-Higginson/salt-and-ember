class_name HandCooking
extends Node3D
## The hands in cooking: whatever goes in a pot is lifted over it and tipped,
## shaken or poured in, where you can see it. Put one under a [Counter3D] (a
## [Hob] too) and it does this for everything used on a vessel there, and for the
## ladling out. The cooking itself is still the counter's.
##
## The parts ([method lift], [method shake], [method pour], [method lower]) can be
## called one by one for a scene of its own.

const Stream = preload("res://scripts/cleaning/pour.gd")
const TRICKLE: AudioStream = preload("res://assets/audio/water/brass_tap.ogg")
## Where on the ladle the hand closes, out from its cup and up; and how far to the cook's
## side of the pot everything is done, in metres.
const LADLE_GRIP: Vector2 = Vector2(0.063, 0.163)
const NEARER: float = 0.06
const PLOP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")

## Where the camera leans in from while your hands are busy, or none.
@export var shot: Marker3D
## How high over the counter's top the rim of the pot is, in metres.
@export var rim: float = 0.17
## Which side things come from, in this node's space: the side the cook stands.
@export var from_side: Vector3 = Vector3(0.0, 0.0, -1.0)
## Where the bowl is held to be ladled into, in this node's space: by the pot, on the
## cook's left.
@export var beside_pot: Vector3 = Vector3(0.0, 0.09, -0.3)
## What hangs in the way of [member shot], put out of sight while it's looked through.
@export var in_the_way: Array[Node3D] = []
## A step that slides out to stand on, for a stove too high for a child, and how far it
## slides, in this node's space. Without one the cook stands on the floor.
@export var step: Node3D
@export var step_slides: Vector3 = Vector3.ZERO
## Whether the step can be seen when nobody is on it: a stool by the stove, not a drawer.
@export var step_stays_out: bool = false
## How far from the pot the cook stands, in metres, and how far they lean in from there:
## the stove keeps their feet off, and a child's arm is only so long.
@export var stands_off: float = 0.46
@export var leans_in: float = 0.0

var busy: bool = false

var _stream: Stream
var _voice: AudioStreamPlayer3D
var _holds: Array[HandHold] = []
var _step_in: Vector3
var _came_from: Vector3
var _grip: Marker3D
var _grip_lies: Basis
var _cook: CharacterModel
## How far up the step has the cook, in metres.
var _lifted: float = 0.0


func _ready() -> void:
	_stream = Stream.new()
	add_child(_stream)
	_stream.layers |= 1
	_stream.drips.layers |= 1
	_stream.girth = 0.03
	_stream.flatness = 0.8
	_stream.throw = 0.05
	_stream.wander = 0.01
	_stream.bead = 0.0032
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 4.0
	_voice.max_polyphony = 3
	add_child(_voice)
	if step != null:
		_step_in = step.position
		step.visible = step_stays_out


# Being lifted wears off unless it's kept up (see [member CharacterModel.board_lift]).
func _process(_delta: float) -> void:
	if _lifted > 0.0 and is_instance_valid(_cook):
		_cook.board_lift = _lifted


## Puts [param item] in the pot by hand. Returns once it's in: the rules (what it
## becomes) are the caller's.
func add(player: Player3D, item: ItemInstance) -> void:
	await _begin(player)
	var thing: Node3D = ItemModel.build(item)
	await lift(player, thing)
	if item.item.liquid:
		await pour(item.item.color)
	else:
		await shake(item.item.color)
	await lower(thing)
	await _end(player)


## Slides [param item] in whole, for something that goes in as one piece: a fillet.
func drop_in(player: Player3D, item: ItemInstance) -> void:
	await _begin(player)
	var thing: Node3D = ItemModel.build(item)
	await lift(player, thing)
	var fall: Tween = create_tween().set_parallel()
	for hold: HandHold in _holds:
		fall.tween_property(hold, ^"amount", 0.0, 0.3)
	fall.tween_property(thing, ^"position", _near(rim - 0.09), 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	_plop(-7.0, 0.8)
	thing.hide()
	_let_go()
	thing.queue_free()
	await _wait(0.4)
	await _end(player)


## Ladles [param colour] into [param bowl], held up beside the pot in the left hand.
func ladle(player: Player3D, bowl: Node3D, colour: Color) -> void:
	await _begin(player)
	add_child(bowl)
	bowl.position = beside_pot + from_side * 0.2 + Vector3.DOWN * 0.25
	var spoon: Node3D = _make_ladle()
	add_child(spoon)
	spoon.position = from_side * 0.3 + Vector3.UP * (rim - 0.1)
	var soup: MeshInstance3D = _make_puddle(colour)
	bowl.add_child(soup)
	# Fingers under the bowl, and round the top of the ladle.
	var ahead: Vector3 = -from_side
	_hold(player, true, bowl, Vector3.DOWN * 0.02 + from_side * 0.03, ahead, Vector3.UP, HandHold.CUPPED)
	if not _holds.is_empty():
		# Elbow back by the ribs, so the arm comes in under the bowl.
		_holds[0].elbow_pole = Vector3(-0.35, -1.0, 0.8)
	var fist: Marker3D = _hold(player, false, spoon, LADLE_GRIP.x * from_side + LADLE_GRIP.y * Vector3.UP, ahead,
			Vector3.UP.cross(ahead), HandHold.FIST)
	var up: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	up.tween_property(bowl, ^"position", beside_pot, 0.5)
	up.tween_property(spoon, ^"position", _near(rim + 0.1), 0.5)
	await up.finished
	# It tips about the way the cook faces, its shaft coming to the hand and not away.
	var towards: float = -signf(beside_pot.dot(ahead.cross(Vector3.UP)))
	var tipped: Basis = Basis(ahead, towards * 0.65)
	var held: Basis = fist.basis if fist != null else Basis()
	var rolled: Basis = Basis(ahead, -towards * 0.35) * held
	var pours: Vector3 = beside_pot + Vector3.UP * 0.13
	for i: int in 2:
		await _along(spoon, [_near(rim - 0.05), _near(rim + 0.1), pours], 1.05)
		_plop(-14.0, 0.9 + 0.1 * i)
		_stream.be(colour)
		var tip: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		tip.tween_property(spoon, ^"basis", tipped, 0.18)
		if fist != null:
			tip.parallel().tween_property(fist, ^"basis", rolled, 0.18)
		var fill: Tween = create_tween().set_parallel()
		fill.tween_property(soup, ^"position:y", 0.03 + 0.016 * i, 0.5).set_delay(0.15)
		fill.tween_property(soup, ^"scale", Vector3.ONE * (0.72 + 0.28 * i), 0.5).set_delay(0.15)
		await _run(0.4, 0.5, pours + Vector3.DOWN * 0.01, beside_pot.y + 0.03)
		var back: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		back.tween_property(spoon, ^"basis", Basis(), 0.2)
		if fist != null:
			back.parallel().tween_property(fist, ^"basis", held, 0.2)
	var down: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	down.tween_property(spoon, ^"position", from_side * 0.34 + Vector3.UP * (rim - 0.16), 0.45)
	down.tween_property(bowl, ^"position", beside_pot + from_side * 0.2 + Vector3.DOWN * 0.22, 0.45)
	for hold: HandHold in _holds:
		down.tween_property(hold, ^"amount", 0.0, 0.25).set_delay(0.25)
	await down.finished
	_let_go()
	spoon.queue_free()
	bowl.queue_free()
	await _end(player)


## Lifts [param thing] from the cook's side, over the pot, and tips it: in the right hand.
func lift(player: Player3D, thing: Node3D) -> void:
	add_child(thing)
	_tip(0.0, thing)
	# From the right of it, as you'd pick up a mug.
	var right: Vector3 = Vector3.UP.cross(from_side)
	_grip = _hold(player, false, thing, right * maxf(_half_width(thing, right) - 0.022, 0.01),
			-from_side, -right, HandHold.CUPPED)
	if _grip != null:
		_grip_lies = _grip.basis
	var up: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	up.tween_interval(0.12)
	up.tween_method(_tip.bind(thing), 0.0, 1.0, 0.85)
	await up.finished


## Three shakes, and what's in it falls in bits of [param colour].
func shake(colour: Color) -> void:
	var bits: CPUParticles3D = CPUParticles3D.new()
	bits.amount = 34
	bits.lifetime = 0.2
	bits.direction = Vector3.DOWN
	bits.spread = 10.0
	bits.initial_velocity_min = 0.3
	bits.initial_velocity_max = 0.6
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bits.emission_sphere_radius = 0.035
	bits.angle_max = 360.0
	var piece: BoxMesh = BoxMesh.new()
	piece.size = Vector3(0.016, 0.011, 0.014)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = colour
	paint.roughness = 0.6
	piece.material = paint
	bits.mesh = piece
	add_child(bits)
	bits.position = _over()
	for i: int in 3:
		_plop(-17.0, 1.3 + 0.12 * i)
		await _wait(0.32)
	bits.emitting = false
	await _wait(0.25)
	bits.queue_free()


## Pours a second and a half of [param colour].
func pour(colour: Color) -> void:
	_stream.be(colour)
	await _run(1.4, 0.6, _over(), 0.07)


## Puts [param thing] away again, empty.
func lower(thing: Node3D) -> void:
	thing.hide()
	if not _holds.is_empty():
		var off: Tween = create_tween().set_parallel()
		for hold: HandHold in _holds:
			off.tween_property(hold, ^"amount", 0.0, 0.3)
		await off.finished
	_let_go()
	thing.queue_free()


func _over() -> Vector3:
	return _near(rim + 0.09)


# Over the cook's half of the pot, [param height] up.
func _near(height: float) -> Vector3:
	return from_side * NEARER + Vector3.UP * height


func _half_width(thing: Node3D, across: Vector3) -> float:
	var widest: float = 0.0
	for node: Node in thing.find_children("*", "VisualInstance3D", true, false):
		var part: VisualInstance3D = node as VisualInstance3D
		var box: AABB = thing.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		widest = maxf(widest, box.get_support(across).dot(across))
	return widest


# Up from beside the cook's hip in an arc, then tipped about its lip, which stays over the pot.
func _tip(share: float, thing: Node3D) -> void:
	var axis: Vector3 = Vector3.UP.cross(-from_side).normalized()
	var over: float = smoothstep(0.45, 1.0, share)
	var up: float = sin(minf(share / 0.7, 1.0) * PI * 0.5)
	thing.transform = Transform3D(Basis(axis, over * 1.7), _over()
			+ from_side * lerpf(0.26, 0.07, smoothstep(0.1, 0.9, share))
			+ from_side.cross(Vector3.UP) * -0.1 * (1.0 - over)
			+ Vector3.UP * lerpf(-0.38, 0.05, up))
	if is_instance_valid(_grip) and _grip.get_parent() == thing:
		# A wrist only turns so far: the rest of the tip is in the fingers.
		_grip.basis = Basis(axis, -over * 1.1) * _grip_lies


# Puts one of the cook's hands to [param thing]: where on it, which way the fingers point
# and which way the palm faces.
func _hold(player: Player3D, left: bool, thing: Node3D, at: Vector3, fingers: Vector3,
		palm: Vector3, curl: Vector3) -> Marker3D:
	var model: CharacterModel = _model_of(player)
	if model == null or model.skeleton == null:
		return null
	var grip: Marker3D = Marker3D.new()
	thing.add_child(grip)
	grip.position = at
	grip.basis = Basis(fingers.cross(palm), fingers, palm).orthonormalized()
	var hand: HandHold = HandHold.take(model, left, grip)
	hand.curl = curl
	hand.body = model
	hand.elbow_pole = Vector3(-0.6 if left else 0.6, -0.8, 0.3)
	hand.amount = 0.0
	create_tween().tween_property(hand, ^"amount", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	_holds.append(hand)
	return grip


func _let_go() -> void:
	for hold: HandHold in _holds:
		if is_instance_valid(hold):
			if is_instance_valid(hold.at):
				hold.at.queue_free()
			hold.queue_free()
	_holds.clear()


func _model_of(player: Player3D) -> CharacterModel:
	return player.get_node_or_null(^"Model/Character") as CharacterModel


## Puts [param cook] at the pot at once, up on the step, or takes them down
## again: for somebody else's turn with the spoon, behind a cut. The caller puts
## them back where they were.
func place_cook(cook: Node3D, model: CharacterModel, up: bool) -> void:
	var lifted: float = 0.0
	if step != null:
		step.visible = up or step_stays_out
		step.position = _step_in + (step_slides if up else Vector3.ZERO)
		step.reset_physics_interpolation()
	if up:
		var floor_at: float = cook.global_position.y
		var stand: Vector3 = to_global(from_side * stands_off)
		stand.y = floor_at
		cook.global_position = stand
		if step != null:
			lifted = maxf(step.global_position.y - floor_at, 0.0)
	_cook = model
	_lifted = lifted
	model.board_lift = lifted
	model.position.z = -leans_in if up else 0.0


# Up to the pot, on to the step, and what was carried is what the hands now show.
func _begin(player: Player3D) -> void:
	busy = true
	player.controls_enabled = false
	player.reset_motion()
	player.face_towards(global_position)
	_set_aside(player, true)
	if shot != null:
		player.camera_rig.hold_shot(shot)
		for thing: Node3D in in_the_way:
			thing.hide()
	_came_from = player.global_position
	await _climb_up(player, true)


func _end(player: Player3D) -> void:
	if is_instance_valid(player):
		if shot != null:
			player.camera_rig.release_shot()
		await _climb_up(player, false)
	busy = false
	for thing: Node3D in in_the_way:
		thing.show()
	if not is_instance_valid(player):
		return
	_set_aside(player, false)
	player.reset_motion()
	player.controls_enabled = true


func _set_aside(player: Player3D, aside: bool) -> void:
	var duellist: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	if duellist != null:
		duellist.knife_put_by = aside
	for node: Node in player.find_children("*", "Node3D", true, false):
		if node is CarriedStack3D:
			(node as CarriedStack3D).put_aside = aside


func _climb_up(player: Player3D, up: bool) -> void:
	if step == null:
		return
	var model: CharacterModel = _model_of(player)
	var floor_at: float = player.global_position.y
	var stand: Vector3 = to_global(from_side * stands_off)
	stand.y = floor_at
	step.show()
	var go: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	go.tween_property(step, ^"position", _step_in + (step_slides if up else Vector3.ZERO), 0.4) \
			.set_delay(0.0 if up else 0.2)
	go.tween_property(player, ^"global_position", stand if up else _came_from, 0.42)
	if model != null:
		var tread: float = maxf(step.global_position.y - floor_at, 0.0)
		_cook = model
		go.tween_property(self, ^"_lifted", tread if up else 0.0, 0.3) \
				.set_delay(0.12 if up else 0.0)
		go.tween_property(model, ^"position:z", -leans_in if up else 0.0, 0.4)
	await go.finished
	if not up:
		step.visible = step_stays_out


# Lets it run from [param from] down to [param to], the height of what it falls into.
func _run(seconds: float, rate: float, from: Vector3, to: float) -> void:
	_stream.ends_at = to
	_stream.cut_at = to
	_voice.stream = TRICKLE
	_voice.volume_db = -14.0
	_voice.pitch_scale = 0.8
	_voice.play()
	_stream.advance(from, 0.0, 0.0, 0.0)
	var gone: float = 0.0
	while gone < seconds:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		gone += delta
		_stream.advance(from, rate * smoothstep(0.0, 0.15, gone)
				* (1.0 - smoothstep(seconds - 0.2, seconds, gone)), 0.0, delta)
	_voice.stop()
	for i: int in 20:
		await get_tree().process_frame
		_stream.advance(from, 0.0, 0.0, get_process_delta_time())
	_stream.clear()


func _along(spoon: Node3D, way: Array[Vector3], seconds: float) -> void:
	var go: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	for to: Vector3 in way:
		go.tween_property(spoon, ^"position", to, seconds / way.size())
	await go.finished


# The soup coming up the bowl.
func _make_puddle(colour: Color) -> MeshInstance3D:
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 0.075
	disc.bottom_radius = 0.06
	disc.height = 0.006
	var wet: StandardMaterial3D = StandardMaterial3D.new()
	wet.albedo_color = colour
	wet.roughness = 0.2
	disc.material = wet
	var puddle: MeshInstance3D = MeshInstance3D.new()
	puddle.mesh = disc
	puddle.position.y = 0.018
	puddle.scale = Vector3.ONE * 0.01
	return puddle


func _make_ladle() -> Node3D:
	var ladle_: Node3D = Node3D.new()
	var tin: StandardMaterial3D = StandardMaterial3D.new()
	tin.albedo_color = Color(0.36, 0.33, 0.32)
	tin.metallic = 0.5
	tin.roughness = 0.5
	var cup: SphereMesh = SphereMesh.new()
	cup.radius = 0.042
	cup.height = 0.042
	cup.is_hemisphere = true
	cup.material = tin
	var handle: CylinderMesh = CylinderMesh.new()
	handle.top_radius = 0.007
	handle.bottom_radius = 0.007
	handle.height = 0.26
	handle.material = tin
	var bowl: MeshInstance3D = MeshInstance3D.new()
	bowl.mesh = cup
	bowl.rotation.x = PI
	var stem: MeshInstance3D = MeshInstance3D.new()
	stem.mesh = handle
	stem.position = from_side * 0.05 + Vector3.UP * 0.12
	stem.rotation = Vector3.UP.cross(from_side) * 0.3
	ladle_.add_child(bowl)
	ladle_.add_child(stem)
	return ladle_


func _plop(db: float, pitch: float) -> void:
	_voice.stream = PLOP
	_voice.volume_db = db
	_voice.pitch_scale = pitch
	_voice.play()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
