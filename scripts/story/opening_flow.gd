class_name OpeningFlow
extends Node
## The flow manager (#232): chains the beats of the new opening in order,
## each in its own scene, with the hand-overs hidden under a fade (fog-white or
## black), so a cut is never seen.
##
##   1. home waters, with the title and the boy-or-girl choice ([HomeTitle]);
##   2. the chain breaks and you're swept away ([TheBreak], #229);
##   3. into the Grave ([IntoTheGrave]);
##   4. adrift, and the lost ship ([LostShip], #939);
##   5. "To be continued": the story aboard hasn't been moved to her yet.
##
## A beat whose scene isn't built yet ([method FlowBeat.is_built]) is skipped,
## so the flow works today and picks the new ones up when [method
## default_beats] gets their scene: a [FlowBeat] with its scene path, and
## whatever its [member FlowBeat.start] should call.
##
## The last beat isn't waited on: the flow takes itself away and leaves that
## scene as the game's current scene.
##
## [Boot] opens this flow. Continue branches off before the first beat ends.

## Emitted as a beat's scene is on screen and has been started.
signal beat_started(id: StringName)
## Emitted when a beat is passed over because it isn't built yet.
signal beat_skipped(id: StringName)
## Emitted when the last beat has started and the flow is done.
signal finished

## This flow's scene.
const Ambush = preload("res://scripts/intro/woodland_ambush.gd")
const FLOW_SCENE: String = "res://scenes/prototype/opening_flow.tscn"
## Seconds the sea takes to come back after the overture.
const SEA_RETURNS_SECONDS: float = 2.0
const HOME_WATERS_SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const GRAVE_SCENE: String = "res://scenes/prototype/intro/into_the_grave.tscn"
const SHIP_SCENE: String = "res://scenes/prototype/sea.tscn"
const LOST_SHIP_SCENE: String = "res://scenes/prototype/ship/lost_ship.tscn"
## The opening a new game plays, and the island it builds for itself.
const VOYAGE_SCENE: String = "res://scenes/prototype/first_voyage/supper_watch.tscn"
const VOYAGE_HOME: String = "res://scenes/prototype/first_voyage/home.tscn"
const ENDING_SCENE: String = "res://scenes/prototype/intro/to_be_continued.tscn"
## The chain breaking and the sweep (#229).
const SWEEP_SCENE: String = "res://scenes/prototype/intro/storm_break.tscn"

const NightCheckpoint = preload("res://scripts/night/night_checkpoint.gd")
const Notes = preload("res://scripts/reading/voyage_notes.gd")

## How much of a load is done once the scenes are off the disk, from 0 to 1.
const SCENES_READ: float = 0.25
## Where the opening film goes on from, once its first parts have been seen.
const AFTER_THE_LEGEND: StringName = &"after_legend"
## How much is done once the first scene's art is too (#964). The rest is building it.
const LOADED: float = 0.35

## Set to pass the title and go straight on with the voyage being played, from
## where its main file says it is. One use.
static var straight_back: bool = false

## The fade that hides the hand-overs. Without one, the beats just cut.
@export var fade: ScreenFade
## Whether to start as soon as it's in the tree.
@export var auto_begin: bool = true
## Editor comparison only. Continue always follows the selected save.
@export var legacy_opening: bool = false
## Skip the title and walk, then play the full voyage from the jetty.
@export var start_at_jetty: bool = false
## How long the first beat takes to fade up from black, in seconds.
@export var open_seconds: float = 2.5

## The beats, in order. Empty uses [method default_beats].
var beats: Array[FlowBeat] = []
## The beats played, in order.
var played: Array[StringName] = []
## The beats skipped because they aren't built.
var skipped: Array[StringName] = []
## The beat on screen now.
var current: StringName = &""
## Whether it has finished.
var is_finished: bool = false
## The scene of the beat on screen.
var scene: Node:
	get:
		return _scene

var _pending: PackedStringArray = []
# The first scene's art, being read or held until the scene has it.
var _art: SceneArt = null
## The journal's paintings, held for as long as the flow is.
var _journal: SceneArt = null
var _panel: VoyageLoading
var _loading: CanvasLayer
# What covers going back to a save, if one is being gone back to.
var _cover: VoyageCover
var _continuing: bool = false
var _past_the_title: bool = false
var _scene: Node = null
var _beat_done: bool = false
var _leaving_white: bool = false
var _swapping: bool = false

