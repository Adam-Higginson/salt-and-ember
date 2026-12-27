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
## The little pan solid things are tipped from, where there is one: how wide it is, how
## deep, and how far out along its handle the hand closes, in metres.
const PAN_RADIUS: float = 0.062
const PAN_DEPTH: float = 0.02
const PAN_GRIP: float = 0.05
## From the wrist to the pan's handle, along the fingers and out from the palm (see [HandHold]).
const PAN_PALM_ALONG: float = 0.045
const PAN_PALM_OUT: float = 0.03
## How much smaller food is, to lie in it.
const PAN_FOOD: float = 0.65
const PLOP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
## Seconds a hand takes to close on what it is given: nothing is seen until it has, or it
## would hang in the air.
const TAKES: float = 0.16

## Where the camera leans in from while your hands are busy, or none.
@export var shot: Marker3D
## How high over the counter's top the rim of the pot is, in metres.
@export var rim: float = 0.17
## Which side things come from, in this node's space: the side the cook stands.
@export var from_side: Vector3 = Vector3(0.0, 0.0, -1.0)
## Where the bowl is held to be ladled into, in this node's space: by the pot, on the
## cook's left.
@export var beside_pot: Vector3 = Vector3(0.0, 0.09, -0.3)
## Where the bowl is held for ladling, from where it would sit beside the pot: up and in,
## so a short arm reaches under it.
@export var ladle_reach: Vector3 = Vector3.ZERO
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
## Whether solid things go to the pot in a little pan held by its handle, rather
## than balanced on an open hand.
@export var uses_pan: bool = false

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
# The pan in the fist, and the rig whose fist it is.
var _pan: Node3D
var _pan_rig: Skeleton3D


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
	var thing: Node3D = _to_carry(item)
	await lift(player, thing)
	if item.item.liquid:
		await pour(item.item.color)
	else:
		await shake(item.item.color)
	if item.item.liquid or item.is_vessel() or thing.has_meta(&"pan"):
		await lower(thing)
	else:
		await _let_fall(thing)
	await _end(player)


## Slides [param item] in whole, for something that goes in as one piece: a fillet.
func drop_in(player: Player3D, item: ItemInstance) -> void:
	await _begin(player)
	var thing: Node3D = _to_carry(item)
	await lift(player, thing)
	var piece: Node3D = thing.get_node_or_null(^"Look/Food") as Node3D
	if thing.has_meta(&"pan") and piece != null:
		# It slides off; the pan stays in your hand and goes back.
		piece.reparent(self)
		var slide: Tween = create_tween()
		slide.tween_property(piece, ^"position", _near(rim - 0.09), 0.3) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await slide.finished
		_plop(-7.0, 0.8)
		piece.queue_free()
		await lower(thing)
		await _wait(0.2)
		await _end(player)
		return
	await _let_fall(thing)
	await _wait(0.4)
	await _end(player)


# Lets go of [param thing] over the pot, and it drops in.
func _let_fall(thing: Node3D) -> void:
	for hold: HandHold in _holds:
		# The hand opens where it is: it doesn't follow it down.
		if is_instance_valid(hold.at):
			hold.at.reparent(self)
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


