class_name HomeTitle
extends Node
## The new opening's title (#232), on home waters. A new game opens close on
## the lantern spirit hanging from the rowboat's bow pole at dusk: half
## asleep, swinging gently on his hook, his warm light sweeping the bow and
## the water, the island's lights soft and blurred behind him. "SALT AND
## EMBER" glows beside him, brightening as he swings toward it and dimming as
## he swings away, so it looks lit by him, and a small "Press any button"
## waits below.
##
## Press a button and the swing settles, he wakes, and you're asked, there by
## the lantern, whether you're a boy or a girl ([LookChoice]); the answer goes
## into the game ([method GameState.set_look]). Then the camera draws back in
## one slow move, out from the lantern, back and up, to show the boat with
## your kid at the oars and the island behind, and ends exactly on the rowing
## camera. Then [signal started] is emitted and [HomeWaters] lets you row
## and has your sibling call.
##
## Off unless [member enabled] (the [OpeningFlow] turns it on for a new game),
## so home waters opened on its own (F6) still starts at once, as it did.

## Emitted when a button is pressed on the title and the question shows.
signal pressed
## Emitted when the pull-back begins (you've answered who you are).
signal pulling_back
## Emitted when the camera has drawn back into the rowing camera and play
## begins.
signal started

## Where it's up to.
enum Phase { OFF, HELD, CHOOSING, PULLING_BACK, DONE }

## The group the title is in.
const GROUP: StringName = &"home_title"

## How long the sweep in towards the island takes, in seconds: the menu's last
## move, once you've said who you are.
const SWEEP_SECONDS: float = 2.4

## Whether this scene opens on the title.
@export var enabled: bool = false
## The boat you row: held still until the title is done.
@export var boat: Rowboat
## The lantern the title is about.
@export var lantern: BowLantern
## The camera you row by: the pull-back ends exactly on it.
@export var rowing_camera: Camera3D
## Where the pull-back ends, when it isn't the rowing camera: the camera of
## the player standing on the jetty (#294, [HomeWalk]). Unset ends on the
## rowing camera.
@export var landing_camera: Camera3D
## The fade the title bows out through once you've answered, so the hand-over
## to whatever plays next is never seen: the shot that follows places the
## player and takes the camera (#573). [HomeWalk] sets this for the opening
## film, which opens on black of its own and lifts this same fade. Unset, the
## hand-over cuts, which is what the lantern's flight wants.
@export var exit_fade: ScreenFade
## The "Who are you?" screen.
@export var choice: LookChoice
## The game's name and the prompt, shown while held.
@export var lettering: Control
## The game's name: it glows with the lantern's swing.
@export var title_name: Control
## The prompt under the name.
@export var prompt: Control
## Things hidden while the title shows (the help text).
@export var hide_while_held: Array[CanvasItem] = []
## Things in the world hidden while the title shows: the boat's wake and spray
## mean nothing while it's still, and near the camera they only smear.
@export var hide_3d_while_held: Array[Node3D] = []

@export_group("The shot")
## Where the camera stands, in the boat's space measured from the lantern:
## a little to the side, in front of the bow, so the island is behind him.
@export var shot_offset: Vector3 = Vector3(0.4, -0.1, -0.9)
## Where the camera looks, in the boat's space from the lantern, so he sits
## off to one side and the name has room.
@export var look_offset: Vector3 = Vector3(-0.42, -0.32, 0.0)
## The title camera's field of view, in degrees.
@export var shot_fov: float = 40.0
## How blurred the island behind is, 0 to 1 (0 is sharp).
@export_range(0.0, 1.0) var blur: float = 0.25
## Which way he swings toward the name: 1 or -1 (the sign of the swing's roll
## that carries his light toward it).
@export var name_side: float = 1.0

@export_group("The swing")
## How wide he swings while he sleeps, in degrees.
@export var swing_degrees: float = 9.0
## Seconds for one full swing.
@export var swing_period: float = 4.2

