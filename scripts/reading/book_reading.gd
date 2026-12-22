class_name BookReading
extends RefCounted
## Which pages of a [Book] are open. Like a real book it lies open at two
## pages: the left one is always the 1st, 3rd, 5th... and turning the page
## moves on (or back) by two. With an odd number of pages, the last right-hand
## page is blank.
##
## Pure logic: the [BookView] shows what this says and plays the sounds.

## The book being read.
var book: Book:
	get:
		return _book

## The index in [member Book.pages] of the open left-hand page.
var left_index: int:
	get:
		return _left_index

var _book: Book = null
var _left_index: int = 0
# The story page to go back to from the recipes, or -1 for the last of them.
var _story_index: int = -1
var _seen_recipes: bool = false


## Opens [param open_book] at the pair of pages holding its
## [member Book.opens_at] page (the first pair if that's past the end).
func _init(open_book: Book) -> void:
	_book = open_book
	if _book != null and _book.opens_at > 0 and _book.opens_at < page_count():
		@warning_ignore("integer_division")
		_left_index = _book.opens_at / 2 * 2
	_note_place()


## How many pages the book has.
func page_count() -> int:
	return _book.pages.size() if _book != null else 0


## The open left-hand page, or null if the book has no pages.
func left_page() -> BookPage:
	return _page_at(_left_index)


## The open right-hand page, or null if it's blank.
func right_page() -> BookPage:
	return _page_at(_left_index + 1)


## Which pair of pages is open, counting from 0.
func spread() -> int:
	@warning_ignore("integer_division")
	return _left_index / 2


## How many pairs of pages the book opens at: at least one, even if empty.
func spread_count() -> int:
	@warning_ignore("integer_division")
	return maxi(1, (page_count() + 1) / 2)


func can_turn_forward() -> bool:
	return _left_index + 2 < page_count()


func can_turn_back() -> bool:
	return _left_index > 0


## Turns to the next two pages. Returns whether it turned: not at the end.
func turn_forward() -> bool:
	if not can_turn_forward():
		return false
	_left_index += 2
	_note_place()
	return true


## Turns back to the two pages before. Returns whether it turned: not at the
## start.
func turn_back() -> bool:
	if not can_turn_back():
		return false
	_left_index -= 2
	_note_place()
	return true


## Whether the open pages are in the journal's Recipes section.
func in_recipes() -> bool:
	return has_recipes() and _left_index >= _book.recipes_at


func has_recipes() -> bool:
	return _book != null and _book.recipes_at >= 0 and _book.recipes_at < page_count()


## Whether a recipe is waiting to be seen, and the section hasn't been opened.
func has_new_recipe() -> bool:
	return has_recipes() and _book.new_recipe and not _seen_recipes


## Goes from the story to the first recipe (or the one it hasn't shown yet),
## or back to where the story was left. Returns whether it moved: not in a book
## with only one of the two.
func flip_section() -> bool:
	if not has_recipes() or _book.recipes_at == 0:
		return false
	if in_recipes():
		_left_index = _story_index if _story_index >= 0 else _book.recipes_at - 2
	else:
		_left_index = _first_unseen_recipe()
	_note_place()
	return true


func _first_unseen_recipe() -> int:
	if has_new_recipe():
		for index: int in range(_book.recipes_at, page_count(), 2):
			if _book.pages[index].unread_flag != &"" and _book.pages[index].fresh:
				return index
	return _book.recipes_at


func _note_place() -> void:
	if in_recipes():
		_seen_recipes = true
	else:
		_story_index = _left_index


func _page_at(index: int) -> BookPage:
	if index < 0 or index >= page_count():
		return null
	return _book.pages[index]
