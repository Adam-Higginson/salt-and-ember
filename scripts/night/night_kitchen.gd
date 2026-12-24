extends Node3D
## Hot chocolate at Nell's range (#834). The pot is an ordinary cooking pot with
## the fire under it, so milk and chocolate become a drink by the same rules as
## any dish. Then it is poured, slowly, into three mugs. No score and no stars.

const NightStage = preload("res://scripts/night/night_stage.gd")
const Props = preload("res://scripts/night/night_props.gd")
const Pour = preload("res://scripts/cleaning/pour.gd")
const PotDrink = preload("res://scripts/night/pot_drink.gd")
const PaintedProp = preload("res://scripts/art/painted_prop.gd")
## The bottle with its cloth off, for pouring.
const MILK_OPEN: PackedScene = preload("res://assets/placeholder/night/milk_open.glb")
const POT: Item = preload("res://data/items/saucepan.tres")
const MILK: Item = preload("res://data/items/milk.tres")
const TIN: Item = preload("res://data/items/chocolate.tres")
const FIRE: Element = preload("res://data/elements/fire.tres")
const TRICKLE: AudioStream = preload("res://assets/audio/water/brass_tap.ogg")
const PLOP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")

## The front of the range, and the middle of the pot's rolled rim.
const AT_RANGE: Vector3 = Vector3(2.04, 0.98, 2.4)
const RIM: float = 0.155
## Where a hand closes on one of the pot's ears: the bar of it, a hair further out so that
## no knuckle reaches the pot. And half how thick the bar is.
const EAR: Vector3 = Vector3(0.1685, 0.143, 0.0)
const EAR_THICK: float = 0.0075
const RIM_RADIUS: float = 0.128
## Half as wide as the sheet that runs over the lip at its fullest.
const LIP_WIDTH: float = 0.026
const EMPTY: Color = Color(0.03, 0.045, 0.085)
## How high the drink stands in the pot, and how much each mug takes off it.
const LEVEL: float = 0.126
const A_MUG: float = 0.011
## How far over the lip the drink stands when it runs at its fullest.
const HEAD: float = 0.02
## Enough to carry the pot over the mugs, in metres.
const CLEAR: float = 0.088
const POUR_SECONDS: float = 3.6
const ENOUGH: float = 0.78

var stage: NightStage
var _pot: ItemInstance = ItemInstance.new(POT)
var _feel: PanFeel
var _model: Node3D
var _drink: MeshInstance3D
var _stood: Transform3D
var _was_drink: Material
var _was_height: float
var _was_mesh: Mesh
var _poured: PotDrink
var _cooking: bool = false
var _creaked: bool = false
var _stream: Pour
var _trickle: AudioStreamPlayer
var _hands: Array[HandHold] = []


## Puts [param item] in the player's toolbar, with whatever they were holding
## still in their hand. With no room it is simply carried.
static func pocket(player: Player3D, item: Item) -> void:
	var held: int = player.toolbar.selected_index
	if player.toolbar.add(ItemInstance.new(item)):
		player.toolbar.select(held)


static func empty_pockets(player: Player3D) -> void:
	for i: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(i)
		if held != null and held.item in [MILK, TIN]:
			player.toolbar.take_item(i)


func setup(on: NightStage) -> void:
	stage = on
	_model = stage.house.get_node(^"Dressing/Hearth/BlueStewPot") as Node3D
	_stood = _model.global_transform
	_drink = _model.get_node(^"Stock") as MeshInstance3D
	_was_drink = _drink.material_override
	_was_height = _drink.position.y
	_was_mesh = _drink.mesh
	_drink.material_override = Props.chocolate(9.0)
	_colour(EMPTY, 0.0)
	_pot.contents.add_element(FIRE)
	_stream = Pour.new()
	add_child(_stream)
	_stream.layers |= 1
	_stream.drips.layers |= 1
	# Its throw is along +Z. Here that is away from whoever is pouring.
	_stream.rotation.y = PI
	_stream.girth = 0.034
	_stream.flatness = 0.8
	_stream.throw = 0.07
	_stream.wander = 0.012
	_stream.bead = 0.0032
	_trickle = AudioStreamPlayer.new()
	_trickle.stream = TRICKLE
	add_child(_trickle)


func _exit_tree() -> void:
	_let_go()
	if is_instance_valid(_model):
		_model.global_transform = _stood
		_drink.material_override = _was_drink
		_drink.mesh = _was_mesh
		_drink.position.y = _was_height


