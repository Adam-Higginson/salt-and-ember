class_name PauseSystemPage
extends Control
## Page two of the [PauseScreen], the ship's business: how loud the game is,
## fullscreen, and leaving. It's the painted board of page one with a slate
## pinned over it.
##
## It only asks to leave; [PauseScreen] decides whether and how.

signal title_requested
signal desktop_requested

## The slate, and the board under it (kept in the private art repo). Without
## them placeholder wood and a plain slate are drawn.
const SLATE_PATH: String = "res://assets/third_party/ui/pause_slate.png"
## Where the slate sits, as fractions of the board.
const SLATE_AREA: Rect2 = Rect2(0.1312, 0.0138, 0.7147, 0.6215)
const SLATE: Color = Color(0.16, 0.19, 0.24)

var _slate: Texture2D = null

@onready var _board: Panel = %Board
@onready var _volume: HSlider = %Volume
@onready var _fullscreen: Button = %Fullscreen
@onready var _quit_title: Button = %QuitToTitle
@onready var _quit_desktop: Button = %QuitToDesktop


func _ready() -> void:
	_dress()
	_board.draw.connect(_draw_board)
	_volume.value_changed.connect(GameSettings.set_volume)
	_fullscreen.pressed.connect(func() -> void:
		GameSettings.toggle_fullscreen()
		_show_fullscreen())
	_quit_title.pressed.connect(func() -> void: title_requested.emit())
	_quit_desktop.pressed.connect(func() -> void: desktop_requested.emit())


## Shows the settings as they are now, with the first of them ready to work.
func bring_out() -> void:
	show()
	_volume.set_value_no_signal(GameSettings.volume())
	_show_fullscreen()
	_volume.grab_focus()


func _show_fullscreen() -> void:
	_fullscreen.text = "Fullscreen: %s" % ("on" if GameSettings.is_fullscreen() else "off")


func _dress() -> void:
	var back: StyleBoxTexture = StyleBoxTexture.new()
	if ResourceLoader.exists(InventoryScreen.ART_PATH):
		back.texture = load(InventoryScreen.ART_PATH) as Texture2D
		_board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		back.texture = InventoryScreen.WOOD
		back.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.modulate_color = InventoryScreen.WOOD_TINT
	_board.add_theme_stylebox_override(&"panel", back)
	if ResourceLoader.exists(SLATE_PATH):
		_slate = load(SLATE_PATH) as Texture2D


func _draw_board() -> void:
	if not ResourceLoader.exists(InventoryScreen.ART_PATH):
		InventoryScreen.draw_trim(_board)
	var area: Rect2 = Rect2(SLATE_AREA.position * _board.size, SLATE_AREA.size * _board.size)
	if _slate != null:
		_board.draw_texture_rect(_slate, area, false)
		return
	_board.draw_rect(area, SLATE)
	_board.draw_rect(area, InventoryScreen.EDGE, false, 3.0)
	_board.draw_rect(area.grow(-2.5), InventoryScreen.BRASS.darkened(0.35), false, 1.0)
