class_name ReefWaters
extends HomeWaters
## The Living Reef (#1143): the home island with a sea you can swim in. It is the real island,
## inherited, with its own copy of everything the water changes (the ground under the sea, the
## sea's paint and waves, the sky's air), so nothing here can reach the island or the story.
## Press F6 and you're ashore and free, with no opening, no quest and nothing saved.

const FirstWatch = preload("res://scripts/intro/first_watch.gd")

enum Start { JETTY, BEACH, CLIFF, SURFACE, IN_THE_REEF, THE_EDGE, THE_DARK_CUT }
enum Hour { MIDDAY, LATE_AFTERNOON, SUNSET, OVERCAST, MOONLIGHT, UNSETTLED }

const GROUND: String = "res://data/terrain/home_reef"
const BED_PAINT: String = "res://shaders/reef/reef_ground.gdshaderinc"
## What that paint needs to know the waves by, put in before it.
const BED_READS: String = "uniform sampler2D bed_map : repeat_disable, filter_linear;\n" \
		+ "#include \"res://shaders/reef/reef_surf.gdshaderinc\"\n"
const LOOKS: Array[String] = [
	"res://data/reef/looks/midday.tres", "res://data/reef/looks/late_afternoon.tres",
	"res://data/reef/looks/sunset.tres", "res://data/reef/looks/overcast.tres",
	"res://data/reef/looks/moonlight.tres", "res://data/reef/looks/unsettled.tres",
]
## How long the day takes to go while somebody is in the Dark Cut, in seconds.
const DUSK_SECONDS: float = 9.0
const LANTERN_FLAME: Shader = preload("res://shaders/lantern_flame.gdshader")
## Where each start stands you, and what you look towards.
const STANDS: Array[Vector3] = [Vector3(38.2, 1.4, 6.5), Vector3(-19.5, 1.4, 7.6),
	Vector3(4.2, 9.6, 16.8), Vector3(20.0, -1.0, -14.0), Vector3(22.0, -7.2, -23.0),
	Vector3(-13.0, -20.0, -72.0), Vector3(-2.5, -16.8, -55.0)]
const FACES: Array[Vector3] = [Vector3(36.0, 0.0, -20.0), Vector3(-18.0, 0.0, -20.0),
	Vector3(3.2, 0.0, -20.0), Vector3(12.0, -4.0, -34.0), Vector3(10.0, -11.0, -38.0),
	Vector3(-18.0, -34.0, -100.0), Vector3(12.0, -21.0, -59.0)]

# Only looks: nothing here is asked whether it can be seen.
## See-through things ashore, drawn after the water's sheet: the falls and streams, the fire on
## the cove's beach, and the wood on the hill, whose far trees fade.
const SHOWS_THROUGH: Array[NodePath] = [^"Island/Lines/Stream", ^"Island/BarleyMill/Race",
		^"CoveShore/Fire", ^"ShrineWood"]
const UP_THE_HILL: Array[NodePath] = [^"Island/Grass", ^"Island/FarGrass", ^"Island/Meadow",
	^"Island/RunnerField", ^"Island/KitchenField", ^"Island/BarleyField", ^"Island/BarleyMill",
	^"Island/HeadlandHives", ^"Island/VillageDressing", ^"Island/Grime", ^"Island/Lines",
	^"Island/Objects/Trees", ^"Island/Cottage2", ^"Island/Cottage3", ^"Island/Cottage4",
	^"Island/Cottage5", ^"Island/Cottage6", ^"Island/LanternBend", ^"ShrineWood",
	^"GeneralStore", ^"GardenDrift", ^"SummitLookout"]

@export var start_at: Start = Start.JETTY:
	set(value):
		start_at = value
		if is_node_ready():
			go_to(value)
@export var hour: Hour = Hour.SUNSET:
	set(value):
		hour = value
		if is_node_ready():
			show_hour(value)
@export var feel: ReefFeel
## Whether F6 opens the dials while it runs (see [ReefDials]).
@export var trying_things: bool = true

## A host adventure supplies its own save, controls, spawn and objectives.
var hosted: bool = false
## The shoals to stock it with, if not the reef's own. Set before it goes into the tree.
var shoals: Array[ReefSchoolPlan] = []
var swimmer: ReefSwimmer
var optics: ReefOptics
var spray: ReefSpray
var life: ReefLife
var edge: ReefEdge
var cut: ReefCut
var _nightfall: Tween
var _own_waves: WaveSettings
var _own_looks: Array[EveningLook] = []
# Where voyages were kept before the reef, to be put back on the way out.
var _voyages: String = ""
var _played: float = 0.0