func _process(delta: float) -> void:
	if not _cooking:
		return
	_pot.contents.tick(delta)
	var active: Array[ActiveReaction] = _pot.contents.get_active_reactions()
	_colour(VesselLook.liquid_colour(_pot.contents), 0.8)
	if not active.is_empty() and active[0].get_fraction() > 0.55 and not _creaked:
		# Behind you, by the table. A board gives.
		_creaked = true
		stage.sound_at(NightStage.BOARD, Vector3(0.3, 0.0, -0.9), 1.0, 0.5)


## Milk and chocolate into the pot, in either order, and then the wait. Only
## what is in the player's hand goes in, as in any other cooking.
func cook(nudge: Callable) -> void:
	for i: int in 2:
		while true:
			await stage.ask_by(AT_RANGE, Vector3(1.3, 1.3, 1.2), _prompt, nudge)
			if _in_hand() != null:
				break
		await _add(_in_hand())
	_feel = PanFeel.new()
	add_child(_feel)
	_feel.global_position = _model.global_position + Vector3.UP * 0.05
	_feel.follow_pot(_pot, FIRE)
	_cooking = true
	stage.let_go(Vector3(0, 0, 1))
	while _pot.contents.get_contents()[0].item in [MILK, TIN]:
		await get_tree().process_frame
	# Done. Its steam goes on; nobody marks it out of three.
	Game.dialogue.set_flag(&"home_hot_chocolate")
	_feel.set_process(false)
	_feel.hush()
	await stage.ask(AT_RANGE, Vector3(1.3, 1.3, 1.2), "Take the hot chocolate to the table", nudge)
	_cooking = false
	_feel.queue_free()


## Everything as it is once the pot is ready, for starting from the pour.
func ready_made() -> void:
	_colour(Props.CHOCOLATE, 0.8)


func _prompt() -> String:
	var held: Item = _in_hand()
	if held == null:
		return "Choose the %s in your bag" % _still_to_add()
	return "Add the %s" % held.display_name.to_lower()


func _in_hand() -> Item:
	return next_to_add(stage.player.toolbar, _pot.contents.get_contents())


## Whichever of the two is in your hand, or null while both wait in the bag. One
## that is neither in the bag nor [param in_pot] had no room there and is simply
## carried, so a full bag can never stop the night.
static func next_to_add(bag: Toolbar, in_pot: Array[ItemInstance]) -> Item:
	var held: ItemInstance = bag.top()
	if held != null and held.item in [MILK, TIN]:
		return held.item
	for wanted: Item in [MILK, TIN]:
		if not bag.has_item(wanted.id) and not in_pot.any(
				func(piece: ItemInstance) -> bool: return piece.item == wanted):
			return wanted
	return null


func _still_to_add() -> String:
	if _has(MILK):
		return "chocolate"
	return "milk" if _has(TIN) else "milk or the chocolate"


func _has(item: Item) -> bool:
	return _pot.contents.get_contents().any(
			func(piece: ItemInstance) -> bool: return piece.item == item)


func _add(item: Item) -> void:
	var bar: Toolbar = stage.player.toolbar
	for i: int in Toolbar.SLOT_COUNT:
		if bar.get_item(i) != null and bar.get_item(i).item == item:
			bar.take_item(i)
			break
	stage.player.face_towards(_model.global_position)
	stage.shot(Vector3(2.62, 1.66, 2.05), Vector3(2.02, 1.12, 2.85), 38.0)
	var thing: Node3D = PaintedProp.make(MILK_OPEN) if item == MILK \
			else ItemModel.food(item, ItemModel.FOOD_SIZE)
	add_child(thing)
	var tall: float = 0.24 if item == MILK else 0.11
	var over: Vector3 = stage.house.to_local(_model.global_position) + Vector3(-0.05, RIM + 0.13, 0)
	# Tipped about its lip, which stays over the pot.
	var tip: Callable = func(t: float) -> void:
		var lean: Basis = Basis(Vector3.BACK, -t * 1.95)
		var lip: Vector3 = over + Vector3(-0.32, 0.12, 0) * (1.0 - smoothstep(0.0, 0.4, t))
		thing.transform = Transform3D(lean, lip - lean * Vector3(0.03, tall, 0))
	tip.call(0.0)
	var lift: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_method(tip, 0.0, 1.0, 0.9)
	await lift.finished
	if item == MILK:
		await _pour_milk(over)
	else:
		await _shake_in(over)
	_pot.contents.add_item(ItemInstance.new(item))
	_colour(VesselLook.liquid_colour(_pot.contents) if _has(MILK) else TIN.color.darkened(0.5),
			0.8 if _has(MILK) else 0.1)
	var away: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	away.tween_method(tip, 1.0, 0.0, 0.6)
	await away.finished
	thing.queue_free()
	stage.let_go(Vector3(0, 0, 1))


