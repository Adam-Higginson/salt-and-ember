class_name InventoryFrame
extends Control
## A frame for one thing the player is wearing or has in their pockets (#546):
## a picture of the real thing, with the name of the slot under it. Pick it (a
## click, or the D-pad) to read about what's there. Nothing is put on or taken
## off from the screen.

## Small enough for the little ledge painted under each recess.
const FONT_SIZE: int = 6
## How far under the box the caption's baseline sits: on that ledge.
const CAPTION_DROP: float = 6.2
## How far the caption may run past the box on each side.
const CAPTION_SPILL: float = 36.0
const FONT: Font = preload("res://assets/fonts/title_font.tres")
const FILL: Color = Color(0.13, 0.08, 0.05, 0.85)
const BRASS: Color = Color(0.9, 0.7, 0.35)
const BRASS_DARK: Color = Color(0.5, 0.35, 0.15)
const CREAM: Color = Color(0.98, 0.93, 0.82)
const EDGE: Color = Color(0.24, 0.14, 0.08)

## What the slot is called, written under it.
@export var caption: String = ""

## The picture of what's in it, or null.
var picture: Texture2D = null:
	set(value):
		picture = value
		queue_redraw()
## Whether there's something in it (the picture may still be on its way).
var filled: bool = false:
	set(value):
		filled = value
		queue_redraw()
## Whether the panel's painting already has a recess here.
var painted: bool = false:
	set(value):
		painted = value
		queue_redraw()
## What its card says.
var note: InventoryNote = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	if not painted:
		draw_rect(box, FILL)
		draw_rect(box.grow(-0.5), BRASS_DARK, false, 1.0)
	if picture != null:
		draw_texture_rect(picture, box.grow(-2.0), false)
	elif filled:
		draw_circle(box.get_center(), 3.0, CREAM)
	if has_focus() or get_rect().has_point(get_parent_control().get_local_mouse_position()):
		draw_rect(box.grow(0.5), BRASS, false, 1.0)
	var at: Vector2 = Vector2(-CAPTION_SPILL, size.y + CAPTION_DROP)
	var width: float = size.x + 2.0 * CAPTION_SPILL
	draw_string_outline(FONT, at, caption, HORIZONTAL_ALIGNMENT_CENTER, width, FONT_SIZE, 2, EDGE)
	draw_string(FONT, at, caption, HORIZONTAL_ALIGNMENT_CENTER, width, FONT_SIZE, CREAM)