@onready var _evening: EveningLight = $EveningLight
@onready var _storm: IslandStorm = $IslandStorm


func _enter_tree() -> void:
	if hosted:
		_take_copies()
		super._enter_tree()
		return
	_put_the_voyages_away()
	var preset: BeatPreset = BeatPreset.new()
	preset.home_entry = BeatPreset.HomeEntry.ASHORE
	preset.flags = {
		&"home_shown_way": 1, &"home_journal_asked": 1, &"home_first_watch": 1,
		&"home_at_nells": 1, &"home_cottage_visit": 1, &"home_family_supper": 1,
		&"home_bees_told": 1, &"home_journal": 1, &"home_island_map": 1, &"home_roll_read": 1,
		&"home_beacon_lit": 1, &"home_learnt_map": 1, &"home_learnt_hand": 1, Grapple.TOOL.owned_flag: 1, NetFishing.TOOL.owned_flag: 1,
	}
	BeatStarter.prepare(preset, self, Game.dialogue, Game.quests)
	walk.first_watch = true
	walk.hand_over_seconds = 0.0
	title.exit_fade_seconds = 0.0
	# Under the water is somewhere you go now, not a hole you fell down.
	walk.fall_below = -1000.0
	(get_node(^"Islanders/FirstWatch") as FirstWatch).show_objective = false
	_take_copies()
	super._enter_tree()
	# There is no title here for the sea to be gentle under, and the hour sets the swell.
	sea.settings = _normal_waves
	_title_waves = null


func _ready() -> void:
	super._ready()
	get_node(^"ClemComesAlong").set_physics_process(false)
	_own_looks = _evening.looks.duplicate()
	_add_swimming()
	show_hour(hour)
	if hosted:
		swimmer.set_physics_process(true)
		return
	if trying_things and OS.is_debug_build():
		var dials: ReefDials = ReefDials.new()
		dials.name = "Dials"
		dials.reef = self
		add_child(dials)
	LentTool.take_up(walk.player, Grapple.TOOL)
	go_to(start_at)
	# The walk stands them on the jetty itself, and gives them their feet a moment later.
	walk.came_ashore.connect(_begin, CONNECT_ONE_SHOT)


func _exit_tree() -> void:
	if hosted:
		return
	VoyageSlots.prefix = _voyages
	VoyageSlots.use(VoyageSlots.current, _played)


# Nothing is saved here, but the pause screen would still load the player's own voyage over
# the one they have. So the reef looks for voyages where there are none: no save to pick, no quick
# save, and nothing of theirs within reach.
func _put_the_voyages_away() -> void:
	_voyages = VoyageSlots.prefix
	_played = VoyageSlots.seconds_played()
	VoyageSlots.prefix = _voyages + "_reef_none"
	VoyageSlots.use(VoyageSlots.current)


func _begin() -> void:
	swimmer.set_physics_process(true)
	go_to(start_at)


## Stands the player at one of the starts, in or out of the water.
func go_to(start: Start) -> void:
	var hero: Player3D = walk.player
	var spot: Vector3 = STANDS[start]
	var towards: Vector3 = FACES[start]
	swimmer.let_go()
	if start == Start.THE_DARK_CUT:
		swimmer.feel.diving_gear = true  # The sea has nobody down there without it.
	if start <= Start.CLIFF:
		spot.y = _ground_under(spot) + 0.05
	hero.global_position = spot
	hero.velocity = Vector3.ZERO
	hero.face_towards(Vector3(towards.x, spot.y, towards.z))
	var way: Vector3 = towards - spot
	hero.camera_rig.look_along(way.slide(Vector3.UP).normalized())
	hero.reset_physics_interpolation()
	if start >= Start.IN_THE_REEF and swimmer.is_physics_processing():
		swimmer.begin_under(way.normalized())


## Puts the light, the weather and the water of [param which] on at once.
func show_hour(which: Hour) -> void:
	show_look(load(LOOKS[which]) as ReefLook)


## Shows [param look] over the land and the water, whatever the hour: a place with a light of its own.
func show_look(look: ReefLook) -> void:
	if _nightfall != null:
		_nightfall.kill()
	_light_the_land(look)
	optics.look = look
	show_swell()


