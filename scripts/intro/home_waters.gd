class_name HomeWaters
extends Node3D
## The opening's first beat (#227): home waters at dusk. You start tied up at
## the jetty with the island behind you; your older sibling calls once from
## the lit window by the jetty, and you row out to the marker buoy while the
## lantern on the bow pole chatters. Coming alongside the buoy ends the beat
## ([signal reached_buoy]) and hands over to [BuoyTending] (#228): tie up,
## climb on, feel the chain's hum, light the lamp, climb back down. When
## that's done, [signal buoy_tended] is emitted and "To be continued" shows
## until the chain breaks (#229).
##
## What the lantern says is in data/dialogue/home_waters.dlg, one section per
## moment. Some moments come with how far you've rowed (a fifth of the way,
## halfway, nearly there: [constant DISTANCE_CUES]); others as you pass
## landmarks (leaving the jetty, passing the chain, seeing the buoy). Each is
## said once, in the order it happened, and never over another line: a moment
## waits its turn until nobody is speaking.
##
## Soft edges: [KeepClear] markers stop you landing on the island or rowing
## through the buoy. Row far out and the fog closes in, and after a while the
## lantern nudges you back towards the buoy.
##
## Open scenes/prototype/intro/home_waters.tscn and press F6.

## Emitted once, when the boat first comes alongside the buoy.
signal reached_buoy
## Emitted once, when the buoy has been tended and you're back in the boat
## (see [signal BuoyTending.tended]): the next beat, the chain breaking (#229),
## starts here.
signal buoy_tended
## Emitted when a moment's lines begin: [param moment] is its name in the
## dialogue file, or [constant SIBLING] for your sibling's call.
signal cue_played(moment: StringName)

const CrossingMist = preload("res://scripts/intro/crossing_mist.gd")
const NightSpray = preload("res://scripts/night/night_spray.gd")
const Takes = preload("res://scripts/night/night_recordings.gd")
## The file the lantern's lines are in.
const LINES: StringName = &"home_waters"
## The name [signal cue_played] gives your sibling's call.
const SIBLING: StringName = &"sibling"
## The moments that come with distance, and the share of the way to the buoy
## (0 at the jetty, 1 at the buoy) each comes at, in order.
const DISTANCE_CUES: Dictionary[StringName, float] = {
	&"out_quarter": 0.2,
	&"out_half": 0.5,
	&"out_most": 0.85,
}
## The storm's own moments, between the things seen in the fog.
const STORM_CUES: Dictionary[StringName, float] = {
	&"storm_boat": 0.05,
	&"storm_oars": 0.3,
	&"storm_bright": 0.52,
	&"storm_big": 0.74,
}
## The moment said again and again (in turn) while you stay far out.
const TOO_FAR: StringName = &"too_far"
## At full swell the bow travels farther than the height of the close-up.
const TITLE_SWELL: float = 0.04
## How long you can go without pulling forward on the crossing before you're told how to
## row, in seconds.
const ROW_NUDGE: float = 2.5
const ROW_WORDS: String = "Row to the beacon"
const PROMPT: PackedScene = preload("res://ui/cutscene_prompt.tscn")
const HORIZON: Shader = preload("res://shaders/home_horizon.gdshader")
## Read ahead with the island though nothing in the scene names them: what these scripts
## name their art in, and people put in by script (see [method SceneArt.everything_in]).
const READ_WITH_IT: Array[Resource] = [
	preload("res://scripts/life/painted_gull.gd"),
	preload("res://scripts/terrain/water_sound.gd"),
	preload("res://scripts/terrain/spillway_rocks.gd"),
	preload("res://scripts/terrain/island_models.gd"),
	preload("res://scripts/grapple/hook_launcher.gd"),
	preload("res://scripts/fishing/fish_tug.gd"),
	preload("res://scripts/night/shrine_boulder.gd"),
	preload("res://data/characters/cast/jo.tres"),
]
const SWELL_RETURN_SECONDS: float = 2.0

