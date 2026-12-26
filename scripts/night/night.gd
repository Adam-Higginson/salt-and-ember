extends Node
## The storm is one continuous walk on the original island. Each film hands
## ownership back to the player's camera before the next encounter can start.

enum Part { DAY, BELLS, REVEAL, RUN, STONE, RETURN, ROOTS, WITNESS, DOOR, QUAY, PIER, END }

const LampSightline = preload("res://scripts/night/lamp_sightline.gd")
const MistVoice = preload("res://scripts/weather/mist_voice.gd")
const Sightings = preload("res://scripts/night/night_sightings.gd")
const Spray = preload("res://scripts/night/night_spray.gd")
const Recordings = preload("res://scripts/night/night_recordings.gd")
const Flight = preload("res://scripts/night/night_flight.gd")
const NightPath = preload("res://scripts/night/night_path.gd")
const BeaconSound = preload("res://scripts/night/beacon_sound.gd")
const BeaconPerformance = preload("res://scripts/night/beacon_performance.gd")
const Thunder = preload("res://scripts/night/night_thunder.gd")
const BANK: Shader = preload("res://shaders/beacon_bank.gdshader")
const Bedtime = preload("res://scripts/intro/twins_bedtime.gd")
const Landing = preload("res://scripts/intro/landing.gd")
const NightNotice = preload("res://scripts/night/night_notice.gd")
## How long the fog takes to have Vale, in seconds.
const FOG_ON_VALE: float = 3.6
const Voice = preload("res://scripts/night/night_voice.gd")
const NellsPan = preload("res://scripts/night/night_pan.gd")
## The head of the jetty, the only way left, and how near it counts.
const QUAY: Vector3 = Vector3(37.8, 1.62, 14.6)
const QUAY_REACHED: float = 6.0
const Cottage = preload("res://scripts/night/night_cottage.gd")
const Shrine = preload("res://scripts/night/night_shrine.gd")
const Encounters = preload("res://scripts/night/night_encounters.gd")
const Flask = preload("res://scripts/night/night_flask.gd")
const Checkpoint = preload("res://scripts/night/night_checkpoint.gd")
const Route = preload("res://scripts/night/night_route.gd")
const Goodbye = preload("res://scripts/night/night_goodbye.gd")
## Clem's run from there to the far end, where she is standing as the goodbye begins.
const OUT_THE_JETTY: PackedVector3Array = [QUAY, Vector3(37.6, 1.16, 11.0), Goodbye.CLEM_AT]
const ClemFollows = preload("res://scripts/night/clem_follows.gd")
const Tether = preload("res://scripts/night/night_tether.gd")

## How near a waiting Hollow you come before the game saves by itself: before it
## has seen you, and before saving stops.
const WARY: float = 16.0

var part: Part = Part.DAY
## The save made as the beat you're in began, while you're in Nell's house. A save
## there comes back to that: too much is in people's hands to come back halfway.
var house_save: Dictionary = {}
var cottage: Cottage = Cottage.new()
var shrine: Shrine = Shrine.new()
var fights: Encounters = Encounters.new()
var companion: ClemFollows = ClemFollows.new()
var goodbye: Goodbye = Goodbye.new()
var _notice: NightNotice = NightNotice.new()
var _pan: NellsPan = NellsPan.new()
var _tether: Tether = Tether.new()
var _harbour: BeaconSound = BeaconSound.new()
var _performance: BeaconPerformance
var _street: Array[Lantern] = []
var _voice: Voice = Voice.new()
var _route: PackedVector3Array
var _waiting: PackedVector3Array
var _remind: float = 0
var _camera: Camera3D
var _guarded: bool = false
var _wood_air: Array[ShaderMaterial] = []
var _watcher: Crab
var _reply: MistVoice
var _flask: Flask = Flask.new()
var _posts: Array[LampSightline] = []
var _reach: float = 5.4
var _flank: Marker3D
var _sightings: Sightings
var _seen: bool = false
var _fright: float = 0.0
var _flight: Flight
# The way down the lane, and which way that is from the step.
var _down_the_lane: PackedVector3Array = PackedVector3Array()
var _along: Vector3 = Vector3.FORWARD
var _trail: NightPath
var _guide: Marker3D = Marker3D.new()
var _path: Curve3D
var _guided_part: Part = Part.DAY
var _guide_delay: float = 0
var _beat: StringName = &""
# The beat a save has just come back to, which needn't be saved again.
var _back_to: StringName = &""
var _settling: bool = false
# The part whose foe you've come near, and the voyage been saved for it.
var _wary_of: Part = Part.DAY
## Black over a checkpoint until the player has been moved to it.
var _cover: ColorRect

@onready var _world: HomeWaters = get_parent() as HomeWaters
@onready var _bed: Bedtime = $"../NellsCottage/Bedtime"
@onready var _walk: HomeWalk = $"../Walk"
@onready var _player: Player3D = _walk.player
@onready var _spirit: LanternSpirit = $"../Player/LanternSpirit"
@onready var _storm: IslandStorm = $"../IslandStorm"
@onready var _stone: Node3D = $"../ShrineWood/ShrineStone"
@onready var _twin: Crewmate = $"../Islanders/Twin"
@onready var _walker: GroundWalker = $"../Islanders/Twin/Walker"
@onready var _actor: CrewAnimator = $"../Islanders/Twin/Animator"
@onready var _step: Marker3D = $"../NellsStepOut"
@onready var _pier: Marker3D = $"../BoatSteps"
@onready var _view: Camera3D = $"../Shots/BeaconFar"


func _ready() -> void:
	_walk.night_first = _world.emergency_crossing
	add_child(_harbour)
	_harbour.setup(_storm)
	add_child(_guide)
	add_child(_notice)
	add_child(_voice)
	add_child(cottage)
	add_child(shrine)
	add_child(fights)
	add_child(_pan)
	_pan.found.connect(_find_the_pan)
	_flask.setup(_player)
	add_child(_flask)
	add_child(_tether)
	_tether.setup(_player, _voice)
	_tether.turned_back.connect(_turned_back)
	add_child(companion)
	add_child(goodbye)
	cottage.setup(_world, _player)
	shrine.setup(_world, _player)
	fights.setup(_world, _player)
	companion.setup(_player, _twin)
	goodbye.setup(_world, _player)
	goodbye.parted.connect(_parted)
	_bed.fell_asleep.connect(_sleep)
	cottage.outside.connect(_reveal)
	cottage.house_night.beat_began.connect(_on_beat_began)
	shrine.hummed.connect(_song)
	shrine.rescued.connect(_rescued)
	fights.cleared.connect(_cleared)
	fights.beaten.connect(_keep_the_win)
	fights.landed.connect(_land_on_the_step)
	if Checkpoint.requested():
		_walk.came_ashore.connect(_jump, CONNECT_ONE_SHOT)
		_cover = _black_out()


func _exit_tree() -> void:
	Checkpoint.stop_trying()
	if _walk != null and is_instance_valid(_walk.hud):
		(_walk.hud as Hud3D).hint_held = false


