extends Node
## The night in Nell's house, from the moment she leaves to the moment Vale gets
## you out (#834). One long build-up: you were told to keep the door shut, and
## you open it for a kind reason. Something comes in behind Otis. Nobody ever
## says so.
##
## Each beat is one function that ends when the next can begin. [method play]
## runs them in order from any of them, so a beat can be tried on its own.

const NightStage = preload("res://scripts/night/night_stage.gd")
const Cellar = preload("res://scripts/night/night_cellar.gd")
const Hiding = preload("res://scripts/night/night_hiding.gd")
const Recordings = preload("res://scripts/night/night_recordings.gd")
const Thunder = preload("res://scripts/night/night_thunder.gd")
const Facade = preload("res://scripts/intro/nells_facade.gd")
const NellsDoor = preload("res://scripts/intro/nells_door.gd")
const KNOCK: AudioStream = preload("res://assets/audio/combat/impactWood_light_000.ogg")
const CREAK: AudioStream = preload("res://assets/audio/ui/wood.wav")
const POUR: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
const CLOTH: AudioStream = preload("res://assets/audio/combat/cloth2.ogg")
const GUST: AudioStream = preload("res://assets/audio/sea/soft_wind.wav")
const CLANG: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_002.ogg")

const BEATS: Array[StringName] = [
	&"window", &"knock", &"otis", &"cellar", &"mugs", &"dark", &"hide", &"vale"]

## What the picture is multiplied by: an ordinary night, the lamps out, and with
## Vale's torch in the room.
const EVENING: Color = Color(0.7, 0.72, 0.88)
const DARK: Color = Color(0.72, 0.8, 1.0)
const TORCHLIT: Color = Color(0.62, 0.58, 0.68)

const THRESHOLD: Vector3 = Vector3(0.7, 0.02, -3.94)
const INSIDE: Vector3 = Vector3(0.62, 0.02, -2.75)
const AT_WINDOW: Vector3 = Vector3(-1.75, 0.03, -2.85)
const BY_WINDOW: Vector3 = Vector3(-0.95, 0.03, -2.95)
const WINDOW: Vector3 = Vector3(-1.6, 1.5, -4.01)
const CELLAR_DOOR: Vector3 = Vector3(-2.2, 0.03, 1.785)
const RANGE: Vector3 = Vector3(1.85, 0.03, 1.75)
const TABLE_TOP: float = 0.748
const STOOLS: Array[Vector3] = [
	Vector3(-0.14, 0.6, -0.61), Vector3(0.45, 0.6, -0.655), Vector3(1.04, 0.6, -0.595)]
const MUG_COLOURS: Array[Color] = [Color("9c2f2a"), Color("e8dcc0"), Color("2d7d78")]
const CANDLE_ON_TABLE: Vector3 = Vector3(0.75, TABLE_TOP, 0.16)
const FULL: float = 0.78
const POUR_SECONDS: float = 3.4

var stage: NightStage
var _otis: Crewmate
var _vale: Crewmate
var _clem_walk: GroundWalker
var _mugs: Array[Node3D] = []
var _steam: Array[CPUParticles3D] = []
var _candle: Node3D
var _carried: bool = false
var _torch: Node3D
var _sword: Node3D
var _hidden: Array[Node3D] = []


func setup(world: Node3D, on: NightStage) -> void:
	stage = on
	_otis = world.get_node(^"Islanders/Neighbours/Otis") as Crewmate
	_vale = world.get_node(^"Islanders/Landing/Vale") as Crewmate
	_clem_walk = stage.clem.get_node(^"Walker") as GroundWalker
	set_process(false)


## Plays the night from [param from] to the open door.
func play(from: StringName = &"window") -> void:
	stage.borrow(_otis)
	stage.borrow(_vale)
	(stage.clem.get_node(^"Reach") as Interactable3D).enabled = false
	_clem_walk.personal_space = 0.0
	_clem_walk.follow_ground = false
	var first: int = maxi(0, BEATS.find(from))
	await _set_out(first)
	for beat: StringName in BEATS.slice(first):
		match beat:
			&"window": await _window()
			&"knock": await _knock()
			&"otis": await _let_otis_in()
			&"cellar": await _down_the_cellar()
			&"mugs": await _three_mugs()
			&"dark": await _lights_out()
			&"hide": await _hide()
			&"vale": await _vale_comes()


# Puts everyone where the beats before [param first] would have left them.
func _set_out(first: int) -> void:
	if first == 0:
		return
	stage.put(stage.clem, BY_WINDOW, THRESHOLD)
	stage.put(stage.player, AT_WINDOW, THRESHOLD)
	if first > BEATS.find(&"otis"):
		_otis.set_present(true)
		stage.put(_otis, Vector3(1.25, 0.02, 1.35), RANGE)
		stage.put(stage.clem, RANGE, Vector3(2.4, 0, 2.5))
		_kindle()
		_take_candle()
	if first > BEATS.find(&"cellar"):
		stage.facade.leave_ajar()
	if first > BEATS.find(&"mugs"):
		_lay_mugs()
		for i: int in 3:
			_pour(i, 1.0)
		_put_down_candle(CANDLE_ON_TABLE)
		await _sit_down()
		stage.shot(Vector3(0.58, 1.13, 1.12), Vector3(0.48, 1.0, -1.0), 46.0)
	else:
		stage.let_go(Vector3(0.4, 0, -1))
	if first > BEATS.find(&"dark"):
		_put_out_the_lights(0.1)
		_cold_light()


