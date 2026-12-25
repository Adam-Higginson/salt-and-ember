extends Node
## The night in Nell's house, from the moment she leaves to the moment Vale gets
## you out (#834). One long build-up: you were told to keep the door shut, and
## you open it for a kind reason. Something comes in behind Otis. Nobody ever
## says so.
##
## Each beat is one function that ends when the next can begin. [method play]
## runs them in order from any of them, so a beat can be tried on its own.

## Emitted as each beat is about to begin, everyone where it starts from.
signal beat_began(beat: StringName)

const NightStage = preload("res://scripts/night/night_stage.gd")
const Cellar = preload("res://scripts/night/night_cellar.gd")
const CellarStairs = preload("res://scripts/night/cellar_stairs.gd")
const Hiding = preload("res://scripts/night/night_hiding.gd")
const HidingPlace = preload("res://scripts/night/hiding_place.gd")
const Hunt = preload("res://scripts/night/night_hunt.gd")
const ClemFollows = preload("res://scripts/night/clem_follows.gd")
const Recordings = preload("res://scripts/night/night_recordings.gd")
const Thunder = preload("res://scripts/night/night_thunder.gd")
const Facade = preload("res://scripts/intro/nells_facade.gd")
const NellsDoor = preload("res://scripts/intro/nells_door.gd")
const Lurker = preload("res://scripts/night/night_lurker.gd")
const Kitchen = preload("res://scripts/night/night_kitchen.gd")
const Startle = preload("res://scripts/night/night_startle.gd")
const Props = preload("res://scripts/night/night_props.gd")
const Flask = preload("res://scripts/night/night_flask.gd")
const MistVoice = preload("res://scripts/weather/mist_voice.gd")
const KNOCK: AudioStream = preload("res://assets/audio/combat/impactWood_light_000.ogg")
const THUD: AudioStream = preload("res://assets/audio/cooking/board_knock.tres")
const CREAK: AudioStream = preload("res://assets/audio/ui/wood.wav")
const CLOTH: AudioStream = preload("res://assets/audio/combat/cloth2.ogg")
const GUST: AudioStream = preload("res://assets/audio/sea/soft_wind.wav")
const CLANG: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_002.ogg")

const BEATS: Array[StringName] = [
	&"window", &"knock", &"otis", &"cellar", &"mugs", &"dark", &"hide", &"vale"]

## The beats with time to yourself in them. The rest are the lights going out and
## the hiding.
const CALM: Array[StringName] = [&"window", &"knock", &"otis", &"cellar", &"mugs", &"vale"]

## What the picture is multiplied by: an ordinary night, the lamps out, and with
## Vale's torch in the room.
const EVENING: Color = Color(0.7, 0.72, 0.88)
const DARK: Color = Color(0.72, 0.8, 1.0)
const TORCHLIT: Color = Color(0.62, 0.58, 0.68)
## Below this, in metres, the kitchen floor is over your head.
const UNDERGROUND: float = -1.2
## Where the three of them stand up from the table and run from.
const RUN_FROM: Array[Vector3] = [
	Vector3(-0.55, 0.03, 0.95), Vector3(0.55, 0.03, 1.0), Vector3(1.05, 0.02, 1.1)]

const THRESHOLD: Vector3 = Vector3(0.7, 0.02, -3.94)
const INSIDE: Vector3 = Vector3(0.62, 0.02, -2.75)
const AT_WINDOW: Vector3 = Vector3(-1.75, 0.03, -2.85)
const BY_WINDOW: Vector3 = Vector3(-0.95, 0.03, -2.95)
const WINDOW: Vector3 = Vector3(-1.6, 1.5, -4.01)
const CELLAR_DOOR: Vector3 = Vector3(-2.2, 0.03, 1.785)
const RANGE: Vector3 = Vector3(1.85, 0.03, 1.75)
## tools/props/clear_table.py makes this from the table that is there.
const CLEAR_TABLE: String = "res://assets/third_party/tripo/nells_table/nells_table_clear.glb"
const TABLE_TINT: Color = Color(0.764706, 0.666667, 0.54902)
const TABLE_TOP: float = 0.748
const STOOLS: Array[Vector3] = [
	Vector3(-0.14, 0.6, -0.61), Vector3(0.45, 0.6, -0.655), Vector3(1.04, 0.6, -0.595)]
## Between the twins' faces, from where Otis sits.
const TWINS: Vector3 = Vector3(1.04, 1.2, -0.55)
## Beyond the last mug, before they are handed round.
const FLASK_AT: Vector3 = Vector3(0.79, TABLE_TOP, 0.2)
const MUG_COLOURS: Array[Color] = [Color("9c2f2a"), Color("e8dcc0"), Color("2d7d78")]
## The three of them from across the table, with the window over one shoulder and
## the door over the other.
const AT_TABLE: Vector3 = Vector3(0.1, 1.24, 1.32)
const OVER_TABLE: Vector3 = Vector3(0.36, 1.06, -1.0)
const CANDLE: HandTool = preload("res://data/tools/candle.tres")
const CANDLE_ON_TABLE: Vector3 = Vector3(0.75, TABLE_TOP, 0.16)
# Clear of the mugs and the flask.
const CANDLE_BY_THE_MUGS: Vector3 = Vector3(0.9, TABLE_TOP, 0.12)
## Where each mug is held while they drink, and how far it is tipped. Otis keeps
## theirs up in front of a mouth that is always smiling.
const HELD: Array[Vector3] = [
	Vector3(-0.14, 0.75, -0.27), Vector3(0.45, 0.9, -0.375), Vector3(1.04, 0.84, -0.3)]
const TIPPED: Array[float] = [0.0, -0.3, 0.0]

var stage: NightStage
## Which of the places to hide in you came through safely in, or -1 for none yet.
var hid_in: int = -1
var _otis: Crewmate
var _startle: Startle
var _vale: Crewmate
var _clem_walk: GroundWalker
var _mugs: Array[Node3D] = []
var _steam: Array[CPUParticles3D] = []
# Nell's flask on the table, for what's left once the mugs are full.
var _flask: Node3D
var _candle: Node3D
var _arm: CarryArm
var _vales_arms: Array[CarryArm] = []
var _cupped: Array[HandHold] = []
var _kitchen: Kitchen
var _cellar: Cellar
var _stairs: CellarStairs
var _drips: Dripping
var _torch: Node3D
var _place: HidingPlace
var _under: bool = false
var _friends: Array[ClemFollows] = []
var _hidden: Array[Node3D] = []
var _moved: Array[Callable] = []


