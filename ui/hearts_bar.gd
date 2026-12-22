class_name HeartsBar
extends Control
## Glass hearts follow the duellist. Only the changing glass and the last
## ember move. All measurements are in the HUD's 480 by 270 design space.

const FULL: Texture2D = preload("res://assets/placeholder/hud/ember.svg")
const EMPTY: Texture2D = preload("res://assets/placeholder/hud/cold_glass.svg")
const SIZE: Vector2 = Vector2(14, 12.25)
const SPACING: float = 16.0
const CRACK_SECONDS: float = 0.45
const REFILL_SECONDS: float = 0.52

## How many half-hearts are drawn filled.
var shown_halves: int:
	get:
		return _hearts.halves if _hearts != null else 0

## Which heart (0 is the first) is showing its crack, or -1 for none.
var cracked_heart: int:
	get:
		return _cracked if _crack_left > 0.0 else -1

var _hearts: Hearts = null
## The half-hearts shown before the last change.
var _was: int = 0
var _cracked: int = -1
var _crack_left: float = 0.0
var _pulse: float = 0.0
var _refill_left: float = 0.0
var _refill_from: int = 0
var _rekindle: AudioStreamPlayer


func _ready() -> void:
	_rekindle = HearthUI.voice(self, preload("res://assets/audio/ui/rekindle.wav"))
	add_to_group(&"interface_preferences")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## Shows [param player]'s hearts, or hides if they have none to show.
func setup(player: Player3D) -> void:
	var duellist: Duellist = player.get_node_or_null("Duellist") as Duellist
	if duellist == null or duellist.hearts == null:
		hide()
		return
	_hearts = duellist.hearts
	_was = _hearts.halves
	_hearts.changed.connect(_on_hearts_changed)
	queue_redraw()


func refresh_interface() -> void:
	_crack_left = 0.0
	_refill_left = 0.0
	_pulse = PI * 0.5
	queue_redraw()


func _process(delta: float) -> void:
	if _hearts == null or GameSettings.steady_hud:
		return
	if _hearts.is_last_heart():
		_pulse = fmod(_pulse + delta * 4.0, TAU)
	elif _crack_left <= 0.0 and _refill_left <= 0.0:
		return
	_crack_left = maxf(_crack_left - delta, 0.0)
	_refill_left = maxf(_refill_left - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	if _hearts == null:
		return
	@warning_ignore("integer_division")
	var count: int = _hearts.max_halves / Hearts.HALVES_PER_HEART
	for heart: int in count:
		var at: Vector2 = Vector2(heart * SPACING, 0)
		if GameSettings.high_contrast:
			draw_circle(at + SIZE * 0.5, 7.8, HearthUI.INK, true, -1, true)
		if heart == 0 and _hearts.is_last_heart():
			var glow: float = 0.5 + 0.5 * sin(_pulse)
			for ring: int in 5:
				draw_circle(at + SIZE * 0.5, 6.0 + ring,
						Color(1, 0.52, 0.12, 0.04 + glow * 0.055), true, -1.0, true)
		var first: int = heart * Hearts.HALVES_PER_HEART
		for side: int in 2:
			var half_index: int = first + side
			var offset: Vector2 = at + Vector2(side * SIZE.x * 0.5, 0)
			if half_index >= shown_halves:
				_draw_piece(EMPTY, offset, side, 0.0, 1.0)
			elif _refill_left > 0.0 and half_index >= _refill_from:
				var line: float = _refill_left / REFILL_SECONDS
				_draw_piece(EMPTY, offset, side, 0.0, line)
				_draw_piece(FULL, offset, side, line, 1.0, Color(1, 1 + line * 1.8, 1))
			else:
				_draw_piece(FULL, offset, side, 0.0, 1.0)
		if heart == cracked_heart:
			_fracture(at)


# Use the same cut in glass and screen space so a refill never stretches the shape.
func _draw_piece(glass: Texture2D, at: Vector2, side: int, top: float, bottom: float,
		tint: Color = Color.WHITE) -> void:
	var part: Vector2 = Vector2(0.5, bottom - top)
	var source: Rect2 = Rect2(Vector2(side * 0.5, top) * glass.get_size(), part * glass.get_size())
	draw_texture_rect_region(glass, Rect2(at + Vector2(0, top * SIZE.y), part * SIZE), source, tint)


func _fracture(at: Vector2) -> void:
	var t: float = 1.0 - _crack_left / CRACK_SECONDS
	var gold: Color = Color(1, 0.87, 0.48, 1.0 - t)
	draw_polyline(PackedVector2Array([at + Vector2(8, 2), at + Vector2(7, 5),
			at + Vector2(10, 6), at + Vector2(9, 10)]), gold, 0.8, true)
	for i: int in 3:
		var travel: Vector2 = Vector2(3 + i * 2, 5 - i * 4) * t
		var spark: Vector2 = at + Vector2(10, 7) + travel + Vector2(0, 4 * t * t)
		draw_circle(spark, 0.72 - 0.5 * t, gold, true, -1.0, true)


## The heart (0 is the first) that a drop from [param was] to [param now]
## half-hearts took something from: the one holding the last half lost.
static func heart_hit(was: int, now: int) -> int:
	if now >= was:
		return -1
	@warning_ignore("integer_division")
	return now / Hearts.HALVES_PER_HEART


func _on_hearts_changed(halves: int) -> void:
	var hit: int = heart_hit(_was, halves)
	# A retry refills from zero. Only warmth regained while alive makes a sound.
	if halves > _was and _was > 0 and is_visible_in_tree() and modulate.a > 0.0:
		_rekindle.play()
	_refill_from = _was
	_was = halves
	if GameSettings.steady_hud:
		refresh_interface()
		return
	if hit >= 0:
		_cracked = hit
		_crack_left = CRACK_SECONDS
		_refill_left = 0.0
	else:
		_refill_left = REFILL_SECONDS
		_crack_left = 0.0
	queue_redraw()
