class_name DayLife
extends Node
## What is up and about besides people. The gulls go out to the stacks to roost at dusk and come
## back with the sun, and the bees are home by dark. Then the crickets start, the owl calls
## from the wood, and the lantern fish come up out of the deep and shine off the end of the jetty.
##
## The fish are something to find, and nobody says so: they are the reef's own shoal, and will
## still lead a gentle swimmer to where the drowned lanterns are.

## The player has seen the lantern fish up at the jetty.
signal fish_seen
## The player has followed them all the way.
signal fish_followed
## The echo wren has got the tower bell right, with the player listening.
signal wren_got_it
## The harbour cat has chosen them.
signal cat_chose_them

const HomeHens = preload("res://scripts/first_voyage/days/home_hens.gd")
const HomeGoats = preload("res://scripts/first_voyage/days/home_goats.gd")
const HomeCat = preload("res://scripts/first_voyage/days/home_cat.gd")
const SHOAL: String = "Lanterns"
## Off the end of the jetty, where they come up at night, and how far under.
const UP: Vector3 = Vector3(35.4, -1.7, -8.5)
## Where they lead you: over the drowned landing, between its two lanterns.
const LANDING: Vector3 = Vector3(-0.4, -5.2, -42.0)
const UP_BAND: Vector2 = Vector2(-2.8, -1.0)
const SHINES: float = 2.0
## How much their whole bodies give, so that they are gold from behind as well.
const BODY: float = 0.5
## What is left of the silver on the other fish at night, so nobody takes them for these.
const NIGHT_SILVER: float = 0.12
## Big enough to be fish and not sparks.
const GROWN: float = 1.3
## The light on the water over them is for finding them by. It is gone by the time you are this
## near, and the fish themselves are what shines. In metres: gone, and all there.
const GLOW_NEAR: Vector2 = Vector2(2.5, 7.5)
## How strong that light is, and how far they stray from under it, in metres.
const GLOW: float = 2.2
const UP_ROAM: float = 1.6
## How fast they go about up here, in metres a second: there and nearly back on one breath.
const UP_CRUISE: float = 0.6
## The way to the landing is learnt at this many places.
const WAY_STEPS: int = 8
## Deeper than this their light doesn't reach the top.
const SHALLOW: float = -5.0
const COLOUR: Color = Color(1.0, 0.6, 0.2)
## How near they are clearly fish, and for how long they must be looked at, in seconds.
const SEEN_FROM: float = 19.0
const LOOKED_AT: float = 1.5
## They aren't seen till they are this far lit, 0 to 1.
const SHOWING: float = 0.6
## Slower than this doesn't trouble them: a steady swim, but not a hard kick. Metres a second.
const CALM: float = 4.2
## How near you are for Clem to say so, in metres.
const SAYS_FROM: float = 9.0
## How far off Clem notices the light coming, in metres.
const CLEM_SEES: float = 26.0
## The gulls' roost, this much further out than their day's round, in metres.
const ROOST: float = 120.0
const SOUNDS: Array[NodePath] = [^"SoundBed/Gulls", ^"SoundBed/DistantGulls",
	^"SoundBed/CottageLife"]
## The day's sounds thin out over this much of the dusk, till their gaps are this many times longer,
## while the crickets come in.
const THINS: Vector2 = Vector2(0.2, 0.7)
const GAPS: float = 3.0
const CRICKETS_FROM: float = 0.3
const CRICKET_DB: Vector2 = Vector2(-24.0, -14.0)
## The gulls wake the island with a few calls close together, at these seconds. Each has a voice
## of its own, so that none cuts another short.
const DAWN_CALLS: PackedFloat32Array = [0.2, 1.7, 2.6, 5.0]
const GULLS: Array[String] = ["res://assets/audio/sea/gull_2.wav",
	"res://assets/audio/sea/gull_3.wav", "res://assets/audio/sea/gull_4.wav"]
## How much of the painted wind is left in the dark, where white lines shout.
const NIGHT_WIND: float = 0.07
const CRICKET: String = "res://assets/audio/water/bank_cricket.ogg"
## The day a gull last let its fish fall on land: once each day.
const FISH_DAY: StringName = &"home_gull_fish_day"
## How near you are for Clem to look round at the night's first owl, in metres.
const HEARS_WITH_YOU: float = 24.0
const JETTY_WORDS: String = "See that? There’s a light under the water."

var is_risen: bool = false
var bees_are_home: bool = false

var hens: HomeHens = HomeHens.new()
var goats: HomeGoats = HomeGoats.new()
var cat: HomeCat = HomeCat.new()