func setup(world: Node3D, on: NightStage) -> void:
	stage = on
	_otis = world.get_node(^"Islanders/Neighbours/Otis") as Crewmate
	_vale = world.get_node(^"Islanders/Landing/Vale") as Crewmate
	_clem_walk = stage.clem.get_node(^"Walker") as GroundWalker
	set_process(false)
	set_physics_process(false)


## Plays the night from [param from] to the open door.
func play(from: StringName = &"window") -> void:
	set_physics_process(true)
	# The door, the storm behind it and the scream all come at once.
	MistVoice.limit_peaks(self)
	(stage.walk.hud as Hud3D).hint_held = true
	stage.borrow(_otis)
	stage.borrow(_vale)
	_cellar = Cellar.new()
	_cellar.fit(stage.house)
	_cellar.visitors = [stage.player, stage.clem, _otis]
	_stairs = CellarStairs.new()
	stage.house.add_child(_stairs)
	_stairs.fit(stage.house)
	(stage.clem.get_node(^"Reach") as Interactable3D).enabled = false
	_clem_walk.personal_space = 0.0
	_clem_walk.follow_ground = false
	var first: int = maxi(0, BEATS.find(from))
	await _set_out(first)
	for beat: StringName in BEATS.slice(first):
		beat_began.emit(beat)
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
	if first > BEATS.find(&"mugs"):
		_lay_mugs()
		for i: int in 3:
			_pour(i, 1.0)
		if not Game.dialogue.is_set(Flask.POURED):
			Game.dialogue.set_flag(Flask.POURED)
		_put_down_candle(CANDLE_ON_TABLE)
		if first <= BEATS.find(&"hide"):
			await _sit_down()
		else:
			_knock_over()
		stage.shot(AT_TABLE, OVER_TABLE, 46.0)
	else:
		stage.let_go(Vector3(0.4, 0, -1))
	if first > BEATS.find(&"dark"):
		stage.blow_door_open()
		stage.storm.door(true)
		_stairs.swing(true, 0.5)
		_put_out_the_lights(0.1)
		_cold_light()


#region The window


# Clem goes to look, and you can too. Nothing comes of it: ships asking for help
# that nobody is going to, and somebody standing still who might be a post.
func _window() -> void:
	stage.clem.rest()
	stage.send(stage.clem, PackedVector3Array([BY_WINDOW]), 1.7, Vector3.FORWARD)
	stage.let_go(Vector3(1, 0, 0.2))
	await stage.wait(3.5)
	stage.fleet.fire(1)
	await stage.wait(1.5)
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
	var view: NightStage.WindowView = stage.look_out(out.global_position + ahead * 20.0 + side * 1.4 + Vector3.UP * 0.6,
			50.0, Vector2(20, 9))
	stage.fleet.fire(1)
	await stage.wait(3.2)
	await stage.say(&"flares")
	stage.fleet.fire(2)
	await stage.wait(2.4)
	await stage.say(&"why_flares")
	await stage.wait(1.6)
	# Close under the window, among Nell's bushes. It is only there while it's lit.
	var still: Lurker.Hollow = Lurker.make(self)
	still.global_position = stage.on_ground(out.global_position + ahead * 4.6 + side * 2.2)
	# Its back is to the house. All you get is that somebody is there.
	still.rotation.y = out.global_rotation.y + 0.5
	still.hide()
	_only_in_the_flash(still)
	stage.storm.strike(1.3, -7.0)
	await stage.wait(2.3)
	await stage.say(&"who")
	await stage.wait(0.7)
	stage.storm.strike(1.0, -6.0)
	await stage.wait(2.2)
	# The third flash shows the same patch of garden with nobody in it.
	still.queue_free()
	stage.storm.strike(0.7, -4.0)
	await stage.wait(1.5)
	await stage.say(&"nobody")
	view.finish()


func _only_in_the_flash(it: Node3D) -> void:
	while is_instance_valid(it) and not it.is_queued_for_deletion():
		it.visible = stage.storm.flash > 0.02
		await get_tree().process_frame


#endregion
#region The door


# Somebody knocks, and it is held far longer than is comfortable. All you get to
# see of them is where their feet stop the light.
func _knock() -> void:
	stage.put(stage.player, Vector3(-0.32, 0.03, -1.95), THRESHOLD)
	stage.put(stage.clem, Vector3(-0.8, 0.03, -1.85), THRESHOLD)
	stage.mood(stage.clem, &"worried", 0.8)
	stage.lull(-14.0, 1.0)
	stage.shot(Vector3(-1.15, 0.8, -0.05), Vector3(0.28, 0.78, -3.8), 44.0)
	await stage.wait(2.6)
	stage.storm.feet(true)
	_rap(2, 0.0)
	await stage.wait(4.2)
	await stage.say(&"did_you_hear")
	await stage.wait(2.2)
	# Down at the boards, where the light is.
	stage.shot(Vector3(0.24, 0.2, -1.75), Vector3(0.74, 0.16, -3.9), 40.0)
	await stage.wait(1.6)
	stage.storm.strike(1.9, -8.0)
	await stage.wait(0.45)
	stage.storm.strike(1.5, -8.0)
	await stage.wait(2.1)
	_rap(3, 3.0)
	await stage.wait(1.8)
	stage.shot(Vector3(-1.15, 0.8, -0.05), Vector3(0.28, 0.78, -3.8), 44.0)
	await stage.say(&"might_be_nell")
	await stage.wait(3.2)
	_rap(2, 2.0)
	await stage.wait(1.2)
	await stage.say(&"please")
	stage.let_go(Vector3(0.2, 0, -1))
	await stage.ask(Vector3(0.7, 0.95, -3.5), Vector3(1.2, 1.7, 0.95), "Open the door",
			func() -> void: _rap(3, 2.0), 9.0)


