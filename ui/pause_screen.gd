class_name PauseScreen
extends CanvasLayer
## The paused screen: Inventory ([InventoryScreen]), Crafts
## ([PauseCraftsPage], #743), Settings ([PauseSystemPage]) and Voyage
## ([PauseVoyagePage], #878), turned with the bumpers. It owns the pause, the
## mouse, the paging, when it may open and the quick save and load keys.
##
## The inventory needs a player who is free to act. Crafts and Settings only
## show things, so they open anywhere, conversations and cutscenes included,
## and nobody is ever trapped.
## [member Player3D] is optional: a scene with no player (the Grave) still
## gets Settings.

signal opened
signal closed

enum Page { THINGS, CRAFTS, SHIP, VOYAGE }

## The brass plate under the inventory's purse, in the board's own pixels: the
## tabs are cut from it. Its ends, pins and all, are [constant PLATE_END] wide.
const NightCheckpoint = preload("res://scripts/night/night_checkpoint.gd")
const PLATE: Rect2 = Rect2(549.0, 641.0, 350.0, 46.0)
const PLATE_END: float = 40.0
## How dim a tab is that isn't the page on show, and one that's locked.
const UNLIT: Color = Color(0.5, 0.45, 0.42)
const LOCKED: Color = Color(0.3, 0.28, 0.28)

## The group the screen is in, so others can find it.
const GROUP: StringName = &"pause_screen"

## The page on show.
var page: Page = Page.THINGS
## Whether holding Skip does something here outside a conversation, as in a
## film with quiet stretches. Start is the same button on a controller, so a
## tap of it opens the screen on release. Say [method forget_tap] when it skips.
var skip_can_be_held: bool = false
## Changes the scene, given its path. Tests swap it for a recorder.
var changer: Callable = Callable()
## Leaves the game. Tests swap it for a recorder.
var quitter: Callable = Callable()

var _player: Player3D = null
var _satchel: AudioStreamPlayer
## Whether the inventory could be opened when the screen was.
var _things_allowed: bool = false
var _leaving_to_title: bool = false
## Start is down in a cutscene: it opens on release, unless it was held long
## enough to skip.
var _tap_waiting: bool = false
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _focus_before: Control = null
## The frame it opened on: the press that opened it mustn't close it.
var _opened_frame: int = -1
## What Yes does to the question being asked.
var _on_yes: Callable = Callable()
## Whether the question came from a quick key, so that No goes back to playing.
var _asked_in_play: bool = false
var _keeper: VoyageKeeper = null
var _voyage_page: PauseVoyagePage = null

@onready var _inventory: InventoryScreen = %InventoryScreen
@onready var _system: PauseSystemPage = %SystemPage
@onready var _crafts_page: PauseCraftsPage = %CraftsPage
@onready var _things_tab: Button = %ThingsTab
@onready var _crafts_tab: Button = %CraftsTab
@onready var _ship_tab: Button = %ShipTab
@onready var _voyage_tab: Button = %VoyageTab
@onready var _tabs: Control = %ThingsTab.get_parent()
@onready var _confirm: ConfirmPanel = %ConfirmPanel
## Catches the mouse behind the question, which only covers its own panel.
@onready var _shield: Control = %Shield


func _ready() -> void:
	_satchel = HearthUI.voice(self, preload("res://assets/audio/ui/satchel.wav"))
	add_to_group(GROUP)
	hide()
	# Drawn by their parent, so the plates lie under the words.
	_tabs.draw.connect(_draw_plates)
	for tab: Button in _tab_buttons():
		tab.item_rect_changed.connect(_tabs.queue_redraw)
	_things_tab.pressed.connect(show_page.bind(Page.THINGS))
	_crafts_tab.pressed.connect(show_page.bind(Page.CRAFTS))
	_ship_tab.pressed.connect(show_page.bind(Page.SHIP))
	_voyage_tab.pressed.connect(show_page.bind(Page.VOYAGE))
	_keeper = VoyageKeeper.new()
	_voyage_page = PauseVoyagePage.new()
	_voyage_page.theme = _system.theme
	add_child(_voyage_page)
	move_child(_voyage_page, _crafts_page.get_index() + 1)
	add_child(_keeper)
	_voyage_page.save_asked.connect(_ask_to_save)
	_voyage_page.quick_save_asked.connect(_save.bind(VoyageSlots.Kind.QUICK, 1))
	_voyage_page.load_asked.connect(_ask_to_load)
	use_crafts(Game.crafts)
	_system.title_requested.connect(_ask_to_leave.bind(true))
	_system.desktop_requested.connect(_ask_to_leave.bind(false))
	_confirm.confirmed.connect(func() -> void: _on_yes.call())
	_confirm.cancelled.connect(_on_stayed)


