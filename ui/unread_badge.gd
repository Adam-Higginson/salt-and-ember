class_name UnreadBadge
extends TextureRect
## A little picture under the hearts that says the journal has something new
## (#844): the book for new writing, the pot for a new recipe. It waits there
## until the page is read, and [method flash] draws the eye to it at first.

const SIZE: Vector2 = Vector2(24, 24)
## Seconds a flash lasts, and how many times it swells in that time.
const FLASH_SECONDS: float = 5.0
const SWELLS: int = 6
const SWELL_SCALE: float = 0.4
const SWELL_LIGHT: float = 0.7

var _left: float = 0.0


static func make(badge_name: String, picture: Texture2D) -> UnreadBadge:
	var badge: UnreadBadge = UnreadBadge.new()
	badge.name = badge_name
	badge.texture = picture
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size = SIZE
	badge.pivot_offset = SIZE * 0.5
	badge.hide()
	return badge


## Swells and brightens a few times. Its time only runs while the badge can be
## seen, so a recipe learned in a conversation or a film still flashes after it.
func flash() -> void:
	_left = FLASH_SECONDS


func is_flashing() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	if _left <= 0.0 or not is_visible_in_tree():
		return
	_left = maxf(0.0, _left - delta)
	var swell: float = absf(sin(PI * SWELLS * _left / FLASH_SECONDS))
	scale = Vector2.ONE * (1.0 + SWELL_SCALE * swell)
	var light: float = 1.0 + SWELL_LIGHT * swell
	self_modulate = Color(light, light, light)