# Knuckles on a thick plank: the tap of them, and the whole door under it.
func _rap(times: int, db: float) -> void:
	for i: int in times:
		var at: Vector3 = THRESHOLD + Vector3.UP * 0.8
		stage.sound_at(KNOCK, at, db + 4.0, randf_range(0.7, 0.76))
		stage.sound_at(THUD, at, db + 6.0, randf_range(0.9, 0.96))
		await stage.wait(0.34)


# It is only Otis. The relief is real, and it lasts long enough to believe in.
func _let_otis_in() -> void:
	stage.shot(Vector3(1.05, 1.14, -0.7), Vector3(0.52, 0.86, -3.7), 44.0)
	# Beside the latch, clear of the leaf as it comes round.
	stage.put(stage.player, Vector3(-0.12, 0.03, -3.2), THRESHOLD)
	stage.put(stage.clem, Vector3(-0.45, 0.03, -2.1), THRESHOLD)
	await stage.latch()
	stage.storm.feet(false)
	_otis.set_present(true)
	# Behind the leaf: stood any nearer he showed through the shut door.
	stage.put(_otis, Vector3(0.74, 0.02, -4.02), INSIDE)
	stage.mood(_otis, &"worried", 1.0)
	_drench(_otis)
	stage.open_door()
	stage.sound(GUST, -3.0, 1.2)
	stage.lull(3.0, 0.25)
	stage.storm.strike(0.8, -3.0, true)
	_let_fog_in()
	await stage.wait(1.9)
	await stage.say(&"hide_in_here")
	stage.calm(stage.clem)
	await stage.say(&"come_in")
	stage.send(_otis, PackedVector3Array([Vector3(0.5, 0.02, -2.5), Vector3(0.05, 0.02, -1.75)]),
			1.7, Vector3(-1, 0, 0.1))
	await stage.wait(2.0)
	stage.let_go(Vector3(0.35, 0, -1))
	stage.voice.cue(&"shut_it", 2.4)
	await stage.ask(Vector3(0.6, 0.95, -3.4), Vector3(1.4, 1.7, 1.1), "Shut the door",
			func() -> void: stage.voice.cue(&"shut_it", 2.4), 10.0)
	stage.put(stage.player, Vector3(-0.05, 0.03, -3.15), THRESHOLD)
	stage.put(stage.clem, Vector3(-1.75, 0.03, -1.7), THRESHOLD)
	stage.shot(Vector3(-0.75, 1.3, -1.6), Vector3(0.62, 1.0, -3.8), 42.0)
	await stage.shut_door()
	stage.lull(-6.0, 0.4)
	# You see the latch drop. You shut it. Remember that.
	await stage.latch()
	await stage.wait(1.6)
	await _warm_up()


func _drench(who: Crewmate) -> void:
	var model: CharacterModel = who.get_node(^"Model/Character") as CharacterModel
	if model.soaking != null and not is_instance_valid(_drips):
		_drips = Dripping.start(who, model.soaking)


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
	for i: int in 3:
		if i > 0:
			await stage.wait(0.7)
		_roll_in()


# Each breath of it leaves all at once: a puff still waiting its turn is drawn
# solid black where the fog starts.
func _roll_in() -> void:
	var fog: CPUParticles3D = CPUParticles3D.new()
	fog.amount = 15
	fog.lifetime = 5.2
	fog.one_shot = true
	fog.explosiveness = 1.0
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
	_candle = Props.candle()
	_arm = CarryArm.candle(stage.hero)
	stage.player.toolbar.carry(CANDLE)
	_arm.grip.add_child(_candle)
	_candle.position.y = 0.008


func _put_down_candle(at: Vector3) -> void:
	if is_instance_valid(_arm):
		_candle.reparent(stage.house)
		_arm.queue_free()
		_arm = null
	stage.player.toolbar.put_down_carried()
	_candle.global_transform = Transform3D(stage.house.global_basis, stage.house.to_global(at))


func _physics_process(delta: float) -> void:
	if stage != null and stage.player.controls_enabled:
		for friend: ClemFollows in _friends:
			friend.step(delta, false)
		# Down under the floor the storm is further off, whenever you go there.
		var under: bool = _here().y < UNDERGROUND
		if under != _under:
			_under = under
			stage.storm.go_under(under, 0.8)


func _process(_delta: float) -> void:
	if is_instance_valid(_torch):
		var beat: float = sin(Time.get_ticks_msec() * 0.017) * sin(Time.get_ticks_msec() * 0.0073)
		(_torch.get_node(^"Fire") as OmniLight3D).light_energy = Props.TORCHLIGHT + beat * 0.2


# Down for the tin and the milk. Two people are upstairs. You count three.
func _down_the_cellar() -> void:
	stage.let_go(Vector3(-0.9, 0, 1))
	await stage.ask(CELLAR_DOOR + Vector3(0, 0.95, 0), Vector3(1.0, 1.7, 1.5),
			"Open the cellar", func() -> void: stage.voice.cue(&"cellar_door", 3.0))
	# From inside, in the dark: a crack of light, and then you in it.
	stage.put(stage.player, Vector3(-1.72, 0.03, 1.72), Vector3(-3.2, 0, 1.72))
	stage.shot(Vector3(-3.78, 0.5, 1.32), Vector3(-2.2, 0.88, 1.8), 68.0)
	stage.lull(-15.0, 4.0)
	await stage.wait(1.1)
	stage.sound_at(CREAK, Vector3(-2.4, 1.0, 1.8), 3.0, 0.42)
	_stairs.swing(true, 3.4)
	await stage.wait(4.6)
	# Alone with one candle under your chin is no place for a smile.
	stage.mood(stage.player, &"worried", 0.75)
	# On the top step, looking down them, so the camera has the landing behind it
	# and never has to be turned for you.
	stage.put(stage.player, Vector3(-3.25, 0.03, 1.12), Vector3(-3.25, 0, -2.0))
	stage.let_go(Vector3(0, -0.3, -1))
	stage.storm.go_under(true)
	await _walk_down()
	# The ordinary sound of two friends overhead, so you know what two is.
	_potter()
	await _take_from_the_shelves()
	await _three_sets_of_feet()
	stage.put(stage.clem, Vector3(1.4, 0.03, 1.85), CELLAR_DOOR)
	stage.put(_otis, Vector3(1.15, 0.02, 1.1), CELLAR_DOOR)
	# Clear of the shelves, or the camera is squeezed up against your face.
	stage.put(stage.player, _cellar.up(Vector3(-0.4, 0.02, -3.6)), _cellar.up(Vector3(-1.3, 0, 1)))
	stage.let_go(Vector3(-1, 0, -0.2))
	while CellarStairs.below(_here()):
		await get_tree().physics_frame
	stage.storm.go_under(false, 0.8)
	await _back_upstairs()


