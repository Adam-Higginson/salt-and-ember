extends Node
## The new prologue's companion and the two responses to the player's song.
## Restoring flags places the companion without replaying either discovery.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const Shopping = preload("res://scripts/intro/shopping.gd")
const LampErrand = preload("res://scripts/intro/lamp_errand.gd")
const Sighting = preload("res://scripts/reading/starback_sighting.gd")
const Recipes = preload("res://scripts/reading/recipe_notes.gd")
const BADGE: Texture2D = preload("res://assets/journal/new_entry.png")
const RECIPE_BADGE: Texture2D = preload("res://assets/journal/new_recipe.png")
# Under the hearts and the coins.
const BADGE_PLACE: Vector2 = Vector2(6, 39)
const BADGE_STEP: Vector2 = Vector2(27, 0)
const NOTE: PackedScene = preload("res://ui/watch_note.tscn")
## Only the main route belongs on screen. Optional finds stay in the book.
const ROUTE: Array[StringName] = [&"home_bedtime",
		&"home_family", &"home_voyage", &"home_wood", &"home_sail",
	&"home_errand", &"home_chain_round", &"home_landing", &"home_nets",
	&"home_music_box", &"home_song_of_chain", &"home_last_light"]
## Those near the bench, kept quiet after the film until you walk away from it.
const BENCH_QUIET: Array[StringName] = [&"Kit", &"Otis", &"Fisherman", &"Tess", &"Dot"]

var _guides: Array[Guide] = []
var _hushed: Dictionary[Crewmate, bool] = {}
var _filming: bool = false
var _note: PanelContainer
var _badge: UnreadBadge
var _recipe_badge: UnreadBadge
var _supper_list: SupperList
var _dirty: bool = true
var _remaining: float = 0.0
var _objective: String = ""

@onready var _fern: Crewmate = $"../Neighbours/Fern"
@onready var _may: Crewmate = $"../Neighbours/May"
@onready var _walk: HomeWalk = get_node_or_null("../../Walk") as HomeWalk
@onready var _fighter: Duellist = get_node_or_null(^"../../Player/Duellist") as Duellist
@onready var _box: MusicBox = $"../MusicBox"
@onready var _twin: Crewmate = $"../Twin"


# Borrow the actual neighbours for the walk, so each still exists only once.
class Guide:
	const STEP_SPEED: float = 4.4

	var person: Crewmate
	var centre: Vector3
	var across: Vector3
	var front: Vector3
	var line: String
	var called: bool = false
	var _limit: float
	var _block: StaticBody3D
	var _animator: CrewAnimator
	var _stepping: bool = false
	var _home: Transform3D
	var _talk: StringName
	var _directed: bool

	func _init(who: Crewmate, spot: Vector3, approach: Vector3,
			reach: float, words: String) -> void:
		person = who
		centre = spot
		front = (approach - spot).slide(Vector3.UP).normalized()
		across = front.cross(Vector3.UP)
		_limit = reach
		_animator = who.get_node(^"Animator") as CrewAnimator
		# Keep the line solid even if the player reverses faster than a step.
		# Top level lets it stay fixed while the neighbour moves across it.
		_block = StaticBody3D.new()
		_block.top_level = true
		# Stop feet without obscuring the guide's face or speech bubble.
		_block.collision_layer = IslandPiece.SOLID_LAYER
		_block.collision_mask = 0
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(2.0 * (reach + 1.55), 4.0, 0.48)
		shape.shape = box
		_block.add_child(shape)
		who.add_child(_block)
		_block.global_transform = Transform3D(Basis.looking_at(front), spot + Vector3.UP)
		line = words
		# They may be out on their round: they'd walk on out of the lane.
		var walker: PersonWalker = who.get_node_or_null(^"Walker") as PersonWalker
		if walker != null:
			walker.stop()
		_home = who.global_transform
		_talk = who.talk
		_directed = who.directed
		who.directed = true
		who.talk = &""
		who.global_position = spot
		who.face_towards(approach)
		who.reset_physics_interpolation()

	func intercept(player: Player3D, delta: float) -> void:
		var offset: Vector3 = player.global_position - centre
		# The bridge path runs beside the steps. Only guard the approach lane.
		var close: bool = offset.length() < 4.0 and offset.dot(front) > 0.0 \
				and absf(offset.dot(across)) < _limit + 0.85
		var target: float = clampf(offset.dot(across), -_limit, _limit) if close else 0.0
		var current: float = (person.global_position - centre).dot(across)
		var moving: bool = absf(target - current) > 0.04
		if moving:
			var step: float = move_toward(current, target, STEP_SPEED * delta)
			# GroundWalker settles the feet against each tread.
			person.global_position += across * (step - current)
		if moving != _stepping:
			_stepping = moving
			_animator.hear_walking(moving)
		person.face_towards(player.global_position if close else centre + front * 3.0)
		if not close:
			return
		if called or not person.is_present() or person.head.muted:
			return
		if offset.length() > 3.0:
			return
		called = true
		person.head.say_now(line)

	func release() -> void:
		_block.queue_free()
		if _stepping:
			_animator.hear_walking(false)
		if called:
			person.head.hush()
		person.global_transform = _home
		person.directed = _directed
		person.talk = _talk
		person.rest()
		person.reset_physics_interpolation()


