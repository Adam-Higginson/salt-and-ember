extends RefCounted
## The Recipes section at the back of the journal (#844). A recipe with a drawn
## spread is written down when the story sets the flag it's learned by, and
## keeps its place after that. They are always after every page of the voyage.


## The recipes that have a drawn page.
static func drawn() -> Array[Recipe]:
	return Catalog.load_default().recipes.filter(func(recipe: Recipe) -> bool:
		return recipe.spread != null)


## Writes down whatever [param flag] teaches. It's only new to the player if
## they have the book to find it in.
static func changed(state: DialogueState, flag: StringName) -> void:
	for recipe: Recipe in drawn():
		if recipe.learned_by == flag and _learn(state, recipe) and state.is_set(&"home_journal"):
			state.set_flag(recipe.unread_flag)
		elif recipe.later_when == flag and flag != &"" and state.is_set(recipe.page_flag) \
				and state.is_set(&"home_journal"):
			state.set_flag(recipe.unread_flag)


## An older voyage may have cooked a dish before its page was drawn.
static func restore(state: DialogueState) -> void:
	for recipe: Recipe in drawn():
		if state.is_set(recipe.learned_by):
			_learn(state, recipe)


static func has_unread(state: DialogueState) -> bool:
	return drawn().any(func(recipe: Recipe) -> bool: return state.is_set(recipe.unread_flag))


## Whether [param flag] is the one that says a recipe is new.
static func is_unread_flag(flag: StringName) -> bool:
	return drawn().any(func(recipe: Recipe) -> bool: return recipe.unread_flag == flag)


## The learned recipes, first learned first.
static func learned(state: DialogueState) -> Array[Recipe]:
	var known: Array[Recipe] = drawn().filter(func(recipe: Recipe) -> bool:
		return state.is_set(recipe.page_flag))
	known.sort_custom(func(a: Recipe, b: Recipe) -> bool:
		return state.value(a.page_flag) < state.value(b.page_flag))
	return known


## Adds the section to the back of [param pages]. Returns the first page the
## player hasn't seen, or -1.
static func append_to(pages: Book, state: DialogueState) -> int:
	return append_known(pages, state, learned(state))


## Local outings learn recipes from their own checkpoints. Both use the same
## spreads, ordering and Recipes tab without writing to another voyage.
static func append_known(pages: Book, state: DialogueState, known: Array[Recipe]) -> int:
	if known.is_empty():
		return -1
	if pages.pages.size() % 2 != 0:
		var blank: BookPage = BookPage.new()
		blank.handwritten = true
		pages.pages.append(blank)
	pages.recipes_at = pages.pages.size()
	var unseen: int = -1
	for recipe: Recipe in known:
		var fresh: bool = recipe.unread_flag != &"" and state.is_set(recipe.unread_flag)
		if fresh and unseen < 0:
			unseen = pages.pages.size()
		for leaf: BookPage in leaves(recipe, state):
			leaf.unread_flag = recipe.unread_flag
			leaf.fresh = fresh
			pages.pages.append(leaf)
	pages.new_recipe = unseen >= 0
	return unseen


## The two leaves of [param recipe]'s page, as it's written by now.
static func leaves(recipe: Recipe, state: DialogueState) -> Array[BookPage]:
	var art: Texture2D = recipe.spread
	var note: PackedStringArray = recipe.note.split("\n", false)
	if recipe.later_when != &"" and state.is_set(recipe.later_when):
		note.append_array(recipe.later_note.split("\n", false))
		if recipe.later_spread != null:
			art = recipe.later_spread
	return BookPage.spread(art, recipe.title, recipe.steps, note)


static func _learn(state: DialogueState, recipe: Recipe) -> bool:
	if state.is_set(recipe.page_flag):
		return false
	var last: int = 0
	for other: Recipe in drawn():
		last = maxi(last, state.value(other.page_flag))
	state.set_flag(recipe.page_flag, last + 1)
	return true