#region The window


# Clem goes to look, and you can too. Nothing comes of it: lamps going the wrong
# way, and somebody standing still who might be a post.
func _window() -> void:
	stage.clem.rest()
	stage.send(stage.clem, PackedVector3Array([BY_WINDOW]), 1.7, Vector3.FORWARD)
	stage.let_go(Vector3(1, 0, 0.2))
	await stage.wait(5.0)
	stage.voice.cue(&"come_and_see", 3.4)
	await stage.ask(Vector3(-1.7, 0.9, -3.1), Vector3(1.3, 1.6, 1.1), "Look outside",
			func() -> void: _groan())
	await _look_out()
	stage.put(stage.player, AT_WINDOW, WINDOW)
	stage.let_go(Vector3(0.4, 0, -1))
	# Long enough to turn round and find the room is still empty.
	stage.lull(-7.0, 9.0)
	await stage.wait(6.0)
	_groan()
	await stage.wait(5.5)


func _groan() -> void:
	stage.sound_at(CREAK, Vector3(randf_range(-2.0, 2.0), 3.2, randf_range(-1.0, 3.0)), -4.0,
			randf_range(0.42, 0.55))


func _look_out() -> void:
	var out: Node3D = stage.facade.get_node(^"Window") as Node3D
	var ahead: Vector3 = -out.global_basis.z
	var side: Vector3 = out.global_basis.x
	var lane: Node3D = Node3D.new()
	add_child(lane)
	var runners: Array[Node3D] = []
	for i: int in 5:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.light_color = Color("ffb35c")
		lamp.light_energy = 2.6
		lamp.omni_range = 5.0
		var ball: MeshInstance3D = MeshInstance3D.new()
		var glass: SphereMesh = SphereMesh.new()
		glass.radius = 0.07
		glass.height = 0.16
		glass.material = NightStage.paint(Color("ffc46a"), 5.0)
		ball.mesh = glass
		lamp.add_child(ball)
		lamp.hide()
		lane.add_child(lamp)
		runners.append(lamp)
	var still: Node3D = Hiding.make_shape()
	still.scale = Vector3(0.62, 1.05, 0.62)
	lane.add_child(still)
	still.global_position = _on_ground(out.global_position + ahead * 8.2 + side * 1.5)
	still.hide()
	stage.peer(WINDOW + Vector3(0.28, 0.02, 0.36), WINDOW + Vector3(0.34, -1.05, -3.0), 52.0,
			Vector2(18, 9))
	await stage.wait(1.4)
	for i: int in runners.size():
		_run_past(runners[i], out.global_position + ahead * (4.2 + 0.7 * (i % 3)), side,
				0.9 * i + 0.35 * (i % 2))
	await stage.voice.cue(&"see_nell", 2.2)
	await stage.wait(1.0)
	await stage.voice.cue(&"same_way", 3.2)
	_strike(still, 0.5)
	await stage.wait(2.4)
	await stage.voice.cue(&"who", 2.6)
	await stage.voice.cue(&"where", 1.6)
	await stage.wait(1.3)
	_strike(still, 0.42)
	await stage.wait(2.2)
	# The third flash shows the same stretch of wall with nobody by it.
	_strike(null, 0.5)
	await stage.wait(1.7)
	await stage.voice.cue(&"nobody", 2.6)
	lane.queue_free()


func _on_ground(at: Vector3) -> Vector3:
	at.y = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), at.x, at.z)
	return at


func _run_past(lamp: Node3D, middle: Vector3, side: Vector3, late: float) -> void:
	var from: Vector3 = _on_ground(middle - side * 7.0) + Vector3.UP * 0.8
	var to: Vector3 = _on_ground(middle + side * 7.0) + Vector3.UP * 0.8
	var run: Tween = lamp.create_tween()
	run.tween_interval(late)
	run.tween_callback(lamp.show)
	run.tween_method(func(t: float) -> void:
		lamp.global_position = from.lerp(to, t) + Vector3.UP * absf(sin(t * 26.0)) * 0.1,
		0.0, 1.0, 4.6)
	run.tween_callback(lamp.hide)


# One flash over the lane. [param shown] is only there while it lasts.
func _strike(shown: Node3D, seconds: float) -> void:
	var out: Node3D = stage.facade.get_node(^"Window") as Node3D
	var flash: OmniLight3D = OmniLight3D.new()
	flash.light_color = Color("cfe2ff")
	flash.omni_range = 26.0
	flash.light_energy = 9.0
	add_child(flash)
	flash.global_position = out.global_position - out.global_basis.z * 15.0 + Vector3.UP * 7.0
	if shown != null:
		shown.show()
	var pulse: Tween = create_tween()
	pulse.tween_property(flash, "light_energy", 0.0, seconds).set_trans(Tween.TRANS_EXPO)
	pulse.tween_callback(func() -> void:
		flash.queue_free()
		if shown != null:
			shown.hide())
	await stage.wait(1.1)
	stage.sound(Recordings.clip(Recordings.ROLL, Thunder.new()), -9.0, 0.9)


#endregion
#region The door