# The milk and the chocolate, whichever you reach for first. The voices upstairs speak up
# once you have one of them.
func _take_from_the_shelves() -> void:
	var things: Array[Node3D] = [_cellar.milk, _cellar.tin]
	var items: Array[Item] = [Kitchen.MILK, Kitchen.TIN]
	var spots: Array[Interactable3D] = [
		stage.offer(_cellar.up(Cellar.MILK + Vector3(0.5, 0.2, 0)), Vector3(1.2, 1.3, 1.3),
				func() -> String: return "Take the milk"),
		stage.offer(_cellar.up(Vector3(Cellar.TIN.x, 1.0, -6.3)), Vector3(1.1, 1.4, 1.3),
				func() -> String: return "Take the chocolate"),
	]
	var taken: Array[int] = []
	for i: int in 2:
		spots[i].interacted.connect(func(_who: Player3D) -> void:
			stage.sound(CLOTH, -8.0)
			things[i].hide()
			Kitchen.pocket(stage.player, items[i])
			taken.append(i)
			stage.asking = null if taken.size() == 2 else spots[1 - i]
			spots[i].queue_free(), CONNECT_ONE_SHOT)
	stage.asking = spots[0]
	while taken.is_empty():
		await get_tree().physics_frame
	stage.voice.cue(&"spoons", 2.8)
	await stage.wait(3.0)
	stage.voice.cue(&"four", 2.4)
	var said: bool = taken.size() == 2
	while taken.size() < 2:
		await get_tree().physics_frame
	# Both taken already: let the second line finish before the feet.
	if said:
		await stage.wait(2.4)


# Every third tread has something to say about it.
func _walk_down() -> void:
	var last: int = 0
	while _here().y > Cellar.PLACE.y + 0.4:
		var tread: int = ceili(-_here().y / 0.6)
		if tread != last and CellarStairs.below(_here()):
			last = tread
			stage.sound_at(CREAK, _here(), -5.0, randf_range(0.5, 0.64))
		await get_tree().physics_frame


# Where the player is in the house.
func _here() -> Vector3:
	return stage.house.to_local(stage.player.global_position)


func _potter() -> void:
	for step: Vector2 in [Vector2(0, 0.9), Vector2(1, 0.2), Vector2(0, 0.45), Vector2(1, -0.2),
			Vector2(0, 0.9), Vector2(1, 0.2), Vector2(0, Cellar.CLEM_AT), Vector2(1, Cellar.OTIS_AT)]:
		await stage.wait(1.35)
		_cellar.tread(int(step.x), step.y)


func _three_sets_of_feet() -> void:
	stage.put(stage.player, _cellar.up(Vector3(0.0, 0.02, -5.85)), _cellar.up(Vector3(-0.3, 0, -7)))
	# From behind, down the length of the shelves: whatever is over there is over
	# there with you.
	stage.shot(_cellar.up(Vector3(0.9, 1.45, -3.9)), _cellar.up(Vector3(-0.5, 1.45, -6.2)), 58.0)
	var height: Marker3D = Marker3D.new()
	_cellar.add_child(height)
	height.position = Vector3(-0.95, 2.3, -5.4)
	await stage.wait(2.4)
	# Both of them have stopped. Something hasn't.
	stage.lull(-24.0, 3.0)
	_cellar.tread(2, Cellar.THIRD_FROM + 0.45, true)
	await stage.wait(1.7)
	stage.hero.watch = height
	stage.hero.turn_head(-0.9, 0.8)
	stage.mood(stage.player, &"worried", 0.9)
	stage.shot(_cellar.up(Vector3(0, 1.05, -4.35)), _cellar.up(Vector3(-0.75, 2.35, -6.05)), 60.0)
	_cellar.tread(2, -1.72, true)
	await stage.wait(2.3)
	_cellar.tread(2, -1.36, true)
	await stage.wait(2.9)
	_cellar.tread(2, Cellar.THIRD_AT, true)
	await stage.wait(0.5)
	_cellar.dust(Cellar.THIRD_AT)
	# It stands there. So do they. So do you.
	await stage.wait(9.0)
	await stage.say(&"found_it")
	await stage.wait(1.2)
	stage.hero.turn_head(0.0, 0.5)
	stage.hero.watch = null
	height.queue_free()


#endregion
#region The table


func _back_upstairs() -> void:
	stage.put(stage.player, Vector3(-1.75, 0.03, 1.6), RANGE)
	stage.shot(Vector3(-1.9, 1.35, 1.2), Vector3(1.0, 0.95, 1.3), 46.0)
	# Down on the table as the picture cuts: you'll want both hands for the pot.
	_put_down_candle(CANDLE_BY_THE_MUGS)
	stage.sound_at(CREAK, Vector3(-2.4, 1.0, 1.8), -4.0, 0.55)
	_stairs.swing(false, 1.3)
	await stage.wait(1.4)
	stage.lull(-5.0, 2.0)
	await stage.say(&"walking_about")
	stage.let_go(Vector3(1, 0, -0.5))


# The same table with the chopping board put away. Without the art there was
# never a board on it.
func _clear_the_table() -> void:
	var table: Node3D = stage.house.get_node(^"Dressing/Supper/FamilyTable") as Node3D
	if not ResourceLoader.exists(CLEAR_TABLE) or not table.visible:
		return
	var clear: ThirdPartyModel = ThirdPartyModel.new()
	clear.path = CLEAR_TABLE
	clear.keep_placement = true
	clear.tint = TABLE_TINT
	stage.house.add_child(clear)
	clear.global_transform = (table.get_node(^"Model/Model") as Node3D).global_transform
	table.hide()
	_hidden.append(table)
	_moved.append(clear.queue_free)