## Whether nothing is after you and nothing is about to be, so you may save.
func is_calm() -> bool:
	if _settling:
		return false
	var pos: Vector3 = _player.global_position
	match part:
		Part.BELLS:
			return not house_save.is_empty() and _beat in cottage.house_night.CALM
		Part.RETURN:
			return pos.distance_to(Encounters.BRIAR) > Encounters.BRIAR_UNEASY
		Part.DOOR:
			return fights.phase == Encounters.Phase.LISTEN and not fights.is_near()
		Part.QUAY, Part.PIER:
			return true
	return false


## What to save for a player who asks to, now.
func capture(keeper: HomeKeeper) -> Dictionary:
	return house_save.duplicate() if part == Part.BELLS else _capture_at(keeper, Checkpoint.OPEN)


func _capture_at(keeper: HomeKeeper, stage: StringName) -> Dictionary:
	var data: Dictionary = keeper.capture_spot()
	HomeKeeper.part_of(data, HomeKeeper.HERE)[Checkpoint.NIGHT_MARK] = {
		"stage": stage,
		"beat": _beat,
		"hid_in": cottage.house_night.hid_in,
	}
	return data


# The night's own saves, made without a word: before each film and danger, and
# after each is over. [param on_the_step] says you stand out of Nell's door, wherever you are.
func _keep(stage: StringName = Checkpoint.OPEN, on_the_step: bool = false) -> void:
	var keeper: HomeKeeper = _world.get_node_or_null(^"Keeper") as HomeKeeper
	var data: Dictionary = _capture_at(keeper, stage) if keeper != null else {}
	if on_the_step and not data.is_empty():
		var here: Dictionary = HomeKeeper.part_of(data, HomeKeeper.HERE)
		var at: Vector3 = _step.global_position
		var out: Vector3 = _way_off_the_step()
		here["at"] = [at.x, at.y, at.z]
		here["facing"] = [out.x, out.y, out.z]
		here["yaw"] = _player.camera_rig.yaw_along(out)
	if stage == Checkpoint.HOUSE:
		house_save = data
		if _beat == _back_to:
			_back_to = &""
			return
	# Only a voyage somebody is playing, or the copy a tried night keeps.
	if not VoyageSlots.being_played and not Checkpoint.is_a_copy():
		return
	if Checkpoint.keep(data):
		get_tree().call_group(VoyageKeeper.GROUP, &"kept_by_the_story")


func _on_beat_began(beat: StringName) -> void:
	_beat = beat
	_keep(Checkpoint.HOUSE)


func _place(at: Vector3, facing: Vector3) -> void:
	_player.global_position = at + Vector3.UP * 0.12
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.face_towards(at + facing)
	_player.camera_rig.look_along(facing)


# A checkpoint starts on the evening jetty and is moved from there. Nobody should
# see that.
func _black_out() -> ColorRect:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var black: ColorRect = ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	return black


# Holds a moment for the fog and the lantern to settle, then shows the night.
func _uncover(after: float = 0.5) -> void:
	var lift: Tween = create_tween()
	lift.tween_interval(after)
	lift.tween_property(_cover, ^"modulate:a", 0.0, 1.1)
	lift.tween_callback(_cover.get_parent().queue_free)


func _jump() -> void:
	Checkpoint.continuing = false
	if Checkpoint.house_beat() == Checkpoint.DOOR:
		Checkpoint.keep_a_copy()
		Game.quests.quietly(func() -> void:
			for flag: StringName in Checkpoint.TO_THE_DOOR:
				Game.dialogue.set_flag(flag)
		)
	var here: Dictionary = Checkpoint.going_back
	Checkpoint.going_back = {}
	var mark: Dictionary = HomeKeeper.part_of(here, Checkpoint.NIGHT_MARK)
	var stage: StringName = StringName(str(mark.get("stage", "")))
	if Checkpoint.house_beat() in [Checkpoint.CLIMB, Checkpoint.STONE]:
		stage = Checkpoint.house_beat()
		here = _try_the_climb(stage)
	if stage == Checkpoint.HOUSE:
		# Until the bedroom has gone dark.
		_uncover(1.6)
		_beat = StringName(str(mark.get("beat", "window")))
		_back_to = _beat
		cottage.house_night.hid_in = str(mark.get("hid_in", -1)).to_int()
		cottage.up_already = true
		_put_to_bed(_beat)
		return
	_uncover()
	var climbing: bool = stage in [Checkpoint.CLIMB, Checkpoint.STONE]
	if Checkpoint.house_beat() != &"" and not climbing \
			and not Game.dialogue.is_set(&"home_night_rescue"):
		var asked: StringName = Checkpoint.house_beat()
		Checkpoint.keep_a_copy()
		_put_to_bed(asked)
		return
	if not climbing and not Game.dialogue.is_set(&"home_night_rescue"):
		_place(_step.global_position - _step.global_basis.z, _step.global_basis.z)
		return
	_dark()
	_empty_village()
	if climbing:
		_back_to_the_climb(here, stage)
		return
	shrine.sync_sleeping(true)
	_blackout(220.0)
	_storm.fog = 0.86
	_listen()
	_open_mist()
	if Game.dialogue.is_set(&"home_night_quay"):
		part = Part.PIER
		_place(QUAY, Vector3.FORWARD)
	elif Game.dialogue.is_set(&"home_night_door"):
		part = Part.QUAY
		_place(Vector3(-21.6, 14.35, 29.8), Vector3.RIGHT)
	elif Game.dialogue.is_set(&"home_night_beacon"):
		part = Part.DOOR
		_place(Encounters.BRIAR, Vector3.FORWARD)
		_wait_at_the_door()
	else:
		part = Part.RETURN
		_place(Vector3(-16.8, 24, 94.6), Vector3.LEFT)
	var safe: Transform3D = _player.global_transform
	if not here.is_empty():
		HomeKeeper.stand(_player, here)
	_spirit.show()
	_spirit.snap_to_player()
	companion.appear(-_player.camera_rig.global_basis.z)
	_remind = 0
	if here.is_empty():
		return
	var clem: Dictionary = HomeKeeper.part_of(HomeKeeper.part_of(here, "company"),
			HomeKeeper.TWIN)
	var beside: Vector3 = HomeKeeper.vector_of(clem.get("at"))
	if beside.distance_to(_player.global_position) < ClemFollows.LOST:
		_twin.global_position = beside
		_twin.reset_physics_interpolation()
	if _is_wary():
		_wary_of = part
	await _settle(here, safe)
	if stage == Checkpoint.WITNESS:
		_witness()


# Up to [param stage] of the climb without a save: where it would have been made.
func _try_the_climb(stage: StringName) -> Dictionary:
	Checkpoint.keep_a_copy()
	Game.quests.quietly(func() -> void:
		for flag: StringName in Checkpoint.TO_THE_CLIMB:
			Game.dialogue.set_flag(flag)
	)
	var at: Vector3 = _step.to_global(Vector3(-0.2, 0.0, -1.2))
	if stage == Checkpoint.STONE:
		at = _stone.global_position + Vector3(-2.6, 1.0, -0.96)
	return {"at": [at.x, at.y, at.z], "facing": [0.9, 0.0, 0.35]}


