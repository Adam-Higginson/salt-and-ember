class_name StaminaRing
extends Control
## The ring of breath beside the player as they sprint (#1182), as in Breath of the Wild: a
## lantern's fuse in a brass rim, an ember at the end that's burning. It runs down clockwise, burns
## red when it's nearly gone, and breaks into dashes while they are winded, so it never depends on colour alone. Full, it goes away.
##
## Display only: the breath is the player's [Stamina].
## Measured in the HUD's 480 by 270 design space.

const RIM: Texture2D = preload("res://assets/placeholder/hud/breath_ring.svg")
## The rim's outside, and the middle of the groove the light runs in, as a share of it.
const RADIUS: float = 11.0
const GROOVE: float = 0.79
const THICK: float = 1.7
## Where it stands from the player's feet, in metres: to the right of the view, by the shoulder.
const ASIDE: float = 0.62
const HIGH: float = 1.05
## The furthest it stands from them on the screen, however near the camera comes.
const FURTHEST: float = 52.0
## How long it stays once it's full, and how fast it comes and goes.
const LINGERS: float = 0.35
const FADE: float = 6.0
const LOW: Color = Color("ff3d1c")
const DASHES: int = 10
## How long it throbs when there isn't the breath for what was asked, in seconds.
const REFUSES: float = 0.35

var player: Player3D
## Set while they swim, when something else moves their body (see [ReefSwimmer]).
var afloat: bool = false

var _time: float = 0.0
var _full_for: float = LINGERS
var _refused: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2.ONE * (RADIUS + 3.0) * 2.0
	modulate.a = 0.0


func setup(who: Player3D) -> void:
	player = who
	player.stamina.refused.connect(func() -> void: _refused = REFUSES)


## Whether there's anything to show: some of it spent, and the player on their own feet or swimming.
func is_wanted() -> bool:
	return player != null \
			and (afloat or (player.controls_enabled and player.is_physics_processing())) \
			and (not player.stamina.is_full() or _full_for < LINGERS)


func _process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	_refused = maxf(_refused - delta, 0.0)
	_full_for = _full_for + delta if player.stamina.is_full() else 0.0
	modulate.a = move_toward(modulate.a, 1.0 if is_wanted() else 0.0, FADE * delta)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if modulate.a <= 0.0 or camera == null:
		return
	var middle: Vector3 = player.get_global_transform_interpolated().origin + Vector3.UP * HIGH
	if camera.is_position_behind(middle):
		modulate.a = 0.0
		return
	var room: Vector2 = get_viewport_rect().size - size
	var at: Vector2 = camera.unproject_position(middle)
	at.x += minf(camera.unproject_position(middle + camera.global_basis.x * ASIDE).x - at.x, FURTHEST)
	position = (at - size * 0.5).clamp(Vector2.ZERO, room)
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var stamina: Stamina = player.stamina
	var middle: Vector2 = size * 0.5
	if GameSettings.high_contrast:
		draw_arc(middle, RADIUS * GROOVE, 0.0, TAU, 48, HearthUI.INK, RADIUS * 0.6, true)
	draw_texture_rect(RIM, Rect2(middle - Vector2.ONE * RADIUS, Vector2.ONE * RADIUS * 2.0),
			false)
	var light: Color = LOW if stamina.is_winded or stamina.is_low() else HearthUI.GOLD
	# What's gone is cut from the top, clockwise.
	var from: float = -PI * 0.5 + TAU * (1.0 - stamina.left)
	if stamina.is_winded:
		for dash: int in DASHES:
			var starts: float = -PI * 0.5 + TAU * (dash + 0.2) / DASHES
			var ends: float = -PI * 0.5 + TAU * (dash + 0.8) / DASHES
			# All of them dimly, so the moment it's empty still burns red and shows
			# how far there is to go.
			draw_arc(middle, RADIUS * GROOVE, starts, ends, 8, Color(light, lerpf(0.35, 1.0, _refused / REFUSES)),
					THICK * (1.0 + _refused / REFUSES), true)
			starts = maxf(starts, from)
			if ends > starts:
				_burn(middle, starts, ends, light, 0.0)
		return
	var swell: float = 0.0
	if stamina.is_low() and not GameSettings.steady_hud:
		swell = 0.5 + 0.5 * sin(_time * 14.0)
	_burn(middle, from, PI * 1.5, light, swell)
	if not stamina.is_full():
		HearthUI.ember(self, middle + Vector2.from_angle(from) * RADIUS * GROOVE,
				1.2 + 0.5 * swell)


# A length of the light in the groove, with its glow, brighter at the core.
func _burn(middle: Vector2, from: float, to: float, light: Color, swell: float) -> void:
	var out: float = RADIUS * GROOVE
	draw_arc(middle, out, from, to, 48, Color(light, 0.35), THICK + 1.6 + swell * 2.0, true)
	draw_arc(middle, out, from, to, 48, light, THICK, true)
	draw_arc(middle, out, from, to, 48, Color(HearthUI.IVORY, 0.6), 0.5, true)