var _world: ReefWaters
var _sky: VoyageSky
var _village: VillageDay
var _shoal: ReefSchool
var _deep: Vector3
var _deep_band: Vector2
var _deep_glow: float
var _deep_roam: float
var _deep_cruise: float
var _glow: float = 0.0
var _gulls: Dictionary[Gull, float] = {}
var _flocks: Array[Node3D] = []
var _fishers: Array[FishingGulls] = []
var _bees: Array[Node3D] = []
var _wind: Dictionary[WindStreaks, float] = {}
var _by_day: Dictionary[BedShot, Vector2] = {}
var _was_dark: float = 0.0
var _dawn: float = INF
var _dawn_voices: Array[BedShot] = []
var _others: Array[ShaderMaterial] = []
var _hums: Array[AudioStreamPlayer3D] = []
var _crickets: Array[BedShot] = []
var _looked: float = 0.0
var _was_seen: bool = false
var _was_followed: bool = false
var _has_pointed: bool = false
var _owl_was_heard: bool = false


## Before the reef stocks itself: a shoal only knows the water between the places it was made for,
## so this one is made for the jetty and the whole way from there.
static func prepare(world: ReefWaters) -> void:
	world.shoals = ReefLife.plans()
	for plan: ReefSchoolPlan in world.shoals:
		if plan.name != SHOAL:
			continue
		plan.route = PackedVector3Array([plan.home])
		for step: int in WAY_STEPS + 1:
			plan.route.append(UP.lerp(LANDING, float(step) / WAY_STEPS))
		plan.size *= GROWN
		plan.calm = CALM
		plan.patient = true
		plan.leads_to = LANDING


func setup(world: ReefWaters, sky: VoyageSky, village: VillageDay) -> void:
	_world = world
	_sky = sky
	_village = village
	for node: Node in world.find_children("*", "", true, false):
		if node is ReefSchool and (node as ReefSchool).plan.name == SHOAL:
			_take_shoal(node as ReefSchool)
		elif node is ReefSchool:
			_others.append((node as ReefSchool).material_override as ShaderMaterial)
		elif node is HomeGulls:
			for gull: Gull in (node as HomeGulls).gulls:
				if gull.perch == null:
					_gulls[gull] = gull.circuit_radius
		elif node is EchoWren:
			(node as EchoWren).learnt.connect(func(_tune: Tune) -> void: wren_got_it.emit())
		elif node is FishingGulls:
			_fishers.append(node as FishingGulls)
			(node as FishingGulls).dropped_ashore.connect(func(_fish: Smell) -> void:
				Game.dialogue.set_flag(FISH_DAY, _village.clock.day()))
		elif node is GullFlock:
			_flocks.append(node as Node3D)
		elif node is BeeSwarm:
			_bees.append(node as Node3D)
		elif node is WindStreaks:
			_wind[node as WindStreaks] = (node as WindStreaks).opacity
	# The trail to the wax is the voyage's own, beside the world and not in it.
	for line: Node in world.get_parent().find_children("*", "Path3D", true, false):
		if line is BeeLine:
			_bees.append(line as Node3D)
	for path: NodePath in SOUNDS:
		var shot: BedShot = world.get_node(path) as BedShot
		_by_day[shot] = Vector2(shot.min_gap, shot.max_gap)
	_hums = (world.get_node(^"AskTheBees") as AskTheBees).hums
	_place_gulls(world)
	_place_crickets(world)
	for owl: Node in get_tree().get_nodes_in_group(Owl.GROUP):
		(owl as Owl).called.connect(_let_clem_listen.bind(owl))
	_was_dark = sky.dark
	show_now()


## Bea's hens have their day too, and [param hearth] to sleep at.
func keep_hens(hearth: HomeHens.Hearth) -> void:
	add_child(hens)
	hens.setup(_world, _village, hearth)


## The goats on the headland have theirs. [param is_wanted] says when the story is sending the
## player past them.
func keep_goats(is_wanted: Callable) -> void:
	goats.is_wanted_there = is_wanted
	add_child(goats)
	goats.setup(_world, _village)


## The harbour cat has the whole quay, and in the end the twins.
func keep_cat(player: Player3D) -> void:
	add_child(cat)
	cat.chose_them.connect(cat_chose_them.emit)
	cat.setup(_world, _village, player)


## What has been seen already, from a kept voyage.
func restore(seen: bool, followed: bool) -> void:
	_was_seen = seen
	_was_followed = followed
	_looked = 0.0


func _process(delta: float) -> void:
	show_now()
	_wake_the_gulls(delta)
	var is_owed: bool = Game.dialogue.value(FISH_DAY) != _village.clock.day()
	for flock: FishingGulls in _fishers:
		flock.may_drop = is_owed
	if _shoal == null:
		return
	_shine(delta)
	_look_out(delta)