# The sun goes down while you are in there with her: you come up after dark, to the lamp on the
# jetty. The sky changes at once, as nobody can see it from the bottom of the cut; the water, slowly.
func _let_night_fall() -> void:
	if hour != Hour.SUNSET and hour != Hour.LATE_AFTERNOON:
		return
	var before: ReefLook = optics.look
	var after: ReefLook = load(LOOKS[Hour.MOONLIGHT]) as ReefLook
	_light_the_land(after)
	_nightfall = create_tween()
	_nightfall.tween_method(func(share: float) -> void:
		optics.look = before.towards(after, share)
		show_swell(), 0.0, 1.0, DUSK_SECONDS)


func _light_the_land(look: ReefLook) -> void:
	var looks: Array[EveningLook] = _own_looks.duplicate()
	if look.land != null:
		_evening.learn(look.land)
		looks[0] = look.land
	_evening.looks = looks
	_evening.follow_errand = false
	_storm.ease_dial(&"night", look.night, 0.0)
	_storm.ease_dial(&"rain", look.rain, 0.0)
	_evening.snap_to(look.evening)


## Raises or lowers the waves to what the look says.
func show_swell() -> void:
	var waves: WaveSettings = sea.settings
	var rough: float = edge.roughness() if edge != null else 1.0
	for i: int in waves.layers.size():
		waves.layers[i].amplitude = _own_waves.layers[i].amplitude * optics.look.swell * rough


# Everything the reef changes, copied before anything can write to the island's own.
func _take_copies() -> void:
	var ground: Terrain3D = get_node(^"Island/Terrain") as Terrain3D
	ground.data_directory = GROUND
	_paint_the_bed(ground)
	var paint: ShaderMaterial = sea.material_override.duplicate() as ShaderMaterial
	paint.shader = preload("res://shaders/reef/reef_sea.gdshader")
	sea.material_override = paint
	_own_waves = sea.settings.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as WaveSettings
	sea.settings = sea.settings.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as WaveSettings
	var air: Environment = world.environment.duplicate() as Environment
	if air.sky != null:
		air.sky = air.sky.duplicate() as Sky
		air.sky.sky_material = air.sky.sky_material.duplicate() as Material
	if air.adjustment_color_correction != null:
		air.adjustment_color_correction = air.adjustment_color_correction.duplicate(true) as Texture
	world.environment = air


# The island's ground shader with the reef's own few lines on its end. Were the island's ever to
# change so that they no longer fit, the bed is simply left as the island has it.
func _paint_the_bed(ground: Terrain3D) -> void:
	var own: Terrain3DMaterial = ground.material.duplicate() as Terrain3DMaterial
	var shader: Shader = own.shader_override
	if shader == null or not shader.code.contains("vec3 p = (INV_VIEW_MATRIX") \
			or not shader.code.strip_edges().ends_with("}"):
		push_warning("The reef's bed keeps the island's paint: its shader has changed.")
		return
	var joined: Shader = Shader.new()
	joined.code = shader.code.strip_edges().trim_suffix("}") + '#include "%s"\n}\n' % BED_PAINT
	joined.code = joined.code.replace("void fragment()", BED_READS + "void fragment()")
	own.shader_override = joined
	ground.material = own
	(sea as ReefSea).wet_the_sand(own)


