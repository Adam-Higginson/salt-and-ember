class_name SupperList
extends Control
## The three things for Gran's stew, on scraps of paper under the journal's
## icons (#862): the fish, the spice and the thyme, each ticked as you get it.
## They stay up while you explore, until you have all three. The fish and the
## thyme are the drawings from the journal's supper page.
##
## The game keeps no checklists on screen otherwise. This is the first thing a
## new player is asked to do, and a note that faded left them lost.
##
## Display only: [Shopping] says what is got. Measurements are in the HUD's 480
## by 270 design space.

const Shopping = preload("res://scripts/intro/shopping.gd")
const HERRING: Texture2D = preload("res://assets/journal/list_herring.png")
const THYME: Texture2D = preload("res://assets/journal/list_thyme.png")
## Nobody has drawn the spice, so it is a photograph of the packet.
const SPICE: Item = preload("res://data/items/spice_packet.tres")
const COUNT: int = 3
## Under the hearts, the coins and the journal's icons.
const PLACE: Vector2 = Vector2(6, 67)
const CARD: Vector2 = Vector2(31, 23)
const GAP: float = 3.0
const PAPER: Color = Color("fbe0c3")
const PAPER_EDGE: Color = Color("3a261bd9")
const TICK: Color = Color("1f7a4d")
const TICK_EDGE: Color = Color("fff4e2")
## How long a new tick takes to settle, and how long all three stay up at the
## end, in seconds.
const SETTLE: float = 0.5
const LINGER: float = 4.0

## Which are got: the fish, the spice, the thyme.
var got: Array[bool] = [false, false, false]

var _icons: ItemIcons = null
var _fresh: Array[float] = [0.0, 0.0, 0.0]
var _left: float = 0.0


func _ready() -> void:
	name = "SupperList"
	position = PLACE
	size = Vector2(COUNT * (CARD.x + GAP) - GAP, CARD.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()


## Takes its pictures from [param icons], the toolbar's own.
func setup(icons: ItemIcons) -> void:
	_icons = icons
	_icons.icon_made.connect(func(_key: String) -> void: queue_redraw())


## Whether [param state] still has something to fetch for supper.
static func is_wanted(state: DialogueState) -> bool:
	return state.is_set(&"home_family_supper") and not _is_cooking(state) \
			and not (Shopping.is_done(state) and Shopping.has_thyme(state))


## Reads what is got from [param state]. [param at_once] is for a voyage just
## loaded: nothing is new, so nothing swells or lingers.
func refresh(state: DialogueState, at_once: bool = false) -> void:
	var now: Array[bool] = [
		Shopping.has_herring(state), Shopping.has_spice(state), Shopping.has_thyme(state)
	]
	for i: int in now.size():
		if at_once or not now[i]:
			_fresh[i] = 0.0
		elif not got[i]:
			_fresh[i] = SETTLE
	got = now
	if is_wanted(state):
		_left = LINGER
	elif at_once or _is_cooking(state):
		_left = 0.0
	queue_redraw()


## Called every frame. Its time only runs while it can be seen, so the last
## tick isn't missed behind a conversation.
func step(state: DialogueState, exploring: bool, delta: float) -> void:
	visible = exploring and _left > 0.0
	if not visible:
		return
	if not is_wanted(state):
		_left -= delta
	modulate.a = clampf(_left, 0.0, 1.0)
	for i: int in _fresh.size():
		if _fresh[i] > 0.0:
			_fresh[i] = maxf(0.0, _fresh[i] - delta)
			queue_redraw()


static func _is_cooking(state: DialogueState) -> bool:
	return state.is_set(&"home_supper_cut") or state.is_set(&"home_supper_served")


func _draw() -> void:
	for i: int in COUNT:
		var card: Rect2 = Rect2(Vector2(i * (CARD.x + GAP), 0.0), CARD)
		draw_rect(card.grow(0.75), PAPER_EDGE)
		draw_rect(card, PAPER)
		var picture: Texture2D = [HERRING, null, THYME][i]
		if i == 1 and _icons != null:
			picture = _icons.icon_for_item(ItemInstance.new(SPICE))
		if picture != null:
			var room: Vector2 = card.size - Vector2.ONE * 2.0
			var shape: Vector2 = picture.get_size()
			shape *= minf(room.x / shape.x, room.y / shape.y)
			draw_texture_rect(picture, Rect2(card.get_center() - shape * 0.5, shape), false,
					Color(1, 1, 1, 0.55) if got[i] else Color.WHITE)
		if got[i]:
			_draw_tick(card, 1.0 + 0.6 * _fresh[i] / SETTLE)


func _draw_tick(box: Rect2, swell: float) -> void:
	var middle: Vector2 = box.get_center()
	var points: PackedVector2Array = PackedVector2Array([
		middle + Vector2(-5.5, 0.5) * swell,
		middle + Vector2(-1.5, 4.5) * swell,
		middle + Vector2(6.0, -5.0) * swell,
	])
	draw_polyline(points, TICK_EDGE, 4.5 * swell, true)
	draw_polyline(points, TICK, 2.4 * swell, true)