signal _beat_over

## The credit and the legend, while a new game's island is made behind them.
var overture: Overture = null
# The title's own world (see [TitleWaters]), until something is opened from it.
var _title_world: TitleWaters = null
var _new_game_asked: bool = false
# What's wanted after the title, held so it isn't let go and read again.
var _rest: Array[PackedScene] = []
var _rest_read: bool = false
# The first voyage was chosen, so what older voyages open on needn't be read.
var _to_the_voyage: bool = false
# The next beat's art, read while this one plays (see [method _read_ahead_of]).
var _ahead: SceneArt = null
# The home island, made in the dark before the overture and not in the tree yet.
var _made: Node = null
# Draws the overture from inside the island's build, and keeps the island unseen under it.
var _behind: BuildWatch = null
# When the overture began, and when what it hides was read, built and first drawn.
var _times: PackedInt64Array = []


func _ready() -> void:
	if auto_begin:
		begin.call_deferred()


func _exit_tree() -> void:
	# Left some other way (a debug key) with the cover still up.
	if is_instance_valid(_cover):
		_cover.lift()
	# A quit mid-load must let the worker finish before the script cache shuts down.
	for path: String in _pending:
		ResourceLoader.load_threaded_get(path)
	_pending.clear()
	if _art != null:
		_art.finish()
	if _journal != null:
		_journal.finish()
	if _ahead != null:
		_ahead.finish()
	if is_instance_valid(_made) and not _made.is_inside_tree():
		_made.free()
	# Or whatever comes next would be neither drawn nor able to hear a key.
	if _behind != null:
		_behind.settle()
		_behind = null


## Resume through the existing save restoration without a second menu.
static func continue_beat() -> FlowBeat:
	var resume: FlowBeat = FlowBeat.make(&"continue", SHIP_SCENE)
	resume.waits = false
	resume.prepare = func(root: Node) -> void:
		(root.get_node(^"Opening") as Opening).start_section = &"carry_on"
	return resume


static func first_voyage_beat(resuming: bool) -> FlowBeat:
	var beat := FlowBeat.make(&"first_voyage", VOYAGE_SCENE)
	beat.waits = false
	beat.loads_itself = true
	beat.prepare = func(root: Node) -> void:
		root.call(&"start_campaign", resuming)
	return beat


## The cove, from a save made there.
static func cove_beat(save: Dictionary) -> FlowBeat:
	var ashore: FlowBeat = FlowBeat.make(&"cove", Opening.ISLAND_SCENE)
	ashore.waits = false
	ashore.prepare = func(_root: Node) -> void:
		CoveKeeper.returning = save
		CoveKeeper.prepare()
	return ashore


## The opening's beats, in order.
static func default_beats(from_jetty: bool = false) -> Array[FlowBeat]:
	var home: FlowBeat = FlowBeat.make(&"home_waters", HOME_WATERS_SCENE)
	home.done_signal = &"reached_buoy"
	home.prepare = func(root: Node) -> void:
		var waters: HomeWaters = root as HomeWaters
		waters.emergency_crossing = true
		waters.title.enabled = not from_jetty
		if not from_jetty:
			waters.open_on_the_film()
		# The flow hands over from here, not "To be continued".
		if waters.ending != null:
			waters.ending.visible = false
		waters.ending = null
	var sweep: FlowBeat = FlowBeat.make(&"sweep", SWEEP_SCENE)
	sweep.done_signal = &"finished"
	sweep.leave_white = false
	sweep.sea_across = true
	sweep.prepare = func(root: Node) -> void:
		var beat: TheBreak = root as TheBreak
		beat.begin_on_start = false
		if beat.ending != null:
			beat.ending.visible = false
		beat.ending = null
	sweep.start = func(root: Node) -> void:
		(root as TheBreak).begin()
	var grave: FlowBeat = FlowBeat.make(&"grave", GRAVE_SCENE)
	grave.done_signal = &"finished"
	grave.leave_white = true
	grave.prepare = func(root: Node) -> void:
		(root as IntoTheGrave).begin_on_start = false
	grave.start = func(root: Node) -> void:
		(root as IntoTheGrave).begin()
	var beats: Array[FlowBeat] = [home, sweep, grave]
	beats.append_array(lost_ship_beats())
	return beats


