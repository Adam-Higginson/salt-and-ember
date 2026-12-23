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
## Set [member player] in the scene; this hands it to each part when ready.

## The group every HUD is in, so what takes over the screen can find it.
const GROUP: StringName = &"hud_3d"

## The player the HUD shows. Set in the scene.
@export var player: Player3D

## The world's conversation, once joined, or null.
var _conversation: Conversation = null

var _covered: bool = false

@onready var _toolbar: ToolbarBar = %Toolbar
@onready var _held_item: HeldItemLabel3D = %HeldItem
@onready var _action_prompt: ActionPrompt = %ActionPrompt
@onready var _hearts: HeartsBar = %HeartsBar
@onready var _hurt_overlay: HurtOverlay = %HurtOverlay
@onready var _dialogue_box: DialogueBox = %DialogueBox
@onready var _dialogue_sounds: DialogueSounds = %DialogueSounds
@onready var _book_view: BookView = %BookView
@onready var _pause: PauseScreen = %PauseScreen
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
	_pause.setup(player, _toolbar.icons())
	_craft_feedback.setup(player, Game.crafts, _pause)
	var duellist: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	if duellist != null:
		duellist.has_an_ending = true
		duellist.beaten.connect(func() -> void: GameOver.begin(duellist))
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


func _process(_delta: float) -> void:
	# Checked every frame too, so nothing that ends out of turn (a book closed
	# part-way through a cutscene) can bring the toolbar back mid-talk.
	_refresh_play_parts()
	_come_back_after_a_cover()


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


## Who takes the pictures of things, for whatever else on the HUD shows them.
func icons() -> ItemIcons:
	return _toolbar.icons()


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


func _refresh_play_parts() -> void:
	var shown: bool = wants_play_parts()
	_toolbar.visible = shown
	_held_item.visible = shown
	_action_prompt.visible = shown