func _pour_milk(from: Vector3) -> void:
	_stream.be(MILK.color)
	_stream.ends_at = -INF
	_trickle.volume_db = -13.0
	_trickle.pitch_scale = 0.8
	_trickle.play()
	# So that it starts here, and not wherever it last ran.
	_run(from, 0.0, 0.0)
	var gone: float = 0.0
	while gone < 1.5:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		gone += delta
		_run(from, 0.6 * smoothstep(0.0, 0.2, gone) * (1.0 - smoothstep(1.3, 1.5, gone)), delta)
		_colour(EMPTY.lerp(MILK.color, smoothstep(0.1, 0.9, gone)), 1.6)
	_trickle.stop()
	await _drain(from)


func _shake_in(from: Vector3) -> void:
	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.amount = 90
	dust.lifetime = 0.26
	dust.direction = Vector3.DOWN
	dust.spread = 9.0
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.6
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.022
	var grain: SphereMesh = SphereMesh.new()
	grain.radius = 0.004
	grain.height = 0.008
	grain.radial_segments = 5
	grain.rings = 3
	grain.material = NightStage.paint(TIN.color)
	dust.mesh = grain
	add_child(dust)
	dust.position = from
	for i: int in 3:
		stage.sound(PLOP, -19.0, 1.7 + 0.1 * i)
		await stage.wait(0.42)
	dust.emitting = false
	await stage.wait(0.3)
	dust.queue_free()


## Puts the pot in the player's hands over the first of [param mugs]. Do it with
## the picture dark: arms take a moment to settle, and would be seen to jump.
func take_up(mugs: Array[Node3D]) -> void:
	ready_made()
	_poured = PotDrink.new()
	_drink.mesh = _poured
	_drink.position = Vector3.ZERO
	# The sheet keeps its shape as it leaves the rim, and gathers as it falls.
	_stream.leaves_at = 0.2
	_stream.be(Props.CHOCOLATE.lightened(0.05))
	_hold_pot()
	_pose_pot(_lip_over(mugs[0]) + Vector3(0, CLEAR + 0.02, 0.1), 0.0, LEVEL)


## Each mug in turn, after [method take_up]. [param on_fill] is told how full
## each one is getting.
## [param last], if there is one, is poured after them, from what's left.
func pour(mugs: Array[Node3D], on_fill: Callable, last: Node3D = null,
		before_last: Callable = Callable()) -> void:
	var steam: CPUParticles3D = Props.steam_over(_model)
	steam.position.y = 0.17
	steam.emission_sphere_radius = 0.08
	steam.amount = 5
	var level: float = LEVEL
	for i: int in mugs.size():
		await _pour_one(i, mugs[i], level, on_fill)
		level -= A_MUG
	if last != null:
		before_last.call()
		await _pour_one(mugs.size(), last, level, on_fill)
	steam.queue_free()
	await _drain(_edge_now())
	# The pot stays in their hands until the picture has gone. Put down here, it
	# would jump back to the hob and leave their arms out in front of them.


func _lip_over(mug: Node3D) -> Vector3:
	var tall: float = mug.get_meta(&"tall", 0.0)
	return stage.house.to_local(mug.global_position) + Vector3(0, 0.2 + tall, 0.012)


## How much higher the lip is held while the pot is level or nearly: its foot is
## straight under the lip then, and would go through the mug. Tipped far enough
## to pour, the foot has swung back out of the way.
static func lift(tilt: float) -> float:
	return CLEAR * (1.0 - smoothstep(0.26, 0.42, tilt))


func _pour_one(i: int, mug: Node3D, level: float, on_fill: Callable) -> void:
	var lip: Vector3 = _lip_over(mug)
	var above: Vector3 = lip + Vector3.UP * lift(0.0)
	var from: Vector3 = _lip_now()
	var move: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	move.tween_method(func(t: float) -> void:
		_pose_pot(from.lerp(above, t) + Vector3.UP * 0.03 * sin(t * PI), 0.0, level), 0.0, 1.0, 0.6)
	await move.finished
	var amount: float = 0.0
	var tilt: float = 0.0
	var last: float = 0.0
	var surface: ShaderMaterial = (mug.get_node(^"Drink") as MeshInstance3D).mesh.surface_get_material(0)
	while true:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		var wants: bool = Input.is_action_pressed(&"interact") and amount < 1.0
		# Let go when it looks right. Stopping early just means pouring again.
		if not wants and amount >= ENOUGH and tilt < 0.02:
			break
		var now: float = level - A_MUG * amount
		# Always as far as what is left needs, or the last mug would never fill.
		tilt = move_toward(tilt, PotDrink.tilt_for(now - HEAD) if wants else 0.0,
				delta * (0.62 if wants else 1.5))
		_pose_pot(lip + Vector3.UP * lift(tilt), tilt, now, last)
		# It runs only once the drink is over the lip, as it does in a real pot.
		var flow: float = clampf((now - PotDrink.brim(tilt)) / HEAD, 0.0, 1.0)
		last = flow
		amount = minf(1.0, amount + flow * delta / POUR_SECONDS)
		_run(_edge_now(), flow * 0.62, delta)
		surface.set_shader_parameter(&"ripple_strength", lerpf(0.5, 2.6, flow))
		_hear(flow, amount)
		on_fill.call(i, amount)
	_trickle.stop()