## From the water beside the lost ship to where the story stops for now, or only that if
## she's [param done] with.
static func lost_ship_beats(done: bool = false) -> Array[FlowBeat]:
	var ship: FlowBeat = FlowBeat.make(&"lost_ship", LOST_SHIP_SCENE)
	ship.done_on = ^"Director"
	ship.done_signal = &"finished"
	ship.prepare = func(root: Node) -> void:
		(root.get_node(^"Director") as LostShip).begin_on_start = false
	ship.start = func(root: Node) -> void:
		(root.get_node(^"Director") as LostShip).begin()
	var ending: FlowBeat = FlowBeat.make(&"to_be_continued", ENDING_SCENE)
	ending.waits = false
	if done:
		return [ending]
	return [ship, ending]


## Carries on from [param waters], a home waters opened by itself (from the F3
## menu, say) and not by a flow: once its boat reaches the beacon, the rest of
## the voyage follows as it would have. Call it as the boat sets off, so what
## comes next can load on the way.
static func follow_on(waters: HomeWaters) -> OpeningFlow:
	var flow: OpeningFlow = (load(FLOW_SCENE) as PackedScene).instantiate() as OpeningFlow
	flow.auto_begin = false
	flow._scene = waters
	flow.current = &"home_waters"
	flow.played.append(flow.current)
	waters.tree_exiting.connect(flow._on_left_behind)
	waters.get_tree().root.add_child(flow)
	flow._carry_on(waters)
	return flow


func _carry_on(waters: HomeWaters) -> void:
	waters.reached_buoy.connect(_on_beat_done, CONNECT_ONE_SHOT)
	var paths: Array[String] = [SWEEP_SCENE, GRAVE_SCENE, LOST_SHIP_SCENE, ENDING_SCENE]
	var loaded: Array[PackedScene] = await _load_scenes(paths)
	if loaded.is_empty():
		push_error("The rest of the voyage didn't load")
		return
	beats = default_beats(true).slice(1)
	while not _beat_done:
		await _beat_over
	for beat: FlowBeat in beats:
		await _play(beat)
	_finish()


# Another scene was opened from the menu before the boat got there.
func _on_left_behind() -> void:
	if not _swapping:
		queue_free()


## Plays the beats from the first. Returns when the last has started.
func begin() -> void:
	if _loading != null or current != &"" or is_finished:
		return
	if straight_back and VoyageCover.is_up():
		_cover = VoyageCover.current
	# Held until the beats have them, or they would be let go and loaded again.
	var loaded: Array[PackedScene] = []
	if beats.is_empty():
		_show_loading()
		if not straight_back and not start_at_jetty:
			if not await _play_the_title():
				return
			await _play_all()
			return
		var paths: Array[String] = [HOME_WATERS_SCENE, SWEEP_SCENE, GRAVE_SCENE,
				LOST_SHIP_SCENE, ENDING_SCENE]
		# Nothing of the opening is needed at the cove.
		var ashore: bool = straight_back and _is_saved_ashore()
		if ashore:
			paths = [Opening.ISLAND_SCENE]
		elif Boot.has_saved_voyage():
			# Any voyage can be picked from the title, and an older one goes back here.
			paths.append(SHIP_SCENE)
		loaded = await _load_scenes(paths, not straight_back)
		if loaded.is_empty():
			return
		# FlowBeat.make now retrieves the same packed scenes from Godot's cache.
		if not ashore:
			beats = default_beats(start_at_jetty)
	if straight_back:
		straight_back = false
		_past_the_title = true
		# As on a fresh run of the game, now the place that was left is gone.
		Game.new_game()
		VoyageSlots.resume(VoyageSlots.current, SaveGame.path)
		beats = _beats_from_the_save()
	if not loaded.is_empty():
		await _read_art(beats[0].scene)
	if fade != null:
		fade.cover_now()
	await _play_all()


func _play_all() -> void:
	for beat: FlowBeat in beats:
		if not beat.is_built():
			skipped.append(beat.id)
			beat_skipped.emit(beat.id)
			continue
		await _play(beat)
	_finish()


func _show_loading() -> void:
	_loading = CanvasLayer.new()
	_loading.layer = 110
	add_child(_loading)
	if _cover == null:
		_panel = VoyageLoading.new()
		_loading.add_child(_panel)