## The boat you row.
@export var boat: Rowboat
## The sea, kept centred under the boat.
@export var sea: Sea
## The marker buoy you row out to.
@export var buoy: Node3D
## The great chain, from the island's summit down into the sea by the buoy.
@export var chain: HangingChain
## The lantern's voice, on the bow pole.
@export var lantern: Speaker
## Your sibling's voice, at the lit window by the jetty.
@export var sibling: Speaker
## What your sibling calls.
@export var sibling_line: String = "And don't let him talk the whole way there!"
## The middle of home waters: row further than [member far_radius] from here
## and you're out in the fog.
@export var home_centre: Node3D
## The invisible walls round the island and the buoy.
@export var walls: Array[KeepClear] = []
## The scene's environment, whose fog thickens far out.
@export var world: WorldEnvironment
## Tending the buoy, which takes over when you come alongside.
@export var tending: BuoyTending
## Shown when the buoy has been tended, until #229 carries on from there.
@export var ending: Control
## The title a new game opens on (#232). While it's holding, the boat is held
## and your sibling doesn't call: both wait for [signal HomeTitle.started].
@export var title: HomeTitle
## Walking the island before you row out (#294). While you walk, the boat is
## held and your sibling doesn't call: both wait for [signal HomeWalk.rowed_out].
@export var walk: HomeWalk

@export_group("Landmarks")
## How far from where you started you must row to have left the jetty, in metres.
@export var leave_distance: float = 8.0
## How near the chain you must pass, flat across the water, in metres.
@export var chain_near: float = 20.0
## How near the buoy must be to see it clearly, in metres.
@export var sight_distance: float = 55.0
## How near the buoy counts as alongside, in metres (from its middle).
@export var alongside_distance: float = 7.0

@export_group("Far out")
## How far from [member home_centre] home waters reach, in metres.
@export var far_radius: float = 170.0
## How far past that the fog takes to close in fully, in metres.
@export var fog_closing: float = 50.0
## How near the far fog banks come when the island's fog closes in, as a
## share of how far off they are (#747).
@export var nearest_banks: float = 0.3
## How thick the fog gets fully out, as the environment's fog density.
@export var far_fog_density: float = 0.06
## Seconds out in the fog before the lantern says something.
@export var nudge_seconds: float = 8.0
## Seconds between his nudges if you stay out there.
@export var nudge_repeat: float = 20.0

## The thinnest the fog gets anywhere: the island's storm raises it as its fog
## closes in (#747). Out past home waters the fog is thicker still. It takes
## effect at once, wherever the boat is, at the buoy too.
var fog_floor: float = 0.0:
	set(value):
		fog_floor = value
		_show_the_fog()

## The moments said so far (and your sibling's call), in the order they began.
var played: Array[StringName] = []
## The moments waiting their turn, in order.
var waiting: Array[StringName] = []
## Whether you've come alongside the buoy.
var at_buoy: bool = false
## The opening hands the rescue to the lantern as soon as the boat arrives.
var emergency_crossing: bool = false
## The words saying how to row, on the crossing.
var row_prompt: CutscenePrompt
var _oars_still: float = 0.0
var _scud: CrossingMist
var _guide: Node3D
var _mist: ShaderMaterial
var _bright: float = 0.0
var _captions: Tween
var _outbound: bool = false
var _course: Vector2
var _crossing_time: float = 0.0
var _next_flash: float = 1.2

var _horizon: ShaderMaterial = null
var _horizon_banks: MeshInstance3D = null
# What the storm last asked of the horizon: light, veiled, closed in. Kept so
# a storm ready before the horizon is made still has its way (#747).
var _horizon_asked: Vector3 = Vector3(1.0, 0.0, 0.0)
# How far out in the fog the boat was last seen, 0 to 1.
var _fog_out: float = 0.0
var _fog_known: bool = false
var _start: Vector3 = Vector3.ZERO
var _start_distance: float = 1.0
var _home_fog: float = 0.0
## Whether this run skips the title (see [method begin_at_opening]).
var _skip_title: bool = false
## Seconds spent out in the fog since the last nudge.
var _far_seconds: float = 0.0
var _nudges: int = 0
var _normal_waves: WaveSettings
var _title_waves: WaveSettings
var _swell_return: float = 0.0

