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
const PLOP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")

## Where the camera leans in from while your hands are busy, or none.
@export var shot: Marker3D
## How high over the counter's top the rim of the pot is, in metres.
@export var rim: float = 0.17
## Which side things come from, in this node's space.
@export var from_side: Vector3 = Vector3(0.0, 0.0, -1.0)
## Where a bowl is held to be ladled into, in this node's space: on its foot, by the pot.
@export var beside_pot: Vector3 = Vector3(0.0, 0.09, -0.3)

## What hangs in the way of [member shot], put out of sight while it's looked through.
@export var in_the_way: Array[Node3D] = []

var busy: bool = false

var _stream: Stream
var _voice: AudioStreamPlayer3D
var _hand: HandHold
var _grip: Marker3D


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


## Puts [param item] in the pot by hand. Returns once it's in: the rules (what it
## becomes) are the caller's.
func add(player: Player3D, item: ItemInstance) -> void:
	_begin(player)
	var thing: Node3D = ItemModel.build(item)
	await lift(player, thing)
	if item.item.liquid:
		await pour(item.item.color)
	else:
		await shake(item.item.color)
	await lower(thing)
	_end(player)


## Ladles [param colour] into [param bowl], which is held up beside the pot.
func ladle(player: Player3D, bowl: Node3D, colour: Color) -> void:
	_begin(player)
	add_child(bowl)
	var beside: Vector3 = beside_pot
	var spoon: Node3D = _make_ladle()
	add_child(spoon)
	for i: int in 2:
		await _along(spoon, [Vector3(0, rim + 0.24, 0), Vector3(0, rim - 0.05, 0),
				Vector3(0, rim + 0.16, 0), beside + Vector3.UP * 0.16], 1.0, bowl, beside)
		_plop(-14.0, 0.9 + 0.1 * i)
		_stream.be(colour)
		await _run(0.35, 0.5, beside + Vector3.UP * 0.12)
	spoon.queue_free()
	bowl.queue_free()
	_end(player)


## Lifts [param thing] over the pot and tips it, held in the right hand.
func lift(player: Player3D, thing: Node3D) -> void:
	add_child(thing)
	_hold(player, thing)
	var up: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	up.tween_method(_tip.bind(thing), 0.0, 1.0, 0.8)
	_tip(0.0, thing)
	await up.finished


## Three shakes, and what's in it falls in bits of [param colour].
func shake(colour: Color) -> void:
	var bits: CPUParticles3D = CPUParticles3D.new()
	bits.amount = 34
	bits.lifetime = 0.3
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
	await _run(1.4, 0.6, _over())


## Puts [param thing] away again, empty.
func lower(thing: Node3D) -> void:
	thing.hide()
	if is_instance_valid(_hand):
		var off: Tween = create_tween()
		off.tween_property(_hand, ^"amount", 0.0, 0.3)
		await off.finished
	_let_go()
	thing.queue_free()


func _over() -> Vector3:
	return from_side * 0.04 + Vector3.UP * (rim + 0.13)


func _tip(share: float, thing: Node3D) -> void:
	# Tipped about its lip, which stays over the pot.
	var axis: Vector3 = Vector3.UP.cross(-from_side).normalized()
	var lean: Basis = Basis(axis, share * 1.7)
	thing.transform = Transform3D(lean,
			_over() + from_side * lerpf(0.34, 0.07, share) + Vector3.UP * lerpf(-0.08, 0.05, share))


func _hold(player: Player3D, thing: Node3D) -> void:
	var model: CharacterModel = player.get_node_or_null(^"Model/Character") as CharacterModel
	if model == null or model.skeleton == null:
		return
	_grip = Marker3D.new()
	thing.add_child(_grip)
	_grip.position = from_side * 0.05
	var palm: Vector3 = Vector3.UP
	_grip.basis = Basis(-from_side.cross(palm), -from_side, palm).orthonormalized()
	_hand = HandHold.take(model, false, _grip)
	_hand.curl = HandHold.CUPPED
	_hand.body = model
	_hand.elbow_pole = Vector3(0.6, -0.8, 0.3)


func _let_go() -> void:
	if is_instance_valid(_hand):
		_hand.queue_free()
	if is_instance_valid(_grip):
		_grip.queue_free()


func _begin(player: Player3D) -> void:
	busy = true
	player.controls_enabled = false
	player.reset_motion()
	player.face_towards(global_position)
	if shot != null:
		player.camera_rig.hold_shot(shot)
		for thing: Node3D in in_the_way:
			thing.hide()


func _end(player: Player3D) -> void:
	busy = false
	for thing: Node3D in in_the_way:
		thing.show()
	if not is_instance_valid(player):
		return
	player.controls_enabled = true
	if shot != null:
		player.camera_rig.release_shot()


func _run(seconds: float, rate: float, from: Vector3) -> void:
	_stream.ends_at = -INF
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


func _along(spoon: Node3D, way: Array[Vector3], seconds: float, bowl: Node3D, beside: Vector3) -> void:
	var go: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	bowl.position = beside
	spoon.position = way[0]
	for to: Vector3 in way.slice(1):
		go.tween_property(spoon, ^"position", to, seconds / (way.size() - 1))
	await go.finished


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