func _add_swimming() -> void:
	swimmer = ReefSwimmer.new()
	swimmer.name = "Swimmer"
	swimmer.player = walk.player
	swimmer.sea = sea
	# Its own copy, for the dials to turn without changing the file it came from.
	swimmer.feel = feel.duplicate() as ReefFeel if feel != null else ReefFeel.new()
	optics = ReefOptics.new()
	optics.name = "Optics"
	optics.sea = sea as ReefSea
	optics.world = world
	optics.swimmer = swimmer
	add_child(swimmer)
	swimmer.set_physics_process(false)
	add_child(optics)
	optics.hide_when_under = [get_node(^"WindStreaks"), get_node(^"SeaSurface/Skirt"),
			get_node(^"HorizonFog"), get_node(^"Buoy/Lamp/Flame"), get_node(^"FarWorld"), get_node(^"FarIslands"),
			get_node(^"Flanks")]
	for high: NodePath in UP_THE_HILL:
		var stands: Node3D = get_node_or_null(high) as Node3D
		if stands != null and stands.visible:
			optics.hide_when_deep.append(stands)
	# Smoke and steam are drawn after the water's sheet, and would show through the sea.
	for smoke: Node in get_node(^"Island").find_children("*", "GPUParticles3D", true, false):
		optics.unseen_from_under(smoke as GeometryInstance3D)
	for shows: NodePath in SHOWS_THROUGH:
		var place: Node = get_node_or_null(shows)
		if place != null:
			optics.places_unseen.append(place)
	# So are the halos round the village's lamps.
	for lamp: Node in find_children("*", "MeshInstance3D", true, false):
		if _is_glow(lamp as MeshInstance3D):
			optics.unseen_from_under(lamp as GeometryInstance3D)
	# And no rain falls down there.
	for drops: Node in _storm.weather.find_children("*", "GPUParticles3D", true, false):
		optics.unseen_from_under(drops as GeometryInstance3D)
	var roof: ReefRoof = ReefRoof.new()
	roof.name = "Roof"
	add_child(roof)
	roof.taken.connect(optics.set_roof)
	swimmer.open_above = roof.is_open
	spray = ReefSpray.new()
	spray.name = "Spray"
	spray.swimmer = swimmer
	spray.optics = optics
	spray.splashes = get_node(^"SeaSpray/Splashes") as SeaSplashes
	# Seen from arm's length, a rowboat's drops are plates.
	spray.splashes.drop_sizes = Vector2(0.014, 0.028)
	spray.splashes.drops_per_splash = 8
	optics.take_splashes(spray.splashes)
	for thrown: Node in spray.splashes.find_children("*", "MultiMeshInstance3D", true, false):
		optics.unseen_from_under(thrown as GeometryInstance3D)
	add_child(spray)
	# Close to the lens, the drops the rocks throw would be as big as eggs.
	spray.splashes.drop_sizes = Vector2(0.008, 0.02)
	spray.splashes.drops_per_splash = 8
	edge = ReefEdge.new()
	edge.name = "Edge"
	edge.reef = self
	add_child(edge)
	life = ReefLife.new()
	life.edge = edge
	life.name = "Life"
	life.swimmer = swimmer
	life.optics = optics
	var garden: ReefGarden = get_node(^"Garden") as ReefGarden
	garden.wake(swimmer, optics, spray)
	life.shoals.assign(ReefLife.plans() if shoals.is_empty() else shoals)
	var rocks: Array[Vector4] = garden.rocks()
	for shoal: Resource in life.shoals:
		(shoal as ReefSchoolPlan).know_rocks(rocks)
	add_child(life)
	var currents: ReefCurrents = ReefCurrents.new()
	currents.name = "Currents"
	currents.swimmer = swimmer
	add_child(currents)
	cut = ReefCut.new()
	cut.name = "DarkCut"
	cut.swimmer = swimmer
	cut.optics = optics
	cut.passing = get_node_or_null(^"Starback") as Starback
	cut.watcher = life.watcher
	cut.lantern = garden.lantern_in(^"TheDarkCut")
	if not hosted:
		cut.reached.connect(_let_night_fall)
	add_child(cut)
	var sound: ReefSound = ReefSound.new()
	sound.name = "Sound"
	sound.swimmer = swimmer
	sound.optics = optics
	sound.life = life
	sound.garden = garden
	sound.edge = edge
	sound.cut = cut
	add_child(sound)
	var surf: ReefSurfSound = ReefSurfSound.new()
	surf.name = "SurfSound"
	surf.sea = sea as ReefSea
	add_child(surf)
	var thrown_up: ReefSurfSpray = ReefSurfSpray.new()
	thrown_up.name = "SurfSpray"
	thrown_up.sea = sea as ReefSea
	thrown_up.optics = optics
	add_child(thrown_up)
	var guide: ReefGuide = ReefGuide.new()
	guide.name = "Guide"
	guide.swimmer = swimmer
	guide.hud = walk.hud as Hud3D
	guide.words = get_node(^"Meter/KeyHint") as KeyHint
	add_child(guide)


func _ground_under(spot: Vector3) -> float:
	var ask: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 6.0, walk.player.collision_mask,
			[walk.player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ask)
	if hit.is_empty():
		return spot.y
	var top: Vector3 = hit.position
	return top.y


# Light laid over the picture, such as a lantern's halo: not one of the reef's own.
func _is_glow(drawn: MeshInstance3D) -> bool:
	if drawn.mesh == null or drawn.mesh.get_surface_count() == 0:
		return false
	var plain: BaseMaterial3D = drawn.get_active_material(0) as BaseMaterial3D
	if plain != null:
		return plain.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
	var paint: ShaderMaterial = drawn.get_active_material(0) as ShaderMaterial
	if paint == null or paint.shader == null or paint.shader.resource_path.contains("/reef/"):
		return false
	return paint.shader == LANTERN_FLAME or paint.shader.code.contains("blend_add")