# The title, on its own small world, with everything after it read while it waits.
# Leaves the beats that follow from what's chosen. Returns whether something was.
func _play_the_title() -> bool:
	var first: Array[PackedScene] = await _load_scenes([HOME_WATERS_SCENE])
	if first.is_empty():
		return false
	VoyageSlots.being_played = false
	HomeKeeper.returning = {}
	CoveKeeper.returning = {}
	Ambush.lost = false
	# The next player in this sitting starts fresh: no extra help, and every lesson.
	Ambush.losses = 0
	ControlLessons.showings.clear()
	# Left over if the last night was quit before it had opened.
	NightCheckpoint.continuing = false
	NightCheckpoint.trying = &""
	_title_world = TitleWaters.made_from(first[0])
	_dress_the_title(_title_world.title, _title_world.title.boat)
	_title_world.title.exit_fade = fade
	_title_world.title.pull_handed_off = true
	await _read_files(SceneArt.named_on(_title_world))
	if fade != null:
		fade.cover_now()
	_scene = _title_world
	_beat_done = false
	_panel.watch(_title_world, LOADED)
	add_child(_title_world)
	_panel.settle()
	current = &"title"
	played.append(current)
	await FrameSettle.wait(get_tree())
	_art = null
	_put_loading_away()
	beat_started.emit(current)
	_read_the_rest(first[0])
	if fade != null:
		fade.fade_in(open_seconds)
	while not _beat_done:
		await _beat_over
	_past_the_title = true
	if _continuing:
		_continuing = false
		if fade != null:
			await fade.fade_out()
		_show_loading()
		_to_the_voyage = not NightCheckpoint.is_latest() \
				and SaveGame.where_of(SaveGame.read()) == SaveGame.FIRST_VOYAGE
		while not _rest_read:
			await get_tree().process_frame
		# What was being read for the island isn't what this voyage opens on. Let it
		# finish while the bar moves: stopping it would freeze the game for as long.
		await _wait_for_art()
		beats = _beats_from_the_save()
		if not beats[0].loads_itself:
			_art = null
			await _read_art(beats[0].scene)
		return true
	if _new_game_asked and not legacy_opening:
		# The island owns its illustrated overture and the match into the glass.
		_show_loading()
		_to_the_voyage = true
		while not _rest_read:
			await get_tree().process_frame
		await _wait_for_art()
		beats = [first_voyage_beat(false)]
		return true
	await _begin_the_overture(first[0])
	return true


# Everything a new game or a save goes on to, while the title waits to be answered.
func _read_the_rest(home: PackedScene) -> void:
	var paths: Array[String] = []
	if not legacy_opening:
		# First, as it's what a new game opens on (#1216).
		paths = [VOYAGE_SCENE, VOYAGE_HOME]
		await _read_one_by_one(paths)
		if not is_inside_tree():
			return
		_read_everything_in(_rest.duplicate())
		paths = []
	if legacy_opening or Boot.has_saved_voyage():
		paths = [SWEEP_SCENE, GRAVE_SCENE, LOST_SHIP_SCENE, ENDING_SCENE]
	if Boot.has_saved_voyage():
		# Any voyage can be picked from the title, and an older one goes back here.
		paths.append(SHIP_SCENE)
	await _read_one_by_one(paths)
	if not is_inside_tree():
		return
	if legacy_opening:
		_read_everything_in([home])
	_rest_read = true
	_read_journal()


func _read_one_by_one(paths: Array[String]) -> void:
	# One after another and with no helpers: all at once, they held the title up for
	# half a second as they came in, and there's no hurry here.
	for path: String in paths:
		if _to_the_voyage and path != VOYAGE_SCENE and path != VOYAGE_HOME:
			return
		if not Seeding.is_on() and ResourceLoader.load_threaded_request(path) == OK:
			_pending.append(path)
		_rest.append(await _request(path, 0, 1))
		if not is_inside_tree():
			return


func _read_everything_in(scenes: Array[PackedScene]) -> void:
	if Seeding.is_on() or ThirdPartyModel.reads_at_once:
		return
	var files: Dictionary[String, bool] = {}
	for scene_read: PackedScene in scenes:
		if scene_read != null:
			for file: String in SceneArt.everything_in(scene_read):
				files[file] = true
	_art = SceneArt.new()
	_art.start(PackedStringArray(files.keys()))


