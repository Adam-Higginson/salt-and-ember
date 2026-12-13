class_name InventorySlot
extends Button
## One box of the inventory screen (#546): a little hollow in the wood with a
## picture of what's in it. Row one shows the toolbar; the boxes of the bag
## that doesn't exist yet are disabled and never take the focus.

const SIZE: float = 24.0
const INSET: float = 2.0
const FILL: Color = Color(0.13, 0.08, 0.05, 0.85)
const RIM: Color = Color(0.45, 0.3, 0.17)
const LOCKED_FILL: Color = Color(0.13, 0.08, 0.05, 0.45)
const SELECTED: Color = Color(1.0, 0.95, 0.82)
const FOCUS: Color = Color(0.9, 0.7, 0.35)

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
## What its card says, or null for an empty box.
var note: InventoryNote = null
## Whether this is the slot you're holding.
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()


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
	draw_rect(box, LOCKED_FILL if disabled else FILL)
	draw_rect(box.grow(-0.5), RIM.darkened(0.35) if disabled else RIM, false, 1.0)
	# The hollow's shadow along its top edge.
	draw_rect(Rect2(1.0, 1.0, size.x - 2.0, 1.0), Color(0.0, 0.0, 0.0, 0.35))
	if picture != null:
		draw_texture_rect(picture, box.grow(-INSET), false)
	elif stand_in.a > 0.0:
		draw_rect(box.grow(-7.0), stand_in)
	if selected:
		draw_rect(box.grow(-0.5), SELECTED, false, 1.0)
	if has_focus() or is_hovered() and not disabled:
		draw_rect(box.grow(0.75), FOCUS, false, 1.0)
