extends Node
## The new prologue's companion and the two responses to the player's song.
## Restoring flags places the companion without replaying either discovery.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const Sighting = preload("res://scripts/reading/starback_sighting.gd")
const BADGE: Texture2D = preload("res://assets/journal/new_entry.png")
const Favours = preload("res://scripts/intro/helping_hands.gd")
const NOTE: PackedScene = preload("res://ui/watch_note.tscn")
## Only the main route belongs on screen. Optional finds stay in the book.
const ROUTE: Array[StringName] = [&"home_family", &"home_voyage", &"home_wood", &"home_sail", &"home_company",
	&"home_errand", &"home_chain_round", &"home_landing", &"home_watch", &"home_nets",
	&"home_music_box", &"home_song_of_chain", &"home_last_light"]
const WHERE: Dictionary[StringName, String] = {
	&"home_help_kit": "Kit's by the jetty lamp.",
	&"home_help_tess": "Tess is by the shop's striped awning.",
	&"home_help_fern": "Fern's by the scarecrow.",
	&"home_help_may": "May's outside Ada's cottage.",
	&"home_help_mara": "Mara's at the ridge cottage.",
}
## Those near the bench, kept quiet after the film until you walk away from it.
const BENCH_QUIET: Array[StringName] = [&"Kit", &"Otis", &"Fisherman", &"Tess", &"Dot"]
const FIRST_VISIT: Dictionary[StringName, String] = {
	&"home_help_kit": "We left a gap for Tom's coat. The wind lifted both sleeves.",
	&"home_help_tess": "Tess signed for the bread. I could still see her name in the flour.",
	&"home_help_fern": "I helped Fern with the garland. My hands still smell of thyme.",
	&"home_help_may": "May and I carried the table out. Now Ada can see the ships.",
	&"home_help_mara": "We latched the shutter. I felt a fourth knock through the wood.",
}

var _guides: Array[Guide] = []
var _hushed: Dictionary[Crewmate, bool] = {}
var _filming: bool = false
var _note: PanelContainer
var _badge: TextureRect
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
		_badge = TextureRect.new()
		_badge.name = "JournalUnread"
		_badge.texture = BADGE
		_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_badge.position = Vector2(6, 21)
		_badge.size = Vector2(24, 24)
		_badge.hide()
		_walk.hud.add_child(_badge)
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
			# The woodland detour takes priority over reporting the flag.
			if quest.id == &"home_sail" and Game.dialogue.is_set(&"home_wood_entered"):
				if not Game.dialogue.is_set(&"home_briar_cleared"):
					words = "Follow Clem towards the shrine."
				elif not Game.dialogue.is_set(&"find_twins_flag"):
					words = "Take the side path to the hideout and fetch your flag."
				else:
					words = "Take your flag back to Nell at the jetty."
			if quest.id == &"home_family" and Game.quests.current_stage(quest.id).id == &"gather":
				if Game.dialogue.is_set(&"home_supper_thyme"):
					words = "Buy a herring at Tom's counter on the promenade."
				elif Game.dialogue.is_set(&"shop.fishmonger.herring"):
					words = "Pick a sprig of thyme in Bea's garden."
			if quest.id == &"home_voyage" and Game.quests.current_stage(quest.id).id == &"clean":
				if Game.dialogue.is_set(&"home_clean_kitchen"):
					words = "Scrub the muddy boards by the front door."
				elif Game.dialogue.is_set(&"home_clean_door"):
					words = "Wash the kitchen window."
			if quest.id == &"home_company":
				var job: int = Game.dialogue.value(&"home_hands")
				if job > 0 and job < Favours.HINTS.size():
					words = Favours.HINTS[job]
		if words != _objective:
			_objective = words
			(_note.get_node(^"Lines/Next") as Label).text = words
			_note.size.y = 0.0
			_remaining = 6.0 if not words.is_empty() else 0.0
	var exploring: bool = _walk.phase == HomeWalk.Phase.ASHORE and not _walk.is_holding() \
			and _walk.player.controls_enabled and (_walk.hud as Hud3D).wants_play_parts()
	_badge.visible = exploring and _has_journal() and Notes.has_unread(Game.dialogue)
	_note.visible = Game.dialogue.is_set(&"home_first_watch") and exploring \
			and _remaining > 0.0 and (_fighter == null or _fighter.woodland_opponent == null)
	if _note.visible:
		_note.modulate.a = smoothstep(0.0, 0.8, _remaining)
		_remaining = maxf(0.0, _remaining - delta)