func show_now() -> void:
	var night: float = _sky.dark
	for gull: Gull in _gulls:
		gull.circuit_radius = _gulls[gull] + ROOST * night
		gull.visible = night < 0.9
	for flock: Node3D in _flocks:
		flock.visible = night < 0.5
	bees_are_home = night > 0.3
	if night < 0.3:
		_owl_was_heard = false
	for bees: Node3D in _bees:
		_send_home(bees, bees_are_home)
	for hum: AudioStreamPlayer3D in _hums:
		hum.stream_paused = bees_are_home
	for silver: ShaderMaterial in _others:
		silver.set_shader_parameter(&"flash_light", lerpf(1.0, NIGHT_SILVER, night))
	for wind: WindStreaks in _wind:
		wind.opacity = _wind[wind] * lerpf(1.0, NIGHT_WIND, night)
		# And any already in the air.
		for streak: WindStreaks.Streak in wind.streaks():
			streak.node.set_instance_shader_parameter(&"opacity", wind.opacity * 0.85)
	var thin: float = smoothstep(THINS.x, THINS.y, night)
	for sound: BedShot in _by_day:
		sound.set_process(thin < 1.0)
		sound.min_gap = _by_day[sound].x * lerpf(1.0, GAPS, thin)
		sound.max_gap = _by_day[sound].y * lerpf(1.0, GAPS, thin)
	Hours.tell(get_tree(), _sky.minute_shown / 60.0)
	for cricket: BedShot in _crickets:
		cricket.set_process(night > CRICKETS_FROM)
		cricket.volume_db = lerpf(CRICKET_DB.x, CRICKET_DB.y, smoothstep(CRICKETS_FROM, 0.8, night))
	_raise(_sky.lamps > 0.15)


## For somebody who slept through the dawn: the same calls, [param after] seconds from now.
func wake_the_gulls(after: float) -> void:
	_dawn = -after


## Night has come round again before they had finished.
func hush_the_gulls() -> void:
	_dawn = INF


func _wake_the_gulls(delta: float) -> void:
	if _was_dark >= 0.5 and _sky.dark < 0.5 and _was_dark - _sky.dark < 0.1:
		_dawn = 0.0
	_was_dark = _sky.dark
	if not is_finite(_dawn):
		return
	var before: float = _dawn
	_dawn += delta
	var eye: Camera3D = get_viewport().get_camera_3d()
	for i: int in DAWN_CALLS.size():
		if eye != null and before < DAWN_CALLS[i] and _dawn >= DAWN_CALLS[i]:
			_dawn_voices[i].play_now(eye.global_position)
	if _dawn > DAWN_CALLS[-1]:
		_dawn = INF


# The sea can show one warm patch and the water one lamp, and the drowned lanterns have them. At
# night the fish take them over whenever they are the nearer.
func _shine(delta: float) -> void:
	var at: Vector3 = _shoal.centre
	_glow = move_toward(_glow, 1.0 if is_risen and at.y > SHALLOW else 0.0, delta * 0.4)
	if _glow <= 0.0:
		return
	var under: bool = _world.swimmer.is_under()
	var here: Vector3 = _world.walk.player.global_position
	var near: float = here.distance_to(at)
	for node: Node in get_tree().get_nodes_in_group(ReefLantern.GROUP_LIT):
		var lantern: ReefLantern = node as ReefLantern
		if lantern.lit > 0.0 and lantern.light_at().distance_to(here) < near:
			return
	var breath: float = 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.0011)
	var far: float = smoothstep(GLOW_NEAR.x, GLOW_NEAR.y, near)
	_world.optics.set_glow_below(at, _glow * GLOW * breath * far)
	if under:
		_world.optics.set_lamp(at, COLOUR, _glow * 2.0 * breath)


func _raise(up: bool) -> void:
	if _shoal == null or up == is_risen:
		return
	is_risen = up
	_has_pointed = false
	_shoal.plan.home = UP if up else _deep
	_shoal.plan.band = UP_BAND if up else _deep_band
	_shoal.plan.roam = UP_ROAM if up else _deep_roam
	_shoal.plan.cruise = UP_CRUISE if up else _deep_cruise
	(_shoal.material_override as ShaderMaterial).set_shader_parameter(&"glow",
			SHINES if up else _deep_glow)
	(_shoal.material_override as ShaderMaterial).set_shader_parameter(&"glow_body",
			BODY if up else 0.0)


