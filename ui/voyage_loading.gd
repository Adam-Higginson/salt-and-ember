class_name VoyageLoading
extends Control
## The first loading screen: how far the opening flow has got with reading its scenes
## and their art, and then with building the first of them.
##
## Building takes seconds with no frames in between, so [method watch] draws some
## from inside it. The bar is its own nodes, moved and stretched and never redrawn,
## because nothing is redrawn in those frames (see [BuildWatch]).

const DUSK: Texture2D = preload("res://assets/placeholder/voyage/dusk.png")
const FONT: Font = preload("res://assets/fonts/title_font.tres")
const GOLD: Color = Color("#ffca78")
## Where the bar starts and ends, as shares of the screen.
const BAR_LEFT: Vector2 = Vector2(0.21, 0.9)
const BAR_RIGHT: Vector2 = Vector2(0.79, 0.9)

## How much is done, from 0 to 1.
var progress: float = 0.0:
	set(value):
		progress = value
		_show()
## Set when loading has failed: it says so, and waits to try again.
var failed: bool = false:
	set(value):
		failed = value
		queue_redraw()
var _time: float = 0.0
var _painting: Control = Control.new()
var _lit: Node2D = Node2D.new()
var _tip: Node2D = Node2D.new()
var _watch: BuildWatch = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The painting is a child so it alone is smoothed: the project default is nearest,
	# which turns it into blocks, and linear here would soften the caption.
	_painting.name = "Painting"
	_painting.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painting.show_behind_parent = true
	_painting.draw.connect(_draw_painting)
	add_child(_painting)
	_painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lit.name = "Lit"
	_lit.draw.connect(_draw_lit)
	add_child(_lit)
	_tip.name = "Tip"
	_tip.draw.connect(_draw_tip)
	add_child(_tip)
	resized.connect(_show)
	_show()


func _exit_tree() -> void:
	settle()


func _process(delta: float) -> void:
	_time += delta
	_show()


## Call before [param place] is added to the tree, to keep the bar moving on from
## [param from] while everything in it gets ready. [method settle] ends it.
func watch(place: Node, from: float) -> void:
	_watch = BuildWatch.new(get_tree().root, func(share: float, delta: float) -> void:
		_time += delta
		progress = lerpf(from, 1.0, share))
	_watch.watch(place)


## The place is built, and may be drawn and played again.
func settle() -> void:
	if _watch != null:
		_watch.settle()
		_watch = null


func _draw() -> void:
	# Only the retry words hold a button's picture, so only they need smoothing.
	if failed:
		InputGlyphs.smooth(self)
	var caption: String = "Loading" if not failed else InputGlyphs.fill(
			"Load failed · Press {button:ui_accept} to retry")
	var baseline: Vector2 = Vector2(0, size.y * 0.84)
	draw_string(FONT, baseline, caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color.FLORAL_WHITE)
	var left: Vector2 = size * BAR_LEFT
	var right: Vector2 = size * BAR_RIGHT
	draw_line(left, right, GOLD, 9.0, true)
	draw_line(left, right, Color("#07192b"), 7.6, true)
	for end: Vector2 in [left, right]:
		var x: Vector2 = Vector2(5, 0)
		var y: Vector2 = Vector2(0, 6)
		draw_polyline(PackedVector2Array([end - x, end - y, end + x, end + y, end - x]), GOLD, 0.8, true)
		draw_circle(end, 2.0, GOLD, true, -1.0, true)


# Moves the lit part of the bar and its glowing tip to where the loading has got to.
func _show() -> void:
	_lit.visible = progress > 0.0
	_tip.visible = progress > 0.0
	var left: Vector2 = size * BAR_LEFT
	var right: Vector2 = size * BAR_RIGHT
	_lit.position = left
	_lit.scale = Vector2(maxf((right.x - left.x) * progress, 0.01), 1.0)
	_tip.position = left.lerp(right, progress)
	_tip.scale = Vector2.ONE * (1.0 + 0.1 * sin(_time * 5.0))


# One unit long: [method _show] stretches it.
func _draw_lit() -> void:
	_lit.draw_rect(Rect2(0.0, -2.5, 1.0, 5.0), Color("#ef8125"))
	_lit.draw_rect(Rect2(0.0, -1.0, 1.0, 2.0), GOLD)


func _draw_tip() -> void:
	for radius: int in range(12, 1, -2):
		_tip.draw_circle(Vector2.ZERO, radius, Color(1, 0.5, 0.1, 0.14))
	_tip.draw_circle(Vector2.ZERO, 2.2, Color.WHITE, true, -1.0, true)


func _unhandled_input(event: InputEvent) -> void:
	if failed and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		get_tree().reload_current_scene()


## Where the painting is drawn to cover an area, centred, as the boot splash does.
static func cover(area: Vector2) -> Rect2:
	var extent: Vector2 = DUSK.get_size()
	extent *= maxf(area.x / extent.x, area.y / extent.y)
	return Rect2((area - extent) / 2.0, extent)


func _draw_painting() -> void:
	_painting.draw_texture_rect(DUSK, cover(_painting.size), false)
