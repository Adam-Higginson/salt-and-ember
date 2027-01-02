class_name Hud3D
extends CanvasLayer
## The 3D player's on-screen HUD: the toolbar and what they're holding at the
## bottom, their hearts in the top-left corner, and what Interact and Use
## tool would do in the top-right. Under all of them, the hurt laid over the
## screen when a blow lands. Over them, XP as it's earned and the ribbon for a
## level reached ([CraftFeedback]).
## While you're in a conversation those step aside for the dialogue box, and
## while you're reading, for the open book.
##
## While you explore, what isn't needed fades out ([HudPresence]), and the
## [code]show_hud[/code] button brings it all back for a moment.
##
## Set [member player] in the scene; this hands it to each part when ready.

## Emitted when what to do next should be shown again: you asked to see
## everything, or have stood still long enough to be wondering.
signal objective_wanted

## The group every HUD is in, so what takes over the screen can find it.
const GROUP: StringName = &"hud_3d"
const SHOW_ACTION: StringName = &"show_hud"
## How long you stand still before you're reminded what to do next.
const WONDER_SECONDS: float = 8.0
## How long the button that brings the HUD back is named for.
const HINT_SECONDS: float = 6.0

## The player the HUD shows. Set in the scene.
@export var player: Player3D

## Keeps every part up, while a new player is still learning what's there.
var stays_up: bool = false
var presence: HudPresence = HudPresence.new()

## Holds back the hint about showing the toolbar, while something is hunting you.
var hint_held: bool = false
## Whether the toolbar is put away, because both hands are busy.
var hides_toolbar: bool = false:
	set(value):
		if hides_toolbar != value:
			hides_toolbar = value
			_refresh_play_parts()
## Whether the name of what is held gives way, because something else is written there.
var hides_held_name: bool = false:
	set(value):
		if hides_held_name != value:
			hides_held_name = value
			_refresh_play_parts()
## Steering keeps the walking player still but doesn't use the toolbar.
var rowing: bool = false

## The world's conversation, once joined, or null.
var _conversation: Conversation = null

var _covered: bool = false
var _still: float = 0.0
var _hint: Label = null
var _hint_left: float = HINT_SECONDS
var _detector: InteractionDetector3D = null
var _duellist: Duellist = null

@onready var _toolbar: ToolbarBar = %Toolbar
@onready var _held_item: HeldItemLabel3D = %HeldItem
@onready var _action_prompt: ActionPrompt = %ActionPrompt
@onready var _hearts: HeartsBar = %HeartsBar
@onready var _hurt_overlay: HurtOverlay = %HurtOverlay
@onready var _dialogue_box: DialogueBox = %DialogueBox
@onready var _dialogue_sounds: DialogueSounds = %DialogueSounds
@onready var _book_view: BookView = %BookView
@onready var _pause: PauseScreen = %PauseScreen
@onready var _stamina_ring: StaminaRing = %StaminaRing
@onready var _craft_feedback: CraftFeedback = %CraftFeedback


func _ready() -> void:
	add_to_group(GROUP)
	if player == null:
		push_error("Hud3D: no player set")
		return
	_toolbar.setup(player)
	_held_item.setup(player)
	_action_prompt.setup(player)
	_hearts.setup(player)
	_hurt_overlay.setup(player)
	_stamina_ring.setup(player)
	_pause.setup(player, _toolbar.icons())
	_craft_feedback.setup(player, Game.crafts, _pause)
	_detector = player.get_node_or_null(^"InteractionDetector") as InteractionDetector3D
	_duellist = player.get_node_or_null(^"Duellist") as Duellist
	if _duellist != null:
		_duellist.has_an_ending = true
		_duellist.beaten.connect(func() -> void: GameOver.begin(_duellist))
		_duellist.hearts.changed.connect(func(_halves: int) -> void:
			presence.wake(HudPresence.Part.HEARTS))
	var woken: Callable = presence.wake.bind(HudPresence.Part.TOOLBAR)
	player.toolbar.changed.connect(woken)
	player.toolbar.vessel_contents_changed.connect(woken)
	_make_hint()
	# Nothing of the HUD over the pause screen. It pauses the tree, so
	# these can't wait for _process.
	_pause.opened.connect(func() -> void:
		_refresh_play_parts()
		_hearts.modulate.a = 0.0)
	_pause.closed.connect(func() -> void:
		_refresh_play_parts()
		# Still hidden if it was a cutscene that was paused.
		var cutscene: bool = _conversation != null and _conversation.is_active() \
				and _conversation.is_cutscene()
		_hearts.modulate.a = 0.0 if cutscene else 1.0)
	# The lantern lights up when a memory comes back.
	_book_view.opened.connect(func(_book: Book) -> void: _refresh_play_parts())
	_book_view.closed.connect(func(_book: Book) -> void: _refresh_play_parts())
	# The world's conversation may be ready after us.
	_join_conversation.call_deferred()