func _ready() -> void:
	if _walk == null or _walk.player == null:
		return
	if _walk.hud is Hud3D:
		_note = NOTE.instantiate() as PanelContainer
		_walk.hud.add_child(_note)
		_badge = UnreadBadge.make("JournalUnread", BADGE)
		_badge.position = BADGE_PLACE
		_walk.hud.add_child(_badge)
		_recipe_badge = UnreadBadge.make("RecipeUnread", RECIPE_BADGE)
		_walk.hud.add_child(_recipe_badge)
		_supper_list = SupperList.new()
		_walk.hud.add_child(_supper_list)
		var hud: Hud3D = _walk.hud as Hud3D
		# The HUD makes its toolbar, which takes the pictures, as it starts.
		if hud.is_node_ready():
			_supper_list.setup(hud.icons())
		else:
			hud.ready.connect(func() -> void: _supper_list.setup(hud.icons()), CONNECT_ONE_SHOT)
		_supper_list.refresh(Game.dialogue, true)
	var whale: Node3D = get_node_or_null("../../Starback") as Node3D
	if whale != null:
		var observer: Sighting = Sighting.new()
		add_child(observer)
		observer.watch(whale, _walk)
	Notes.restore(Game.dialogue, Game.quests)
	_walk.came_ashore.connect(_restore)
	if _walk.conversation != null:
		_walk.conversation.started.connect(_start_film)
		_walk.conversation.ended.connect(_end_film)
	_box.home_tune_played.connect(_sing_along)
	Game.dialogue.restored.connect(_restore)
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func _start_film(tree_id: StringName) -> void:
	if tree_id != HomeWalk.OPENING_FILM:
		return
	_filming = true
	Chatter.hush_all(get_tree())
	# Everyone stays where they are through the film, so nobody appears when it
	# hands over. They only keep quiet, so no bark talks over the twins.
	for node: Node in get_parent().find_children("*", "Crewmate", true, false):
		var neighbour: Crewmate = node as Crewmate
		if neighbour == _twin or _hushed.has(neighbour):
			continue
		_hushed[neighbour] = neighbour.head.muted
		neighbour.head.muted = true


func _end_film(tree_id: StringName) -> void:
	if tree_id != HomeWalk.OPENING_FILM:
		return
	_filming = false
	_unhush_neighbours(_walk.first_watch and _walk.film_start != null)


func _unhush_neighbours(keep_bench_quiet: bool) -> void:
	for neighbour: Crewmate in _hushed.keys():
		if keep_bench_quiet and neighbour.name in BENCH_QUIET:
			continue
		neighbour.head.muted = _hushed[neighbour]
		_hushed.erase(neighbour)


