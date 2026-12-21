class_name CraftFeedback
extends Control
## The HUD's word on the crafts (#743). Work that earns XP has its "+12
## Cleaning" rise from where it was done, in the painted floating words the
## chopping board uses, with the craft's glyph, and a small brass ring shows
## for a few seconds how far the craft has come. Reaching a level brings a
## ribbon across the top with the craft's icon, a chime, and the lantern
## brightening.
##
## The ring and the ribbons wait for the player to be free: not in a
## conversation or cutscene, over a book or the pause screen, nor while the
## HUD is put away (a close-up, the family at supper). Their time only runs
## while they're on screen. Ribbons come one at a time, in order. A load
## gains nothing, so it shows nothing.
##
## [Hud3D] hands it the player and the crafts ([method setup]).

## The ribbon (Codex, our own art). Without it a slate band is drawn.
const RIBBON_PATH: String = "res://assets/placeholder/crafts/ribbon.png"
## Where the brass medallion on the ribbon is, as fractions of the ribbon.
const MEDALLION: Rect2 = Rect2(0.114, 0.167, 0.125, 0.667)
## Where the words go on the ribbon, as fractions of it.
const BAND: Rect2 = Rect2(0.28, 0.14, 0.58, 0.72)
const CHIME: AudioStream = preload("res://assets/audio/combat/charged.tres")
const TITLE_FONT: Font = preload("res://assets/fonts/title_font.tres")
const SLATE: Color = Color(0.17, 0.23, 0.25)
## How long the ring and a ribbon stay, and fade, in seconds on screen.
const RING_SECONDS: float = 3.0
const RIBBON_SECONDS: float = 3.4
const FADE_SECONDS: float = 0.45
## The ring's radius and the gap to the screen's corner, in HUD pixels.
const RING_RADIUS: float = 9.0
const RING_MARGIN: float = 8.0
## The ribbon's width, in HUD pixels, and its gap from the top.
const RIBBON_WIDTH: float = 200.0
const RIBBON_TOP: float = 8.0

## A level waiting for its ribbon.
class Pending:
	var craft: StringName
	var level: int

	func _init(which: StringName, reached: int) -> void:
		craft = which
		level = reached


var _player: Player3D = null
var _crafts: Crafts = null
var _pause: PauseScreen = null
var _waiting: Array[Pending] = []
## The ribbon on show, or null, how long it has been up, and whether its
## chime has sounded (it shows again if something interrupts it).
var _ribbon: Pending = null
var _ribbon_age: float = 0.0
var _rang: bool = false
var _ribbon_art: Texture2D = null
## The craft the ring is for (&"" when it's not showing), how far round it
## was and is now, and how long it has been up.
var _ring_craft: StringName = &""
var _ring_from: float = 0.0
var _ring_to: float = 0.0
var _ring_age: float = 0.0
var _chime: AudioStreamPlayer = null


func _ready() -> void:
	# Runs while paused too, only to clear itself: nothing counts down then,
	# since the player isn't free.
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(RIBBON_PATH):
		_ribbon_art = load(RIBBON_PATH) as Texture2D
	_chime = AudioStreamPlayer.new()
	_chime.stream = CHIME
	_chime.volume_db = -4.0
	_chime.pitch_scale = 0.84
	add_child(_chime)


## Shows [param crafts] for [param player], who must be free before a ring
## or ribbon shows, as [param pause] judges it.
func setup(player: Player3D, crafts: Crafts, pause: PauseScreen) -> void:
	if _crafts != null:
		_crafts.xp_gained.disconnect(_on_xp_gained)
		_crafts.levelled_up.disconnect(_on_levelled_up)
		_crafts.restored.disconnect(_on_restored)
	_player = player
	_crafts = crafts
	_pause = pause
	_crafts.xp_gained.connect(_on_xp_gained)
	_crafts.levelled_up.connect(_on_levelled_up)
	_crafts.restored.connect(_on_restored)


## Whether the player is free for a ring or ribbon to show now.
func is_free() -> bool:
	var layer: CanvasLayer = get_parent() as CanvasLayer
	if layer != null and not layer.visible:
		return false
	return is_visible_in_tree() and _pause != null and _pause.can_open()


## The ribbon on show: the craft and level, or an empty array.
func ribbon_on_show() -> Array:
	return [_ribbon.craft, _ribbon.level] if _ribbon != null and is_free() else []


## How many ribbons are waiting their turn, besides any on show.
func ribbons_waiting() -> int:
	return _waiting.size()


## The craft the ring is showing, or &"" when it isn't.
func ring_on_show() -> StringName:
	return _ring_craft if is_free() else &""


func _process(delta: float) -> void:
	var free: bool = is_free()
	if _ring_craft != &"" and free:
		_ring_age += delta
		if _ring_age >= RING_SECONDS + FADE_SECONDS:
			_ring_craft = &""
	if _ribbon == null and free and not _waiting.is_empty():
		_ribbon = _waiting.pop_front()
		_ribbon_age = 0.0
		_rang = false
	if _ribbon != null:
		if not free:
			# Interrupted: it starts again, quietly, once the player is free.
			_ribbon_age = 0.0
		else:
			if not _rang:
				_ring_in()
			_ribbon_age += delta
			if _ribbon_age >= RIBBON_SECONDS + FADE_SECONDS:
				_ribbon = null
	queue_redraw()