## Shows [param crafts] on the Crafts page: the game's own unless a test
## hands it others.
func use_crafts(crafts: Crafts) -> void:
	_crafts_page.setup(crafts)


## Reads [param player]'s things for page one, with pictures from
## [param icons].
func setup(player: Player3D, icons: ItemIcons) -> void:
	_player = player
	_inventory.setup(player, icons)


func _unhandled_input(event: InputEvent) -> void:
	if _confirm.is_open():
		return
	if _tap_waiting and event.is_action_released(&"inventory"):
		_tap_waiting = false
		get_viewport().set_input_as_handled()
		open(Page.THINGS if can_open() else Page.SHIP)
	elif event.is_action_pressed(&"quick_save"):
		get_viewport().set_input_as_handled()
		if visible or can_pause():
			_save(VoyageSlots.Kind.QUICK, 1)
	elif event.is_action_pressed(&"quick_load"):
		get_viewport().set_input_as_handled()
		_quick_load()
	elif visible:
		_input_while_open(event)
	else:
		_input_while_closed(event)


func _exit_tree() -> void:
	# Never leave the game paused behind a screen that's gone.
	if visible:
		get_tree().paused = false
		Audio.hold_music(false)


## The world's pause screen, looked for from [param from], or null if there's
## none.
static func find(from: Node) -> PauseScreen:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_tree().get_first_node_in_group(GROUP) as PauseScreen


## The press under way was a hold that skipped something, so letting go of it
## opens nothing.
func forget_tap() -> void:
	_tap_waiting = false


## Whether [param event] is a press the screen will act on, so that nothing
## else should (Esc also frees the mouse).
static func claims(from: Node, event: InputEvent) -> bool:
	var screen: PauseScreen = find(from)
	return screen != null and not screen.visible and screen._page_for(event) >= 0


## Whether the screen may open at all: not while it's open already, while the
## tree is paused (another panel is up, and closing this one would unpause
## under it), or while the title is asking something.
func can_pause() -> bool:
	if visible or get_tree().paused:
		return false
	for node: Node in get_tree().get_nodes_in_group(HomeTitle.GROUP):
		if (node as HomeTitle).is_asking():
			return false
	return true


## Whether the inventory may be opened: not in a conversation or cutscene, over
## a book, or while the player can't act (chopping, asleep, and so on). Also
## the test for whether any other panel may open now.
func can_open() -> bool:
	if _player == null or not can_pause() or not _player.controls_enabled:
		return false
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.is_active():
		return false
	var book: BookView = BookView.find(self)
	# Still on screen while it fades shut, and pausing then would leave it there.
	return book == null or not book.visible


## Shows [param wanted], pauses the game and frees the mouse, if that page may
## be opened now.
func open(wanted: Page = Page.THINGS) -> void:
	var things: bool = can_open()
	if not can_pause() or (wanted == Page.THINGS and not things):
		return
	_things_allowed = things
	_tap_waiting = false
	_opened_frame = Engine.get_process_frames()
	_focus_before = get_viewport().gui_get_focus_owner()
	_mouse_mode_before = Input.mouse_mode
	var conversation: Conversation = Conversation.find(self)
	Audio.hold_music(conversation != null and conversation.is_active())
	get_tree().paused = true
	_keeper.hush()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_things_tab.disabled = not things
	_turn_to(wanted)
	opened.emit()


func close() -> void:
	if not visible:
		return
	_inventory.put_away()
	hide()
	get_tree().paused = false
	Audio.hold_music(false)
	Input.mouse_mode = _mouse_mode_before
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	closed.emit()


func is_open() -> bool:
	return visible


## Turns to [param wanted], unless it's the inventory and it's locked.
func show_page(wanted: Page) -> void:
	if not visible or _confirm.is_open() or wanted == page \
			or (wanted == Page.THINGS and not _things_allowed):
		return
	_turn_to(wanted)


## Turns one page on in [param step]'s direction (-1 back, 1 on), past a
## locked inventory. The ends don't wrap round.
func turn(step: int) -> void:
	var wanted: int = page + step
	if wanted == Page.THINGS and not _things_allowed:
		wanted += step
	if wanted < Page.THINGS or wanted > Page.VOYAGE:
		return
	show_page(wanted as Page)