func _process(delta: float) -> void:
	# Checked every frame too, so nothing that ends out of turn (a book closed
	# part-way through a cutscene) can bring the toolbar back mid-talk.
	_refresh_play_parts()
	_come_back_after_a_cover()
	if player == null:
		return
	if visible and shows_play_parts():
		_fade_what_is_not_needed(delta)
	else:
		_hint.hide()
		# Hearts stay up through a talk, so they still come and go.
		presence.step_part(HudPresence.Part.HEARTS, stays_up or _needs_hearts(), delta)
		_show_strengths()


# Whatever pauses the game stops _process. A box opened (the pantry) works from the
# toolbar, so it's put up; the pause screen hides it anyway.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _hint != null:
		_hint.hide()
		presence.show_now(HudPresence.Part.TOOLBAR)
		_show_strengths()


# self_modulate, because cutscenes, pausing and covers use modulate.
func _fade_what_is_not_needed(delta: float) -> void:
	var free: bool = player.controls_enabled
	if free and Input.is_action_just_pressed(SHOW_ACTION):
		presence.glance()
		GameSettings.learn_show_hud()
		objective_wanted.emit()
	if Input.is_action_just_pressed(&"use_tool"):
		presence.wake(HudPresence.Part.TOOLBAR)
	presence.step(_needed(), stays_up, delta)
	_show_strengths()
	_remind(free, delta)
	_show_hint(free, delta)


func _show_strengths() -> void:
	_hearts.self_modulate.a = presence.strength(HudPresence.Part.HEARTS)
	_toolbar.self_modulate.a = presence.strength(HudPresence.Part.TOOLBAR)
	_held_item.self_modulate.a = _toolbar.self_modulate.a


func _needs_hearts() -> bool:
	return _duellist != null and (_duellist.is_threatened()
			or _duellist.hearts.halves < _duellist.hearts.max_halves)


func _needed() -> Array[HudPresence.Part]:
	var needed: Array[HudPresence.Part] = []
	if _needs_hearts():
		needed.append(HudPresence.Part.HEARTS)
	# Busy hands (chopping, filling a pot) work from the toolbar.
	if not player.controls_enabled and not rowing:
		needed.append(HudPresence.Part.TOOLBAR)
	for node: Node in get_tree().get_nodes_in_group(KeyHint.GROUP):
		if node is ControlLessons and (node as ControlLessons).is_about_the_toolbar() \
				and not needed.has(HudPresence.Part.TOOLBAR):
			needed.append(HudPresence.Part.TOOLBAR)
	if _detector != null and is_instance_valid(_detector.focused):
		if not _detector.tool_prompt().is_empty() \
				and not needed.has(HudPresence.Part.TOOLBAR):
			needed.append(HudPresence.Part.TOOLBAR)
		if _detector.focused.get_parent() is ShopCounter:
			needed.append(HudPresence.Part.COINS)
	return needed