@onready var _bow: BowLantern = $Rowboat/BowPole/BowLantern
@onready var _crossing_storm: IslandStorm = $IslandStorm


func _enter_tree() -> void:
	const Checkpoint = preload("res://scripts/night/night_checkpoint.gd")
	if Checkpoint.requested() and walk != null and title != null:
		Checkpoint.prepare()
		walk.first_watch = true
		walk.going_back = not Checkpoint.going_back.is_empty()
		begin_at_opening(true)
	elif not HomeKeeper.returning.is_empty() and walk != null and title != null:
		HomeKeeper.prepare()
		walk.first_watch = true
		walk.going_back = true
		walk.hand_over_seconds = 0.0
		title.exit_fade_seconds = 0.0
		begin_at_opening(true)
	# Before the shared player's _ready fills its toolbar, for both a fresh
	# title and a restored watch. The kitchen and Kit lend their own tools.
	if walk != null and walk.player != null and (walk.first_watch or Game.dialogue.is_set(
			&"home_first_watch")):
		walk.player.start_tools = []
		walk.player.start_items = []
	# Shelter just this instance before the title frames the boat. The sea
	# and the hull must still sample the same waves.
	if title == null or not title.enabled or sea == null or sea.settings == null:
		return
	_normal_waves = sea.settings
	_title_waves = _normal_waves.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as WaveSettings
	sea.settings = _title_waves
	_set_swell(TITLE_SWELL)


# Jo stays behind the counter. Keep the existing voice marker and a single
# interaction even when the player approaches from the side.
func _staff_store() -> void:
	var counter: ShopCounter = get_node_or_null(^"GeneralStore/Counter3D") as ShopCounter
	if counter == null:
		return
	var jo: Crewmate = (preload("res://scenes/prototype/people/islander_cast.tscn")
			as PackedScene).instantiate() as Crewmate
	jo.name = "Jo"
	jo.person = preload("res://data/people/shopkeeper.tres")
	(jo.get_node(^"Model/Character") as CharacterModel).parts_override = preload(
			"res://data/characters/cast/jo.tres")
	var moves: CrewAnimator = jo.get_node(^"Animator") as CrewAnimator
	moves.idle_animation = &"Idle"
	moves.listen_animation = &"Idle"
	moves.talk_animations = [&"Talk_with_Right_Hand_Open", &"Talk_with_Left_Hand_Raised"]
	jo.talk = &"home_shops"
	# Clear of the shelf behind her and the counter in front.
	jo.position = Vector3(0, 0, -0.9)
	jo.rotation.y = PI
	(jo.get_node(^"Reach/Shape") as CollisionShape3D).disabled = true
	counter.get_parent().add_child(jo)
	counter.keeper = jo


# Keep the banks beyond the outer ships, independent of the fog that closes
# around the rowboat. The sea follows the boat, but the horizon stays put.
func _add_horizon() -> void:
	_horizon_banks = horizon_banks()
	_horizon = _horizon_banks.material_override as ShaderMaterial
	add_child(_horizon_banks)
	# As it's drawn, not in _process: the first voyage turns that off here.
	RenderingServer.frame_pre_draw.connect(_settle_horizon)
	set_horizon(_horizon_asked.x, _horizon_asked.y, _horizon_asked.z)


# Has the far sea drawn just after the fog banks, whichever way the player looks. It's the far
# sea that fades away into them: drawn first, it ends in a hard line.
func _settle_horizon() -> void:
	if not is_inside_tree():
		return
	var far_sea: GeometryInstance3D = sea.get_node_or_null(^"Skirt") as GeometryInstance3D \
			if sea != null else null
	var camera: Camera3D = get_viewport().get_camera_3d()
	if far_sea == null or camera == null or _horizon_banks == null:
		return
	far_sea.sorting_offset = sort_after(-camera.global_basis.z, far_sea.global_position,
			_horizon_banks.global_position)