# Lands on the kept spot in the dark. If the island has changed and it isn't there,
# it's [param safe] instead.
func _settle(here: Dictionary, safe: Transform3D) -> void:
	_settling = true
	_player.controls_enabled = false
	for i: int in HomeKeeper.SETTLE_TICKS:
		await get_tree().physics_frame
	if not HomeKeeper.has_landed(_player, here):
		_player.global_transform = safe
		_player.reset_motion()
		_player.reset_physics_interpolation()
		_spirit.snap_to_player()
		companion.appear(-_player.camera_rig.global_basis.z)
	_player.controls_enabled = true
	_settling = false


# The fog has the harbour, and Clem is at Nell's step ready to run, or the two of
# you have reached the stone.
func _back_to_the_climb(here: Dictionary, stage: StringName) -> void:
	_blackout(220.0)
	_storm.fog = 0.68
	HomeKeeper.stand(_player, here)
	_twin.set_present(true)
	_twin.directed = true
	_twin.global_position = _step.to_global(Vector3(-1.05, 0, -0.7))
	_twin.reset_physics_interpolation()
	if stage == Checkpoint.STONE:
		part = Part.STONE
		_listen()
		shrine.begin()
		return
	_harbour.start_after_the_bells()
	_start_the_climb()


# Straight to [param beat] of the night in the house, by way of the beds.
func _put_to_bed(beat: StringName) -> void:
	var house: Node3D = _world.get_node(^"NellsCottage") as Node3D
	(_world.get_node(^"EveningLight") as EveningLight).show_lamplit_quay()
	house.visible = true
	cottage.first_beat = beat
	_place(house.to_global(Vector3(-1.56, 3.7, 0.5)), Vector3.FORWARD)
	_bed.go_to_sleep(_player)


func _dark() -> void:
	shrine.raise_stone()
	Audio.stop_music(0.8)
	# The promenade lamps live outside EveningLight's island lamp group.
	for node: Node in _world.get_node(^"Promenade").find_children("*", "", true, false):
		if node is Lantern and (node as Lantern).lit:
			_street.append(node as Lantern)
	# The normal island peal must not restart after the fog cuts the alarm.
	var bells: SoundSpot = _world.get_node(^"Island/Bells") as SoundSpot
	bells.automatic = false
	bells.stop()
	(_world.get_node(^"WindStreaks") as WindStreaks).hide()
	# Nobody but the Returners is out in this.
	(_world.get_node(^"FarWorld/Traffic") as Node3D).hide()
	# No gull sits out on a post in this.
	(_world.get_node(^"SmallLife/Gulls") as Node3D).hide()
	if _sightings == null:
		_sightings = Sightings.new()
		add_child(_sightings)
		var spray: Spray = Spray.new()
		add_child(spray)
		spray.darken(_world.get_node(^"SeaSpray") as SeaSpray)
	_wood_air.clear()
	for node: Node in _world.get_node(^"ShrineWood/Air").get_children():
		var haze: WarmHaze = node as WarmHaze
		if haze != null:
			var air: ShaderMaterial = haze.material_override as ShaderMaterial
			_wood_air.append(air)
			air.set_shader_parameter(&"storm", true)
	_storm.night = 1
	_storm.rain = 0.95
	_storm.beacon.doused = true
	_walk.boarding.enabled = false
	Chatter.hush_all(get_tree())
	for chatter: Node in get_tree().get_nodes_in_group(Chatter.GROUP):
		chatter.set_process(false)
	for node: Node in _world.find_children("*", "Node", true, false):
		if node is BedShot:
			# Let the wind, hull and surf carry on without the daytime calls.
			for clip: String in (node as BedShot).recordings:
				if "gull" in clip or "bell" in clip or "bird" in clip:
					node.process_mode = Node.PROCESS_MODE_DISABLED
		elif node is BedLoop and "bird" in (node as BedLoop).recording:
			node.process_mode = Node.PROCESS_MODE_DISABLED


func _sleep() -> void:
	await get_tree().create_timer(0.95, false).timeout
	if not Game.dialogue.is_set(&"home_twins_asleep"):
		return
	part = Part.BELLS
	_dark()
	# The window looks out on the real lane, so nobody may be left strolling in it.
	_empty_village()
	cottage.begin()


func _empty_village() -> void:
	(_world.get_node(^"Islanders/Landing") as Landing).close_quay()
	_world.get_node(^"PromenadeLife").set_physics_process(false)
	for node: Node in _world.find_children("*", "Node3D", true, false):
		if node is ShopCounter:
			(node.get_node(^"Reach") as Interactable3D).enabled = false
		if node is Crewmate and node != _twin:
			(node as Crewmate).set_present(false)
		if node is Driftseed:
			node.set_process(false)
			(node as Driftseed).hide()


func _hold(eye: Vector3, focus: Vector3, lens: float) -> void:
	_player.controls_enabled = false
	_player.reset_motion()
	_walk.hud.hide()
	if _camera == null:
		_camera = Camera3D.new()
		_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_camera)
	_camera.global_position = eye
	_camera.look_at(focus)
	_camera.fov = lens
	_camera.make_current()


func _release() -> void:
	_player.camera_rig.camera.make_current()
	_player.controls_enabled = true
	_walk.hud.show()
	_camera.queue_free()
	_camera = null


func _reveal() -> void:
	part = Part.REVEAL
	house_save = {}
	_empty_village()
	_flight = Flight.new()
	add_child(_flight)
	_flight.setup(_world)
	_twin.set_present(true)
	_twin.directed = true
	_twin.global_position = _step.to_global(Vector3(-1.05, 0, -0.7))
	_twin.reset_physics_interpolation()
	_twin.face_towards(_world.buoy.global_position)
	_player.face_towards(_world.buoy.global_position)
	# During this shot only the cued flashes should break the darkness.
	var lightning: Lightning = _storm.weather.get_node(^"Lightning") as Lightning
	var threshold: float = lightning.min_intensity
	lightning.min_intensity = 1.0
	_performance = BeaconPerformance.new()
	add_child(_performance)
	_performance.setup(_twin, _player, _world.buoy)
	_harbour.start()
	cottage.house_night.stage.fleet.gather(_world.buoy.global_position, _view.global_position)
	await _vale_tells_them()
	_player.face_towards(_world.buoy.global_position)
	_twin.face_towards(_world.buoy.global_position)
	_hold(_view.global_position, _view.global_position - _view.global_basis.z, _view.fov)
	await get_tree().create_timer(1.65, false).timeout
	var tower: Vector3 = _world.buoy.global_position
	var bowl: Vector3 = tower + Vector3.UP * 6.45
	_harbour.dead_light()
	_performance.steam(_world.buoy.get_node(^"Lamp/Brazier") as Node3D)
	_hold(tower + Vector3(7, 7.9, 15), bowl, 24)
	await create_tween().set_trans(Tween.TRANS_SINE).tween_property(
			_camera, "fov", 17.0, 2.8).finished
	_twins()
	await Voice.talk(_walk.conversation, &"never")
	await _follow_the_torch()
	await _bank_crosses(tower)
	_twin.face_towards(_player.global_position)
	await _look_for_the_torch()
	_harbour.wrong_song()
	_performance.listen(_stone)
	await get_tree().create_timer(2.55, false).timeout
	_performance.exchange_look()
	_player.face_towards(_twin.global_position)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color("b9ccff")
	glow.omni_range = 3.2
	glow.light_energy = 1.1
	glow.light_volumetric_fog_energy = 0.0
	add_child(glow)
	_over_shoulder(_twin, _player, glow)
	await Voice.talk(_walk.conversation, &"shrine")
	_over_shoulder(_player, _twin, glow)
	await Voice.talk(_walk.conversation, &"made_up")
	_twins()
	await Voice.talk(_walk.conversation, &"up_there")
	glow.queue_free()
	await _performance.finish()
	lightning.min_intensity = threshold
	Game.dialogue.set_flag(&"home_night_path")
	_release()
	_start_the_climb()
	_keep(Checkpoint.CLIMB)