func _lay_mugs() -> void:
	_clear_the_table()
	for prop: String in ["ChoppedLeek", "CarrotsAndLeeks", "Onion", "SecondOnion", "LeafBowl",
			"NellsTea", "NellsCoin1", "NellsCoin2", "NellsCoin3", "VegetableCrate", "TeaTowel"]:
		_hide_for_the_night(stage.house.get_node("Dressing/Supper/" + prop) as Node3D)
	# Supper's bread was eaten with supper.
	_hide_for_the_night(stage.house.get_node(^"Dressing/Worktop/BreadBasket") as Node3D)
	for i: int in 3:
		var mug: Node3D = Props.mug(MUG_COLOURS[i])
		stage.house.add_child(mug)
		# Together by the pot, to be handed round once they are full.
		mug.position = Vector3(0.45 + (i - 1) * 0.17, TABLE_TOP, 0.2)
		_mugs.append(mug)
		_steam.append(null)
	_flask = Props.flask()
	stage.house.add_child(_flask)
	_flask.position = FLASK_AT
	_moved.append(_flask.queue_free)


func _hide_for_the_night(thing: Node3D) -> void:
	if thing.visible:
		thing.hide()
		_hidden.append(thing)


func _pour(i: int, amount: float) -> void:
	if i == _mugs.size():
		Props.fill_flask(_flask, amount)
		return
	Props.fill(_mugs[i], amount)
	# As soon as you could stop: whatever comes in later reads every mug's steam.
	if amount >= Kitchen.ENOUGH and _steam[i] == null:
		_steam[i] = Props.steam_over(_mugs[i])


# One slow pour each. No score and no stars: it is the last kind thing tonight.
func _three_mugs() -> void:
	_kitchen = Kitchen.new()
	stage.house.add_child(_kitchen)
	_kitchen.setup(stage)
	# Down on the table, for a save loaded here: it comes back in your hand.
	_put_down_candle(CANDLE_BY_THE_MUGS)
	await _kitchen.cook(func() -> void: _groan())
	await stage.fade.fade_out(0.35)
	_lay_mugs()
	_put_down_candle(CANDLE_BY_THE_MUGS)
	stage.put(stage.player, Vector3(0.45, 0.03, 0.76), Vector3(0.45, 0, -1))
	stage.put(stage.clem, Vector3(1.5, 0.03, 1.12), Vector3(0.6, 0, 0.1))
	stage.put(_otis, Vector3(-0.12, 0.02, 0.98), Vector3(0.4, 0, 0))
	stage.shot(Vector3(0.98, 1.28, -0.72), Vector3(0.44, 0.93, 0.2), 42.0)
	_kitchen.take_up(_mugs)
	await stage.wait(0.6)
	stage.fade.fade_in(0.5)
	stage.notice.ask("Hold to pour")
	# What's left goes in Nell's flask, the same way: one more slow pour.
	await _kitchen.pour(_mugs, _pour, _flask, _speak_of_the_flask)
	Props.cork(_flask, true)
	stage.sound(CREAK, -12.0, 1.7)
	Game.dialogue.set_flag(Flask.POURED)
	stage.notice.clear()
	await stage.wait(0.6)
	await stage.fade.fade_out(0.5)
	_kitchen.queue_free()
	_kitchen = null
	_put_down_candle(CANDLE_ON_TABLE)
	await _sit_down()
	stage.shot(AT_TABLE, OVER_TABLE, 46.0)
	stage.fade.fade_in(0.9)
	await _drink()


# Said while you pour, so it's a bubble: the banner would take the same button. The picture
# moves along to take in the flask, and Clem, who says it.
func _speak_of_the_flask() -> void:
	stage.glide(Vector3(0.95, 1.32, -1.3), Vector3(0.84, 1.15, 0.2), 1.1)
	stage.voice.cue(&"what_is_left", 4.0)


func _sit_down() -> void:
	# In your bag by now.
	_flask.hide()
	var seats: Array[Node3D] = [stage.player, _otis, stage.clem]
	var looks: Array[float] = [0.42, 0.5, 0.52]
	for i: int in 3:
		await stage.sit(seats[i], STOOLS[i], Vector3(STOOLS[i].x, 0, 1.0),
				Vector3(looks[i], 1.12, 0.35))
		_mugs[i].position = HELD[i]
		_mugs[i].rotation = Vector3(TIPPED[i], 0, 0)
		_cupped.append_array(CarryArm.cup(seats[i].get_node(^"Model/Character") as CharacterModel,
				_mugs[i], stage.house))


# Hands off the mugs, which are set down where they were.
func _put_mugs_down() -> void:
	for hold: HandHold in _cupped:
		if is_instance_valid(hold):
			hold.queue_free()
	_cupped.clear()
	# They stay where they were dropped.
	if is_instance_valid(_startle):
		_startle.finish()
		return
	_knock_over()


# Loaded after the fright: knocked over and gone cold.
func _knock_over() -> void:
	for i: int in _mugs.size():
		_mugs[i].transform = Startle.tumble(60.0, _mugs[i].transform,
				Startle.LANDS[i] + Vector3.UP * (TABLE_TOP + Startle.GIRTH), Startle.POINTS[i])
		(_mugs[i].get_node(^"Drink") as Node3D).hide()
		if is_instance_valid(_steam[i]):
			_steam[i].queue_free()


# Nearly cosy. The door behind them is shut, and you remember shutting it.
func _drink() -> void:
	stage.shot(AT_TABLE, OVER_TABLE, 46.0)
	stage.creep(0.34, 34.0)
	stage.calm(stage.player)
	stage.calm(stage.clem)
	await stage.wait(4.0)
	await stage.say(&"stay_up")
	await stage.wait(4.5)
	stage.lull(-28.0, 8.0)
	await stage.say(&"find_them")
	await stage.wait(5.0)
	await stage.say(&"gone_quiet")
	await stage.wait(2.0)
	await _past_the_window()