# A small knock, held far longer than is comfortable.
func _knock() -> void:
	stage.put(stage.player, Vector3(-0.32, 0.03, -1.95), THRESHOLD)
	stage.put(stage.clem, Vector3(-0.8, 0.03, -1.85), THRESHOLD)
	stage.mood(stage.clem, &"worried", 0.8)
	stage.lull(-9.0, 1.0)
	var gap: Node3D = _light_under_the_door()
	stage.shot(Vector3(-1.15, 0.8, -0.05), Vector3(0.28, 0.78, -3.8), 44.0)
	await stage.wait(2.6)
	_rap(2, -13.0)
	await stage.wait(4.2)
	await stage.say(&"did_you_hear")
	await stage.wait(3.4)
	_rap(3, -7.0)
	await stage.wait(1.8)
	await stage.say(&"might_be_nell")
	await stage.wait(3.6)
	_rap(2, -9.0)
	await stage.wait(1.2)
	await stage.say(&"please")
	stage.let_go(Vector3(0.2, 0, -1))
	await stage.ask(Vector3(0.7, 0.95, -3.5), Vector3(1.2, 1.7, 0.95), "Open the door",
			func() -> void: _rap(3, -8.0), 9.0)
	gap.queue_free()


func _rap(times: int, db: float) -> void:
	for i: int in times:
		stage.sound_at(KNOCK, THRESHOLD + Vector3.UP * 0.8, db + 6.0, randf_range(0.7, 0.76))
		await stage.wait(0.34)


# A line of storm light under the door, with two small feet standing in it.
func _light_under_the_door() -> Node3D:
	var gap: Node3D = Node3D.new()
	stage.house.add_child(gap)
	gap.position = Vector3(0.7, 0.028, -3.93)
	var strip: MeshInstance3D = MeshInstance3D.new()
	var plank: BoxMesh = BoxMesh.new()
	plank.size = Vector3(0.96, 0.018, 0.05)
	plank.material = NightStage.paint(Color("9dc1ff"), 1.6)
	strip.mesh = plank
	gap.add_child(strip)
	var dark: StandardMaterial3D = NightStage.paint(Color("04060a"))
	for x: float in [-0.1, 0.09]:
		var foot: MeshInstance3D = MeshInstance3D.new()
		var sole: BoxMesh = BoxMesh.new()
		sole.size = Vector3(0.09, 0.03, 0.07)
		sole.material = dark
		foot.mesh = sole
		foot.position = Vector3(x, 0, 0.005)
		gap.add_child(foot)
		var shuffle: Tween = foot.create_tween().set_loops()
		shuffle.tween_interval(2.1 + x * 4.0)
		shuffle.tween_property(foot, "position:x", x + 0.05, 0.16)
		shuffle.tween_interval(1.3)
		shuffle.tween_property(foot, "position:x", x, 0.2)
	return gap


# It is only Otis. The relief is real, and it lasts long enough to believe in.
func _let_otis_in() -> void:
	stage.shot(Vector3(-0.75, 1.02, -0.62), Vector3(0.5, 0.86, -3.7), 48.0)
	stage.put(stage.player, Vector3(1.32, 0.03, -3.02), THRESHOLD)
	stage.put(stage.clem, Vector3(-0.3, 0.03, -2.55), THRESHOLD)
	await stage.latch()
	_otis.set_present(true)
	stage.put(_otis, THRESHOLD, INSIDE)
	stage.mood(_otis, &"worried", 1.0)
	stage.open_door()
	stage.sound(GUST, -3.0, 1.2)
	stage.lull(0.0, 0.25)
	_let_fog_in()
	await stage.wait(1.9)
	await stage.say(&"hide_in_here")
	stage.calm(stage.clem)
	await stage.say(&"come_in")
	stage.send(_otis, PackedVector3Array([Vector3(0.05, 0.02, -1.75)]), 1.7,
			Vector3(-1, 0, 0))
	await stage.wait(2.0)
	stage.let_go(Vector3(-0.35, 0, -1))
	stage.voice.cue(&"shut_it", 2.4)
	await stage.ask(Vector3(0.8, 0.95, -3.4), Vector3(1.3, 1.7, 1.1), "Shut the door",
			func() -> void: stage.voice.cue(&"shut_it", 2.4), 10.0)
	stage.put(stage.clem, Vector3(-1.75, 0.03, -1.7), THRESHOLD)
	stage.shot(Vector3(-0.35, 1.3, -1.95), Vector3(0.82, 1.0, -3.8), 42.0)
	await stage.shut_door()
	stage.lull(-6.0, 0.4)
	# You see the latch drop. You shut it. Remember that.
	await stage.latch()
	await stage.wait(1.6)
	await _warm_up()


