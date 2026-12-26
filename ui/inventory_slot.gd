class_name InventorySlot
extends Button
## One box of the inventory screen (#546): a little hollow in the wood with a
## picture of what's in it. Row one shows the toolbar; the boxes of the bag
## that doesn't exist yet are disabled and never take the focus.

const SIZE: float = 24.0
const INSET: float = 2.0
## The picture of what's in the box, or null.
var picture: Texture2D = null:
	set(value):
		picture = value
		queue_redraw()
## A colour to stand in while there's no picture, or transparent for none.
var stand_in: Color = Color.TRANSPARENT:
	set(value):
		stand_in = value
		queue_redraw()
## How many are in the box, shown when more than one.
var count: int = 0:
	set(value):
		count = value
		queue_redraw()
## What its card says, or null for an empty box.
var note: InventoryNote = null
## Whether this is the slot you're holding.
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()


var _focus: StyleBoxFlat = HearthUI.panel(Color.TRANSPARENT, HearthUI.IVORY, 5, 1)


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## Makes it a box of the bag: shut, and passed over by the D-pad.
func lock() -> void:
	disabled = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	HearthUI.slot(self, box, picture != null or stand_in.a > 0.0, selected, disabled)
	if picture != null:
		draw_texture_rect(picture, box.grow(-INSET), false)
	elif stand_in.a > 0.0:
		draw_circle(box.get_center(), 5.0, stand_in, true, -1, true)
	HearthUI.stack_count(self, box, count)
	if not disabled and (has_focus() or is_hovered()):
		draw_style_box(_focus, box.grow(0.85))
