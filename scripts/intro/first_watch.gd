extends Node
## The new prologue's companion and the two responses to the player's song.
## Restoring flags places the companion without replaying either discovery.

const NOTE: PackedScene = preload("res://ui/watch_note.tscn")
## Only the main route belongs on screen. Optional finds stay in the book.
const ROUTE: Array[StringName] = [&"home_sail", &"home_company", &"home_errand",
	&"home_chain_round", &"home_landing", &"home_watch", &"home_nets",
	&"home_music_box", &"home_song_of_chain", &"home_last_light"]
const HOUSEHOLDS: Dictionary[StringName, String] = {
	&"home_help_kit": "Kit by the jetty lantern",
	&"home_help_tess": "Tess by the bread sign",
	&"home_help_fern": "Fern by the scarecrow",
	&"home_help_may": "May by the porch steps",
	&"home_help_mara": "Mara by the red shutters",
}

var _note: PanelContainer
var _dirty: bool = true
var _has_entry: bool = false

@onready var _walk: HomeWalk = get_node_or_null("../../Walk") as HomeWalk
@onready var _box: MusicBox = $"../MusicBox"
@onready var _twin: Crewmate = $"../Twin"


func _ready() -> void:
	if _walk == null or _walk.player == null:
		return
	if _walk.hud is Hud3D:
		_note = NOTE.instantiate() as PanelContainer
		_walk.hud.add_child(_note)
	_walk.came_ashore.connect(_restore)
	_box.home_tune_played.connect(_sing_along)
	Game.dialogue.restored.connect(_restore)
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func _process(_delta: float) -> void:
	if _note == null:
		return
	if _dirty:
		_dirty = false
		var quest: Quest = next_quest(Game.quests)
		var heading: Label = _note.get_node(^"Lines/Title") as Label
		var body: Label = _note.get_node(^"Lines/Next") as Label
		heading.text = quest.title if quest != null else ""
		body.text = Game.quests.current_stage(quest.id).journal if quest != null else ""
		_note.size.y = 0.0
		_has_entry = not body.text.is_empty()
	_note.visible = Game.dialogue.is_set(&"home_first_watch") and _walk.phase == HomeWalk.Phase.ASHORE \
			and not _walk.is_holding() and _walk.player.controls_enabled \
			and (_walk.hud as Hud3D).wants_play_parts() and _has_entry


## The stew waits for the summit. Don't tell the player to wait for a bell
## that can't ring until they've visited the chain.
static func next_quest(book: QuestBook) -> Quest:
	for id: StringName in ROUTE:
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
	var quests: Array[Quest] = book.all().duplicate()
	if lead != null:
		quests.erase(lead)
		quests.push_front(lead)
	for quest: Quest in quests:
		if not String(quest.id).begins_with("home_") or not book.is_started(quest.id):
			continue
		# The supper quest starts in the film to initialise the island.
		# Don't reveal it before Nell sends us home or the twin asks.
		if quest.id == &"home_errand" and not book.is_stage_done(quest.id, &"asked") \
				and (book.is_active(&"home_sail") or book.is_active(&"home_company")):
			continue
		var stage: QuestStage = book.current_stage(quest.id)
		var lines: PackedStringArray = []
		if stage == null:
			lines.append("Complete")
		elif quest.id == &"home_errand" and stage.id == &"sundown" \
				and book.is_active(&"home_chain_round"):
			continue
		elif not stage.journal.is_empty():
			lines.append(stage.journal)
		if not quest.journal.is_empty() and not lines.has(quest.journal):
			lines.append(quest.journal)
		if not lines.is_empty():
			pages.pages.append(BookPage.make(quest.title, lines))
		if quest.id == &"home_company" and stage != null and state.is_set(&"home_notice"):
			var visits: PackedStringArray = []
			for flag: StringName in HOUSEHOLDS:
				if not state.is_set(flag):
					visits.append(HOUSEHOLDS[flag])
			if not visits.is_empty():
				var title: String = "If I want to stay" if stage.id == &"report" else "Nell's list"
				pages.pages.append(BookPage.make(title, visits))
	return pages


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"journal") and _walk != null and _walk.player != null \
			and _walk.phase == HomeWalk.Phase.ASHORE and not _walk.is_holding() \
			and _walk.player.controls_enabled and Game.quests.is_started(&"home_errand"):
		var view: BookView = BookView.find(_walk.player)
		if view != null and view.open(island_journal(Game.quests, Game.dialogue), _walk.player):
			get_viewport().set_input_as_handled()
		return
	var keyboard: bool = event is InputEventKey and (event as InputEventKey).keycode == KEY_M
	var stick: bool = event is InputEventJoypadButton and (
			event as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_STICK
	if not (keyboard or stick) or not event.is_pressed() or event.is_echo():
		return
	if _walk == null or _walk.phase != HomeWalk.Phase.ASHORE or _walk.player == null:
		return
	if _walk.player.can_dodge() and not _walk.is_holding() and _box.open_free_play():
		get_viewport().set_input_as_handled()


func _restore() -> void:
	_dirty = true
	if _walk.phase != HomeWalk.Phase.ASHORE or not Game.dialogue.is_set(&"home_first_watch"):
		return
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	spirit.visible = Game.dialogue.is_set(&"home_lantern_awake")
	if spirit.visible:
		spirit.snap_to_player()


func _on_flag_changed(flag: StringName, value: int) -> void:
	_dirty = true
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