func _warm_up() -> void:
	stage.put(stage.clem, Vector3(-1.75, 0.03, -1.3), Vector3(-0.95, 0, -1.35))
	stage.put(_otis, Vector3(-0.98, 0.02, -1.35), Vector3(-1.75, 0, -1.3))
	stage.put(stage.player, Vector3(-2.3, 0.03, -1.75), Vector3(-0.98, 0, -1.35))
	stage.shot(Vector3(-0.85, 1.14, -3.45), Vector3(-1.55, 0.95, -1.3), 43.0)
	# The one warm minute of the night.
	var comfort: OmniLight3D = OmniLight3D.new()
	comfort.light_color = Color("ffbf80")
	comfort.omni_range = 3.4
	comfort.light_energy = 0.0
	stage.house.add_child(comfort)
	comfort.position = Vector3(-1.3, 1.75, -2.5)
	create_tween().tween_property(comfort, "light_energy", 1.3, 1.6)
	stage.sound(CLOTH, -4.0, 0.8)
	await stage.say(&"soaked")
	stage.calm(_otis)
	await stage.say(&"chocolate")
	stage.send(stage.clem, PackedVector3Array([Vector3(-1.2, 0.03, 0.55),
			Vector3(0.7, 0.03, 1.25), RANGE]), 1.6, Vector3(1, 0, 1))
	stage.send(_otis, PackedVector3Array([Vector3(-0.95, 0.02, 0.0), Vector3(-0.8, 0.02, 1.0),
			Vector3(1.05, 0.02, 1.45)]), 1.4, Vector3(1, 0, 1))
	_take_candle()
	await stage.wait(1.4)
	comfort.queue_free()
	_kindle()


# Fog comes over the step and along the floor, further into the room than Otis,
# and is gone under the table before anyone looks down.
func _let_fog_in() -> void:
	var fog: CPUParticles3D = CPUParticles3D.new()
	fog.amount = 46
	fog.lifetime = 5.2
	fog.one_shot = true
	fog.explosiveness = 0.15
	fog.direction = Vector3(-0.12, 0, 1)
	fog.spread = 17.0
	fog.flatness = 0.94
	fog.gravity = Vector3.ZERO
	fog.initial_velocity_min = 0.55
	fog.initial_velocity_max = 1.05
	fog.scale_amount_min = 0.7
	fog.scale_amount_max = 1.5
	fog.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fog.emission_box_extents = Vector3(0.45, 0.05, 0.1)
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.65, 1.0])
	fade.colors = PackedColorArray([Color(0.62, 0.74, 0.9, 0.0), Color(0.62, 0.74, 0.9, 0.2),
			Color(0.62, 0.74, 0.9, 0.12), Color(0.62, 0.74, 0.9, 0.0)])
	fog.color_ramp = fade
	var puff: QuadMesh = QuadMesh.new()
	puff.size = Vector2(0.75, 0.38)
	var soft: StandardMaterial3D = StandardMaterial3D.new()
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soft.vertex_color_use_as_albedo = true
	soft.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	soft.proximity_fade_enabled = true
	soft.proximity_fade_distance = 0.25
	var blur: GradientTexture2D = GradientTexture2D.new()
	blur.fill = GradientTexture2D.FILL_RADIAL
	blur.fill_from = Vector2(0.5, 0.5)
	blur.fill_to = Vector2(1.0, 0.5)
	var ring: Gradient = Gradient.new()
	ring.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	blur.gradient = ring
	soft.albedo_texture = blur
	puff.material = soft
	fog.mesh = puff
	stage.house.add_child(fog)
	fog.position = Vector3(0.7, 0.14, -3.75)
	fog.emitting = true
	fog.finished.connect(fog.queue_free)


#endregion
#region The cellar


func _kindle() -> void:
	var fire: OmniLight3D = stage.house.get_node(^"Firelight") as OmniLight3D
	create_tween().tween_property(fire, "light_energy", 1.5, 2.5)


func _take_candle() -> void:
	_candle = NightStage.make_candle()
	add_child(_candle)
	_carried = true
	var hand: Marker3D = Marker3D.new()
	hand.name = "Hand"
	stage.player.get_node(^"Model").add_child(hand)
	hand.position = Vector3(-0.2, 0.92, -0.4)
	stage.hero.reach_for = hand
	stage.hero.reach = 0.85
	stage.hero.hand_grip = 0.8
	set_process(true)
	_process(0.0)


func _put_down_candle(at: Vector3) -> void:
	_carried = false
	stage.hero.reach_for = null
	stage.hero.reach = 0.0
	stage.hero.hand_grip = 0.0
	var hand: Node = stage.player.get_node_or_null(^"Model/Hand")
	if hand != null:
		hand.queue_free()
	(_candle.get_node(^"Glow") as OmniLight3D).light_energy = 0.62
	_candle.global_transform = Transform3D(stage.house.global_basis, stage.house.to_global(at))


func _process(_delta: float) -> void:
	if _carried:
		_candle.global_position = _palm(stage.hero, true, Vector3(-0.2, 0.95, -0.4)) \
				+ Vector3.UP * 0.015
		var glow: OmniLight3D = _candle.get_node(^"Glow") as OmniLight3D
		glow.light_energy = 1.5 + 0.16 * sin(Time.get_ticks_msec() * 0.009) \
				* sin(Time.get_ticks_msec() * 0.0041)
	if is_instance_valid(_torch):
		var model: CharacterModel = _vale.get_node(^"Model/Character") as CharacterModel
		# Vale's hands are one piece, and the bone sits at the wrist: on into the fist.
		var fist: Vector3 = _palm(model, true, Vector3(-0.35, 1.3, -0.3))
		var shoulder: Vector3 = _vale.global_position + Vector3.UP * 1.42
		_torch.global_position = fist + shoulder.direction_to(fist) * 0.12
		_sword.global_position = _palm(model, false, Vector3(0.35, 0.85, -0.2))
		var fire: OmniLight3D = _torch.get_node(^"Fire") as OmniLight3D
		var beat: float = sin(Time.get_ticks_msec() * 0.017) * sin(Time.get_ticks_msec() * 0.0073)
		fire.light_energy = 3.0 + beat * 1.1