# In the dark the title has gone into. The credit is a few words on black with the sea
# under it, so the title's world stays for that long.
func _begin_the_overture(home: PackedScene) -> void:
	_show_loading()
	_made = home.instantiate()
	overture = Overture.new()
	add_child(overture)
	overture.begin()
	_times = [Time.get_ticks_msec()]
	# Put away by a long pause, the credit only comes back once the island is ready.
	while not _rest_read or (_art != null and not _art.is_done()) \
			or (overture.part == &"credit" and not overture.is_held):
		if _art != null:
			_panel.progress = lerpf(0.0, LOADED, _art.progress())
		await get_tree().process_frame
	_times.append(Time.get_ticks_msec())
	beats = beats_from_the_first_film()
	var set_up: Callable = beats[0].prepare
	beats[0].prepare = func(root: Node) -> void:
		set_up.call(root)
		(root as HomeWaters).walk.film_from = AFTER_THE_LEGEND


func _put_loading_away() -> void:
	if _loading != null:
		_loading.queue_free()
		_loading = null
		_panel = null


# Back into the storm night if the voyage was kept there, or to its first film
# if it had only begun, and on from there to the ship. Otherwise straight aboard.
func _beats_from_the_save() -> Array[FlowBeat]:
	if NightCheckpoint.is_latest():
		NightCheckpoint.continuing = true
		return default_beats(true)
	var save: Dictionary = SaveGame.read()
	if SaveGame.where_of(save) == SaveGame.FIRST_VOYAGE:
		Game.set_look(SaveGame.look_of(save))
		Game.set_hero_name(SaveGame.name_of(save))
		var resuming: bool = save.get("island") == 1
		return [first_voyage_beat(resuming)]
	if SaveGame.where_of(save) == SaveGame.EVENING:
		HomeKeeper.returning = save
		return default_beats(true)
	if SaveGame.where_of(save) == SaveGame.LOST_SHIP:
		LostShipKeeper.returning = save
		LostShipKeeper.prepare()
		var flags: Dictionary = save.get("flags", {})
		var done: bool = flags.has(String(LostShip.DONE))
		if done:
			LostShipKeeper.returning = {}
		return lost_ship_beats(done)
	if _past_the_title and _is_saved_ashore():
		return [cove_beat(save)]
	if SaveGame.where_of(save) != SaveGame.HOME:
		return [continue_beat()]
	Game.set_look(SaveGame.look_of(save))
	Game.set_hero_name(SaveGame.name_of(save))
	SaveGame.restore(save, null, null, Game.dialogue, Game.pockets, Game.home_exploration,
			Game.crafts)
	return beats_from_the_first_film()


static func _is_saved_ashore() -> bool:
	return not NightCheckpoint.is_latest() and SaveGame.where_of(SaveGame.read()) == SaveGame.COVE


## The opening's beats for a voyage already named: the title is passed over in
## the dark, and the film opens as it does after the questions.
static func beats_from_the_first_film() -> Array[FlowBeat]:
	var from_film: Array[FlowBeat] = default_beats()
	var home: FlowBeat = from_film[0]
	var open: Callable = home.prepare
	home.prepare = func(root: Node) -> void:
		open.call(root)
		(root as HomeWaters).title.exit_fade_seconds = 0.0
	home.start = func(root: Node) -> void:
		(root as HomeWaters).title.skip()
	return from_film


## Hold references until the flow has taken ownership of the cached scenes. With
## [param first_opens] the first is what opens, so its art is started on while
## the others are still being read.
func _load_scenes(paths: Array[String], first_opens: bool = false) -> Array[PackedScene]:
	var scenes: Array[PackedScene] = []
	if not Seeding.is_on():
		for path: String in paths:
			# With helpers: a big scene is read in half the time.
			if ResourceLoader.load_threaded_request(path, "PackedScene", true) == OK:
				_pending.append(path)
	for path: String in paths:
		var packed: PackedScene = await _request(path, scenes.size(), paths.size())
		if packed == null:
			if _panel != null:
				_panel.failed = true
			if _cover != null:
				_cover.failed = true
				# It asks to try again by itself, and stays up for that.
				_cover = null
			return []
		scenes.append(packed)
		if first_opens and scenes.size() == 1:
			_start_art(packed)
	if _panel != null:
		_panel.progress = SCENES_READ
	await get_tree().process_frame
	return scenes