func _hear(flow: float, full: float) -> void:
	if flow > 0.05 and not _trickle.playing:
		_trickle.play()
	elif flow <= 0.05 and _trickle.playing:
		_trickle.stop()
	_trickle.volume_db = linear_to_db(maxf(0.0001, flow * 0.3))
	# A filling mug sings higher.
	_trickle.pitch_scale = 0.72 + 0.62 * full


# Where the drink leaves the pot, whichever way it is leaning.
func _edge_now() -> Vector3:
	return stage.house.to_local(_model.to_global(PotDrink.edge(_tilt_of(_model))))


func _lip_now() -> Vector3:
	var tilt: float = _tilt_of(_model)
	return stage.house.to_local(_model.global_position) \
			+ Basis(Vector3.RIGHT, -tilt) * Vector3(0, RIM, -RIM_RADIUS)


func _tilt_of(pot: Node3D) -> float:
	var up: Vector3 = stage.house.global_basis.inverse() * pot.global_basis.y
	return atan2(-up.z, up.y)


# The pot tipped about its lip, away from whoever holds it, with the drink in it
# lying level.
func _pose_pot(lip: Vector3, tilt: float, level: float, flow: float = 0.0) -> void:
	var tipped: Basis = Basis(Vector3.RIGHT, -tilt)
	# Whoever is pouring moves along with it.
	if not _hands.is_empty():
		var stands: Vector3 = stage.house.to_global(Vector3(lip.x, 0.03, 0.7))
		# Only when they do: put back every frame, their hair never settles.
		if not stage.player.global_position.is_equal_approx(stands):
			stage.player.global_position = stands
			stage.player.reset_physics_interpolation()
	_model.global_transform = stage.house.global_transform \
			* Transform3D(tipped, lip - tipped * Vector3(0, RIM, -RIM_RADIUS))
	_poured.draw(tilt, minf(level, PotDrink.brim(tilt)), LIP_WIDTH * sqrt(flow))


func _run(lip: Vector3, rate: float, delta: float) -> void:
	_stream.advance(_stream.transform.affine_inverse() * lip, rate, 0.0, delta)


func _drain(lip: Vector3) -> void:
	for i: int in 24:
		await get_tree().process_frame
		_run(lip, 0.0, get_process_delta_time())
	_stream.clear()


func _colour(colour: Color, ripples: float) -> void:
	var coat: ShaderMaterial = _drink.material_override as ShaderMaterial
	coat.set_shader_parameter(&"colour", colour)
	coat.set_shader_parameter(&"ripple_strength", ripples)


# A hand on each of the pot's ears.
func _hold_pot() -> void:
	# The pot says where they stand. Their own feet would argue with it every
	# tick, and the argument comes out in their hair.
	stage.player.set_physics_process(false)
	if stage.hero.skeleton == null:
		return
	for left: bool in [true, false]:
		# You face -Z here, so your left is -X.
		var side: float = -1.0 if left else 1.0
		var ear: Marker3D = Marker3D.new()
		_model.add_child(ear)
		# Down from the outside, the fingers hooked under the bar and up through the loop.
		# Any flatter underneath, and the knuckles come through the pot.
		ear.position = EAR * Vector3(side, 1.0, 1.0)
		var thumb: Vector3 = Vector3(side * 0.4, 0.0, -0.92).normalized()
		var palm: Vector3 = Vector3(-side * 0.975, 0.22, 0.0).slide(thumb).normalized()
		ear.basis = Basis(thumb.cross(palm), thumb, palm)
		var hold: HandClasp = HandClasp.close_on(stage.hero, left, ear, EAR_THICK)
		if hold == null:
			ear.queue_free()
			continue
		hold.amount = 1.0
		hold.body = stage.house
		hold.elbow_pole = Vector3(side, -0.7, 0.35)
		_hands.append(hold)


func _let_go() -> void:
	for hold: HandHold in _hands:
		if is_instance_valid(hold):
			if is_instance_valid(hold.at):
				hold.at.queue_free()
			hold.queue_free()
	_hands.clear()