func _turn_to(wanted: Page) -> void:
	page = wanted
	_things_tab.set_pressed_no_signal(page == Page.THINGS)
	_crafts_tab.set_pressed_no_signal(page == Page.CRAFTS)
	_ship_tab.set_pressed_no_signal(page == Page.SHIP)
	_voyage_tab.set_pressed_no_signal(page == Page.VOYAGE)
	_light_tabs()
	if page != Page.THINGS:
		_inventory.put_away()
	if page != Page.SHIP:
		_system.hide()
	if page != Page.CRAFTS:
		_crafts_page.hide()
	if page != Page.VOYAGE:
		_voyage_page.hide()
	match page:
		Page.THINGS:
			_inventory.bring_out()
			_satchel.play()
		Page.CRAFTS:
			_crafts_page.bring_out()
		Page.SHIP:
			_system.bring_out()
		Page.VOYAGE:
			_voyage_page.bring_out(_keeper.why_not())


func _tab_buttons() -> Array[Button]:
	return [_things_tab, _crafts_tab, _ship_tab, _voyage_tab]


func _light_tabs() -> void:
	for tab: Button in _tab_buttons():
		var ink: Color = InventoryScreen.CREAM if tab.button_pressed \
				else Color(InventoryScreen.CREAM, 0.35 if tab.disabled else 0.7)
		for state: StringName in [&"font_color", &"font_pressed_color", &"font_hover_color",
				&"font_hover_pressed_color", &"font_disabled_color"]:
			tab.add_theme_color_override(state, ink)
	_tabs.queue_redraw()


# A brass plate under each tab: bright for the page on show.
func _draw_plates() -> void:
	for tab: Button in _tab_buttons():
		var tint: Color = Color.WHITE if tab.button_pressed \
				else (LOCKED if tab.disabled else UNLIT)
		draw_plate(_tabs, tab.get_rect(), tint)


## Draws the board's brass plate on [param canvas] over [param box], tinted
## [param tint]: the tabs, and the name plates on the Crafts page's cards.
## Its pinned ends keep their shape and the middle stretches.
static func draw_plate(canvas: CanvasItem, box: Rect2, tint: Color) -> void:
	var art: Texture2D = null
	if ResourceLoader.exists(InventoryScreen.ART_PATH):
		art = load(InventoryScreen.ART_PATH) as Texture2D
	if art == null:
		canvas.draw_rect(box, InventoryScreen.BRASS.darkened(0.25) * tint)
		canvas.draw_rect(box, InventoryScreen.EDGE, false, 1.0)
		return
	var end: float = PLATE_END * box.size.y / PLATE.size.y
	var middle: float = PLATE.size.x - 2.0 * PLATE_END
	canvas.draw_texture_rect_region(art, Rect2(box.position, Vector2(end, box.size.y)),
			Rect2(PLATE.position, Vector2(PLATE_END, PLATE.size.y)), tint)
	canvas.draw_texture_rect_region(art,
			Rect2(box.position + Vector2(end, 0.0), Vector2(box.size.x - 2.0 * end, box.size.y)),
			Rect2(PLATE.position + Vector2(PLATE_END, 0.0), Vector2(middle, PLATE.size.y)), tint)
	canvas.draw_texture_rect_region(art,
			Rect2(box.position + Vector2(box.size.x - end, 0.0), Vector2(end, box.size.y)),
			Rect2(PLATE.position + Vector2(PLATE.size.x - PLATE_END, 0.0),
					Vector2(PLATE_END, PLATE.size.y)), tint)


# Which page a press would open, or -1. Esc and Start give the inventory if
# it's free, and Settings if not. I is only for the inventory.
func _page_for(event: InputEvent) -> int:
	var pause: bool = event.is_action_pressed(&"pause")
	if not pause and not event.is_action_pressed(&"inventory"):
		return -1
	if can_open():
		return Page.THINGS
	if (pause or not event is InputEventKey) and can_pause():
		return Page.SHIP
	return -1


func _input_while_closed(event: InputEvent) -> void:
	var wanted: int = _page_for(event)
	if wanted < 0:
		return
	get_viewport().set_input_as_handled()
	var conversation: Conversation = Conversation.find(self)
	var in_cutscene: bool = conversation != null and conversation.is_cutscene()
	if (in_cutscene or skip_can_be_held) and event.is_action(Conversation.SKIP_ACTION):
		# Holding this button skips the cutscene, so wait to see which it is.
		_tap_waiting = true
		if in_cutscene and not conversation.skip_started.is_connected(forget_tap):
			conversation.skip_started.connect(forget_tap)
		return
	open(wanted as Page)