func _palm(model: CharacterModel, left: bool, otherwise: Vector3) -> Vector3:
	var hand: Node3D = model.left_hand if left else model.right_hand
	if is_instance_valid(hand):
		return hand.to_global(model.palm_contact(left))
	return (model.get_parent() as Node3D).to_global(otherwise)


# Down for the tin and the milk. Two people are upstairs. You count three.
func _down_the_cellar() -> void:
	stage.let_go(Vector3(-0.9, 0, 1))
	await stage.ask(CELLAR_DOOR + Vector3(0, 0.95, 0), Vector3(1.0, 1.7, 1.5),
			"Go down to the cellar", func() -> void: stage.voice.cue(&"cellar_door", 3.0))
	stage.player.controls_enabled = false
	stage.player.reset_motion()
	stage.sound(CREAK, 0.0, 0.5)
	stage.lull(-15.0, 2.0)
	await stage.fade.fade_out(0.7)
	var cellar: Cellar = Cellar.new()
	stage.house.get_parent().add_child(cellar)
	cellar.global_transform = stage.house.global_transform.translated_local(Cellar.OFFSET)
	var up: Vector3 = Cellar.OFFSET
	stage.put(stage.player, up + Cellar.START, up + Vector3(0, 0, -5))
	stage.shot(up + Vector3(0.55, 0.42, -3.1), up + Vector3(0.02, 0.98, 0.6), 60.0)
	for i: int in 3:
		stage.sound(CREAK, -5.0, 0.62 - 0.05 * i)
		await stage.wait(0.6)
	await stage.fade.fade_in(1.4)
	await stage.wait(3.2)
	stage.let_go(Vector3(0, 0, -1))
	stage.notice.show_text("Find the milk and the chocolate", 4.0)
	# The ordinary sound of two friends overhead, so you know what two is.
	_potter(cellar)
	var milk: Node3D = NightStage.round_part(0.09, 0.12, 0.27, NightStage.paint(Color("d9d4c6")))
	cellar.add_child(milk)
	milk.position = Cellar.MILK + Vector3.UP * 0.12
	await stage.ask(up + Cellar.MILK + Vector3(0.5, 0.2, 0), Vector3(1.3, 1.3, 1.2), "Take the milk")
	stage.sound(CLOTH, -8.0)
	milk.queue_free()
	stage.voice.cue(&"spoons", 2.8)
	await stage.wait(3.0)
	stage.voice.cue(&"four", 2.4)
	var tin: Node3D = NightStage.round_part(0.085, 0.085, 0.19, NightStage.paint(Color("8a5a2b")))
	cellar.add_child(tin)
	tin.position = Cellar.TIN + Vector3.UP * 0.1
	await stage.ask(up + Vector3(Cellar.TIN.x, 1.0, -6.3), Vector3(1.3, 1.4, 1.1),
			"Take the chocolate")
	tin.queue_free()
	await _three_sets_of_feet(cellar, up)
	stage.let_go(Vector3(0, 0, 1))
	await stage.ask(up + Vector3(0, 1.0, 0.75), Vector3(1.6, 2.0, 1.3), "Go back up")
	stage.player.controls_enabled = false
	stage.player.reset_motion()
	await stage.fade.fade_out(0.6)
	stage.put(stage.player, CELLAR_DOOR, RANGE)
	cellar.queue_free()
	# The door you latched is open by a hand's width. Nothing points at it.
	stage.facade.leave_ajar()
	await _back_upstairs()


func _potter(cellar: Cellar) -> void:
	for step: Vector2 in [Vector2(0, -0.9), Vector2(1, -0.2), Vector2(0, -0.45), Vector2(1, 0.2),
			Vector2(0, -0.9), Vector2(1, -0.2), Vector2(0, Cellar.CLEM_AT), Vector2(1, Cellar.OTIS_AT)]:
		await stage.wait(1.35)
		if not is_instance_valid(cellar):
			return
		cellar.tread(int(step.x), step.y)


func _three_sets_of_feet(cellar: Cellar, up: Vector3) -> void:
	stage.put(stage.player, up + Vector3(0.0, 0.02, -5.85), up + Vector3(0.3, 0, -7))
	stage.shot(up + Vector3(-1.75, 0.72, -4.35), up + Vector3(0.1, 1.25, -5.95), 58.0)
	var height: Marker3D = Marker3D.new()
	cellar.add_child(height)
	height.position = Vector3(0.95, 2.3, -5.4)
	await stage.wait(2.4)
	# Both of them have stopped. Something hasn't.
	stage.lull(-24.0, 3.0)
	cellar.tread(2, Cellar.THIRD_FROM - 0.45, true)
	await stage.wait(1.7)
	stage.hero.watch = height
	stage.hero.turn_head(0.9, 0.8)
	stage.mood(stage.player, &"worried", 0.9)
	var tilt: Tween = create_tween()
	tilt.tween_method(func(t: float) -> void:
		stage.shot(up + Vector3(-1.75, 0.72, -4.35),
				up + Vector3(0.1, lerpf(1.25, 1.95, t), -5.95), 58.0),
			0.0, 1.0, 3.4).set_trans(Tween.TRANS_SINE)
	cellar.tread(2, 1.72, true)
	await stage.wait(2.3)
	cellar.tread(2, 1.36, true)
	await stage.wait(2.9)
	cellar.tread(2, Cellar.THIRD_AT, true)
	await stage.wait(0.5)
	cellar.dust(Cellar.THIRD_AT)
	# It stands there. So do they. So do you.
	await stage.wait(9.0)
	stage.voice.cue(&"found_it", 2.8)
	await stage.wait(3.6)
	stage.hero.turn_head(0.0, 0.5)
	stage.hero.watch = null
	height.queue_free()