# Up to the stone behind Clem, with the fog closing the lanes.
func _start_the_climb() -> void:
	_route = Route.to_stone(_world)
	_walker.follow_ground = true
	_walker.speed = 4.3
	_walker.personal_space = 0.0
	_waiting = _route.duplicate()
	_player.camera_rig.look_along(_route[1] - _player.global_position)
	_trail = NightPath.new()
	add_child(_trail)
	(_twin.get_node(^"Reach") as Interactable3D).enabled = false
	_trail.turned_back.connect(func(left: PackedVector3Array) -> void: _waiting = left)
	_trail.begin(_player, _twin, _voice, _route)
	_listen()
	_harbour.climb(_player)
	part = Part.RUN
	_remind = 14


# Vale has the torch up and has already seen it. Otis is close by.
func _vale_tells_them() -> void:
	_down_the_lane.clear()
	var way: Node3D = _world.get_node(^"NellsWay") as Node3D
	var lane: Curve3D = (way as Path3D).curve
	for i: int in range(lane.point_count - 2, maxi(-1, lane.point_count - 7), -1):
		_down_the_lane.append(way.to_global(lane.get_point_position(i)))
	_along = _step.global_position.direction_to(_down_the_lane[2])
	_along = Vector3(_along.x, 0, _along.z).normalized()
	_put_escorts(2.7)
	for actor: Crewmate in cottage.house_night.escorts():
		actor.face_towards(_player.global_position)
	var vale: Crewmate = cottage.house_night.escorts()[0]
	_player.face_towards(vale.global_position)
	_twin.face_towards(vale.global_position)
	_hold_on_vale()
	await get_tree().create_timer(0.9, false).timeout
	await Voice.talk(_walk.conversation, &"out")


func _hold_on_vale() -> void:
	var vale: Crewmate = cottage.house_night.escorts()[0]
	var face: Vector3 = vale.global_position + Vector3.UP * 1.45
	var side: Vector3 = _along.cross(Vector3.UP)
	# Low enough that Otis, half the height, is clear of the words.
	_hold(face - _along * 2.0 + side * 0.55 - Vector3.UP * 0.1,
			face - side * 0.15 - Vector3.UP * 0.31, 45)


# Vale [param far] down the lane, and Otis a step behind and to one side.
func _put_escorts(far: float) -> void:
	var two: Array[Crewmate] = cottage.house_night.escorts()
	var side: Vector3 = _along.cross(Vector3.UP)
	for i: int in 2:
		var walker: GroundWalker = two[i].get_node(^"Walker") as GroundWalker
		walker.stop()
		(two[i].get_node(^"Animator") as CrewAnimator).release_pose()
		two[i].set_present(true)
		two[i].global_position = cottage.house_night.stage.on_ground(
				_step.global_position + _along * (far + 0.5 * i) - side * 0.85 * i)
		two[i].rest()
		two[i].reset_physics_interpolation()


func _send_escorts(speed: float) -> void:
	for actor: Crewmate in cottage.house_night.escorts():
		var walker: GroundWalker = actor.get_node(^"Walker") as GroundWalker
		(actor.get_node(^"Model") as Node3D).rotation.y = 0.0
		actor.look_at(Vector3(_down_the_lane[2].x, actor.global_position.y, _down_the_lane[2].z))
		actor.reset_physics_interpolation()
		walker.follow_ground = true
		walker.speed = speed
		walker.walk_via(_down_the_lane.slice(2))
		(actor.get_node(^"Animator") as CrewAnimator).direct(&"Jog_Fwd", &"loop")


# Vale goes first with the torch, and Otis after. They are only ever a few steps
# ahead.
func _follow_the_torch() -> void:
	_hold_on_vale()
	await Voice.talk(_walk.conversation, &"run_for_it")
	_send_escorts(3.2)
	var here: Vector3 = _player.global_position
	_hold(here - _along * 2.5 + Vector3.UP * 1.75, here + _along * 5.0 + Vector3.UP * 0.7, 46)
	await get_tree().create_timer(1.5, false).timeout


# It comes up the lane to meet them. Vale stops, and looks back for the twins,
# and that is the last anybody sees: the torch, and then not the torch.
func _fog_takes_vale() -> void:
	_put_escorts(5.2)
	_send_escorts(2.6)
	var here: Vector3 = _player.global_position
	var side: Vector3 = _along.cross(Vector3.UP)
	_hold(here - _along * 0.4 + side * 0.5 + Vector3.UP * 1.5,
			here + _along * 7.0 + Vector3.UP * 1.0, 38)
	var fog: ShaderMaterial = ShaderMaterial.new()
	fog.shader = Flight.SURGE
	fog.set_shader_parameter(&"way", -_along)
	var bank: FogVolume = FogVolume.new()
	bank.material = fog
	bank.size = Vector3(30, 14, 30)
	add_child(bank)
	bank.global_position = here + _along * 11.0 + Vector3.UP * 2.0
	var near: float = here.dot(-_along)
	var comes: Tween = create_tween().set_parallel()
	comes.tween_method(func(front: float) -> void:
		fog.set_shader_parameter(&"front", front), near - 15.0, near - 1.5, FOG_ON_VALE)
	comes.tween_callback(func() -> void:
		for actor: Crewmate in cottage.house_night.escorts():
			(actor.get_node(^"Walker") as GroundWalker).stop()
			(actor.get_node(^"Animator") as CrewAnimator).release_pose()
			actor.face_towards(here)).set_delay(1.25)
	comes.tween_callback(cottage.house_night.lose_the_torch.bind(0.6)).set_delay(1.9)
	var look: PaintedLook = _world.get_node(^"PaintedLook") as PaintedLook
	comes.tween_method(look.rim_people, 1.0, 0.0, 0.8).set_delay(1.4)
	comes.tween_callback(func() -> void:
		for actor: Crewmate in cottage.house_night.escorts():
			actor.set_present(false)).set_delay(FOG_ON_VALE - 0.1)
	comes.chain().tween_interval(0.6)
	comes.chain().tween_callback(bank.queue_free)
	comes.tween_callback(look.rim_people.bind(1.0))


# The torch went into the fog and didn't come out.
func _look_for_the_torch() -> void:
	cottage.house_night.finish()
	await Voice.talk(_walk.conversation, &"lost")


func _twins() -> void:
	var centre: Vector3 = _player.global_position + Vector3(-0.6, 1.07, 0)
	_hold(centre + Vector3(-0.65, 0.18, -2.39), centre, 38)