func _input_while_open(event: InputEvent) -> void:
	# The press that opened the screen mustn't close it again.
	if Engine.get_process_frames() != _opened_frame and (event.is_action_pressed(&"pause") \
			or event.is_action_pressed(&"inventory") or event.is_action_pressed(&"ui_cancel") \
			or event.is_action_pressed(&"menu_back")):
		# So nothing else also reacts to this press.
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"page_previous"):
		get_viewport().set_input_as_handled()
		turn(-1)
	elif event.is_action_pressed(&"page_next"):
		get_viewport().set_input_as_handled()
		turn(1)


func _ask_to_leave(to_title: bool) -> void:
	_leaving_to_title = to_title
	_ask("Quit to title?" if to_title else "Quit the game?", _what_leaving_costs(), _leave)


func _what_leaving_costs() -> String:
	if not VoyageSlots.being_played and not SaveGame.exists():
		return "Nothing is saved yet: sleep in your bunk to keep your voyage."
	var note: String = _keeper.saving_note()
	if not note.is_empty():
		return note
	if NightCheckpoint.is_latest() and not _keeper.has_a_place():
		return "You'll carry on from the last safe place you reached in the storm."
	match SaveGame.where_of(SaveGame.read()):
		SaveGame.HOME:
			return "This evening isn't saved yet: you'll start it again."
		SaveGame.EVENING, SaveGame.NIGHT:
			if not _keeper.would_lose_something():
				return "Your voyage is saved."
			var minutes: int = _keeper.minutes_since()
			if minutes < 1:
				return "You'll lose what you've done in the last minute."
			return "You'll lose what you've done since your last save, %d minute%s ago." \
					% [minutes, "" if minutes == 1 else "s"]
	return "You'll wake again at your last sleep in your bunk."


# Asks, over the page on show. No is ready, so a second press can't say Yes.
func _ask(question: String, detail: String, on_yes: Callable) -> void:
	_on_yes = on_yes
	_shield.show()
	_confirm.ask(question, detail, true)


func _ask_to_save(file: String, number: int) -> void:
	var held: VoyageSummary = VoyageSummary.read(file)
	if held.is_empty():
		_save(VoyageSlots.Kind.MANUAL, number)
	else:
		_ask("Save over this?", "Save %d: %s" % [number, held.moment()],
				_save_over.bind(number))


func _save_over(number: int) -> void:
	_stay()
	_save(VoyageSlots.Kind.MANUAL, number)


func _save(kind: VoyageSlots.Kind, number: int) -> void:
	_keeper.save(kind, number)
	if visible and page == Page.VOYAGE:
		_voyage_page.refresh(VoyageSlots.file_of(VoyageSlots.current, kind, number))


func _ask_to_load(file: String) -> void:
	if _keeper.would_lose_something():
		_ask("Go back to this save?", "You'll lose what you've done since you last saved.",
				_load.bind(file))
	else:
		_load(file)


func _quick_load() -> void:
	if not visible and not can_pause():
		return
	if not VoyageKeeper.has_quick_save():
		_keeper.say("There's no quick save yet.")
		return
	if not visible:
		open(Page.VOYAGE)
		_asked_in_play = true
	_ask_to_load(VoyageKeeper.quick_file())


func _load(file: String) -> void:
	_shield.hide()
	if SaveGame.state(file) != SaveGame.State.READY:
		_keeper.say("That save can't be loaded.")
		_stay()
		return
	_put_away()
	_keeper.changer = changer
	_keeper.load_from(file)
	closed.emit()


func _put_away() -> void:
	_asked_in_play = false
	_inventory.put_away()
	hide()
	get_tree().paused = false
	Audio.hold_music(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# The panel unpauses on any answer, and staying means staying paused.
func _stay() -> void:
	_shield.hide()
	get_tree().paused = true


func _on_stayed() -> void:
	_stay()
	if _asked_in_play:
		_asked_in_play = false
		close()
	elif page == Page.VOYAGE:
		_voyage_page.refresh()
	else:
		_system.bring_out()


func _leave() -> void:
	_shield.hide()
	if not _leaving_to_title:
		if quitter.is_valid():
			quitter.call()
		else:
			get_tree().quit()
		return
	# Changing scene takes this screen out of the tree, so finish with it first.
	var tree: SceneTree = get_tree()
	_put_away()
	VoyageSlots.being_played = false
	if changer.is_valid():
		changer.call(OpeningFlow.FLOW_SCENE)
	else:
		tree.change_scene_to_file(OpeningFlow.FLOW_SCENE)
	# The title starts a voyage from nothing, as on a fresh run of the game.
	Game.new_game()
	closed.emit()