# Behind all three of them, and nobody points it out: the picture stays on the
# table. The lightning shows somebody a way down the garden, then a face at the
# glass, then nobody. Whoever is watching the window sees it.
func _past_the_window() -> void:
	var it: Lurker.Hollow = Lurker.make(stage.house.get_parent())
	var fog: MeshInstance3D = Props.lit_fog()
	stage.house.get_parent().add_child(fog)
	fog.global_position = _through_the_glass(Vector3(-2.5, 1.6, -9.5))
	fog.look_at(_through_the_glass(Vector3(-2.5, 1.6, -4.0)))
	it.hide()
	_only_in_the_flash(it)
	_only_in_the_flash(fog)
	await stage.wait(1.9)
	_stand_outside(it, Vector3(-3.1, 0.0, -8.6), AT_TABLE, Vector3(0, 0, 0.12))
	stage.storm.strike(2.6, -12.0)
	await stage.wait(2.7)
	# Its face to the pane, and its head on one side.
	var at_the_glass: Vector3 = Vector3(-1.6, 0.3, -4.8)
	_stand_outside(it, at_the_glass, AT_TABLE, Vector3(0.0, 0.05, 0.5))
	var glare: OmniLight3D = OmniLight3D.new()
	glare.light_color = Color("cfe0ff")
	glare.light_energy = 3.0
	glare.omni_range = 3.0
	glare.light_volumetric_fog_energy = 0.0
	stage.house.get_parent().add_child(glare)
	glare.global_position = _through_the_glass(at_the_glass + Vector3(0.5, 2.1, 1.0))
	glare.hide()
	_only_in_the_flash(glare)
	stage.storm.strike(1.6, -8.0)
	await stage.wait(2.9)
	# An empty garden, which is worse. It has gone round to the door.
	it.queue_free()
	glare.queue_free()
	stage.storm.strike(1.2, -6.0)
	await stage.wait(1.9)
	fog.queue_free()
	await stage.wait(1.4)


# Puts it in the garden, looking at [param towards], both in the house's space.
func _stand_outside(it: Lurker.Hollow, at: Vector3, towards: Vector3, head: Vector3) -> void:
	it.global_position = _through_the_glass(at)
	var gap: Vector3 = _through_the_glass(towards) - it.global_position
	it.rotation.y = atan2(-gap.x, -gap.z)
	it.velocity = Vector3.ZERO
	it.thrown_head = head


# Where a place beyond the kitchen window, in the house, is on the island.
func _through_the_glass(at: Vector3) -> Vector3:
	return stage.facade.outdoors(stage.house.to_global(at))


#endregion
#region The dark


# The lights go one at a time, the furthest from the table last to be missed.
func _lights_out() -> void:
	stage.mood(_otis, &"worried", 0.9)
	stage.mood(stage.clem, &"worried", 0.9)
	# The latch lifts by itself, and drops. Then the wind has the door, and what
	# comes in takes the lights.
	stage.sound_at(CREAK, THRESHOLD + Vector3.UP, 0.0, 0.36)
	await stage.wait(1.0)
	await stage.latch()
	await stage.wait(1.1)
	stage.shot(Vector3(-0.85, 1.02, -0.95), Vector3(0.82, 1.0, -4.0), 52.0)
	stage.creep(0.16, 1.4)
	stage.sound(GUST, -12.0, 0.6)
	stage.blow_door_open()
	await stage.wait(NightStage.Facade.WindDoor.BURSTS_AT)
	stage.storm.door(true)
	stage.lull(4.0, 0.1)
	stage.storm.strike(0.12, 2.0, true)
	stage.gust(GUST, -1.0, 0.85, 4.5)
	_blow_in()
	# The draught has the cellar doors open as well.
	_stairs.swing(true, 0.5)
	_put_out_the_lights(2.6)
	# The same moment again, from the table.
	await stage.wait(0.35)
	stage.shot(AT_TABLE, OVER_TABLE, 46.0)
	stage.jolt(0.03)
	_jump()
	await stage.wait(3.0)
	_cold_light()
	await stage.wait(1.3)
	_startle.ease_back()
	for who: Node3D in [stage.player, _otis, stage.clem]:
		stage.mood(who, &"worried", 1.0)
	await stage.wait(0.9)
	_look(TWINS, 1)
	await stage.say(&"did_you")
	_look(THRESHOLD + Vector3.UP * 1.2, 0)
	await stage.wait(2.2)
	_look(THRESHOLD + Vector3.UP * 1.5, 1)
	_look(THRESHOLD + Vector3.UP * 1.5, 2)
	stage.sound_at(CREAK, THRESHOLD + Vector3.UP, 2.0, 0.4)
	await stage.wait(1.6)
	_look(_eyes(0), 2)
	_look(_eyes(2), 0)
	await stage.say(&"i_shut_it")
	stage.lull(-6.0, 2.5)
	_look(_eyes(2), 1)
	await stage.wait(1.4)
	# Clem has seen enough of the door, and looks at the two who haven't moved.
	_look(_eyes(0), 2)
	await stage.say(&"hide")


# Where one of the three at the table turns their eyes, by seat.
func _look(at: Vector3, seat: int) -> void:
	if is_instance_valid(_startle):
		_startle.look(seat, at)


func _eyes(seat: int) -> Vector3:
	return STOOLS[seat] + Vector3(0.0, 0.62, 0.0)


func _jump() -> void:
	_startle = Startle.new()
	_startle.stage = stage
	stage.house.add_child(_startle)
	for steam: CPUParticles3D in _steam:
		if is_instance_valid(steam):
			steam.emitting = false
	_startle.begin([stage.player, _otis, stage.clem], _mugs, _cupped, TABLE_TOP)
	_cupped.clear()