#endregion
#region The table


func _back_upstairs() -> void:
	stage.put(stage.clem, Vector3(1.4, 0.03, 1.85), CELLAR_DOOR)
	stage.put(_otis, Vector3(1.15, 0.02, 1.1), CELLAR_DOOR)
	stage.shot(Vector3(-1.9, 1.35, 1.2), Vector3(1.0, 0.95, 1.3), 46.0)
	await stage.fade.fade_in(0.7)
	await stage.wait(0.8)
	stage.lull(-5.0, 2.0)
	await stage.say(&"walking_about")
	stage.let_go(Vector3(1, 0, -0.5))


func _lay_mugs() -> void:
	for prop: String in ["ChoppedLeek", "CarrotsAndLeeks", "Onion", "SecondOnion", "LeafBowl",
			"NellsTea", "NellsCoin1", "NellsCoin2", "NellsCoin3", "VegetableCrate", "TeaTowel"]:
		var thing: Node3D = stage.house.get_node("Dressing/Supper/" + prop) as Node3D
		if thing.visible:
			thing.hide()
			_hidden.append(thing)
	for i: int in 3:
		var mug: Node3D = NightStage.make_mug(MUG_COLOURS[i])
		stage.house.add_child(mug)
		mug.position = Vector3(STOOLS[i].x, TABLE_TOP, -0.2)
		var glaze: Material = (mug.get_node(^"Wall") as MeshInstance3D).mesh.surface_get_material(0)
		glaze.set_meta(&"warm", MUG_COLOURS[i])
		_mugs.append(mug)
		_steam.append(null)


func _pour(i: int, amount: float) -> void:
	NightStage.fill(_mugs[i], amount)
	if amount > 0.35 and _steam[i] == null:
		_steam[i] = NightStage.steam_over(_mugs[i])


# One slow pour each. No score and no stars: it is the last kind thing tonight.
func _three_mugs() -> void:
	await stage.ask(Vector3(0.45, 0.85, 0.75), Vector3(1.9, 1.2, 0.9), "Pour the hot chocolate",
			func() -> void: _groan())
	_lay_mugs()
	_put_down_candle(CANDLE_ON_TABLE)
	stage.put(stage.player, Vector3(0.45, 0.03, 0.85), Vector3(0.45, 0, -1))
	stage.shot(Vector3(0.45, 1.42, 0.66), Vector3(0.45, 0.76, -0.24), 44.0)
	var pan: MeshInstance3D = NightStage.round_part(0.095, 0.082, 0.1, NightStage.paint(Color("6e4a34")))
	stage.house.add_child(pan)
	var stream: MeshInstance3D = NightStage.round_part(0.007, 0.009, 1.0, NightStage.paint(Color("5a321c")))
	stage.house.add_child(stream)
	stage.notice.show_text("Hold Interact to pour", 5.0, true)
	for i: int in 3:
		await _pour_one(i, pan, stream)
	pan.queue_free()
	stream.queue_free()
	await stage.wait(0.6)
	await _sit_down()
	await _drink()


func _pour_one(i: int, pan: Node3D, stream: Node3D) -> void:
	var over: Vector3 = _mugs[i].position + Vector3(-0.13, 0.25, 0.0)
	await create_tween().set_trans(Tween.TRANS_SINE).tween_property(
			pan, "position", over, 0.55).finished
	var amount: float = 0.0
	var tilt: float = 0.0
	var next_glug: float = 0.0
	# Let go when it looks right. Stopping early just means pouring again.
	while true:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		var pouring: bool = Input.is_action_pressed(&"interact") and amount < 1.0
		if not pouring and amount >= FULL:
			break
		tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 4.0)
		pan.rotation.z = -0.95 * tilt
		stream.visible = tilt > 0.8
		if stream.visible:
			amount += delta / POUR_SECONDS
			var top: Vector3 = pan.position + Vector3(0.11, 0.0, 0.0)
			var foot: float = TABLE_TOP + 0.02 + 0.08 * amount
			stream.position = Vector3(_mugs[i].position.x - 0.01, (top.y + foot) * 0.5, top.z)
			stream.scale.y = maxf(0.02, top.y - foot)
			next_glug -= delta
			if next_glug <= 0.0:
				next_glug = 0.75
				stage.sound(POUR, -13.0, 1.0 + 0.35 * amount)
		_pour(i, amount)
	stream.hide()
	create_tween().tween_property(pan, "rotation:z", 0.0, 0.25)