## The [member VisualInstance3D.sorting_offset] that has something see-through centred on
## [param this] drawn just after something centred on [param that], looking along [param way].
## Only just, as whatever is drawn before it and stands in front of it (smoke) is painted over.
static func sort_after(way: Vector3, this: Vector3, that: Vector3) -> float:
	return way.dot(this - that) + 1.0


## The fog banks along the horizon, all the way round.
static func horizon_banks() -> MeshInstance3D:
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = 810.0
	ring.bottom_radius = 810.0
	ring.height = 520.0
	ring.cap_top = false
	ring.cap_bottom = false
	ring.radial_segments = 128
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = HORIZON
	var banks: MeshInstance3D = MeshInstance3D.new()
	banks.name = "HorizonFog"
	banks.mesh = ring
	banks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	banks.material_override = paint
	return banks


func _ready() -> void:
	_add_horizon()
	var ground: Terrain3D = get_node_or_null(^"Island/Terrain") as Terrain3D
	if ground != null:
		GroundBlocker.under(ground)
		# These go on far behind everything, and the sea is drawn with waves its flat bounds
		# know nothing of: the land would take a strip off them along the horizon.
		_horizon_banks.ignore_occlusion_culling = true
		if sea != null:
			sea.ignore_occlusion_culling = true
			for part: Node in sea.find_children("*", "GeometryInstance3D", true, false):
				(part as GeometryInstance3D).ignore_occlusion_culling = true
	add_child(UnseenPeople.new())
	_staff_store()
	BuildWatch.breathe()
	if has_node(^"NellsCottage/Bedtime"):
		const Night = preload("res://scripts/night/night.gd")
		var night: Night = Night.new()
		night.name = "Night"
		add_child(night)
		BuildWatch.breathe()
	if walk != null and walk.player != null and title != null and title.enabled:
		var keeper: HomeKeeper = HomeKeeper.new()
		keeper.name = "Keeper"
		add_child(keeper)
	# Run after the boat has moved each tick, so the walls see where it went.
	process_physics_priority = 10
	RowingGreybox.clear_hull_cutout(sea)
	if world != null and world.environment != null:
		_home_fog = world.environment.fog_density
		_fog_known = true
		_show_the_fog()
	if ending != null:
		ending.visible = false
	if boat != null:
		_start = boat.global_position
		if buoy != null:
			_start_distance = maxf(_flat_distance(_start, buoy.global_position), 1.0)
	if tending != null:
		tending.tended.connect(_on_tended)
	if walk != null:
		walk.rowed_out.connect(_set_off)
	if title != null and title.enabled:
		# The boat and your sibling's call wait for the title.
		if title.voyage_menu != null:
			var evening: EveningLight = get_node(^"EveningLight") as EveningLight
			var previous: int = evening.target
			evening.snap_to(EveningLight.LAST_LIGHT)
			# Handing off the title can start the film inside this signal.
			# Let its first cue own the light through the whole opening.
			if walk == null or not walk.first_watch:
				title.pulling_back.connect(evening.snap_to.bind(previous), CONNECT_ONE_SHOT)
			title.frame_island(home_centre.global_position)
		title.started.connect(_on_title_started)
		if _skip_title:
			title.skip.call_deferred()
	elif emergency_crossing:
		_set_off()
	else:
		_call_from_the_window()


## Makes this run open as a new game does but without the title (#325): you
## stand on the jetty and the opening cutscene plays, or, with
## [param skip_cutscene], you're free to walk at once. Call it before the scene
## is ready (see [BeatStarter]); it only needs the title and the walk to be there.
func begin_at_opening(skip_cutscene: bool = false) -> void:
	if title == null:
		return
	title.enabled = true
	_skip_title = true
	if skip_cutscene and walk != null:
		walk.view_talk = &""
		walk.hold_seconds = 0.0


## Has the walk open on the New Game film, as the opening's flow does. Call it
## before the scene is ready.
func open_on_the_film() -> void:
	if walk != null:
		walk.first_watch = true
		walk.view_talk = HomeWalk.OPENING_FILM