# Once each time you stop, so it can fade again while you take in the view.
func _remind(free: bool, delta: float) -> void:
	if not free or player.velocity.length() > 0.2:
		_still = 0.0
		return
	var before: float = _still
	_still += delta
	if before < WONDER_SECONDS and _still >= WONDER_SECONDS:
		objective_wanted.emit()


func _make_hint() -> void:
	_hint = Label.new()
	_hint.name = "ShowHint"
	HearthUI.caption(_hint)
	_hint.add_theme_font_size_override(&"font_size", 9)
	_hint.add_theme_constant_override(&"outline_size", 3)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -20.0
	_hint.offset_bottom = -6.0
	_hint.hide()
	add_child(_hint)


# The first time the toolbar goes, say how to get it back, in the place it was.
# Not again once the button has been used.
func _show_hint(free: bool, delta: float) -> void:
	var fighting: bool = _duellist != null and _duellist.is_threatened()
	_hint.visible = free and not fighting and not hint_held and _hint_left > 0.0 and not GameSettings.knows_show_hud \
			and presence.strength(HudPresence.Part.TOOLBAR) <= 0.0
	if _hint.visible:
		_hint_left -= delta
		_hint.modulate.a = clampf(minf(_hint_left, HINT_SECONDS - _hint_left) / 0.5, 0.0, 1.0)
		_hint.text = "%s  Show hearts, Tideglass and toolbar" % InputGlyphs.name_of(SHOW_ACTION)
		InputGlyphs.smooth(_hint)


# Going back to a save, the HUD waits until the picture has gone, then fades in. The
# hearts of a fight just lost stay to be seen breaking.
func _come_back_after_a_cover() -> void:
	var down: Duellist = player.get_node_or_null(^"Duellist") as Duellist if player != null else null
	var covered: bool = VoyageCover.is_up() and (down == null or not down.is_down)
	if covered == _covered:
		return
	_covered = covered
	_hearts.visible = not covered
	if covered:
		return
	var parts: Array[CanvasItem] = [_toolbar, _held_item, _action_prompt, _hearts]
	for part: CanvasItem in parts:
		var shown: float = part.modulate.a
		part.modulate.a = 0.0
		create_tween().tween_property(part, ^"modulate:a", shown, 0.25)


## The pause screen, for a scene that has its own use for the button that opens it.
func pause_screen() -> PauseScreen:
	return _pause


## Whether the toolbar, the held item's name and the action prompt are
## showing: not while you're talking or reading.
func shows_play_parts() -> bool:
	return _toolbar.visible


## Whether the toolbar and the rest should show now: not during a
## conversation or cutscene, nor while a book is open (#206).
func wants_play_parts() -> bool:
	var talking: bool = _conversation != null and _conversation.is_active()
	return not talking and not _book_view.is_open() and not _pause.is_open() \
			and not VoyageCover.is_up()


# Gives the world's conversation (if it has one) the box to speak through,
# and steps the rest of the HUD aside while it does.
func _join_conversation() -> void:
	var conversation: Conversation = Conversation.find(self)
	if conversation == null:
		return
	_conversation = conversation
	conversation.box = _dialogue_box
	_dialogue_sounds.setup(conversation)
	conversation.started.connect(func(_tree_id: StringName) -> void:
		_refresh_play_parts()
		# A cutscene is a picture, not play: nothing of the HUD over it.
		_hearts.modulate.a = 0.0 if conversation.is_cutscene() else 1.0)
	var back: Callable = func(_tree_id: StringName) -> void:
		_refresh_play_parts()
		_hearts.modulate.a = 1.0
	conversation.ended.connect(back)
	conversation.set_aside.connect(back)


## Whether whoever has the player's body lets their breath show: swimming, it isn't on its own feet.
func show_breath_afloat(shown: bool) -> void:
	_stamina_ring.afloat = shown


func _refresh_play_parts() -> void:
	var shown: bool = wants_play_parts()
	_toolbar.visible = shown and not hides_toolbar
	_held_item.visible = shown and not hides_held_name and not hides_toolbar
	_stamina_ring.visible = shown
	_action_prompt.visible = shown

