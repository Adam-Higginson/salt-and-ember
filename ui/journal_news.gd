class_name JournalNews
extends Node
## Tells the player the journal has something new: the book and the pot under the
## hearts (see [UnreadBadge]). Give it the HUD with [method join], say each frame
## whether the journal could be read now ([method show_if]), and open the book
## through [method read], which marks each page read as it's seen. Wherever the
## player carries the journal has one of these.

const BADGE: Texture2D = preload("res://assets/journal/new_entry.png")
const RECIPE_BADGE: Texture2D = preload("res://assets/journal/new_recipe.png")
const Notes = preload("res://scripts/reading/voyage_notes.gd")
const Recipes = preload("res://scripts/reading/recipe_notes.gd")
const PLACE: Vector2 = Vector2(6, 39)
const STEP: Vector2 = Vector2(27, 0)
## Set once you have had the journal open at your recipes.
const LEARNT: StringName = &"home_learnt_recipes"

var _book: UnreadBadge
var _pot: UnreadBadge
# The journal's button, under the pot until you know the way to your recipes.
var _how: Label


func _enter_tree() -> void:
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func _exit_tree() -> void:
	Game.dialogue.flag_changed.disconnect(_on_flag_changed)


func join(hud: Node) -> void:
	_book = UnreadBadge.make("JournalUnread", BADGE)
	_book.position = PLACE
	hud.add_child(_book)
	_pot = UnreadBadge.make("RecipeUnread", RECIPE_BADGE)
	hud.add_child(_pot)
	_how = Label.new()
	_how.name = "RecipeHow"
	_how.theme_type_variation = &"HudLabel"
	HearthUI.caption(_how)
	InputGlyphs.smooth(_how)
	_how.hide()
	hud.add_child(_how)


## Shows what's waiting to be read, if [param can_read]. [param player] is whose journal it
## is, so that a fight keeps the button quiet.
func show_if(can_read: bool, player: Player3D = null) -> void:
	if _book == null:
		return
	_book.visible = can_read and Notes.has_unread_story(Game.dialogue)
	_pot.visible = can_read and Recipes.has_unread(Game.dialogue)
	# The pot stands beside the book, or in its place when it's alone.
	_pot.position = PLACE + (STEP if _book.visible else Vector2.ZERO)
	_how.visible = _pot.visible and not Game.dialogue.is_set(LEARNT) \
			and not _busy_with_another_lesson(player)
	if _how.visible:
		_how.text = InputGlyphs.name_of(&"journal")
		_how.position = _pot.position + Vector2(2, 26)


# One lesson at a time, and none in a fight.
func _busy_with_another_lesson(player: Player3D) -> bool:
	if player != null:
		var fighter: Duellist = player.get_node_or_null(^"Duellist") as Duellist
		if fighter != null and fighter.is_threatened():
			return true
	for node: Node in get_tree().get_nodes_in_group(ControlHints.GROUP):
		if not (node as ControlHints).lesson_text().is_empty():
			return true
	for node: Node in get_tree().get_nodes_in_group(KeyHint.GROUP):
		if not str(node.call(&"hud_hint")).is_empty():
			return true
	return false


## Opens [param pages] for [param player], at the recipes if asked. Returns whether
## it opened. At the recipes, an unread story page stays unread: you haven't seen it.
func read(pages: Book, player: Player3D, at_recipes: bool = false) -> bool:
	var view: BookView = BookView.find(player)
	if view == null or view.is_open() or not view.open(pages, player):
		return false
	if at_recipes:
		view.show_recipes()
	var mark: Callable = _mark_read.bind(view)
	view.page_turned.connect(mark)
	view.closed.connect(func(_closed: Book) -> void:
		view.page_turned.disconnect(mark), CONNECT_ONE_SHOT)
	_mark_read(view)
	return true


func _mark_read(view: BookView) -> void:
	var page: BookPage = view.reading.left_page()
	if page != null and page.unread_flag != &"":
		Game.dialogue.clear(page.unread_flag)


func _on_flag_changed(flag: StringName, value: int) -> void:
	if value == 0:
		return
	Notes.changed(Game.dialogue, flag)
	if _pot != null and Recipes.is_unread_flag(flag):
		_pot.flash()