func _process(delta: float) -> void:
	RowingGreybox.centre_sea_under(sea, boat)
	if _title_waves == null or title.is_holding():
		return
	if title.pull_handed_off and title.landing_camera != null and title.landing_camera.current:
		return
	_swell_return = minf(1.0, _swell_return + delta / SWELL_RETURN_SECONDS)
	_set_swell(lerpf(TITLE_SWELL, 1.0, smoothstep(0.0, 1.0, _swell_return)))
	if _swell_return >= 1.0:
		sea.settings = _normal_waves
		_title_waves = null


func _unhandled_input(event: InputEvent) -> void:
	# The mouse turns the camera only while it's captured: Esc frees it, and a
	# click captures it again (as in the rowing greybox). Not while the title
	# is asking who you are: the buttons need the mouse.
	if title != null and title.is_holding():
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if boat == null:
		return
	# The title boat is offshore for the camera, not on its rowing route.
	if title != null and title.voyage_menu != null and title.is_holding():
		return
	if _outbound and not at_buoy:
		_guide_crossing(delta)
		_say_how_to_row(delta)
	for wall: KeepClear in walls:
		wall.hold_off(boat)
	notice(delta)
	play_next()


## Looks at where the boat is and queues whatever that calls for: the
## distance and landmark moments, the buoy, and the fog far out.
func notice(delta: float) -> void:
	if at_buoy:
		return
	var here: Vector3 = boat.global_position
	if emergency_crossing:
		for moment: StringName in STORM_CUES:
			if progress_at(here) >= STORM_CUES[moment]:
				cue(moment)
		if _flat_distance(here, buoy.global_position) < alongside_distance:
			_arrive()
		return
	if _flat_distance(here, _start) > leave_distance:
		cue(&"left_jetty")
	var progress: float = progress_at(here)
	for moment: StringName in DISTANCE_CUES:
		if progress >= DISTANCE_CUES[moment]:
			cue(moment)
	if chain != null and chain_distance(here) < chain_near:
		cue(&"by_chain")
	if buoy != null:
		var to_buoy: float = _flat_distance(here, buoy.global_position)
		if to_buoy < sight_distance:
			cue(&"buoy_sighted")
		if to_buoy < alongside_distance:
			_arrive()
			return
	_watch_the_fog(here, delta)


## Queues [param moment] to be said when nobody's speaking. Each is said only
## once, except [constant TOO_FAR]. Returns whether it was queued.
func cue(moment: StringName) -> bool:
	if waiting.has(moment):
		return false
	if moment != TOO_FAR and played.has(moment):
		return false
	waiting.append(moment)
	return true


## Starts the next moment waiting, if nobody's speaking. Returns whether one
## began.
func play_next() -> bool:
	if waiting.is_empty() or is_anyone_speaking():
		return false
	var moment: StringName = waiting.pop_front()
	var lines: Array[DialogueStep] = lines_for(moment, _nudges)
	if moment == TOO_FAR:
		_nudges += 1
	played.append(moment)
	if moment == &"storm_bright":
		_brighten()
	if emergency_crossing:
		_say_in_the_storm(lines)
	elif lantern != null:
		for line: DialogueStep in lines:
			lantern.say(line.text, Speaker.style_for(line.tag))
	cue_played.emit(moment)
	return true


# A bubble over his head is lost in the fog, so the storm uses the same panel
# as the chain breaking. It never holds the oars up.
func _say_in_the_storm(lines: Array[DialogueStep]) -> void:
	var talk: Conversation = (get_node(^"Walk") as HomeWalk).conversation
	_captions = create_tween()
	for line: DialogueStep in lines:
		_captions.tween_callback(talk.say_aside.bind(&"lantern", line.text))
		_captions.tween_interval(1.0 + line.text.length() * 0.04)
	_captions.tween_callback(talk.end_aside)


## Whether the lantern or your sibling is saying something.
func is_anyone_speaking() -> bool:
	if _captions != null and _captions.is_running():
		return true
	return (lantern != null and lantern.is_busy()) or (sibling != null and sibling.is_busy())


