class_name BookPage
extends Resource
## One page of a [Book]: a heading, a few lines of text, and perhaps a small
## drawing under them. The [BookView] lays it out on the paper.

## The page's heading, set larger at the top. Can be empty.
@export var heading: String = ""
## The page's text, a paragraph a line.
@export_multiline var lines: PackedStringArray = PackedStringArray()
## A small drawing under the text, or null.
@export var picture: Texture2D = null

## Personal notes use the writer's hand. Printed books keep their usual type.
var handwritten: bool = false
## One half of a full spread. Ordinary books use the text layout instead.
var kitchen_sketch: AtlasTexture
var illustration: AtlasTexture
## Positions of completed tasks in this leaf's own illustration pixels.
var pencil_ticks: PackedVector2Array = PackedVector2Array()
var unread_flag: StringName = &""
## Whether it was still unread when the book was opened.
var fresh: bool = false
## The twin sketches the pennant only after looking through the spyglass.
var pennant: bool = false


## A page headed [param page_heading] with [param page_lines] on it.
static func make(page_heading: String, page_lines: PackedStringArray) -> BookPage:
	var page: BookPage = BookPage.new()
	page.heading = page_heading
	page.lines = page_lines
	return page


## Two facing leaves of one drawing, with the words that are written on each.
static func spread(art: Texture2D, page_heading: String, left: PackedStringArray,
		right: PackedStringArray, right_art: Texture2D = null) -> Array[BookPage]:
	var leaves: Array[BookPage] = []
	var half: float = art.get_width() * 0.5
	for side: int in 2:
		var page: BookPage = make(page_heading if side == 0 else "", left if side == 0 else right)
		page.handwritten = true
		page.illustration = AtlasTexture.new()
		page.illustration.atlas = right_art if side == 1 and right_art != null else art
		page.illustration.region = Rect2(side * half, 0, half, art.get_height())
		leaves.append(page)
	return leaves