# Reads the art [param scene] will ask for on other threads, while the loading
# screen moves. Its nodes would otherwise read it one file at a time as they come
# in, with the game stopped.
func _read_art(scene: PackedScene) -> void:
	if _art == null:
		_start_art(scene)
	await _wait_for_art()


func _read_files(files: PackedStringArray) -> void:
	if Seeding.is_on() or ThirdPartyModel.reads_at_once:
		return
	_art = SceneArt.new()
	_art.start(files)
	await _wait_for_art()


func _wait_for_art() -> void:
	if _art == null:
		return
	while not _art.is_done():
		var share: float = lerpf(SCENES_READ, LOADED, _art.progress())
		if _cover != null:
			_cover.progress = maxf(_cover.progress, share)
		if _panel != null:
			_panel.progress = maxf(_panel.progress, share)
		await get_tree().process_frame


func _start_art(scene: PackedScene) -> void:
	# Read on the spot, so a run lasts the same number of frames every time.
	if Seeding.is_on() or ThirdPartyModel.reads_at_once:
		return
	_art = SceneArt.new()
	_art.start(SceneArt.named_in(scene))


# The journal's paintings, read behind the first scene and kept, so the journal
# doesn't stop the game the first time it's opened.
func _read_journal() -> void:
	if _journal != null or Seeding.is_on() or ThirdPartyModel.reads_at_once:
		return
	_journal = SceneArt.new()
	_journal.start(Notes.pictures())
	while is_inside_tree() and not _journal.is_done():
		await get_tree().process_frame


func _request(path: String, index: int, count: int) -> PackedScene:
	# A worker thread finishes when the disk lets it, so the loading screen
	# would last a different number of frames each run (#599).
	if Seeding.is_on():
		await get_tree().process_frame
		return load(path) as PackedScene
	if not _pending.has(path):
		return null
	var fraction: Array[float] = []
	while true:
		await get_tree().process_frame
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
				path, fraction)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_pending.erase(path)
			return ResourceLoader.load_threaded_get(path) as PackedScene
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending.erase(path)
			return null
		if _cover != null and not fraction.is_empty():
			_cover.progress = maxf(_cover.progress, SCENES_READ * (index + fraction[0]) / count)
		if _panel != null and not fraction.is_empty():
			_panel.progress = maxf(_panel.progress,
					SCENES_READ * (index + fraction[0]) / count)
	return null