## How far you are towards the buoy at [param spot]: 0 where you started, 1
## at the buoy, by how much nearer you are.
func progress_at(spot: Vector3) -> float:
	if buoy == null:
		return 0.0
	return clampf(1.0 - _flat_distance(spot, buoy.global_position) / _start_distance, 0.0, 1.0)


## How far [param spot] is from the chain, flat across the water, in metres.
func chain_distance(spot: Vector3) -> float:
	var top: Vector3 = chain.to_global(chain.top)
	var bottom: Vector3 = chain.to_global(chain.bottom)
	var flat: Vector2 = Vector2(spot.x, spot.z)
	var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(flat,
			Vector2(top.x, top.z), Vector2(bottom.x, bottom.z))
	return flat.distance_to(nearest)


## How lit the far fog banks round the horizon are (1 as at dusk), how much
## of them the near fog hides (0 none, 1 all) and how far they have closed in
## on the island (0 on the horizon, 1 as near as they come): the island's
## night and fog (#747).
func set_horizon(light_level: float, veiled: float, closed_in: float = 0.0) -> void:
	_horizon_asked = Vector3(light_level, veiled, closed_in)
	if _horizon_banks != null:
		_horizon_banks.scale = Vector3.ONE * lerpf(1.0, nearest_banks, closed_in)
	if _horizon != null:
		_horizon.set_shader_parameter(&"light_level", light_level)
		_horizon.set_shader_parameter(&"veiled", veiled)


## How far out in the fog [param spot] is, 0 (in home waters) to 1 (fully out).
func fog_at(spot: Vector3) -> float:
	if home_centre == null:
		return 0.0
	var past: float = _flat_distance(spot, home_centre.global_position) - far_radius
	return clampf(past / maxf(fog_closing, 0.01), 0.0, 1.0)


## The lines for [param moment]: its [code][on][/code] section in
## [constant LINES]. Where there are several sections for it, [param turn]
## picks which, in turn.
static func lines_for(moment: StringName, turn: int = 0) -> Array[DialogueStep]:
	var found: Array[Remark] = []
	for remark: Remark in DialogueLibrary.remarks(LINES):
		if remark.moment == moment:
			found.append(remark)
	if found.is_empty():
		push_warning("HomeWaters: nothing to say for '%s'" % moment)
		return []
	return RemarkPlayback.lines_of(found[turn % found.size()], Game.dialogue)


## Keep the lantern on the same side of the beacon through the scene change.
func guide_position() -> Vector3:
	return _bow.face.global_position


func _arrive() -> void:
	at_buoy = true
	Game.dialogue.set_flag(&"home_at_buoy")
	# Let the boat glide to a stop alongside: #228 carries on from here.
	boat.controls_enabled = false
	# Rowing-out chatter still waiting (a distance or landmark line) is out of
	# date now: drop it, so tending starts with a clean slate. The line being
	# said is let finish.
	waiting.clear()
	if lantern != null:
		lantern.clear_waiting()
	if emergency_crossing:
		if row_prompt != null:
			row_prompt.hide_prompt()
		boat.velocity = Vector2.ZERO
		# The fade to black follows: let what he's saying finish first.
		if _captions != null and _captions.is_running():
			_captions.finished.connect(reached_buoy.emit, CONNECT_ONE_SHOT)
		else:
			reached_buoy.emit()
		return
	cue(&"at_buoy")
	if tending != null:
		tending.arrive()
	elif ending != null:
		ending.visible = true
	reached_buoy.emit()


func _set_swell(fraction: float) -> void:
	set_swell(_title_waves, _normal_waves, fraction)


## Makes [param waves] as high as a [param fraction] of [param normal]'s.
static func set_swell(waves: WaveSettings, normal: WaveSettings, fraction: float) -> void:
	for index: int in waves.layers.size():
		waves.layers[index].amplitude = normal.layers[index].amplitude * fraction


func _on_title_started() -> void:
	# Walking ashore, the boat waits until you get into it.
	if walk != null and walk.walks:
		return
	_set_off()


