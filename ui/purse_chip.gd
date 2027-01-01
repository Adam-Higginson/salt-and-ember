class_name PurseChip
extends CanvasLayer
## Shows the purse: a piece of Tideglass and how many you have, in the top left under your
## hearts, when they change, at a shop's counter and when you ask to see the HUD
## ([HudPresence]). When it changes (#300) the coin swells and "+3" shows beside
## the count for a moment.
##
## Display only: it listens to [signal Pockets.coins_changed] and draws its
## coin and labels in code. Measurements are in the HUD's 480 by 270 design space.

## The group every chip is in, so a shop window can hide them while it is open.
const GROUP: StringName = &"purse_chips"

const COIN: Texture2D = preload("res://assets/placeholder/hud/tideglass.png")
const COIN_SIZE: Vector2 = Vector2(15, 15)
## Under the hearts, and over the journal's icons.
const PLACE: Vector2 = Vector2(5.5, 21)
const FONT_SIZE: int = 12
## How much the coin swells when coins come or go.
const SWELL: float = 1.35

## How long the change takes to fade in and to fade out, and how long it holds,
## in seconds.
@export var fade_seconds: float = 0.25
@export var hold_seconds: float = 2.4

## The pockets shown. Tests set their own before adding it; otherwise
## [code]Game.pockets[/code].
var pockets: Pockets = null

## What it says changed (what a test reads).
var text: String:
	get:
		return _change.text

## What the count says now (what a test reads).
var count_text: String:
	get:
		return _count.text

var _row: HBoxContainer = HBoxContainer.new()
var _coin: TextureRect = TextureRect.new()
var _count: Label = Label.new()
var _change: Label = Label.new()
var _tween: Tween = null
var _announcing: bool = false


func _ready() -> void:
	layer = 20
	add_to_group(GROUP)
	if pockets == null:
		pockets = Game.pockets
	_row.position = PLACE
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override(&"separation", 3)
	add_child(_row)
	_coin.texture = COIN
	_coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin.custom_minimum_size = COIN_SIZE
	_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_coin.pivot_offset = COIN_SIZE * 0.5
	_row.add_child(_coin)
	for label: Label in [_count, _change]:
		HearthUI.caption(label)
		label.add_theme_font_size_override(&"font_size", FONT_SIZE)
		label.add_theme_constant_override(&"outline_size", 4)
		_row.add_child(label)
	_change.add_theme_color_override(&"font_color", HearthUI.GOLD)
	_change.modulate.a = 0.0
	_count.text = str(pockets.coins)
	pockets.coins_changed.connect(_on_coins_changed)


# Whatever pauses the game takes the screen, and _process stops with it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_row.hide()


# You are mostly paid in the middle of a talk, so a change shows then too.
func _process(_delta: float) -> void:
	_row.visible = _announcing or _in_play()
	var hud: Hud3D = _hud()
	_row.modulate.a = 1.0 if _announcing or hud == null \
			else hud.presence.strength(HudPresence.Part.COINS)


# The count steps aside with the toolbar: for talk, cutscenes, books and pausing.
func _in_play() -> bool:
	var hud: Hud3D = _hud()
	return hud == null or (hud.visible and hud.shows_play_parts())


func _hud() -> Hud3D:
	return get_tree().get_first_node_in_group(Hud3D.GROUP) as Hud3D


## The words for a change of [param change] coins: "+3" or "-2".
static func describe(change: int) -> String:
	return "%+d" % change


## Whether what changed is showing now.
func is_showing() -> bool:
	return _change.modulate.a > 0.01


## Whether the count is showing now.
func is_counting() -> bool:
	return _row.visible


func _on_coins_changed(coins: int, change: int) -> void:
	_count.text = str(coins)
	if change == 0:
		return
	_change.text = describe(change)
	var hud: Hud3D = _hud()
	if hud != null:
		# Past the end of what follows, so the count fades rather than vanishing.
		hud.presence.wake(HudPresence.Part.COINS, fade_seconds * 4.0 + hold_seconds + 0.5)
	if _tween != null:
		_tween.kill()
	_announcing = true
	_coin.scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(_change, "modulate:a", 1.0, fade_seconds)
	if not GameSettings.steady_hud:
		_tween.parallel().tween_property(_coin, "scale", Vector2.ONE * SWELL, fade_seconds * 0.6)
		_tween.tween_property(_coin, "scale", Vector2.ONE, fade_seconds)
	_tween.tween_interval(hold_seconds)
	_tween.tween_property(_change, "modulate:a", 0.0, fade_seconds * 2.0)
	_tween.tween_callback(func() -> void: _announcing = false)