func _on_xp_gained(craft: StringName, amount: int, where: Vector3) -> void:
	var known: Craft = _crafts.craft(craft)
	if known == null:
		return
	var at: Vector3 = where
	if at == Crafts.NOWHERE and is_instance_valid(_player):
		at = _player.global_position + Vector3.UP * 1.9
	var world: Node = _player.get_parent() if is_instance_valid(_player) else null
	if world != null and at != Crafts.NOWHERE:
		var words: DamageNumber = DamageNumber.spawn_words(world, at,
				"+%d %s" % [amount, known.display_name], known.colour, false, known.glyph)
		words.lifetime = 1.6
		words.rise = 0.45
	var total: int = _crafts.xp(craft)
	var before: float = _crafts.progress_at(craft, total - amount)
	var levelled: bool = known.level_for(total - amount) < known.level_for(total)
	_ring_from = before if _ring_craft != craft else _ring_shown()
	_ring_to = 1.0 if levelled else _crafts.progress(craft)
	_ring_craft = craft
	_ring_age = 0.0


func _on_levelled_up(craft: StringName, level: int) -> void:
	_waiting.append(Pending.new(craft, level))


# A save or a new game: nothing was gained, so nothing waits to be shown.
func _on_restored() -> void:
	_waiting.clear()
	_ribbon = null
	_ring_craft = &""


func _ring_in() -> void:
	_rang = true
	_chime.play()
	var spirit: LanternSpirit = _player.get_node_or_null(^"LanternSpirit") as LanternSpirit \
			if is_instance_valid(_player) else null
	if spirit != null:
		spirit.excite()


# How far round the ring is drawn now, as it fills from before to after.
func _ring_shown() -> float:
	var t: float = clampf(_ring_age / 0.7, 0.0, 1.0)
	return lerpf(_ring_from, _ring_to, 1.0 - pow(1.0 - t, 3.0))


func _fade(age: float, seconds: float) -> float:
	return clampf(age / 0.25, 0.0, 1.0) * clampf((seconds + FADE_SECONDS - age) / FADE_SECONDS,
			0.0, 1.0)


func _draw() -> void:
	if not is_free():
		return
	if _ring_craft != &"":
		_draw_ring()
	if _ribbon != null:
		_draw_ribbon()


# A small brass ring in the bottom-right corner, the craft's glyph inside and
# its progress round the rim.
func _draw_ring() -> void:
	var known: Craft = _crafts.craft(_ring_craft)
	var alpha: float = _fade(_ring_age, RING_SECONDS)
	var centre: Vector2 = size - Vector2.ONE * (RING_MARGIN + RING_RADIUS)
	var edge: Color = Color(InventoryScreen.EDGE, 0.85 * alpha)
	draw_circle(centre, RING_RADIUS + 1.5, Color(SLATE, 0.8 * alpha), true, -1.0, true)
	draw_arc(centre, RING_RADIUS, 0.0, TAU, 40, edge, 3.5, true)
	draw_arc(centre, RING_RADIUS, 0.0, TAU, 40,
			Color(InventoryScreen.BRASS.darkened(0.55), alpha), 2.0, true)
	var shown: float = _ring_shown()
	if shown > 0.0:
		draw_arc(centre, RING_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * shown, 40,
				Color(PauseSystemPage.GOLD, alpha), 2.0, true)
	if known != null and known.glyph != null:
		var side: float = RING_RADIUS * 1.35
		draw_texture_rect(known.glyph, Rect2(centre - Vector2.ONE * side / 2.0,
				Vector2.ONE * side), false, Color(1.0, 1.0, 1.0, alpha))


# The ribbon across the top: the craft's icon in its medallion, its name and
# the level reached.
func _draw_ribbon() -> void:
	var known: Craft = _crafts.craft(_ribbon.craft)
	var alpha: float = _fade(_ribbon_age, RIBBON_SECONDS)
	var drop: float = (1.0 - clampf(_ribbon_age / 0.3, 0.0, 1.0)) * -6.0
	var tall: float = RIBBON_WIDTH / 3.0
	if _ribbon_art != null:
		tall = RIBBON_WIDTH * _ribbon_art.get_height() / _ribbon_art.get_width()
	var box: Rect2 = Rect2(Vector2((size.x - RIBBON_WIDTH) / 2.0, RIBBON_TOP + drop),
			Vector2(RIBBON_WIDTH, tall))
	var tint: Color = Color(1.0, 1.0, 1.0, alpha)
	if _ribbon_art != null:
		draw_texture_rect(_ribbon_art, box, false, tint)
	else:
		draw_rect(box, Color(SLATE, alpha))
		draw_rect(box, Color(InventoryScreen.BRASS, alpha), false, 1.0)
	var medallion: Rect2 = Rect2(box.position + MEDALLION.position * box.size,
			MEDALLION.size * box.size)
	if known != null and known.icon != null:
		var side: float = minf(medallion.size.x, medallion.size.y) * 1.05
		draw_texture_rect(known.icon, Rect2(medallion.get_center() - Vector2.ONE * side / 2.0,
				Vector2.ONE * side), false, tint)
	var band: Rect2 = Rect2(box.position + BAND.position * box.size, BAND.size * box.size)
	var name_size: int = 11
	var level_size: int = 8
	var ink: Color = Color(InventoryScreen.CREAM, alpha)
	var title: String = known.display_name if known != null else String(_ribbon.craft)
	draw_string_outline(TITLE_FONT, Vector2(band.position.x, band.get_center().y - 1.0), title,
			HORIZONTAL_ALIGNMENT_CENTER, band.size.x, name_size, 2,
			Color(InventoryScreen.EDGE, 0.7 * alpha))
	draw_string(TITLE_FONT, Vector2(band.position.x, band.get_center().y - 1.0), title,
			HORIZONTAL_ALIGNMENT_CENTER, band.size.x, name_size, ink)
	draw_string(TITLE_FONT, Vector2(band.position.x, band.get_center().y + level_size + 1.0),
			"Level %d" % _ribbon.level, HORIZONTAL_ALIGNMENT_CENTER, band.size.x, level_size,
			Color(PauseSystemPage.GOLD, alpha))