## Close on [param who] past the shoulder of [param listener], from the side
## the two of them have been filmed from, with [param glow] on their face.
func _over_shoulder(who: Node3D, listener: Node3D, glow: OmniLight3D) -> void:
	var along: Vector3 = (listener.global_position - who.global_position).normalized()
	var side: Vector3 = along.cross(Vector3.UP)
	if side.z > 0.0:
		side = -side
	var face: Vector3 = who.global_position + Vector3.UP * 1.2
	var eye: Vector3 = listener.global_position + along * 0.55 + side * 0.62 + Vector3.UP * 1.38
	_hold(eye, face, 33)
	glow.global_position = face + along * 0.75 + side * 0.55 + Vector3.UP * 0.35


func _blackout(radius: float) -> void:
	var evening: EveningLight = _storm.evening
	evening.blackout(_storm.fog_origin(), radius)
	for lamp: Lantern in _street:
		var power: float = evening.power_at(lamp.global_position)
		lamp.set_glow(power)
		var halo: GeometryInstance3D = lamp.get_node_or_null(^"Halo") as GeometryInstance3D
		if halo != null:
			halo.transparency = 1.0 - power


func _strike(sweep: Tween, clap: Thunder, at: float, delay: float, db: float, pitch: float) -> void:
	sweep.tween_callback(_storm.strike).set_delay(at)
	sweep.tween_callback(_thunder.bind(clap, db, pitch)).set_delay(at + delay)


func _bank_crosses(tower: Vector3) -> void:
	_flight.start()
	_harbour.offshore()
	var original: Material = _storm.wall.material_override
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = BANK
	painted.render_priority = 1
	_storm.wall.material_override = painted
	_hold(tower + Vector3(17, 8, 40), tower + Vector3.UP * 6.8, 31)
	var clap: Thunder = Thunder.new(true)
	var sweep: Tween = create_tween().set_parallel()
	var clock: Callable = func(seconds: float) -> void:
		painted.set_shader_parameter(&"elapsed", seconds)
	sweep.tween_method(clock, 0.0, 14.0, 14.0)
	# The front accelerates over open water, then creeps towards the quay.
	sweep.tween_property(_storm, "fog", 0.15, 2.5).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN)
	sweep.tween_property(_storm, "fog", 0.43, 7.5).set_delay(2.5)
	sweep.tween_property(_storm, "fog", 0.49, 3.0).set_delay(10.0)
	sweep.tween_callback(_performance.advance.bind(tower)).set_delay(1.1)
	sweep.tween_callback(cottage.house_night.stage.fleet.swallow.bind(3.4)).set_delay(1.1)
	sweep.tween_callback(_hold.bind(Vector3(19, 28, 41),
			Vector3(23, 3, -20), 47)).set_delay(9.3)
	_strike(sweep, clap, 3.6, 1.45, -14.0, 0.78)
	_strike(sweep, clap, 7.8, 0.9, -10.0, 0.92)
	_strike(sweep, clap, 11.3, 0.5, -8.0, 0.84)
	# The jetty, then the street lamps, then the last windows uphill.
	sweep.tween_callback(_hold.bind(Vector3(26, 18, 30),
			Vector3(33, 0, 1), 52)).set_delay(13.0)
	sweep.tween_property(_storm, "fog", 0.55, 6.5).set_delay(13.0)
	sweep.tween_method(_blackout, 130.0, 159.0, 6.5).set_delay(13.0)
	sweep.tween_callback(_harbour.warning).set_delay(14.7)
	sweep.tween_callback(_harbour.cry).set_delay(17.55)
	sweep.tween_callback(_hold.bind(Vector3(41.8, 2.85, 15.2),
			Vector3(37.8, 1.95, 11.7), 45)).set_delay(16.8)
	sweep.tween_callback(_fog_takes_vale).set_delay(19.5)
	sweep.tween_callback(_twins).set_delay(19.5 + FOG_ON_VALE)
	sweep.tween_callback(_flight.finish).set_delay(19.5 + FOG_ON_VALE)
	sweep.tween_callback(_performance.recoil).set_delay(19.8 + FOG_ON_VALE)
	sweep.tween_property(_storm, "fog", 0.68, 4.0).set_delay(19.5 + FOG_ON_VALE)
	sweep.tween_method(_blackout, 159.0, 220.0, 4.0).set_delay(19.5 + FOG_ON_VALE)
	sweep.tween_callback(_performance.flash).set_delay(20.8 + FOG_ON_VALE)
	sweep.tween_callback(_thunder.bind(clap, -6.0, 1.0)).set_delay(20.98 + FOG_ON_VALE)
	sweep.tween_callback(_harbour.impact).set_delay(21.35 + FOG_ON_VALE)
	sweep.tween_callback(_performance.engulf).set_delay(21.7 + FOG_ON_VALE)
	var close: Vector3 = _player.global_position + Vector3(-0.38, 1.16, 0.03)
	sweep.tween_callback(_hold.bind(close + Vector3(-0.14, 0.07, -1.35),
			close, 32)).set_delay(22.55 + FOG_ON_VALE)
	sweep.tween_callback(_performance.let_go).set_delay(22.32 + FOG_ON_VALE)
	await get_tree().create_timer(18.2, false).timeout
	await Voice.talk(_walk.conversation, &"fog")
	if sweep.is_running():
		await sweep.finished
	_storm.wall.material_override = original
	await get_tree().create_timer(2.55, false).timeout


func _thunder(clip: Thunder, volume: float, pitch: float) -> void:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	var take: String = Recordings.CRACK if volume >= -10.0 else Recordings.ROLL
	sound.stream = Recordings.clip(take, clip)
	sound.volume_db = volume + 2.0
	sound.pitch_scale = pitch
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func _listen() -> void:
	if _reply == null:
		MistVoice.limit_peaks(self)
		_reply = MistVoice.new()
		add_child(_reply)
		_reply.follow(_storm, _player, false)


# During a duel keep the light just outside the line between eye and opponent.
# The marker belongs to this night only. Never take it from a story hold.
func _clear_sight() -> void:
	var fighting: bool = fights.phase == Encounters.Phase.BRIAR
	var eye: Camera3D = get_viewport().get_camera_3d()
	if not fighting or eye == null or not _player.controls_enabled:
		if _spirit.held == _flank:
			_spirit.let_go()
		for post: LampSightline in _posts:
			post.restore()
		return
	var centre: Vector3 = _player.global_position + Vector3.UP * .9
	var across: Vector3 = eye.global_basis.x
	_flank.global_position = centre - across * 1.24 + Vector3.UP * .66 - eye.global_basis.z * .45
	if _spirit.held == null:
		_spirit.hold_at(_flank)
	for post: LampSightline in _posts:
		post.adjust(eye.global_position, centre)


