class_name PurseChip
extends CanvasLayer
## Shows the purse: the count in the bottom right corner all the while you play,
## and a chip at the top right when it changes (#300), "+3  (5 coins)", that
## fades in, holds a moment and fades away.
##
## Display only: it listens to [signal Pockets.coins_changed] and draws its
## labels and panels in code.

## The group every chip is in, so a shop window can hide them while it is open.
const GROUP: StringName = &"purse_chips"

## How long it takes to fade in and to fade out, and how long it holds, in
## seconds.
@export var fade_seconds: float = 0.25
@export var hold_seconds: float = 2.4

## The pockets shown. Tests set their own before adding it; otherwise
## [code]Game.pockets[/code].
var pockets: Pockets = null

## The text on the chip now (what a test reads).
var text: String:
	get:
		return _label.text

var _label: Label = Label.new()
var _panel: PanelContainer = PanelContainer.new()
var _tween: Tween = null
var _count: Label = Label.new()
var _count_panel: PanelContainer = PanelContainer.new()
var _announcing: bool = false

## What the count in the corner says now (what a test reads).
var count_text: String:
	get:
		return _count.text


func _ready() -> void:
	layer = 20
	add_to_group(GROUP)
	if pockets == null:
		pockets = Game.pockets
	var box: StyleBoxFlat = HearthUI.panel(HearthUI.INK, HearthUI.BRASS, 5, 2)
	box.set_content_margin_all(3)
	box.content_margin_left = 6
	box.content_margin_right = 6
	_panel.add_theme_stylebox_override(&"panel", box)
	HearthUI.caption(_label)
	_label.add_theme_color_override(&"font_color", HearthUI.GOLD)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	# Below the action prompt's lines, which have the corner.
	_panel.offset_top = 56.0
	_panel.offset_right = -6.0
	_panel.modulate.a = 0.0
	add_child(_panel)
	_count_panel.add_theme_stylebox_override(&"panel", box)
	_count_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HearthUI.caption(_count)
	_count.add_theme_color_override(&"font_color", HearthUI.GOLD)
	_count_panel.add_child(_count)
	_count_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_count_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_count_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_count_panel.offset_right = -6.0
	_count_panel.offset_bottom = -5.0
	add_child(_count_panel)
	_count.text = _coins(pockets.coins)
	pockets.coins_changed.connect(_on_coins_changed)


# Whatever pauses the game takes the screen, and _process stops with it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_count_panel.hide()


# Long action descriptions can wrap. Follow their lower edge only while
# the purse is on screen, including during device changes.
func _process(_delta: float) -> void:
	_count_panel.visible = _in_play()
	if not _announcing:
		return
	var top: float = 56.0
	for node: Node in get_tree().get_nodes_in_group(&"hud_actions"):
		var actions: Control = node as Control
		if actions.get_viewport() == get_viewport() and actions.is_visible_in_tree():
			top = maxf(top, actions.get_global_rect().end.y + 5.0)
	_panel.position.y = top


# The count steps aside with the toolbar: for talk, cutscenes, books and pausing.
func _in_play() -> bool:
	var hud: Hud3D = get_tree().get_first_node_in_group(Hud3D.GROUP) as Hud3D
	return hud == null or (hud.visible and hud.shows_play_parts())


static func _coins(coins: int) -> String:
	return "%d %s" % [coins, "coin" if coins == 1 else "coins"]


## The words for a change of [param change] to [param coins]: "+3  (5 coins)".
static func describe(coins: int, change: int) -> String:
	var sign_text: String = "+" if change > 0 else "-"
	return "%s%d  (%s)" % [sign_text, absi(change), _coins(coins)]


## Whether the chip is showing at all now.
func is_showing() -> bool:
	return _panel.modulate.a > 0.01


## Whether the count in the corner is showing now.
func is_counting() -> bool:
	return _count_panel.visible


func _on_coins_changed(coins: int, change: int) -> void:
	_count.text = _coins(coins)
	if change == 0:
		return
	_label.text = describe(coins, change)
	if _tween != null:
		_tween.kill()
	_announcing = true
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, fade_seconds)
	_tween.tween_interval(hold_seconds)
	_tween.tween_property(_panel, "modulate:a", 0.0, fade_seconds * 2.0)
	_tween.tween_callback(func() -> void: _announcing = false)