## Ladles [param colour] into [param bowl], held up beside the pot in the left hand.
func ladle(player: Player3D, bowl: Node3D, colour: Color) -> void:
	await _begin(player)
	add_child(bowl)
	var held_at: Vector3 = beside_pot + ladle_reach
	bowl.position = held_at + from_side * 0.2 + Vector3.DOWN * 0.25
	var spoon: Node3D = _make_ladle()
	add_child(spoon)
	spoon.position = from_side * 0.3 + Vector3.UP * (rim - 0.1)
	var soup: MeshInstance3D = _make_puddle(colour)
	bowl.add_child(soup)
	_show_when_held(bowl)
	_show_when_held(spoon)
	# Fingers under the bowl, and round the top of the ladle.
	var ahead: Vector3 = -from_side
	_hold(player, true, bowl, Vector3.DOWN * 0.02 + from_side * 0.03, ahead, Vector3.UP, HandHold.CUPPED)
	if not _holds.is_empty():
		# Elbow back by the ribs, so the arm comes in under the bowl.
		_holds[0].elbow_pole = Vector3(-0.35, -1.0, 0.8)
	var fist: Marker3D = _hold(player, false, spoon, LADLE_GRIP.x * from_side + LADLE_GRIP.y * Vector3.UP, ahead,
			Vector3.UP.cross(ahead), HandHold.FIST)
	var up: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	up.tween_property(bowl, ^"position", held_at, 0.5)
	up.tween_property(spoon, ^"position", _near(rim + 0.1), 0.5)
	await up.finished
	# It tips about the way the cook faces, its shaft coming to the hand and not away.
	var towards: float = -signf(beside_pot.dot(ahead.cross(Vector3.UP)))
	var tipped: Basis = Basis(ahead, towards * 0.65)
	var held: Basis = fist.basis if fist != null else Basis()
	var rolled: Basis = Basis(ahead, -towards * 0.35) * held
	var pours: Vector3 = held_at + Vector3.UP * 0.13
	# Over the pot, and high enough to clear the bowl's rim on the way across.
	var high: Vector3 = _near(maxf(rim + 0.1, held_at.y + 0.17))
	for i: int in 2:
		var way: Array[Vector3] = [_near(rim - 0.05), high, pours]
		if i > 0:
			way.push_front(high)
		await _along(spoon, way, 1.05)
		_plop(-14.0, 0.9 + 0.1 * i)
		_stream.be(colour)
		var tip: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		tip.tween_property(spoon, ^"basis", tipped, 0.18)
		if fist != null:
			tip.parallel().tween_property(fist, ^"basis", rolled, 0.18)
		var fill: Tween = create_tween().set_parallel()
		fill.tween_property(soup, ^"position:y", 0.03 + 0.016 * i, 0.5).set_delay(0.15)
		fill.tween_property(soup, ^"scale", Vector3.ONE * (0.72 + 0.28 * i), 0.5).set_delay(0.15)
		await _run(0.4, 0.5, pours + Vector3.DOWN * 0.01, held_at.y + 0.03)
		var back: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		back.tween_property(spoon, ^"basis", Basis(), 0.2)
		if fist != null:
			back.parallel().tween_property(fist, ^"basis", held, 0.2)
	await _along(spoon, [high], 0.3)
	var down: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	down.tween_property(spoon, ^"position", from_side * 0.34 + Vector3.UP * (rim - 0.16), 0.45)
	down.tween_property(bowl, ^"position", held_at + from_side * 0.2 + Vector3.DOWN * 0.22, 0.45)
	await down.finished
	spoon.hide()
	bowl.hide()
	await _open_hands()
	spoon.queue_free()
	bowl.queue_free()
	await _end(player)


## Lifts [param thing] from the cook's side, over the pot, and tips it: in the right hand.
func lift(player: Player3D, thing: Node3D) -> void:
	add_child(thing)
	_show_when_held(thing)
	_tip(0.0, thing)
	var right: Vector3 = Vector3.UP.cross(from_side)
	if thing.has_meta(&"pan"):
		# A fist round the handle, knuckles up.
		_grip = _hold(player, false, thing,
				right * (PAN_RADIUS + PAN_GRIP) + Vector3.UP * PAN_DEPTH * 0.7,
				-from_side, Vector3.DOWN, HandHold.FIST)
		if _grip != null:
			# Where these hands' own fingers close: measured, so the handle is inside
			# the fist and not under it.
			_holds[-1].palm_along = PAN_PALM_ALONG
			_holds[-1].palm_out = PAN_PALM_OUT
			_seat(player, thing)
	else:
		# From the right of it, as you'd pick up a mug.
		_grip = _hold(player, false, thing,
				right * maxf(_half_width(thing, right) - 0.022, 0.01),
				-from_side, -right, HandHold.CUPPED)
	if _grip != null:
		_grip_lies = _grip.basis
	var up: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	up.tween_interval(0.12)
	up.tween_method(_tip.bind(thing), 0.0, 1.0, 0.85)
	await up.finished


# An arm can stop a few centimetres short of where the handle was meant to be.
# Each frame the pan is drawn where the fist really ended up, so it never leaves it.
func _seat(player: Player3D, thing: Node3D) -> void:
	_pan = thing
	_pan_rig = _model_of(player).skeleton
	_pan_rig.skeleton_updated.connect(_follow_fist)


func _follow_fist() -> void:
	if not is_instance_valid(_pan) or not is_instance_valid(_grip) or _holds.is_empty():
		return
	var look: Node3D = _pan.get_node_or_null(^"Look") as Node3D
	var bone: int = _pan_rig.find_bone(_holds[0].hand_bone)
	if look == null or bone < 0:
		return
	var wrist: Vector3 = _pan_rig.global_transform * _pan_rig.get_bone_global_pose(bone).origin
	var lie: Basis = _grip.global_basis.orthonormalized()
	var fist: Vector3 = wrist + lie.y * PAN_PALM_ALONG + lie.z * PAN_PALM_OUT
	look.global_position = _pan.global_position + fist - _grip.global_position
	# Not before the hand is there to take it: it would hang in the air.
	look.visible = _holds[0].amount > 0.75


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