func _play(beat: FlowBeat) -> void:
	if beat.loads_itself and _panel != null:
		# All its files are read, and its own loading bar goes on from here.
		_panel.progress = LOADED
	var first: bool = _scene == null
	var sea: SeaAcross = null
	if beat.sea_across and not first and fade != null:
		sea = SeaAcross.new()
		add_child(sea)
		sea.come_in(fade.fade_seconds)
	if not first and fade != null and not fade.is_covering():
		# Under white or black, whichever the beat that's ending leaves by.
		if _leaving_white:
			await fade.fade_to_white()
		else:
			await fade.fade_out()
	# The fade runs on through a pause. The swap mustn't: it would take the
	# pause screen, which is in the outgoing scene, with it.
	while is_inside_tree() and get_tree().paused:
		await get_tree().process_frame
	if _ahead != null:
		while is_inside_tree() and not _ahead.is_done():
			await get_tree().process_frame
	var next: Node = _made if _made != null else beat.scene.instantiate()
	_made = null
	if beat.prepare.is_valid():
		beat.prepare.call(next)
	if next is StormBreak and _scene is HomeWaters:
		var crossing: HomeWaters = _scene as HomeWaters
		(next as StormBreak).approach_from = crossing.guide_position()
		(next as StormBreak).take_over(crossing.get_node(^"Island"))
	var hair: Array[Resource] = CharacterModel.hair_about()
	_remove_scene()
	if not first:
		# Under the cover. The next scene may read a save as it comes in, and the
		# old one's people would answer to that when they're nowhere.
		await get_tree().process_frame
	_beat_done = false
	_scene = next
	if beat.loads_itself and _cover == null:
		_hand_over(beat, next)
		return
	if _cover != null:
		_cover.watch(next)
	if overture != null:
		_behind = _build_behind_the_overture(next)
	elif _panel != null:
		_panel.watch(next, LOADED)
	add_child(next)
	hair.clear()
	if _cover != null:
		_cover.settle()
	if _panel != null:
		_panel.settle()
	if _behind != null:
		_hide_the_pointer()
	current = beat.id
	played.append(beat.id)
	var waiting: bool = beat.waits and beat.done_signal != &""
	if waiting:
		next.get_node(beat.done_on).connect(beat.done_signal, _on_beat_done, CONNECT_ONE_SHOT)
	# Let the new scene's own start-up finish under the cover before it's
	# seen, so the fade runs smoothly (#675).
	await FrameSettle.wait(get_tree())
	if _behind != null:
		# Not before: some of the island's set-up, like the film's grass, is put off until
		# it's in the tree, and the pictures must move through that too.
		_behind.built()
	if overture != null:
		_times.append(Time.get_ticks_msec())
		if overture.is_held:
			# The loading painting is up, so the island's slow first frames go under it too.
			get_tree().root.disable_3d = false
			await FrameSettle.wait(get_tree())
			if not is_inside_tree():
				return
		overture.go_on()
		if not overture.is_over:
			# The pictures cover all of it, so there's no more loading to show.
			_loading.hide()
			await overture.finished
			if not is_inside_tree():
				return
		# Its first frames are as long as building it, so it's drawn for the first time
		# here: in the dark the legend ends in, or under the loading painting if the
		# legend was skipped before the island was ready.
		var slow: BuildWatch = _behind
		_behind.settle()
		_behind = null
		_bring_the_sea_back(next)
		var ended: int = Time.get_ticks_msec()
		await FrameSettle.wait(get_tree())
		_log_the_load(slow, Time.get_ticks_msec() - ended)
		overture.queue_free()
		overture = null
	# What the scene uses, it holds by now. The rest can go.
	_art = null
	_ahead = null
	_read_journal()
	_put_loading_away()
	if beat.start.is_valid():
		beat.start.call(next)
	beat_started.emit(beat.id)
	if _cover != null:
		# It clears to the place itself, so there's nothing for the fade to do.
		if fade != null:
			fade.uncover_now()
		_cover.lift()
		_cover = null
	elif fade != null:
		if sea != null:
			# Slower than the picture: the new place's own sea is up at once.
			sea.go_out(fade.fade_seconds * 2.0)
		await fade.fade_in(open_seconds if first else -1.0)
	if waiting:
		_read_ahead_of(beat, next)
	_leaving_white = beat.leave_white
	while waiting and not _beat_done:
		await _beat_over


# To a scene with a loading screen of its own, the same as this one's, so nothing is seen
# to change.
func _hand_over(beat: FlowBeat, next: Node) -> void:
	next.set(&"read_ahead", _art)
	_art = null
	add_child(next)
	current = beat.id
	played.append(beat.id)
	_put_loading_away()
	if fade != null:
		fade.uncover_now()
	beat_started.emit(beat.id)


# Reads the next beat's art while this one plays, so it opens without a wait. From home
# that's once you've rowed out: you may be hours ashore, and it's held in memory.
func _read_ahead_of(beat: FlowBeat, place: Node) -> void:
	if Seeding.is_on() or ThirdPartyModel.reads_at_once:
		return
	var after: int = beats.find(beat) + 1
	if after == 0 or after >= beats.size() or not beats[after].is_built():
		return
	var start: Callable = func() -> void:
		if _ahead == null:
			_ahead = SceneArt.new()
			_ahead.start(SceneArt.named_in(beats[after].scene))
	var waters: HomeWaters = place as HomeWaters
	if waters != null and waters.walk != null:
		waters.walk.rowed_out.connect(start, CONNECT_ONE_SHOT)
	else:
		start.call()