func _sit_down() -> void:
	var seats: Array[Node3D] = [stage.player, _otis, stage.clem]
	var looks: Array[float] = [0.42, 0.5, 0.52]
	for i: int in 3:
		await stage.sit(seats[i], STOOLS[i], Vector3(STOOLS[i].x, 0, 1.0),
				Vector3(looks[i], 1.12, 0.35))
		var palm: Marker3D = Marker3D.new()
		_mugs[i].add_child(palm)
		palm.position = Vector3(-0.05, 0.05, -0.02)
		var model: CharacterModel = seats[i].get_node(^"Model/Character") as CharacterModel
		model.reach_for = palm
		model.reach = 1.0
		model.hand_grip = 0.7


# Nearly cosy. The door behind them is open, and nobody has noticed.
func _drink() -> void:
	stage.shot(Vector3(0.58, 1.13, 1.12), Vector3(0.48, 1.0, -1.0), 46.0)
	stage.calm(stage.player)
	stage.calm(stage.clem)
	stage.mood(_otis, &"happy", 0.5)
	await stage.wait(4.0)
	await stage.say(&"stay_up")
	await stage.wait(4.5)
	stage.lull(-28.0, 8.0)
	await stage.say(&"find_them")
	await stage.wait(5.0)
	await stage.say(&"gone_quiet")
	await stage.wait(3.0)


#endregion
#region The dark


# The lights go one at a time, the furthest from the table last to be missed.
func _lights_out() -> void:
	stage.mood(_otis, &"worried", 0.9)
	stage.mood(stage.clem, &"worried", 0.9)
	_put_out_the_lights(5.0)
	stage.sound(GUST, -7.0, 0.7)
	await stage.wait(5.4)
	_cold_light()
	await stage.say(&"did_you")
	await stage.wait(2.2)
	stage.sound_at(CREAK, THRESHOLD + Vector3.UP, 2.0, 0.4)
	await stage.wait(1.6)
	await stage.say(&"i_shut_it")
	await stage.wait(1.4)
	await stage.say(&"under_the_table")


func _put_out_the_lights(seconds: float) -> void:
	stage.darken(DARK, seconds)
	stage.dim_the_air(0.045, seconds)
	_snuff_the_house(seconds * 0.92)
	var lit: Array[Light3D] = []
	for node: Node in stage.house.find_children("*", "Light3D", true, false):
		var light: Light3D = node as Light3D
		# Lanterns look after their own; the one on the table is yours.
		if light.get_parent() != _candle and not light.get_parent() is Lantern \
				and light.is_visible_in_tree() and light.light_energy > 0.0:
			lit.append(light)
	lit.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return stage.house.to_local(a.global_position).z < stage.house.to_local(b.global_position).z)
	for i: int in lit.size():
		var out: Tween = create_tween()
		out.tween_property(lit[i], "light_energy", 0.0, 0.35).set_delay(
				seconds * 0.92 * i / lit.size())
		# A guttering candle sets its own strength every frame, so put it out of sight.
		out.tween_callback(lit[i].hide)


# Every lantern and candle that stands in the room, not only the painted light.
func _snuff_the_house(seconds: float) -> void:
	var lamps: Array[Node] = stage.house.find_children("*", "Lantern", true, false)
	for i: int in lamps.size():
		get_tree().create_timer(seconds * i / lamps.size(), false).timeout.connect(
				(lamps[i] as Lantern).set_lit.bind(false))
	for called: String in ["*Lit*", "*Flame*"]:
		for part: Node in stage.house.find_children(called, "MeshInstance3D", true, false):
			if not _candle.is_ancestor_of(part):
				(part as Node3D).hide()


# Just enough blue to read a shape against: the window and the open door.
func _cold_light() -> void:
	for at: Vector3 in [Vector3(-0.95, 1.7, -3.3), Vector3(0.75, 1.1, -3.45)]:
		var moon: OmniLight3D = OmniLight3D.new()
		moon.name = "ColdLight"
		moon.light_color = Color("7fa6e8")
		moon.light_energy = 0.0
		moon.omni_range = 4.2
		stage.house.add_child(moon, true)
		moon.position = at
		create_tween().tween_property(moon, "light_energy", 0.75, 1.5)


func _hide() -> void:
	_put_down_candle(Vector3(0.62, 0.035, 0.02))
	stage.put(stage.player, Vector3(0.5, 0.03, 1.7), Vector3(0.5, 0, 0))
	# On the floor, knees up. Their feet are below the boards, out of sight.
	for actor: Node3D in [stage.clem, _otis, stage.player]:
		stage.stand(actor)
	await stage.sit(stage.clem, Vector3(0.02, 0.03, -0.1), Vector3(0.9, 0, 0.1),
			Vector3(0.75, 0.42, -0.5))
	await stage.sit(_otis, Vector3(1.12, 0.07, -0.05), Vector3(0.0, 0, -0.35),
			Vector3(0.35, 0.4, -0.9))
	stage.hero.hide()
	stage.lull(-28.0, 1.5)
	var hiding: Hiding = Hiding.new()
	hiding.stage = stage
	hiding.mugs = _mugs
	hiding.steam = _steam
	hiding.candle = _candle
	stage.house.add_child(hiding)
	hiding.begin()
	await hiding.over
	hiding.queue_free()
	stage.hero.show()