# Whatever the wind had with it, along the floor and over the table.
func _blow_in() -> void:
	var leaves: CPUParticles3D = CPUParticles3D.new()
	leaves.one_shot = true
	leaves.explosiveness = 0.72
	leaves.amount = 34
	leaves.lifetime = 2.6
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(0.45, 0.8, 0.1)
	leaves.direction = Vector3(-0.12, 0.12, 1.0)
	leaves.spread = 17.0
	leaves.gravity = Vector3(0, -2.1, 0)
	leaves.initial_velocity_min = 2.4
	leaves.initial_velocity_max = 5.6
	leaves.damping_min = 0.9
	leaves.damping_max = 1.8
	leaves.particle_flag_rotate_y = true
	leaves.angle_max = 360.0
	leaves.angular_velocity_min = -420.0
	leaves.angular_velocity_max = 420.0
	leaves.scale_amount_min = 0.6
	leaves.scale_amount_max = 1.3
	leaves.mesh = _leaf()
	stage.house.add_child(leaves)
	leaves.position = Vector3(0.7, 0.95, -3.7)
	leaves.emitting = true
	leaves.finished.connect(leaves.queue_free)


# A leaf, folded a little along its middle.
func _leaf() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along: Array[Vector2] = [Vector2(0, -0.032), Vector2(0.011, -0.016), Vector2(0.015, 0.002),
			Vector2(0.009, 0.02), Vector2(0, 0.034)]
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			var a: Vector3 = Vector3(along[i].x * side, along[i].y, along[i].x * 0.45)
			var b: Vector3 = Vector3(along[i + 1].x * side, along[i + 1].y, along[i + 1].x * 0.45)
			for corner: Vector3 in [a, b, Vector3(0, b.y, 0), a, Vector3(0, b.y, 0), Vector3(0, a.y, 0)]:
				st.set_normal(Vector3(-0.4 * side, 0, 0.9))
				st.add_vertex(corner)
	var skin: StandardMaterial3D = NightStage.paint(Color("3b3a22"), 0.75)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(skin)
	return st.commit()


func _put_out_the_lights(seconds: float) -> void:
	stage.darken(DARK, seconds)
	stage.dim_the_air(0.045, seconds)
	_snuff_the_house(seconds * 0.92)
	var lit: Array[Light3D] = []
	for node: Node in stage.house.find_children("*", "Light3D", true, false):
		var light: Light3D = node as Light3D
		# Lanterns look after their own; the one on the table is yours.
		if not _candle.is_ancestor_of(light) and not light.get_parent() is Lantern \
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
		moon.light_cull_mask &= ~Cellar.LAYER
		moon.omni_range = 4.2
		stage.house.add_child(moon, true)
		moon.position = at
		create_tween().tween_property(moon, "light_energy", 0.75, 1.5)


# Where to? Down the cellar, or up under the beds. There isn't long, and whoever
# is still about when it runs out gets the table again.
func _hide() -> void:
	_put_mugs_down()
	_kick_the_stools_away()
	_place = null
	var again: bool = false
	while _place == null:
		await _run_for_it(again)
		again = true
	var hiding: Hiding = Hiding.new()
	hiding.stage = stage
	hiding.place = _place
	hiding.candle = _candle
	stage.house.add_child(hiding)
	hiding.begin()
	await hiding.over
	# Nobody comes in. One voice from outside is enough.
	stage.lull(0.0, 0.3)
	stage.sound(CLANG, -8.0, 0.6)
	hiding.hear()
	await stage.say(&"out_now")
	hiding.dissolve()
	await stage.wait(1.5)
	await stage.say(&"nell_sent_me")
	await stage.wait(1.6)
	await stage.fade.fade_out(0.4)
	hiding.queue_free()


# The second time, nobody has just told you where to go.
func _run_for_it(again: bool) -> void:
	var three: Array[Node3D] = [stage.player, stage.clem, _otis]
	for i: int in 3:
		stage.stand(three[i])
		stage.put(three[i], RUN_FROM[i], CELLAR_DOOR if i == 0 else RUN_FROM[0])
	_pick_up_candle()
	stage.mood(stage.player, &"worried", 0.9)
	_together()
	var hunt: Hunt = Hunt.new()
	hunt.stage = stage
	hunt.candle = _candle
	hunt.friends = [stage.clem, _otis]
	stage.house.add_child(hunt)
	var places: Array[HidingPlace] = _hiding_places()
	hunt.begin(places)
	if stage.fade.is_covering():
		stage.fade.fade_in(0.3)
	stage.lull(2.0, 0.4)
	stage.let_go(Vector3(-1, -0.1, 0.15))
	if again:
		stage.voice.cue(&"where_to", 3.0)
	stage.storm.strike(0.5, 0.0, true)
	_place = await hunt.over
	hid_in = places.find(_place)
	_part()
	if _place == null:
		await hunt.take(again)
		for friend: Crewmate in [stage.clem, _otis]:
			friend.set_present(false)
		hunt.queue_free()
		# Nothing at all, for longer than you would like.
		await stage.wait(1.9)
		return
	hunt.queue_free()
	stage.player.controls_enabled = false
	await stage.fade.fade_out(0.22)
	_put_down_candle(_place.candle)
	stage.hero.hide()
	for friend: Crewmate in [stage.clem, _otis]:
		friend.set_present(false)
	stage.put(stage.player, _place.out, _place.aim)
	stage.storm.go_under(_place.below, 0.4)
	stage.lull(-9.0, 1.0)
	stage.fade.fade_in(0.5)


func _hiding_places() -> Array[HidingPlace]:
	var table: HidingPlace = HidingPlace.new()
	table.in_cellar(_cellar)
	var by_window: HidingPlace = HidingPlace.new()
	by_window.under_bed(Vector3(-2.43, 3.88, -2.95), Vector3(-2.3, 4.245, -2.9),
			Vector3(0.9, 1.5, 1.8))
	var by_map: HidingPlace = HidingPlace.new()
	by_map.under_bed(Vector3(0.08, 3.88, -2.74), Vector3(0.06, 4.245, -2.6),
			Vector3(1.8, 1.5, 0.9))
	return [table, by_window, by_map]


func _pick_up_candle() -> void:
	if is_instance_valid(_arm):
		return
	_arm = CarryArm.candle(stage.hero)
	stage.player.toolbar.carry(CANDLE)
	_candle.reparent(_arm.grip)
	_candle.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.008, 0))


# Whoever is with the player keeps up with them, wherever they go.
func _together(whom: Array[Crewmate] = [stage.clem, _otis]) -> void:
	for actor: Crewmate in whom:
		var friend: ClemFollows = ClemFollows.new()
		add_child(friend)
		friend.setup(stage.player, actor)
		friend.join()
		_friends.append(friend)