func _physics_process(delta: float) -> void:
	# In the dark a trunk against the lens is the whole picture.
	_player.camera_rig.stop_at_trunks(part in [Part.RUN, Part.RETURN])
	if part >= Part.RETURN and part <= Part.PIER and _player.controls_enabled \
			and not _walk.conversation.is_active():
		# Down the wooded path and the lanes she can go in front, but never up
		# to a foe. On the jetty she runs right out to the end of it.
		_lose_clem()
		if part == Part.PIER:
			companion.run_out(OUT_THE_JETTY)
		else:
			companion.step(delta, fights.is_near(),
					_path if _guided_part == part else null, _clear_until())
	if _guarded:
		_clear_sight()
		_shelter()
	if part >= Part.STONE:
		for air: ShaderMaterial in _wood_air:
			air.set_shader_parameter(&"sanctuary", _storm.sanctuary)
	if part >= Part.RUN:
		_storm.wake = _wake(_storm.wake, _player, delta)
		if _twin.is_present():
			_storm.companion_wake = _wake(_storm.companion_wake, _twin, delta)
		else:
			_storm.companion_wake = Vector4.ZERO
	if part in [Part.DOOR, Part.QUAY, Part.PIER]:
		_storm.draw_point = Vector4.ZERO
		if is_instance_valid(fights.hollow):
			var source: Vector3 = fights.hollow.global_position
			_storm.draw_point = Vector4(source.x, source.y, source.z, 5.5)
	if part == Part.DOOR and fights.phase != Encounters.Phase.LISTEN:
		# Run where you like now: it is what stops you.
		_tether.let_go()
		if _voice.is_busy():
			_voice.hush()
		return
	if part == Part.DAY or not _player.controls_enabled or _walk.conversation.is_active():
		return
	var pos: Vector3 = _player.global_position
	if part in [Part.RETURN, Part.DOOR, Part.QUAY, Part.PIER]:
		_show_way(pos, delta)
	if part in [Part.RETURN, Part.DOOR]:
		_tether.hold_to(_path)
	else:
		_tether.let_go()
	if part == Part.QUAY:
		_sightings.downhill(pos)
	if _wary_of != part and _is_wary():
		_wary_of = part
		_keep()
	_remind -= delta
	match part:
		Part.RUN:
			if _trail.step(delta):
				return
			_fright = maxf(0.0, _fright - delta)
			if _fright <= 0:
				_lead(pos)
			_sightings.uphill(pos)
			_in_the_trees(pos)
			if pos.distance_to(_stone.global_position) < 4.1 and _player.is_on_floor():
				part = Part.STONE
				_trail.finish()
				if is_instance_valid(_watcher):
					_watcher.queue_free()
				_voice.hush()
				_actor.release_pose()
				_harbour.release()
				_keep(Checkpoint.STONE)
				shrine.begin()
		Part.RETURN:
			if Encounters.wakes_the_briar(pos) and _player.is_on_floor():
				part = Part.ROOTS
				(_walk.hud as Hud3D).hint_held = false
				_voice.hush()
				fights.start_briar()
				companion.hide_at(Encounters.BEHIND_THE_STONE)
		Part.QUAY:
			if pos.distance_to(QUAY) < QUAY_REACHED and _player.is_on_floor():
				_reach_the_quay()
		Part.PIER:
			if pos.distance_to(_pier.global_position) < 4.0 and _player.is_on_floor():
				_end()
	if _remind <= 0 and not _voice.is_busy():
		_hint()


# Whether the Hollow that waits at Nell's is close, but not yet too close.
func _is_wary() -> bool:
	return part == Part.DOOR and is_calm() \
			and _player.global_position.distance_to(Encounters.DOOR) < WARY


# How far along the path home it's safe for Clem to run in front.
func _clear_until() -> float:
	if part == Part.QUAY:
		return INF
	var foe: Vector3 = Encounters.DOOR if part == Part.DOOR else Encounters.BRIAR
	return _path.get_closest_offset(foe) - Encounters.UNEASY - 2.0 if _path != null else 0.0


# Let the ground mist close a little way behind each moving figure. Snap
# on a checkpoint restore so no wake crosses the island in a single frame.
func _wake(previous: Vector4, actor: Node3D, delta: float) -> Vector4:
	var foot: Vector3 = actor.global_position
	var lag: Vector3 = Vector3(previous.x, previous.y, previous.z)
	if previous.w == 0.0 or foot.distance_squared_to(lag) > 9.0:
		lag = foot
	lag = lag.lerp(foot, 1.0 - exp(-3.4 * delta))
	return Vector4(lag.x, lag.y, lag.z, 0.55 + minf(0.85, lag.distance_to(foot)))


func _open_mist() -> void:
	if _guarded:
		_shelter()
		return
	_motes()
	_guarded = true
	_flank = Marker3D.new()
	add_child(_flank)
	for lamp: Node in get_tree().get_nodes_in_group(Lantern.GROUP):
		var hook: Node = lamp.get_parent()
		if hook != null and hook.name == &"LanternHook":
			var post: Node3D = hook.get_parent() as Node3D
			if post != null and _world.is_ancestor_of(post) \
					and post.scene_file_path == "res://scenes/props/home/lamp_post.tscn":
				_posts.append(LampSightline.new(post))
	_shelter()


# Moisture in the light. World coordinates let each fleck drift away as
# the Guardian flies on, instead of travelling with him like an accessory.
func _motes() -> void:
	var drops: GPUParticles3D = GPUParticles3D.new()
	drops.name = "Glimmers"
	drops.amount = 42
	drops.lifetime = 2.2
	drops.local_coords = false
	drops.visibility_aabb = AABB(Vector3(-8, -5, -8), Vector3(16, 10, 16))
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mist: ParticleProcessMaterial = ParticleProcessMaterial.new()
	mist.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = 1.45
	mist.gravity = Vector3(.13, .15, -.08)
	mist.scale_min = .35
	mist.scale_max = 1.0
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0., .23, .62, 1.])
	fade.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.WHITE, Color.TRANSPARENT])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = fade
	mist.color_ramp = ramp
	drops.process_material = mist
	var fleck: QuadMesh = QuadMesh.new()
	fleck.size = Vector2(.019, .019)
	var gold: ShaderMaterial = ShaderMaterial.new()
	gold.shader = preload("res://shaders/mist_glint.gdshader")
	fleck.material = gold
	drops.draw_pass_1 = fleck
	_spirit.add_child(drops)


func _shelter() -> void:
	var light: Vector3 = _spirit.global_position
	# In a fight the light holds the mist off the whole of the ground, so what's coming can be seen.
	_reach = move_toward(_reach, 13.0 if fights.phase == Encounters.Phase.BRIAR else 5.4,
			get_physics_process_delta_time() * 6.0)
	# Between him and the player, so it never rolls over the twins when he flies ahead.
	light = light.lerp(_player.global_position + Vector3.UP, 0.5)
	_storm.sanctuary = Vector4(light.x, light.y, light.z, _reach * _spirit.flame_strength())


# The same path leads home. Every few seconds the lantern goes a couple
# of steps ahead, including at blind bends, then drifts back to the player.
func _show_way(pos: Vector3, delta: float) -> void:
	if _guided_part != part:
		_guided_part = part
		_guide_delay = 1.1
		_path = Curve3D.new()
		var points: PackedVector3Array
		if part in [Part.RETURN, Part.DOOR]:
			points = Route.to_stone(_world)
			points.reverse()
			points.append(_step.global_position)
		elif part == Part.QUAY:
			var lane: Path3D = _world.get_node(^"NellsWay") as Path3D
			for i: int in range(lane.curve.point_count - 1, -1, -1):
				points.append(lane.to_global(lane.curve.get_point_position(i)))
			points.append(QUAY)
		else:
			points = PackedVector3Array([QUAY, Vector3(37.8, 1.16, 10), _pier.global_position])
		for point: Vector3 in points:
			_path.add_point(point)
	_guide_delay -= delta
	if _guide_delay <= 0 and not _spirit.is_visiting():
		_guide_delay = 6.5
		var along: float = _path.get_closest_offset(pos)
		var next: Vector3 = _path.sample_baked(minf(along + 3.6, _path.get_baked_length()))
		# Only a little way while you stand still: he wants you to see it, not to be left.
		var lead: float = 4.2 if _player.velocity.length() > 0.5 else 2.2
		_guide.global_position = pos + (next - pos).limit_length(lead) + Vector3.UP
		_spirit.visit(_guide, 1.8)


