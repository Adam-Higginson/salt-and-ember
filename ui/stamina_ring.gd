class_name StaminaRing
extends Control
## The ring of breath beside the player as they sprint (#1182), as in Breath of the Wild. It
## runs down clockwise, burns red when it's nearly gone, and breaks into dashes while they are
## winded, so it never depends on colour alone. Full, it goes away.
##
## Display only: the breath is the player's [Stamina].
## Measured in the HUD's 480 by 270 design space.

const RADIUS: float = 8.0
const THICK: float = 3.0
## Where it stands from the player's feet, in metres: to the right of the view, by the shoulder.
const ASIDE: float = 0.62
const HIGH: float = 1.3
## How long it stays once it's full, and how fast it comes and goes.
const LINGERS: float = 0.35
const FADE: float = 6.0
const LOW: Color = Color("ff3d1c")
const DASHES: int = 10

var player: Player3D

var _time: float = 0.0
var _full_for: float = LINGERS


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ONE * (RADIUS + THICK) * 2.0
	modulate.a = 0.0


func setup(who: Player3D) -> void:
	player = who


## Whether there's anything to show: some of it spent, and the player on their own feet.
func is_wanted() -> bool:
	return player != null and player.controls_enabled and player.is_physics_processing() \
			and (not player.stamina.is_full() or _full_for < LINGERS)


func _process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	_full_for = _full_for + delta if player.stamina.is_full() else 0.0
	modulate.a = move_toward(modulate.a, 1.0 if is_wanted() else 0.0, FADE * delta)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if modulate.a <= 0.0 or camera == null:
		return
	var at: Vector3 = player.get_global_transform_interpolated().origin \
			+ Vector3.UP * HIGH + camera.global_basis.x * ASIDE
	if camera.is_position_behind(at):
		modulate.a = 0.0
		return
	var room: Vector2 = get_viewport_rect().size - size
	position = (camera.unproject_position(at) - size * 0.5).clamp(Vector2.ZERO, room)
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var stamina: Stamina = player.stamina
	var middle: Vector2 = size * 0.5
	var backing: float = 1.0 if GameSettings.high_contrast else 0.62
	draw_arc(middle, RADIUS, 0.0, TAU, 48, Color(HearthUI.INK, backing), THICK + 1.6, true)
	var light: Color = LOW if stamina.is_winded or stamina.is_low() else HearthUI.GOLD
	var thick: float = THICK
	if stamina.is_low() and not stamina.is_winded and not GameSettings.steady_hud:
		thick += 0.5 + 0.5 * sin(_time * 14.0)
	if stamina.left <= 0.0:
		return
	# What's gone is cut from the top, clockwise.
	var from: float = -PI * 0.5 + TAU * (1.0 - stamina.left)
	var end: float = PI * 1.5
	if not stamina.is_winded:
		draw_arc(middle, RADIUS, from, end, 48, light, thick, true)
		draw_arc(middle, RADIUS, from, end, 48, Color(HearthUI.IVORY, 0.55), 0.7, true)
		return
	for dash: int in DASHES:
		var starts: float = maxf(from, -PI * 0.5 + TAU * (dash + 0.2) / DASHES)
		var ends: float = -PI * 0.5 + TAU * (dash + 0.8) / DASHES
		if ends > starts:
			draw_arc(middle, RADIUS, starts, ends, 6, light, thick, true)