@export_group("Timing")
## How long before "Press any button" fades in, in seconds.
@export var prompt_delay: float = 2.0
## How long the prompt takes to fade in, in seconds.
@export var prompt_fade: float = 1.2
## How long the lettering takes to fade away once a button is pressed.
@export var lettering_fade: float = 0.6
## How long the swing takes to settle once a button is pressed.
@export var settle_seconds: float = 1.2
## How long the title's last shot takes to dissolve into [member exit_fade],
## in seconds. Ignored when there is no fade to bow out through.
@export var exit_fade_seconds: float = 0.9
## How long the camera takes to draw back to the boat, in seconds.
@export var pullback_seconds: float = 5.0
## How far the camera swings out to the side on the way back, in metres, so
## it goes round the kid at the oars, never close over them.
@export var arc_side: float = 4.5
## How high the camera rises on the way back, in metres.
@export var arc_height: float = 4.5

## Where it's up to.
var phase: Phase = Phase.OFF
## Whether something else moves the camera once you've answered (#294: the
## walk ashore follows the lantern's flight with it). The title then only
## hands its camera over ([method title_camera]) and waits for
## [method end_pull].
var pull_handed_off: bool = false
## The body chosen, once there is one.
var chosen_body: PlayerLook.Body = PlayerLook.Body.BOY
## How much the name is lit just now, 0 to 1.
var name_light: float = 0.0

## Only the full game supplies the menu. Rehearsals keep their press-to-start cue.
var voyage_menu: VoyageMenu

var _heading: float
var _glow: float
var _mooring: Vector3
var _island: Vector3
var _camera: Camera3D = null
var _attributes: CameraAttributesPractical = null
var _swing: Swinging = null
## The menu's sweep in to the island, while it's on screen, and how long the
## skip button has been held over it.
var _sweep: Tween = null
var _sweep_held: float = 0.0
var _sweep_skipped: bool = false
var _tween: Tween = null
var _lettering_tween: Tween = null
var _prompt_tween: Tween = null
## How far the pull-back has come, 0 to 1.
var _pull: float = 0.0
var _pull_from: Transform3D = Transform3D.IDENTITY
var _pull_from_fov: float = 40.0


func _ready() -> void:
	add_to_group(GROUP)
	if lettering != null:
		lettering.visible = false
	if enabled:
		if voyage_menu != null:
			title_name.hide()
			prompt.hide()
			lettering.add_child(voyage_menu)
			title_name = voyage_menu.logo
			voyage_menu.new_game_requested.connect(press)
			voyage_menu.install_crest(lettering.get_node(^"../OpeningTitle/Name") as Control)
		begin()


func _process(delta: float) -> void:
	_watch_for_skip(delta)
	match phase:
		Phase.HELD, Phase.CHOOSING:
			_light_the_name()
		Phase.PULLING_BACK:
			if not pull_handed_off:
				_place_pull()


func _unhandled_input(event: InputEvent) -> void:
	if voyage_menu != null or phase != Phase.HELD or not is_any_button(event):
		return
	get_viewport().set_input_as_handled()
	press()