func _in_the_trees(pos: Vector3) -> void:
	var trees: Vector3 = Vector3(-28.7, 0, 77.9)
	var gap: float = LockOn.flat_distance(pos, trees)
	if not _seen and gap < 14:
		_seen = true
		trees.y = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), trees.x, trees.z)
		_watcher = NightPath.apparition(self)
		_watcher.global_position = trees
		_watcher.look_at(Vector3(pos.x, trees.y, pos.z))
		_watcher.reset_physics_interpolation()
	if is_instance_valid(_watcher) and gap < 10.0 and _fright == 0:
		_fright = 2.7
		if _walker.is_walking:
			_waiting = _walker.remaining()
			_walker.stop()
			_actor.release_pose()
		_twin.face_towards(trees)
		_trail.sounds.scream()
		_harbour.trees()
		var dart: Tween = create_tween()
		dart.tween_property(_watcher, "position:x", -21.5, 0.53).set_delay(0.24)
		dart.tween_callback(_watcher.queue_free)
		dart.tween_callback(_voice.cue.bind(&"trees", 1.85)).set_delay(0.25)
		_storm.strike()


func _lead(pos: Vector3) -> void:
	var apart: float = _twin.global_position.distance_to(pos)
	# Match a walking player before turning back. Allow the twins to swap
	# places at the hairpin without Clem waiting for a player in front.
	var ahead: bool = _trail.ahead()
	_walker.speed = 4.6 if ahead else lerpf(4.3, 2.7, smoothstep(3.5, 6.2, apart))
	if _walker.is_walking and apart > 7 and not ahead:
		_waiting = _walker.remaining()
		_walker.stop()
		_actor.release_pose()
		_twin.face_towards(pos)
	elif not _walker.is_walking and not _waiting.is_empty() and (apart < 6 or ahead):
		_walker.walk_via(_waiting)
		_waiting = PackedVector3Array()
		_actor.direct(&"Jog_Fwd", &"loop")
	elif not _walker.is_walking and _waiting.is_empty():
		_actor.release_pose()


func _hint() -> void:
	_remind = 32
	match part:
		Part.RUN:
			_voice.cue(&"beans", 3)
		Part.RETURN:
			_voice.cue(&"calling", 3.5)
		Part.DOOR:
			if fights.phase == Encounters.Phase.LISTEN:
				_voice.cue(&"gate", 3.5)
		Part.QUAY:
			_voice.cue(&"bridge", 4)
		Part.PIER:
			_voice.cue(&"jetty", 3.5)


func _song() -> void:
	Game.dialogue.set_flag(&"home_night_song")
	_storm.ease_dial(&"fog", 1.0, 3.5)


func _rescued() -> void:
	part = Part.RETURN
	_open_mist()
	companion.join()
	Game.dialogue.set_flag(&"home_lantern_awake")
	Game.dialogue.set_flag(&"home_night_rescue")
	# Clear for as long as the ring lasts, and then the night closes in.
	var closing: Tween = create_tween()
	closing.tween_interval(Shrine.Fog.LINGERS * 0.8)
	closing.tween_callback(func() -> void:
		if part in [Part.RETURN, Part.ROOTS]:
			_storm.ease_dial(&"fog", 0.86, 18)
	)
	# A quiet walk, with nothing to read about the toolbar.
	(_walk.hud as Hud3D).hint_held = true
	_remind = 3
	_keep()


func _cleared() -> void:
	match part:
		Part.ROOTS:
			_witness()
		Part.DOOR:
			Game.dialogue.set_flag(&"home_night_door")
			part = Part.QUAY
			_remind = 4
			_keep()
			# The banner is up, so they stand and listen: nothing else holds them here.
			_player.reset_motion()
			_player.controls_enabled = false
			await Voice.talk(_walk.conversation, &"beacon_next")
			_player.controls_enabled = true


# The harbour walk has nothing left in it to fight, only to see.
func _reach_the_quay() -> void:
	Game.dialogue.set_flag(&"home_night_quay")
	part = Part.PIER
	_remind = 1
	_keep()


# The mask has fallen and you are still a long way from home: kept at once, so that
# quitting now doesn't cost the fight. It is kept as though you stood on Nell's step,
# with what you carry.
func _keep_the_win() -> void:
	Game.dialogue.set_flag(&"home_night_door")
	_keep(Checkpoint.OPEN, true)


# Out of the light of Nell's door, onto her own step, with Clem there.
func _land_on_the_step() -> void:
	_place(_step.global_position, _way_off_the_step())
	_spirit.snap_to_player()
	# Beside you, not between you and the lane.
	companion.appear((-_player.camera_rig.global_basis.z).rotated(Vector3.UP, 0.9))


# Which way you look as you come out of her door.
func _way_off_the_step() -> Vector3:
	var out: Vector3 = Vector3(-21.6, 14.35, 29.8) - _step.global_position
	out.y = 0.0
	return out.normalized()


# Clem has got out of the way of it, once you aren't looking.
func _lose_clem() -> void:
	if fights.stalk.beat == NightStalk.Beat.OFF or not _twin.visible:
		return
	if not _player.camera_rig.camera.is_position_in_frustum(_twin.global_position + Vector3.UP):
		_twin.set_present(false)


func _witness() -> void:
	part = Part.WITNESS
	_keep(Checkpoint.WITNESS)
	var seed: Driftseed = Driftseed.new()
	seed.carries_leaf = true
	add_child(seed)
	var spot: Vector3 = Encounters.BRIAR
	spot.y = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), spot.x, spot.z)
	seed.global_position = spot
	seed.rotation.y = PI
	var rest: Marker3D = Marker3D.new()
	add_child(rest)
	rest.global_position = spot + Vector3(0.49, 0.74, 0)
	_spirit.hold_at(rest)
	_spirit.face_actor(seed)
	_hold(spot + Vector3(0.17, 0.6, -1.9), spot + Vector3(0.2, 0.34, 0), 43)
	seed.shelter_behind_leaf(1.6, 1, 0, spot)
	var flutter: Tween = create_tween()
	flutter.tween_method(func(t: float) -> void:
		seed.shelter_behind_leaf(t, 1 - smoothstep(1.65, 2.45, t), 0.5, spot),
			1.6, 11.5, 9.9)
	await Voice.talk(_walk.conversation, &"hurt")
	_chirp(seed)
	await get_tree().create_timer(1.0, false).timeout
	_spirit.excite()
	await Voice.talk(_walk.conversation, &"understand")
	_chirp(seed)
	await Voice.talk(_walk.conversation, &"light")
	flutter.kill()
	_spirit.face_actor(null)
	_spirit.let_go()
	seed.queue_free()
	rest.queue_free()
	_player.camera_rig.look_along(Vector3.FORWARD)
	_release()
	Game.dialogue.set_flag(&"home_night_beacon")
	part = Part.DOOR
	_remind = 2
	_wait_at_the_door()
	_keep()
	if _flask.is_wanted():
		_remind = 9
		_voice.cue(&"flask", 5.0)


