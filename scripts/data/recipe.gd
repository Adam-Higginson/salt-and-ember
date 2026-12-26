class_name Recipe
extends Resource
## How to make a dish, as written in the galley's recipe book: a title and a
## few short steps. One .tres file per recipe under res://data/recipes/.

## Stable internal name.
@export var id: StringName = &""
## The dish it makes.
@export var dish: Item
## What the book calls it.
@export var title: String = ""
## The steps, in order, a line each.
@export_multiline var steps: PackedStringArray = PackedStringArray()

@export_group("Journal")
## Both leaves of its drawn page in the journal's Recipes section, or null if
## it hasn't got one.
@export var spread: Texture2D = null
## The same page drawn with [member later_note] in too. A drawn page shows only
## what's painted, so a later note needs one.
@export var later_spread: Texture2D = null
## What the right-hand leaf says, beside the steps on the left.
@export_multiline var note: String = ""
## What you write under the note later on, and the story flag that says when. It
## makes the page new again.
@export_multiline var later_note: String = ""
@export_custom(PROPERTY_HINT_NONE, "story:condition") var later_when: StringName = &""
## The story flag that means the player has learned it.
@export_custom(PROPERTY_HINT_NONE, "story:condition") var learned_by: StringName = &""
## The flag that keeps its place among the recipes, set when it's learned.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var page_flag: StringName = &""
## Set until the player has seen the page.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var unread_flag: StringName = &""