func _guide_walk() -> void:
	var following: bool = not _filming and _walk.phase == HomeWalk.Phase.ASHORE \
			and Game.dialogue.is_set(&"home_first_watch") \
			and Game.quests.is_active(&"home_errand") \
			and not Game.dialogue.is_set(&"home_island_map") \
			and not Game.dialogue.is_set(&"home_asked")
	if not following:
		for guide: Guide in _guides:
			guide.release()
		_guides.clear()
		return
	if _guides.is_empty():
		# Stand beyond the turn so the direct path stays outside earshot.
		_guides.append(Guide.new(_fern,
				Vector3(28.88, 10.25, 33.46), Vector3(28.4, 9.84, 31.4), 1.35,
				"Going the long way round, are you? Nell's waiting for you."))
		_guides.append(Guide.new(_may,
				Vector3(9.76, 16.3, 33.59), Vector3(13.3, 14.37, 31.7), 0.72,
				"Unless you're taking your supper up the mountain, I'd follow Clem!"))


func _physics_process(delta: float) -> void:
	if _guides.is_empty() or not _walk.player.controls_enabled:
		return
	for guide: Guide in _guides:
		guide.intercept(_walk.player, delta)


func _process(delta: float) -> void:
	if _walk == null or _walk.player == null:
		return
	_guide_walk()
	# Keep the jetty quiet until the player clears the bend, even on a skip.
	if not _filming and not _hushed.is_empty() and (
			_walk.player.global_position.distance_to(_walk.film_start.global_position) > 15.0
			or Game.dialogue.is_set(&"find_hideout_spyglass")):
		_unhush_neighbours(false)
	if _note == null:
		return
	if _dirty:
		_dirty = false
		var quest: Quest = next_quest(Game.quests)
		var words: String = ""
		if quest != null:
			words = Game.quests.current_stage(quest.id).objective
			if quest.id == &"home_family" and Game.quests.current_stage(quest.id).id == &"gather":
				words = Shopping.objective(Game.dialogue)
				if not Shopping.has_thyme(Game.dialogue) \
						and not Game.dialogue.is_set(&"home_bees_told"):
					# An older voyage, from when the thyme was in Bea's garden.
					words = "Ask Nell where to find the thyme for Gran's stew."
			elif quest.id == &"home_family" and Game.dialogue.is_set(&"home_thyme_found") \
					and not Game.dialogue.is_set(&"home_thyme_shown") \
					and not Game.dialogue.is_set(&"home_supper_cut"):
				words = "Show Nell the thyme you found."
			if quest.id == &"home_wood" and Game.quests.current_stage(quest.id).id == &"lamp":
				words = LampErrand.OBJECTIVE
			# In the wood the trip to the hideout takes the note.
			if quest.id == &"home_sail" and Game.dialogue.is_set(&"home_wood_entered"):
				if not Game.dialogue.is_set(&"home_briar_cleared"):
					words = "Follow Clem towards the shrine."
				elif not Game.dialogue.is_set(&"find_twins_flag"):
					words = "Take the side path to the hideout and fetch your flag."
				else:
					words = "Hear what the Returners have to say."
		if words != _objective:
			_objective = words
			(_note.get_node(^"Lines/Next") as Label).text = words
			_note.size.y = 0.0
			_remaining = 6.0 if not words.is_empty() else 0.0
	var exploring: bool = _walk.phase == HomeWalk.Phase.ASHORE and not _walk.is_holding() \
			and _walk.player.controls_enabled and (_walk.hud as Hud3D).wants_play_parts()
	var can_read: bool = exploring and _has_journal()
	_badge.visible = can_read and Notes.has_unread_story(Game.dialogue)
	_recipe_badge.visible = can_read and Recipes.has_unread(Game.dialogue)
	# The pot stands beside the book, or in its place when it's alone.
	_recipe_badge.position = BADGE_PLACE + (BADGE_STEP if _badge.visible else Vector2.ZERO)
	_supper_list.step(Game.dialogue, exploring, delta)
	_note.visible = Game.dialogue.is_set(&"home_first_watch") and exploring \
			and _remaining > 0.0 and (_fighter == null or _fighter.woodland_opponent == null)
	if _note.visible:
		_note.modulate.a = smoothstep(0.0, 0.8, _remaining)
		_remaining = maxf(0.0, _remaining - delta)