## Takes [param thing] back down the way it came, empty, and puts it away.
func lower(thing: Node3D) -> void:
	# Shaken out of the pan, if it was in one.
	var food: Node3D = thing.get_node_or_null(^"Look/Food") as Node3D
	if food != null:
		food.hide()
	var back: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	back.tween_method(_tip.bind(thing), 1.0, 0.0, 0.55)
	await back.finished
	thing.hide()
	await _open_hands()
	thing.queue_free()


# The hands leave what they held, and are the cook's own again.
func _open_hands() -> void:
	if not _holds.is_empty():
		var off: Tween = create_tween().set_parallel()
		for hold: HandHold in _holds:
			off.tween_property(hold, ^"amount", 0.0, 0.3)
		await off.finished
	_let_go()


func _show_when_held(thing: Node3D) -> void:
	thing.hide()
	create_tween().tween_callback(thing.show).set_delay(TAKES)


# What's lifted for [param item]: itself, or in the little pan.
func _to_carry(item: ItemInstance) -> Node3D:
	if not uses_pan or item.item.liquid or item.is_vessel():
		return ItemModel.build(item)
	var pan: Node3D = _make_pan()
	var piece: Node3D = ItemModel.food(item.item, ItemModel.FOOD_SIZE, item.item.laid_out_path)
	piece.name = "Food"
	piece.scale = Vector3.ONE * PAN_FOOD
	piece.position.y = 0.006
	pan.get_node(^"Look").add_child(piece)
	return pan


# Copper, like the kitchen's own, with a wooden handle to the cook's right.
func _make_pan() -> Node3D:
	var pan: Node3D = Node3D.new()
	pan.name = "Pan"
	pan.set_meta(&"pan", true)
	var look: Node3D = Node3D.new()
	look.name = "Look"
	pan.add_child(look)
	var copper: StandardMaterial3D = StandardMaterial3D.new()
	copper.albedo_color = Color(0.78, 0.42, 0.24)
	copper.metallic = 0.7
	copper.roughness = 0.38
	copper.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.2, 0.1)
	wood.roughness = 0.7
	var base: CylinderMesh = CylinderMesh.new()
	base.top_radius = PAN_RADIUS * 0.82
	base.bottom_radius = PAN_RADIUS * 0.82
	base.height = 0.006
	base.material = copper
	var wall: CylinderMesh = CylinderMesh.new()
	wall.top_radius = PAN_RADIUS
	wall.bottom_radius = PAN_RADIUS * 0.82
	wall.height = PAN_DEPTH
	wall.cap_top = false
	wall.cap_bottom = false
	wall.material = copper
	var right: Vector3 = Vector3.UP.cross(from_side)
	var handle: CylinderMesh = CylinderMesh.new()
	handle.top_radius = 0.011
	handle.bottom_radius = 0.009
	handle.height = PAN_GRIP + 0.05
	handle.material = wood
	var bottom: MeshInstance3D = MeshInstance3D.new()
	bottom.mesh = base
	bottom.position.y = 0.003
	var sides: MeshInstance3D = MeshInstance3D.new()
	sides.mesh = wall
	sides.position.y = PAN_DEPTH * 0.5
	var stick: MeshInstance3D = MeshInstance3D.new()
	stick.mesh = handle
	stick.basis = Basis(Vector3.UP.cross(right).normalized(), -PI * 0.5)
	stick.position = right * (PAN_RADIUS + handle.height * 0.5 - 0.004) + Vector3.UP * PAN_DEPTH * 0.7
	look.add_child(bottom)
	look.add_child(sides)
	look.add_child(stick)
	return pan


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
	if is_instance_valid(_pan_rig) and _pan_rig.skeleton_updated.is_connected(_follow_fist):
		_pan_rig.skeleton_updated.disconnect(_follow_fist)
	_pan = null
	for hold: HandHold in _holds:
		if is_instance_valid(hold):
			if is_instance_valid(hold.at):
				hold.at.queue_free()
			hold.queue_free()
	_holds.clear()


func _model_of(player: Player3D) -> CharacterModel:
	return player.get_node_or_null(^"Model/Character") as CharacterModel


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