# Only what is really in front of the player, near enough to know for fish, counts as seen.
func _look_out(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null or not is_risen:
		return
	var at: Vector3 = _shoal.centre
	var player: Vector3 = _world.walk.player.global_position
	if at.y < SHALLOW and not _world.swimmer.is_under():
		return
	if at.y >= SHALLOW and _glow < SHOWING:
		return
	var near: bool = player.distance_to(at) < SEEN_FROM and eye.is_position_in_frustum(at)
	_looked = _looked + delta if near else 0.0
	if not _was_seen and _looked > LOOKED_AT:
		_was_seen = true
		fish_seen.emit()
	if not _was_followed and _shoal.errand == ReefSchool.Errand.THERE \
			and player.distance_to(at) < 9.0 and _sees_a_lantern(eye):
		_was_followed = true
		fish_followed.emit()
	_let_clem_point(player)


# One of the landing's own, awake, in front of them.
func _sees_a_lantern(eye: Camera3D) -> bool:
	for node: Node in get_tree().get_nodes_in_group(ReefLantern.GROUP_LIT):
		var lantern: ReefLantern = node as ReefLantern
		if lantern.lit > 0.5 and lantern.light_at().distance_to(LANDING) < 6.0 \
				and eye.is_position_in_frustum(lantern.light_at()):
			return true
	return false


func _let_clem_point(player: Vector3) -> void:
	if _has_pointed or _glow < SHOWING or _shoal.centre.y < SHALLOW \
			or not _village.is_about(RowingMate.WHO):
		return
	var clem: Crewmate = _village.residents[RowingMate.WHO].body
	if clem.global_position.distance_to(_shoal.centre) < CLEM_SEES \
			and clem.global_position.distance_to(player) < SAYS_FROM and not clem.head.is_busy():
		_has_pointed = true
		clem.head.say_now(JETTY_WORDS)


func _take_shoal(shoal: ReefSchool) -> void:
	_shoal = shoal
	_deep = shoal.plan.home
	_deep_band = shoal.plan.band
	_deep_glow = shoal.plan.glow
	_deep_roam = shoal.plan.roam
	_deep_cruise = shoal.plan.cruise
	shoal.plan.route = PackedVector3Array()
	(shoal.material_override as ShaderMaterial).set_shader_parameter(&"glow_colour", COLOUR)


func _send_home(bees: Node3D, home: bool) -> void:
	if bees.visible != home:
		return
	bees.visible = not home
	bees.process_mode = Node.PROCESS_MODE_DISABLED if home else Node.PROCESS_MODE_INHERIT
	var swarm: BeeSwarm = bees as BeeSwarm
	if home and swarm != null:
		# Asleep, they can't quieten themselves, or forget whoever stirred them up.
		swarm.settle()
		if swarm.angry != null:
			swarm.angry.stop()
			swarm.angry.volume_db = BeeSwarm.ANGRY_DB.x


# Overhead wherever you are, indoors or out: these are for waking up to.
func _place_gulls(world: Node3D) -> void:
	for i: int in DAWN_CALLS.size():
		var gull: BedShot = BedShot.new()
		gull.name = "DawnGull%d" % i
		gull.recordings = [GULLS[i % GULLS.size()]]
		gull.around_listener = true
		gull.ring = Vector2(14.0, 26.0)
		gull.lift = 12.0
		gull.audible_range = 110.0
		gull.volume_db = -16.0
		world.add_child(gull)
		gull.set_process(false)
		_dawn_voices.append(gull)


# In the grass by the paths, from the marks in village_day.tscn.
func _place_crickets(world: Node3D) -> void:
	for mark: Node in _village.get_node(^"Crickets").get_children():
		var cricket: BedShot = BedShot.new()
		cricket.name = "Cricket" + mark.name
		cricket.recordings = [CRICKET]
		cricket.anchors = [mark as Node3D]
		cricket.audible_range = 32.0
		cricket.min_gap = 1.5
		cricket.max_gap = 5.0
		cricket.volume_db = CRICKET_DB.x
		cricket.pitch_spread = 0.12
		cricket.scatter = 2.5
		cricket.layer = "Crickets"
		# One in the grass beside you stops dead, and starts again behind you.
		cricket.living = true
		cricket.shy_metres = 4.0
		world.add_child(cricket)
		_crickets.append(cricket)


# Once a night, if they are out with you when it starts. No words: it's there to be followed.
func _let_clem_listen(owl: Owl) -> void:
	if _owl_was_heard or not _village.is_about(RowingMate.WHO):
		return
	_owl_was_heard = true
	var clem: Crewmate = _village.residents[RowingMate.WHO].body
	var ears: Onlooker = clem.get_node_or_null(^"Onlooker") as Onlooker
	if ears != null and not clem.head.is_busy() \
			and clem.global_position.distance_to(_world.walk.player.global_position) < HEARS_WITH_YOU:
		ears.react(Commotion.Kind.HEARD, owl, false)