# For a player's log: what a slow machine is, and what held it up (#1053).
func _log_the_load(watch: BuildWatch, first_frames: int) -> void:
	if _times.size() < 3:
		return
	var parts: Array[String] = watch.slow_parts.keys()
	parts.sort_custom(func(a: String, b: String) -> bool:
		return watch.slow_parts[a] > watch.slow_parts[b])
	var slowest: PackedStringArray = []
	for part: String in parts.slice(0, 8):
		slowest.append("%s %.1f s" % [part, watch.slow_parts[part] / 1000.0])
	print("Opening load: read %.1f s, built %.1f s, first frames %.1f s, slowest frame %.1f s" % [
			(_times[1] - _times[0]) / 1000.0, (_times[2] - _times[1]) / 1000.0,
			first_frames / 1000.0, watch.slowest_frame / 1000.0])
	print("Opening load, pauses: ", "; ".join(overture.pauses))
	print("Opening load, slowest parts: ", "; ".join(slowest))
	var memory: int = OS.get_memory_info()["physical"]
	print("Opening load, on: %s (%d threads), %s, %d MB of memory" % [OS.get_processor_name(),
			OS.get_processor_count(), RenderingServer.get_video_adapter_name(),
			memory / 1048576])


# Moves the overture on, from inside the build, and the loading screen under it that
# shows if it's skipped.
func _build_behind_the_overture(place: Node) -> BuildWatch:
	var bed: SoundBed = place.get_node_or_null(^"SoundBed") as SoundBed
	if bed != null and not overture.is_over:
		# The legend has sounds of its own, and brings the sea back as it ends.
		bed.hush = 1.0
	# Its own title is passed over once the legend ends. Until then a key pressed at the
	# pictures isn't an answer to it.
	var title: HomeTitle = (place as HomeWaters).title
	title.ready.connect(title.set_process_unhandled_input.bind(false), CONNECT_ONE_SHOT)
	var watch: BuildWatch = BuildWatch.new(get_tree().root, func(share: float, delta: float) -> void:
		overture.advance(delta)
		_hide_the_pointer()
		if _panel != null:
			_panel.progress = lerpf(LOADED, 1.0, share))
	watch.watch(place)
	return watch


# The walk brings the pointer out as it comes in, for the title's menu it usually follows.
func _hide_the_pointer() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# The legend does this as it ends, but one skipped before the island's sounds were in the
# tree had nothing to bring back.
func _bring_the_sea_back(place: Node) -> void:
	var bed: SoundBed = place.get_node_or_null(^"SoundBed") as SoundBed
	if bed != null and bed.hush > 0.0:
		bed.create_tween().tween_property(bed, ^"hush", 0.0, SEA_RETURNS_SECONDS)


# The game's own title: its menu, and the close shot that leaves room for it.
func _dress_the_title(title: HomeTitle, boat: Node3D) -> void:
	title.voyage_menu = VoyageMenu.new()
	title.voyage_menu.has_save = Boot.has_saved_voyage()
	title.voyage_menu.continue_requested.connect(_continue_voyage)
	# Only a new game the player asked for takes a slot: the title can also be
	# passed over (see [method HomeTitle.skip]).
	title.voyage_menu.new_game_requested.connect(func() -> void: _new_game_asked = true)
	title.pulling_back.connect(_on_title_over, CONNECT_ONE_SHOT)
	title.look_offset.x = 0.57
	title.shot_offset = Vector3(-0.42, -0.28, -1.04)
	title.hide_3d_while_held.append(boat.get_node(^"OarStarboard") as Node3D)
	title.hide_3d_while_held.append(boat.get_node(^"OarPort") as Node3D)
	title.lettering_fade = 1.2


# The new character has been named: only now is the slot theirs.
func _on_title_over() -> void:
	if _new_game_asked:
		VoyageSlots.begin(_title_world.title.voyage_menu.chosen_slot,
				SaveGame.HOME if legacy_opening else SaveGame.FIRST_VOYAGE)
	_on_beat_done()


func _continue_voyage() -> void:
	var menu: VoyageMenu = _title_world.title.voyage_menu
	HomeKeeper.rested = false
	VoyageSlots.resume(menu.chosen_slot, menu.chosen_file)
	_continuing = true
	_on_beat_done()


func _on_beat_done() -> void:
	_beat_done = true
	_beat_over.emit()


func _remove_scene() -> void:
	if _scene == null:
		return
	_swapping = true
	_scene.get_parent().remove_child(_scene)
	_scene.queue_free()
	if get_tree().current_scene == null and get_parent() == get_tree().root:
		get_tree().current_scene = self
	_scene = null


func _finish() -> void:
	is_finished = true
	# The game goes on in the last beat's scene, where it is. It isn't moved
	# out: leaving the tree runs every node's _exit_tree (the dialogue facts,
	# the painted look's filter) and entering again doesn't rerun _ready.
	finished.emit()