## The stew waits for the summit. Don't tell the player to wait for a bell
## that can't ring until they've visited the chain.
static func next_quest(book: QuestBook) -> Quest:
	if book.is_done(&"home_bedtime"):
		return null
	for id: StringName in ROUTE:
		if id == &"home_errand" and book.is_started(&"home_family"):
			continue
		var stage: QuestStage = book.current_stage(id)
		if stage == null:
			continue
		if id == &"home_errand" and stage.id == &"sundown" and book.is_active(&"home_chain_round"):
			return book.find(&"home_chain_round")
		return book.find(id)
	return null


## Rebuild from the same stage as the note. Only show other work the
## player has discovered. The ship has its own book and recipes later.
static func island_journal(book: QuestBook, state: DialogueState) -> Book:
	var pages: Book = Book.new()
	pages.title = "Journal"
	var lead: Quest = next_quest(book)
	Notes.restore(state, book)
	if state.is_set(&"home_journal"):
		Notes.append_to(pages, state, book)
		return pages
	var quests: Array[Quest] = book.all().duplicate()
	if lead != null:
		quests.erase(lead)
		quests.push_front(lead)
	for quest: Quest in quests:
		if not String(quest.id).begins_with("home_") or not book.is_started(quest.id):
			continue
		if quest.id == &"home_voyage":
			continue
		# The supper quest starts in the film to initialise the island.
		# Don't reveal it before Nell sends us home or the twin asks.
		if quest.id == &"home_errand" and not book.is_stage_done(quest.id, &"asked") \
				and (book.is_started(&"home_family") or book.is_active(&"home_voyage")):
			continue
		var stage: QuestStage = book.current_stage(quest.id)
		if quest.id == &"home_errand" and stage != null and stage.id == &"sundown" \
				and book.is_active(&"home_chain_round"):
			continue
		var entry: String = quest.journal if stage == null else stage.journal
		_write(pages, quest.title, entry)
	Notes.append_to(pages, state, book)
	return pages


static func _write(pages: Book, heading: String, words: String) -> void:
	if words.is_empty():
		return
	var page: BookPage = BookPage.make(heading, words.split("\n"))
	page.handwritten = true
	pages.pages.append(page)


func _unhandled_input(event: InputEvent) -> void:
	if _walk == null or _walk.player == null or _walk.phase != HomeWalk.Phase.ASHORE \
			or _walk.is_holding() or not _walk.player.controls_enabled or get_tree().paused:
		return
	if event.is_action_pressed(&"local_map"):
		if not Game.dialogue.is_set(&"home_island_map"):
			return
		var paused: PauseScreen = PauseScreen.find(_walk.player)
		if paused == null or not paused.can_open():
			return
		var chart: HomeChart = HomeChart.new(_walk, Game.home_exploration)
		var sheet: LocalMap = LocalMap.new(chart, event is InputEventJoypadButton,
				_has_journal())
		sheet.journal_requested.connect(_read_journal)
		add_child(sheet)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"journal") and _read_journal():
		get_viewport().set_input_as_handled()
	# Only the key: the pad's button for it plays the flute out here.
	# Nor in the wood's fight, where a hurried R is a try at a parry.
	elif event is InputEventKey and event.is_action_pressed(&"journal_recipes") \
			and (_fighter == null or _fighter.woodland_opponent == null) \
			and _read_journal(true):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pocket_flute") and _walk.player.can_dodge() \
			and _box.open_free_play():
		get_viewport().set_input_as_handled()


# Earlier saves that already reached the ridge or supper keep their journal.
# A save made on the older Three sails (#761) keeps its journal too.
static func _has_journal() -> bool:
	return Game.quests.is_started(&"home_errand") and (Game.dialogue.is_set(&"home_journal") \
			or Game.quests.is_started(&"home_sail") \
			or Game.dialogue.is_set(&"home_asked") \
			or not Game.dialogue.is_set(&"home_first_watch"))