# You're at the oars and off: the boat answers, and your sibling calls.
func _set_off() -> void:
	if boat != null and not at_buoy:
		boat.controls_enabled = true
	if not emergency_crossing:
		_call_from_the_window()
		return
	if _outbound or at_buoy:
		return
	_outbound = true
	row_prompt = PROMPT.instantiate() as CutscenePrompt
	row_prompt.delay_seconds = 0.0
	# The lantern talks as you go, so clear of the dialogue box.
	row_prompt.raised = true
	add_child(row_prompt)
	_start = boat.global_position
	var route: Vector3 = buoy.global_position - _start
	_course = Vector2(route.x, route.z).normalized()
	_start_distance = Vector2(route.x, route.z).length()
	boat.heading = atan2(-_course.x, -_course.y)
	boat.stroke_power = 16.6
	boat.turn_speed = 58.0
	boat.velocity = Vector2.ZERO
	boat.ride()
	# The bright fair-weather ribbons read as hard streaks in the dark.
	var ribbons: WindStreaks = get_node_or_null(^"WindStreaks") as WindStreaks
	if ribbons != null:
		ribbons.hide()
	_crossing_storm.night = 1.0
	_crossing_storm.rain = 0.88
	var spray: NightSpray = NightSpray.new()
	add_child(spray)
	spray.darken(get_node(^"SeaSpray") as SeaSpray)
	Takes.give_oars(boat)
	chain.cool_for_the_night()
	_mist = _crossing_storm.bank.material.duplicate() as ShaderMaterial
	_crossing_storm.bank.material = _mist
	_crossing_storm.fog = 1.0
	_scud = CrossingMist.new()
	add_child(_scud)
	_scud.begin(boat, sea, _crossing_storm, _course)
	_guide = Node3D.new()
	_guide.name = "LanternGuide"
	add_child(_guide)
	_guide.global_position = _bow.face.global_position
	# Keep the flame readable from behind, through the rain and the brass casing.
	var halo: MeshInstance3D = MeshInstance3D.new()
	var glow: ShaderMaterial = ShaderMaterial.new()
	glow.shader = preload("res://shaders/beacon_halo.gdshader")
	glow.render_priority = 5  # After the sea, which draws its own fog.
	glow.set_shader_parameter(&"strength", 1.18)
	halo.mesh = QuadMesh.new()
	halo.position.y = -0.06
	halo.material_override = glow
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide.add_child(halo)
	_bow.set_shown(true)
	_bow.face.direct("determined")
	_bow.face.direct("streaked")
	_bow.light.light_volumetric_fog_energy = 1.6
	_bow.light.omni_range = 7.0
	_bow.light.base_energy = 4.5
	_crossing_storm.beacon.doused = true
	_crossing_storm.beacon.out_seconds = 0.12


# There's nothing else on the dark water to say that the boat is yours.
func _say_how_to_row(delta: float) -> void:
	if Input.get_action_strength("move_up") > 0.0:
		_oars_still = 0.0
		row_prompt.hide_prompt()
		return
	_oars_still += delta
	if _oars_still > ROW_NUDGE and boat.controls_enabled and not row_prompt.is_prompting:
		row_prompt.show_push(ROW_WORDS)