## Whether [param event] is a press of any key, pad button or mouse button.
static func is_any_button(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		return key.pressed and not key.echo
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	return false


## Whether it's waiting on you: for a button, or for who you are.
func is_asking() -> bool:
	return phase == Phase.HELD or phase == Phase.CHOOSING


## Whether the title is showing and holding the boat and your sibling.
func is_holding() -> bool:
	return phase == Phase.HELD or phase == Phase.CHOOSING or phase == Phase.PULLING_BACK


## Whether the lantern is swinging on his hook.
func is_swinging() -> bool:
	return _swing != null and _swing.swing_degrees > 0.01


## The camera the pull-back ends on: [member landing_camera] if there is one,
## otherwise [member rowing_camera].
func end_camera() -> Camera3D:
	return landing_camera if landing_camera != null else rowing_camera


## The title's own camera, while it's up (null before and after).
func title_camera() -> Camera3D:
	return _camera


## Takes the lantern off his swing, back onto his hook, so he can leave it.
func release_lantern() -> void:
	_stop_swinging()


## How blurred the far distance is, as a share of [member blur] (1 is the
## title's own, 0 sharp). For whoever moves the camera after a hand-off.
func set_blur_share(share: float) -> void:
	if _attributes != null:
		_attributes.dof_blur_amount = blur * 0.2 * clampf(share, 0.0, 1.0)


## Ends a handed-off pull-back: [member landing_camera] (or the rowing camera)
## takes over and [signal started] is emitted. Does nothing otherwise.
func end_pull() -> void:
	if phase == Phase.PULLING_BACK and pull_handed_off:
		_finish()


## Compose the island behind Lantern after HomeWaters has recorded the real mooring.
func frame_island(center: Vector3) -> void:
	_mooring = boat.global_position
	_island = center
	_heading = boat.heading
	_glow = lantern.light.level
	lantern.light.level = 0.32
	boat.heading = 2.69
	boat.global_position = center + Vector3(106, 0, 467)
	boat.ride()
	boat.reset_physics_interpolation()
	_camera.global_transform = shot_transform()
	_camera.reset_physics_interpolation()
	set_blur_share(0.0)


## The camera's place for the close shot, from where the boat is now.
func shot_transform() -> Transform3D:
	var at: Transform3D = boat.global_transform.orthonormalized()
	var hook: Vector3 = _hook_position()
	var eye: Vector3 = hook + at.basis * shot_offset
	var target: Vector3 = hook + at.basis * look_offset
	return Transform3D(Basis.looking_at(target - eye, Vector3.UP), eye)


## Opens the title: close on the lantern, the boat held, the lettering up.
## Does nothing unless [member phase] is OFF.
func begin() -> void:
	if phase != Phase.OFF:
		return
	phase = Phase.HELD
	enabled = true
	if boat != null:
		boat.controls_enabled = false
		# Frame once at the waterline, before the first physics tick. The hook
		# and its pendulum can move without dragging the horizon with them.
		boat.ride()
	for item: CanvasItem in hide_while_held:
		item.visible = false
	for thing: Node3D in hide_3d_while_held:
		thing.visible = false
	_start_swinging()
	if lantern != null and lantern.face != null:
		lantern.face.direct("asleep")
	_attributes = CameraAttributesPractical.new()
	_attributes.dof_blur_far_enabled = blur > 0.0
	_attributes.dof_blur_far_distance = 2.2
	_attributes.dof_blur_far_transition = 10.0
	_attributes.dof_blur_amount = blur * 0.2
	_camera = Camera3D.new()
	_camera.name = "TitleCamera"
	_camera.fov = shot_fov
	_camera.far = rowing_camera.far if rowing_camera != null else 1200.0
	_camera.attributes = _attributes
	add_child(_camera)
	_camera.global_transform = shot_transform()
	_camera.make_current()
	if lettering != null:
		lettering.visible = true
		lettering.modulate.a = 1.0
	if prompt != null:
		prompt.modulate.a = 0.0
		_prompt_tween = create_tween()
		_prompt_tween.tween_interval(prompt_delay)
		_prompt_tween.tween_property(prompt, "modulate:a", 1.0, prompt_fade)


## Skips the title for testing (#325): no button, no question. Does nothing
## unless the title is holding. You're whoever [member Game.look] says, and
## the pull-back (or its hand-over to [HomeWalk]) goes on as usual. Returns
## whether it skipped.
func skip() -> bool:
	if phase != Phase.HELD:
		return false
	phase = Phase.CHOOSING
	_settle_the_swing()
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	if lettering != null:
		lettering.visible = false
	if Game.hero_name.is_empty():
		Game.set_hero_name(PlayerName.DEFAULT)
	_on_chosen(Game.look)
	return true


## A button was pressed on the title: the swing settles, he wakes, the
## lettering goes and the question shows. Does nothing unless the title is
## holding for a button. Returns whether it moved on.
func press() -> bool:
	if phase != Phase.HELD:
		return false
	phase = Phase.CHOOSING
	_settle_the_swing()
	_fade_lettering()
	if lantern != null and lantern.face != null:
		lantern.face.direct("surprised")
		get_tree().create_timer(0.9).timeout.connect(_content)
	if choice != null:
		choice.chosen.connect(_on_answered, CONNECT_ONE_SHOT)
		if voyage_menu == null:
			choice.ask()
		else:
			# Let the sparks clear before a second press can choose a character.
			_lettering_tween.tween_callback(choice.ask)
	else:
		_on_chosen(PlayerLook.Body.BOY)
	pressed.emit()
	return true


# The lantern's body and light hang from a swing, only while the title shows.
func _start_swinging() -> void:
	if lantern == null or lantern.face == null or lantern.light == null:
		return
	var pole: Node = lantern.face.get_parent()
	_swing = Swinging.new()
	_swing.name = "TitleSwing"
	_swing.swing_degrees = swing_degrees
	_swing.period = swing_period
	pole.add_child(_swing)
	lantern.face.reparent(_swing, false)
	lantern.light.reparent(_swing, false)


func _stop_swinging() -> void:
	if _swing == null:
		return
	var pole: Node = _swing.get_parent()
	lantern.face.reparent(pole, false)
	lantern.light.reparent(pole, false)
	_swing.queue_free()
	_swing = null


func _settle_the_swing() -> void:
	if _swing == null:
		return
	var settle: Tween = create_tween()
	settle.tween_property(_swing, "swing_degrees", 0.0, settle_seconds)


func _content() -> void:
	if lantern != null and lantern.face != null and phase != Phase.DONE:
		lantern.face.direct("pleased")


# Where the lantern hangs from now, in the world.
func _hook_position() -> Vector3:
	if _swing != null:
		return _swing.global_position
	if lantern != null and lantern.face != null:
		return lantern.face.get_parent_node_3d().global_position
	return boat.global_position


# The name is lit as he swings toward it and dim as he swings away.
func _light_the_name() -> void:
	if _swing == null or title_name == null:
		return
	var widest: float = deg_to_rad(maxf(swing_degrees, 0.01))
	var lean: float = clampf(_swing.basis.get_euler().z / widest * name_side, -1.0, 1.0)
	name_light = lean * 0.5 + 0.5
	if phase == Phase.HELD:
		var minimum: float = 0.75 if voyage_menu != null else 0.2
		title_name.modulate.a = lerpf(minimum, 1.0, name_light * name_light)


func _fade_lettering() -> void:
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	if lettering == null:
		return
	# Its own tween: the pull-back kills _tween and mustn't cut this short.
	_lettering_tween = create_tween()
	_lettering_tween.tween_property(lettering, "modulate:a", 0.0, lettering_fade)
	_lettering_tween.tween_callback(func() -> void: lettering.visible = false)


func _on_answered(body: PlayerLook.Body) -> void:
	Game.set_hero_name(choice.called)
	_on_chosen(body)


func _on_chosen(body: PlayerLook.Body) -> void:
	chosen_body = body
	Game.set_look(body)
	var swept: bool = voyage_menu != null and choice != null and _camera != null
	if swept:
		await _sweep_to_the_island()
	# Bow out to black before anything hands over (#573): what follows shows
	# the player where they have been standing all along and changes the
	# camera to its own, and neither should be seen. Putting the boat back
	# waits for the black too, for the same reason.
	if exit_fade != null:
		if _sweep_skipped:
			exit_fade.cover_now()
		else:
			await exit_fade.fade_out(exit_fade_seconds)
	if swept:
		_put_the_boat_back()
	_pull_back()


# The menu's last move: out from the lantern and in towards the island.
func _sweep_to_the_island() -> void:
	var eye: Vector3 = _camera.global_position
	var destination: Vector3 = eye + Vector3.UP * 6.0 + (_island - eye).normalized() * 72.0
	var target: Vector3 = _island + Vector3.UP * 6.0
	var facing: Quaternion = Basis.looking_at(target - destination).get_rotation_quaternion()
	_sweep_held = 0.0
	_sweep_skipped = false
	var sweep: Tween = create_tween().set_parallel()
	sweep.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sweep.tween_property(_camera, "global_position", destination, SWEEP_SECONDS)
	sweep.tween_property(_camera, "quaternion", facing, SWEEP_SECONDS)
	sweep.tween_property(_camera, "fov", 36.0, SWEEP_SECONDS)
	_sweep = sweep
	await sweep.finished
	_sweep = null


# Holding the skip button ends the sweep, as it ends a part of a film.
func _watch_for_skip(delta: float) -> void:
	if _sweep == null or _sweep_skipped or not Input.is_action_pressed(Conversation.SKIP_ACTION):
		_sweep_held = 0.0
		return
	_sweep_held += delta
	if _sweep_held >= Conversation.SKIP_HOLD_SECONDS:
		_sweep_skipped = true
		_sweep.custom_step(SWEEP_SECONDS)


# [method frame_island] moved the boat out to compose the island behind the
# lantern: this puts it back on its real mooring, where the pull-back starts.
func _put_the_boat_back() -> void:
	boat.heading = _heading
	lantern.light.level = _glow
	boat.global_position = _mooring
	boat.ride()
	boat.reset_physics_interpolation()


# Draws the title camera back from the lantern to the rowing camera, which has
# been following the boat all along, then hands over to it.
func _pull_back() -> void:
	phase = Phase.PULLING_BACK
	pulling_back.emit()
	if pull_handed_off:
		return
	if _camera == null or end_camera() == null:
		_finish()
		return
	_pull_from = _camera.global_transform
	_pull_from_fov = _camera.fov
	_pull = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_pull", 1.0, pullback_seconds)
	_tween.tween_callback(_finish)


# One step of the pull-back: a slow ease, rising and turning on the way.
func _place_pull() -> void:
	var eased: float = ease(_pull, -2.0)
	var goal: Transform3D = end_camera().global_transform
	# It climbs and swings out first, and only then travels back, so it never
	# slides low past the kid at the oars.
	var travel: float = pow(eased, 1.7)
	var swing_out: float = sin(PI * pow(eased, 0.7))
	var origin: Vector3 = _pull_from.origin.lerp(goal.origin, travel)
	origin += Vector3.UP * arc_height * swing_out
	origin += boat.global_basis.x.normalized() * arc_side * swing_out
	# It starts facing as it was, then keeps the boat in view as it sweeps over
	# and round it, and only turns to face where the boat's going at the end.
	var on_boat: Vector3 = _hook_position().lerp(
			boat.global_position + Vector3.UP * 0.3, smoothstep(0.0, 0.5, eased))
	var watching: Basis = Basis.looking_at(on_boat - origin, Vector3.UP)
	var facing: Basis = _pull_from.basis.slerp(watching, smoothstep(0.0, 0.25, eased))
	facing = facing.slerp(goal.basis, smoothstep(0.55, 1.0, eased))
	_camera.global_transform = Transform3D(facing, origin)
	_camera.fov = lerpf(_pull_from_fov, end_camera().fov, eased)
	_attributes.dof_blur_amount = blur * 0.2 * (1.0 - eased)


func _finish() -> void:
	phase = Phase.DONE
	_stop_swinging()
	if lantern != null and lantern.face != null:
		lantern.face.release()
	for item: CanvasItem in hide_while_held:
		item.visible = true
	for thing: Node3D in hide_3d_while_held:
		thing.visible = true
	if end_camera() != null:
		end_camera().make_current()
	if _camera != null:
		_camera.queue_free()
		_camera = null
	started.emit()