func _part() -> void:
	for friend: ClemFollows in _friends:
		friend.queue_free()
	_friends.clear()
	for actor: Crewmate in [stage.clem, _otis]:
		(actor.get_node(^"Walker") as GroundWalker).stop()
		# Stopped is not the same as told to stop running.
		(actor.get_node(^"Animator") as CrewAnimator).release_pose()
		stage.player.remove_collision_exception_with(actor)


# Nobody pushed one in. One is on its side, and there is nothing now between you
# and the door.
func _kick_the_stools_away() -> void:
	var gone: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.78, 0.0, -0.92)),
		Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.35, 0.17, -1.95)),
		Transform3D(Basis(Vector3.UP, -0.7), Vector3(1.62, 0.0, -0.85))]
	for i: int in 3:
		var stool: Node3D = stage.house.get_node("Dressing/Supper/Stool%d" % (i + 1)) as Node3D
		var stood: Transform3D = stool.transform
		stool.transform = Transform3D(gone[i].basis * stood.basis, gone[i].origin)
		_moved.append(func() -> void:
			if is_instance_valid(stool):
				stool.transform = stood)


# It has gone, or it says it has. Vale is outside with a torch, and will not come
# one step nearer the house.
func _vale_comes() -> void:
	if _place == null:
		_place = _hiding_places()[clampi(hid_in, 0, 2)]
	stage.stand(stage.player)
	stage.stand(stage.clem)
	stage.stand(_otis)
	_vale.set_present(true)
	stage.put(_vale, THRESHOLD, Vector3(0.7, 0, -8.0))
	_arm_vale()
	stage.send_outside(_vale, PackedVector3Array([Vector3(0.6, 0, -7.0)]), 3.0, Vector3(0.1, 0, 1))
	stage.clem.set_present(true)
	stage.hero.show()
	stage.put(stage.player, _place.out, _place.aim)
	stage.put(stage.clem, _place.beside, _place.out)
	stage.darken(TORCHLIT, 0.6)
	stage.lull(-3.0, 0.5)
	for light: Node in stage.house.find_children("ColdLight*", "OmniLight3D", false, false):
		(light as OmniLight3D).light_energy = 1.5
	# The torch, all the way in from the front door, to find your way out by.
	_torchlight(_place.behind)
	_torchlight(Vector3(0.6, 1.5, -2.7))
	stage.let_go(_place.aim - _place.out)
	stage.player.controls_enabled = false
	stage.fade.fade_in(0.5)
	await stage.say(&"is_it_gone")
	# Otis is out of the door before either of them.
	_otis.set_present(true)
	stage.put(_otis, THRESHOLD, Vector3(0.7, 0, -8.0))
	stage.send_outside(_otis, PackedVector3Array([Vector3(0.7, 0, -5.4),
			Vector3(0.75, 0, -6.4), Vector3(1.5, 0, -6.75)]), 2.8, Vector3(0, 0, 1))
	_together([stage.clem])
	stage.let_go()
	while CellarStairs.below(_here()) and _here().y < 0.5:
		await get_tree().physics_frame
	stage.storm.go_under(false, 0.8)


func _torchlight(at: Vector3) -> void:
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "ColdLight"
	glow.light_color = Color("ff9a50")
	glow.light_energy = 1.7
	glow.omni_range = 6.0
	glow.light_volumetric_fog_energy = 0.3
	stage.house.add_child(glow, true)
	glow.position = at


## Leaves everyone where they are, for the step outside.
func stop_following() -> void:
	set_physics_process(false)
	_part()


# The torch high and well out to the side, clear of the eyes that need the light; the sword
# low at the other side, blade straight down out of a thumb-up fist.
func _arm_vale() -> void:
	var model: CharacterModel = _vale.get_node(^"Model/Character") as CharacterModel
	_torch = Props.torch()
	var sword: Node3D = Props.sword()
	sword.basis = Basis(Vector3.RIGHT, PI) * sword.basis
	sword.position.y = 0.07
	_vales_arms = [
		CarryArm.handle(model, true, Vector3(-0.54, 1.46, -0.24), Vector3(-0.6, 0.3, -1),
				Vector3(-0.35, -1, 0), Vector3(-0.22, 0, 0.14), _torch),
		CarryArm.handle(model, false, Vector3(0.36, 0.94, -0.16), Vector3(-0.12, 0, -1),
				Vector3(0.4, -1, 0.6), Vector3.ZERO, sword)]
	set_process(true)


## Vale's torch and whoever is behind it, for the walk away down the lane.
func escorts() -> Array[Crewmate]:
	return [_vale, _otis]


## The fog has Vale. The torch goes with them, over [param seconds].
func lose_the_torch(seconds: float) -> void:
	if not is_instance_valid(_torch):
		return
	create_tween().tween_property(_torch.get_node(^"Fire"), "light_energy", 0.0, seconds)
	for part: Node in _torch.find_children("Tongue*", "MeshInstance3D", false, false):
		create_tween().tween_property(((part as MeshInstance3D).mesh as QuadMesh).material,
				"shader_parameter/intensity", 0.0, seconds)
	create_tween().tween_callback(_torch.hide).set_delay(seconds)


## Puts the house and everyone borrowed back as they were.
func finish() -> void:
	set_process(false)
	(stage.walk.hud as Hud3D).hint_held = false
	_part()
	stage.stand(_vale)
	stage.give_back()
	_put_mugs_down()
	stage.player.set_physics_process(true)
	stage.player.toolbar.put_down_carried()
	Kitchen.empty_pockets(stage.player)
	for thing: Node in _vales_arms + [_arm, _candle, _drips, _kitchen, _cellar, _stairs, _startle]:
		if is_instance_valid(thing):
			thing.queue_free()
	_vales_arms.clear()
	for mug: Node3D in _mugs:
		mug.queue_free()
	_mugs.clear()
	for thing: Node3D in _hidden:
		thing.show()
	_hidden.clear()
	for back: Callable in _moved:
		back.call()
	_moved.clear()


#endregion