# At the recipes, an unread story page stays unread: you haven't seen it.
func _read_journal(at_recipes: bool = false) -> bool:
	var view: BookView = BookView.find(_walk.player)
	if view == null or not _has_journal() or view.is_open():
		return false
	if not view.open(island_journal(Game.quests, Game.dialogue), _walk.player):
		return false
	if at_recipes:
		view.show_recipes()
	var mark: Callable = _mark_read.bind(view)
	view.page_turned.connect(mark)
	view.closed.connect(func(_book: Book) -> void:
		view.page_turned.disconnect(mark), CONNECT_ONE_SHOT)
	_mark_read(view)
	return true


func _mark_read(view: BookView) -> void:
	var page: BookPage = view.reading.left_page()
	if page != null and page.unread_flag != &"":
		Game.dialogue.clear(page.unread_flag)


func _restore() -> void:
	Notes.restore(Game.dialogue, Game.quests)
	_objective = ""
	_remaining = 0.0
	_dirty = true
	if _supper_list != null:
		_supper_list.refresh(Game.dialogue, true)
	if _walk.phase != HomeWalk.Phase.ASHORE or not Game.dialogue.is_set(&"home_first_watch"):
		return
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	spirit.visible = Game.dialogue.is_set(&"home_lantern_awake")
	if spirit.visible:
		spirit.snap_to_player()


func _on_flag_changed(flag: StringName, value: int) -> void:
	_dirty = true
	if _supper_list != null:
		_supper_list.refresh(Game.dialogue)
	if value != 0:
		Notes.changed(Game.dialogue, flag)
		if flag == &"home_journal":
			Game.pockets.keep(&"voyage_journal")
		if _recipe_badge != null and Recipes.is_unread_flag(flag):
			_recipe_badge.flash()
	if value == 0 or _walk.phase != HomeWalk.Phase.ASHORE or not _box.is_node_ready():
		return
	if flag == &"home_lantern_awake" and Game.dialogue.is_set(&"home_box_open") \
			and not Game.dialogue.is_set(&"home_twins_asleep"):
		_wake()
	elif flag == &"home_bell_song" and Game.dialogue.is_set(&"home_bell_song_started"):
		_reply()


func _sing_along() -> void:
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	if spirit.visible:
		spirit.excite()
		spirit.hum()


func _wake() -> void:
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	var lid: Marker3D = Marker3D.new()
	_twin.add_child(lid)
	lid.position = Vector3(0.0, 1.0, -0.45)
	spirit.hold_at(lid, true)
	spirit.visible = true
	spirit.excite()
	spirit.hum()
	# First he overshoots the lid. The player catches him in front of their chest.
	var player: Player3D = _walk.player
	var hands: Vector3 = LanternSpirit.follow_spot(player.global_position,
			player.facing, Vector3(0.13, 1.04, -0.52))
	var crest: Vector3 = lid.global_position.lerp(hands, 0.5) + Vector3.UP * 1.0
	var rise: Tween = create_tween()
	rise.tween_property(lid, ^"global_position", crest, 0.54).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
	rise.tween_property(lid, ^"global_position", hands, 0.43).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_IN)
	rise.tween_interval(0.65)
	rise.tween_callback(_finish_catch.bind(spirit, lid))
	if _walk.conversation != null:
		_walk.conversation.play(&"first_light", _walk.player)


func _finish_catch(spirit: LanternSpirit, lid: Marker3D) -> void:
	# An early skip may already have given him a new target.
	if spirit.held == lid:
		spirit.let_go()
	lid.queue_free()


func _reply() -> void:
	var echo: ChainHum = ChainHum.new()
	echo.pitch_hz = 110.0
	_walk.player.add_child(echo)
	echo.position = Vector3.DOWN
	var beat: Tween = create_tween()
	beat.tween_interval(0.65)
	beat.tween_callback(echo.start_humming)
	beat.tween_interval(1.6)
	beat.tween_callback(echo.stop_humming)
	beat.tween_callback(echo.queue_free)
	if _walk.conversation != null:
		_walk.conversation.play(&"under_the_bells", _walk.player)