func _wait_at_the_door() -> void:
	fights.start_hollow()
	_pan.lay(_player, Encounters.DOOR)


# You hold it up as you would anything you found. Then the three of you look at it, and then
# at where it came from.
func _find_the_pan() -> void:
	_voice.hush()
	_player.controls_enabled = false
	_player.reset_motion()
	companion.halt()
	var lightning: Lightning = _storm.weather.get_node(^"Lightning") as Lightning
	var threshold: float = lightning.min_intensity
	lightning.min_intensity = 1.0
	var fighter: Duellist = _player.get_node(^"Duellist") as Duellist
	fighter.pan_shown = Duellist.PanShown.PUT_BY
	var hero: CharacterModel = _player.get_node(^"Model/Character") as CharacterModel
	var clem: CharacterModel = _twin.get_node(^"Model/Character") as CharacterModel
	var door: Vector3 = Encounters.DOOR
	var here: Vector3 = _on_the_planks(NellsPan.LIES_AT)
	var on: Vector3 = Duellist.flat_direction(here, door)
	var across: Vector3 = on.cross(Vector3.UP)
	# His light falls on your face, and he is out of the picture.
	var between: Marker3D = Marker3D.new()
	add_child(between)
	between.global_position = _player.global_position + _player.facing * 1.1 \
			- _player.facing.cross(Vector3.UP) * 1.3 + Vector3.UP * 1.5
	_spirit.hold_at(between, true)
	# There it lies, in the rain, with your feet beside it.
	var lying: Vector3 = _pan.spot()
	_player.face_towards(lying)
	_twin.hide()
	_hold(lying + on * 0.95 + across * 0.35 + Vector3.UP * 0.62, lying + Vector3.UP * 0.1, 40)
	await get_tree().create_timer(1.1, false).timeout
	_pan.lift()
	_player.camera_rig.camera.make_current()
	await Voice.talk(_walk.conversation, &"nells_pan")
	_twin.show()
	# It comes down from over your head to where all three of you can see it.
	fighter.pan_shown = Duellist.PanShown.IN_HAND
	hero.hold_up = 0.0
	_player.global_position = _on_the_planks(here - across * 0.5)
	_player.reset_physics_interpolation()
	companion.join()
	_twin.global_position = _on_the_planks(here + across * 0.5)
	_twin.reset_physics_interpolation()
	_player.face_towards(_twin.global_position + on * 1.4)
	_twin.face_towards(_player.global_position + on * 1.1)
	_player.camera_rig.look_along(on)
	var pan_held: Marker3D = Marker3D.new()
	add_child(pan_held)
	pan_held.global_position = _player.global_position + on * 0.3 + across * 0.22 + Vector3.UP * 0.92
	hero.reach_for = pan_held
	hero.reach = 1.0
	hero.hand_grip = 1.0
	for actor: CharacterModel in [hero, clem]:
		var face: FacePerformer = FacePerformer.of(actor)
		if face != null:
			face.set_mood(&"worried", 0.9, 0.0)
			face.gaze_at(pan_held, 0.1)
	between.global_position = here + across * 0.1 + Vector3.UP * 1.42 + on * 0.5
	_spirit.hold_at(between, true)
	_hold(here + on * 2.5 + Vector3.UP * 1.45, here + Vector3.UP * 1.03, 42)
	await Voice.talk(_walk.conversation, &"whose_pan")
	# Over their shoulders, at Nell's.
	_player.face_towards(door)
	_twin.face_towards(door)
	between.global_position = here - across * 1.0 + Vector3.UP * 0.5 + on * 0.2
	_spirit.hold_at(between, true)
	_hold(here - on * 2.7 + Vector3.UP * 1.75, door + Vector3.UP * 0.7, 36)
	# Whatever is at the door is for you to come upon, not to be lit up here.
	fights.hollow.hide()
	var lamp: OmniLight3D = _light_at_nells()
	await Voice.talk(_walk.conversation, &"get_back")
	for actor: CharacterModel in [hero, clem]:
		var face: FacePerformer = FacePerformer.of(actor)
		if face != null:
			face.set_mood(&"")
			face.gaze_ahead()
	hero.reach = 0.0
	hero.hand_grip = 0.0
	hero.reach_for = null
	pan_held.queue_free()
	lamp.queue_free()
	fights.hollow.show()
	fighter.pan_shown = Duellist.PanShown.WORN
	lightning.min_intensity = threshold
	_spirit.let_go()
	between.queue_free()
	_player.camera_rig.look_along(on)
	# Setting off from in front of you, not past the lens.
	_twin.global_position = _on_the_planks(here + across * 0.6 + on * 2.2)
	_twin.reset_physics_interpolation()
	_release()
	_remind = 14


# One light is still on at her door, and as you look at it, it goes out.
func _light_at_nells() -> OmniLight3D:
	var step: Marker3D = _world.get_node(^"NellsDoor") as Marker3D
	var lamp: OmniLight3D = OmniLight3D.new()
	add_child(lamp)
	lamp.global_position = step.global_position + step.global_basis.z * 1.5 + Vector3.UP * 1.7
	lamp.light_color = Color("ffb45e")
	lamp.light_energy = 16.0
	lamp.light_volumetric_fog_energy = 8.0
	lamp.omni_range = 9.0
	var out: Tween = lamp.create_tween()
	out.tween_property(lamp, "light_energy", 0.0, 0.7).set_delay(1.1).set_ease(Tween.EASE_IN) \
			.set_trans(Tween.TRANS_QUAD)
	return lamp


func _on_the_planks(spot: Vector3) -> Vector3:
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			spot + Vector3.UP * 3.0, spot + Vector3.DOWN * 2.0)
	down.exclude = [_player.get_rid(), _twin.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(down)
	if hit.is_empty():
		return spot
	var planks: Vector3 = hit["position"]
	return planks


# The fog has put you back on the way. Clem is with you.
func _turned_back(way: Vector3) -> void:
	companion.appear(way)
	_spirit.snap_to_player()
	_remind = 20


func _chirp(seed: Driftseed) -> void:
	var chirp: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	seed.add_child(chirp)
	chirp.stream = Hum.recording()
	chirp.pitch_scale = 3.25
	chirp.volume_db = -12
	chirp.play(0.56)
	chirp.finished.connect(chirp.queue_free)


func _end() -> void:
	part = Part.END
	_voice.hush()
	Game.dialogue.set_flag(&"home_night_pier")
	goodbye.begin()


# The boat, the crossing and all that follows are the sea's own scenes. On the
# way out her lamp is the one place the fog keeps off.
func _parted() -> void:
	_guarded = false
	_storm.draw_point = Vector4.ZERO
	_world.emergency_crossing = true
	if not _world.get_parent() is OpeningFlow:
		OpeningFlow.follow_on(_world)