# Ease the bow back towards the beacon as the boat strays. A narrowing
# channel catches sustained turns, but never supplies a forward stroke.
func _guide_crossing(delta: float) -> void:
	_crossing_time += delta
	if _crossing_time >= _next_flash:
		_crossing_storm.strike()
		_next_flash += 7.8
	var origin: Vector2 = Vector2(_start.x, _start.z)
	var pos: Vector2 = Vector2(boat.global_position.x, boat.global_position.z)
	var side: Vector2 = _course.orthogonal()
	var along: float = (pos - origin).dot(_course)
	var across: float = (pos - origin).dot(side)
	var remaining: float = _start_distance - along
	var width: float = lerpf(3.5, 15.0, smoothstep(8.0, 50.0, remaining))
	var pressure: float = smoothstep(width * 0.24, width * 0.9, absf(across))
	var aim: Vector2 = _course * clampf(remaining, 4.0, 19.0) - side * across
	var wanted: float = atan2(-aim.x, -aim.y)
	var correction: float = angle_difference(boat.heading, wanted)
	var response: float = lerpf(0.92, 4.0, pressure)
	boat.heading += correction * (1.0 - exp(-response * delta))
	if not boat.is_stroking():
		boat.velocity *= exp(-1.45 * delta)
	var lateral: float = boat.velocity.dot(side)
	if across * lateral > 0.0:
		boat.velocity -= side * lateral * pressure
	if along < 0.0:
		boat.velocity -= _course * minf(0.0, boat.velocity.dot(_course))
	if along < 0.0 or absf(across) > width:
		var safe: Vector2 = origin + _course * maxf(along, 0.0)
		safe += side * clampf(across, -width, width)
		boat.global_position = Vector3(safe.x, boat.global_position.y, safe.y)
	_lead_boat()
	_scud.advance(delta, along / maxf(_start_distance, .1), _guide.global_position)


# He says he's bright, and then shows it: a slow swell that opens the fog.
func _brighten() -> void:
	var swell: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	swell.tween_property(self, "_bright", 1.0, 1.6).set_delay(5.1)
	swell.tween_interval(1.2)
	swell.tween_property(self, "_bright", 0.3, 2.5)


# Lead by distance, not elapsed time. The last few metres are his climb
# to the beacon, so wait clear of the buoy until the boat comes alongside.
func _lead_boat() -> void:
	if _crossing_time < 1.5:
		_guide.global_position = _bow.face.global_position
		return
	if not _bow.is_following():
		_bow.follow(_guide)
		_bow.grow_to_walking()
	var lift: float = smoothstep(1.5, 3.6, _crossing_time)
	var to_lamp: Vector3 = buoy.global_position - boat.global_position
	to_lamp.y = 0.0
	var lead: float = clampf(to_lamp.length() - 4.5, 0.0, 6.5)
	var ahead: Vector3 = boat.global_position + to_lamp.normalized() * lead
	ahead.y = sea.global_position.y + 1.9 + 0.15 * sin(_crossing_time * 2.4)
	var hook: Node3D = _bow.get_parent_node_3d()
	_guide.global_position = hook.global_position.lerp(ahead, lift)
	_guide.scale = Vector3.ONE * (lerpf(1.0, 2.8, lift) + 1.3 * _bright)
	_bow.light.omni_range = 7.0 + 4.0 * _bright
	var centre: Vector3 = _guide.global_position
	_mist.set_shader_parameter(&"beacon_front", Vector4(centre.x, centre.y, centre.z, lift * (9.5 + 5.0 * _bright)))


# Your sibling calls once, from the lit window by the jetty.
func _call_from_the_window() -> void:
	if sibling == null:
		return
	sibling.say(sibling_line)
	played.append(SIBLING)
	cue_played.emit(SIBLING)


func _on_tended() -> void:
	Game.dialogue.set_flag(&"home_buoy_tended")
	if ending != null:
		ending.visible = true
	buoy_tended.emit()


# The fog as thick as where the boat was last seen, and never thinner than
# the storm's floor. Waits for the home fog to be known.
func _show_the_fog() -> void:
	if not _fog_known or world == null or world.environment == null:
		return
	world.environment.fog_density = maxf(lerpf(_home_fog, far_fog_density, _fog_out), fog_floor)


# Thickens the fog the further out you are, and has the lantern nudge you
# back after a while out there.
func _watch_the_fog(here: Vector3, delta: float) -> void:
	var out: float = fog_at(here)
	_fog_out = out
	_show_the_fog()
	if out <= 0.0:
		_far_seconds = 0.0
		# Back in home waters: a nudge still waiting its turn is out of date.
		waiting.erase(TOO_FAR)
		return
	_far_seconds += delta
	var due: float = nudge_seconds if _nudges == 0 else nudge_repeat
	if _far_seconds >= due and cue(TOO_FAR):
		_far_seconds = 0.0


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