# Vale is frightened too. The torch only makes it lean back.
func _vale_comes() -> void:
	_vale.set_present(true)
	stage.put(_vale, THRESHOLD, Vector3(0.45, 0, 0))
	_arm_vale()
	stage.open_door()
	stage.lull(0.0, 0.15)
	stage.sound(Recordings.clip(Recordings.CRACK, Thunder.new(true)), -4.0)
	stage.sound(GUST, -2.0, 1.3)
	stage.darken(TORCHLIT, 0.6)
	stage.dim_the_air(0.16, 0.8)
	stage.shot(Vector3(-0.75, 0.5, -0.55), Vector3(0.55, 1.08, -3.6), 50.0)
	var dark: Node3D = Hiding.make_shape()
	stage.house.add_child(dark)
	dark.position = Vector3(1.75, 0, -0.9)
	var back: Tween = create_tween()
	back.tween_interval(0.5)
	back.tween_property(dark, "position", Vector3(3.2, 0, 1.6), 2.2).set_trans(Tween.TRANS_SINE)
	back.parallel().tween_property(dark, "rotation:z", -0.4, 1.2)
	stage.send(_vale, PackedVector3Array([Vector3(0.7, 0.02, -2.6)]), 2.0, Vector3(0, 0, 1))
	await stage.wait(1.7)
	stage.sound(CLANG, -15.0, 0.6)
	await stage.say(&"out_now")
	for actor: Node3D in [stage.clem, _otis, stage.player]:
		stage.stand(actor)
	stage.put(stage.clem, Vector3(-0.72, 0.03, -1.45), THRESHOLD)
	stage.put(_otis, Vector3(-0.25, 0.02, -1.75), THRESHOLD)
	stage.put(stage.player, Vector3(-0.62, 0.03, -0.75), THRESHOLD)
	stage.shot(Vector3(-1.5, 1.35, -0.2), Vector3(0.45, 1.1, -2.9), 46.0)
	await stage.wait(0.5)
	await stage.say(&"what_is_it")
	stage.send(_otis, PackedVector3Array([Vector3(0.45, 0.02, -2.9), THRESHOLD]), 2.6)
	await stage.wait(0.7)
	stage.send(_vale, PackedVector3Array([THRESHOLD]), 2.3)
	await stage.wait(0.6)
	dark.queue_free()
	for light: Node in stage.house.find_children("ColdLight*", "OmniLight3D", false, false):
		(light as OmniLight3D).light_energy = 1.5
	stage.send(stage.clem, PackedVector3Array([Vector3(0.1, 0.03, -2.95)]), 2.2,
			Vector3(1, 0, -0.7))
	stage.let_go(Vector3(0.5, 0, -1))


func _arm_vale() -> void:
	_torch = Node3D.new()
	add_child(_torch)
	var stick: MeshInstance3D = NightStage.round_part(0.022, 0.016, 0.52, NightStage.paint(Color("4b3423")))
	stick.position.y = 0.12
	_torch.add_child(stick)
	var flames: Array[Color] = [Color("ff8a2e"), Color("ffb347"), Color("ffe6a0")]
	for i: int in 3:
		var tongue: MeshInstance3D = MeshInstance3D.new()
		var drop: SphereMesh = SphereMesh.new()
		drop.radius = 0.055 - 0.012 * i
		drop.height = 0.2 - 0.02 * i
		drop.material = NightStage.paint(flames[i], 3.5)
		tongue.mesh = drop
		tongue.position = Vector3(0.012 * i, 0.44 + 0.035 * i, 0)
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_torch.add_child(tongue)
	var fire: OmniLight3D = OmniLight3D.new()
	fire.name = "Fire"
	fire.light_color = Color("ff9d4d")
	fire.omni_range = 5.5
	fire.position.y = 0.5
	_torch.add_child(fire)
	_sword = Node3D.new()
	add_child(_sword)
	_sword.rotation = Vector3(-0.5, stage.house.global_rotation.y, 0.35)
	var blade: MeshInstance3D = MeshInstance3D.new()
	var steel: BoxMesh = BoxMesh.new()
	steel.size = Vector3(0.035, 0.72, 0.01)
	var shine: StandardMaterial3D = NightStage.paint(Color("aab4be"))
	shine.metallic = 0.7
	shine.roughness = 0.35
	steel.material = shine
	blade.mesh = steel
	blade.position.y = -0.42
	_sword.add_child(blade)
	# Held up and out to the side, so his face is lit and not hidden.
	var up: Marker3D = Marker3D.new()
	_vale.get_node(^"Model").add_child(up)
	up.position = Vector3(-0.62, 1.42, -0.3)
	var model: CharacterModel = _vale.get_node(^"Model/Character") as CharacterModel
	model.reach_for = up
	model.reach = 1.0
	model.hand_grip = 1.0
	set_process(true)


## Vale's torch and whoever is behind it, for the walk away down the lane.
func escorts() -> Array[Crewmate]:
	return [_vale, _otis]


## Puts the house and everyone borrowed back as they were.
func finish() -> void:
	set_process(false)
	stage.stand(_vale)
	stage.give_back()
	for thing: Node in [_torch, _sword, _candle]:
		if is_instance_valid(thing):
			thing.queue_free()
	for mug: Node3D in _mugs:
		mug.queue_free()
	_mugs.clear()
	for thing: Node3D in _hidden:
		thing.show()
	_hidden.clear()


#endregion
