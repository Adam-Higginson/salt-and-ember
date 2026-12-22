class_name PurseChip
extends CanvasLayer
## Shows the purse simply, only when it changes (#300): a small chip at the top
## right, "+3  (5 coins)", that fades in, holds a moment and fades away. No
## always-on counter: the coins aren't a toolbar item, and there's nothing to
## buy yet.
##
## Display only: it listens to [signal Pockets.coins_changed] and draws its
## label and panel in code.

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
	set_process(false)
	_panel.add_child(_label)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	# Below the action prompt's lines, which have the corner.
	_panel.offset_top = 56.0
	_panel.offset_right = -6.0
	_panel.modulate.a = 0.0
	add_child(_panel)
	pockets.coins_changed.connect(_on_coins_changed)


# Long action descriptions can wrap. Follow their lower edge only while
# the purse is on screen, including during device changes.
func _process(_delta: float) -> void:
	var top: float = 56.0
	for node: Node in get_tree().get_nodes_in_group(&"hud_actions"):
		var actions: Control = node as Control
		if actions.get_viewport() == get_viewport() and actions.is_visible_in_tree():
			top = maxf(top, actions.get_global_rect().end.y + 5.0)
	_panel.position.y = top


## The words for a change of [param change] to [param coins]: "+3  (5 coins)".
static func describe(coins: int, change: int) -> String:
	var unit: String = "coin" if coins == 1 else "coins"
	var sign_text: String = "+" if change > 0 else "-"
	return "%s%d  (%d %s)" % [sign_text, absi(change), coins, unit]


## Whether the chip is showing at all now.
func is_showing() -> bool:
	return _panel.modulate.a > 0.01


func _on_coins_changed(coins: int, change: int) -> void:
	if change == 0:
		return
	_label.text = describe(coins, change)
	if _tween != null:
		_tween.kill()
	set_process(true)
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, fade_seconds)
	_tween.tween_interval(hold_seconds)
	_tween.tween_property(_panel, "modulate:a", 0.0, fade_seconds * 2.0)
	_tween.tween_callback(set_process.bind(false))