## The stew waits for the summit. Don't tell the player to wait for a bell
## that can't ring until they've visited the chain.
static func next_quest(book: QuestBook) -> Quest:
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
	if state.is_set(&"home_journal") or book.is_active(&"home_sail"):
		Notes.append_to(pages, state, book)
		return pages
	var quests: Array[Quest] = book.all().duplicate()
	if lead != null:
		quests.erase(lead)
		quests.push_front(lead)
	for quest: Quest in quests:
		if not String(quest.id).begins_with("home_") or not book.is_started(quest.id):
			continue
		if quest.id == &"home_voyage" or quest.id == &"home_sail":
			continue
		# The supper quest starts in the film to initialise the island.
		# Don't reveal it before Nell sends us home or the twin asks.
		if quest.id == &"home_errand" and not book.is_stage_done(quest.id, &"asked") \
				and (book.is_started(&"home_family") or book.is_active(&"home_voyage") or book.is_active(&"home_sail") \
						or book.is_active(&"home_company")):
			continue
		var stage: QuestStage = book.current_stage(quest.id)
		if quest.id == &"home_errand" and stage != null and stage.id == &"sundown" \
				and book.is_active(&"home_chain_round"):
			continue
		if quest.id == &"home_company" and stage != null:
			_write_visits(pages, quest, stage, state)
		else:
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


static func _write_visits(pages: Book, quest: Quest, stage: QuestStage,
		state: DialogueState) -> void:
	var places: PackedStringArray = []
	var entry: String = stage.journal
	for flag: StringName in WHERE:
		if not state.is_set(flag):
			places.append(WHERE[flag])
		elif stage.id == &"second":
			entry = FIRST_VISIT[flag] + "\n" + entry
	var job: int = state.value(&"home_hands")
	if job > 0 and job < Favours.NOTES.size():
		entry = Favours.NOTES[job] + "\n" + stage.journal
	if places.is_empty():
		entry = "That's everyone. I'll tell Nell at the jetty we're ready for supper."
	_write(pages, quest.title, entry)
	if state.is_set(&"home_notice") and not places.is_empty():
		var heading: String = "Who else?" if stage.id == &"report" else "Where is everyone?"
		_write(pages, heading, " ".join(places))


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
	elif event.is_action_pressed(&"pocket_flute") and _walk.player.can_dodge() \
			and _box.open_free_play():
		get_viewport().set_input_as_handled()


# Earlier saves that already reached the ridge or supper keep their journal.
func _has_journal() -> bool:
	return Game.quests.is_started(&"home_errand") and (Game.dialogue.is_set(&"home_journal") \
			or Game.quests.is_started(&"home_sail") or Game.dialogue.is_set(&"home_asked") \
			or not Game.dialogue.is_set(&"home_first_watch"))


func _read_journal() -> bool:
	var view: BookView = BookView.find(_walk.player)
	if view == null or not _has_journal() or view.is_open():
		return false
	if not view.open(island_journal(Game.quests, Game.dialogue), _walk.player):
		return false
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
	if _walk.phase != HomeWalk.Phase.ASHORE or not Game.dialogue.is_set(&"home_first_watch"):
		return
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	spirit.visible = Game.dialogue.is_set(&"home_lantern_awake")
	if spirit.visible:
		spirit.snap_to_player()


func _on_flag_changed(flag: StringName, value: int) -> void:
	_dirty = true
	if value != 0:
		Notes.changed(Game.dialogue, flag)
	if value == 0 or _walk.phase != HomeWalk.Phase.ASHORE or not _box.is_node_ready():
		return
	if flag == &"home_lantern_awake" and Game.dialogue.is_set(&"home_box_open"):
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
