extends Node
## Somebody playing the Gullet (#1180), for playthrough.gd. It goes by only what a player could
## see: the mark on the floor, the shadow, and the arm going round.

const TRIAL: String = "res://scenes/prototype/great_mooring/gullet_trial.tscn"
const WHOLE: String = "res://scenes/prototype/great_mooring/expedition.tscn"

var fight: Gullet
var arena: GulletArena
var player: Player3D
var hook: Grapple
var hearts: Hearts
var slow: float = 0.25
var limit: float = 420.0
var t: float = 0.0
var pressing: float = 0.0
var _held: Dictionary[String, bool] = {}
var _had: int = 0
var _seen: String = ""
var _seen_for: float = 0.0
var _state: int = -1
var _ends: int = -1
var _downs: int = 0
var _way: Vector3 = Vector3.ZERO
## A lens on their hands, with --close.
var _close: Camera3D
var _was_yaw: float = 0.0


func _ready() -> void:
	process_physics_priority = -50
	slow = float(_arg("--slow", "0.25"))
	limit = float(_arg("--limit", "420"))
	var whole: bool = OS.get_cmdline_user_args().has("--whole")
	var trial: Node3D = (load(WHOLE if whole else TRIAL) as PackedScene).instantiate() as Node3D
	if whole:
		trial.set(&"preview", "swallow" if not OS.get_cmdline_user_args().has("--quick") else "gullet")
	trial.set(&"from_part", int(_arg("--from", "1")))
	trial.set(&"wakes_slowly", not OS.get_cmdline_user_args().has("--quick"))
	get_tree().root.add_child.call_deferred(trial)
	await trial.ready
	get_tree().current_scene = trial
	player = trial.get_node(^"Player") as Player3D
	var den: Node = trial.get_node(^"Gullet") if whole else trial
	fight = den.get_node(^"Gullet") as Gullet
	arena = den.get_node(^"Arena") as GulletArena
	hook = trial.get_node(^"Grapple") as Grapple
	hearts = (player.get_node(^"Duellist") as Duellist).hearts
	_had = hearts.halves
	fight.cue.connect(func(title: StringName, _at: Vector3) -> void: say("cue " + title))
	fight.beaten.connect(func(quality: float) -> void: say("BEATEN %.2f" % quality))
	fight.tried_again.connect(func() -> void: say("TRIED AGAIN"))
	if OS.get_cmdline_user_args().has("--close"):
		_close = Camera3D.new()
		_close.fov = 42.0
		trial.add_child(_close)
		_close.make_current()


func _arg(named: String, otherwise: String) -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find(named)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else otherwise


func say(what: String) -> void:
	print("PLAY %6.2f %s" % [_film_time(), what])


# Where it is in the film, if there is one. Every blow that stops the game for a moment goes on being
# filmed, so the fight's own clock falls behind.
func _film_time() -> float:
	var rate: float = float(_arg("--film", "0"))
	return Engine.get_process_frames() / rate if rate > 0.0 else t


func _physics_process(delta: float) -> void:
	if fight == null:
		return
	t += delta
	if hearts.halves < _had:
		say("HURT to %d in %s, at %s, feet %.2f over an arm at %.2f" % [hearts.halves,
				Gullet.Step.keys()[fight.step], arena.to_local(player.global_position).snappedf(0.1),
				player.global_position.y, fight.tendril.global_position.y])
	_had = hearts.halves
	if _ends >= 0 or t > limit or fight.step == Gullet.Step.GONE:
		_finish()
		return
	if (player.get_node(^"Duellist") as Duellist).is_down:
		_let_all_go()
		_get_up()
		return
	_think(delta)
	# Nobody stands about looking at their feet.
	if not _held.get("lock_on", false) and hook.hangs_from() == null:
		player.camera_rig.pitch = lerpf(player.camera_rig.pitch, -0.14, 0.05)


func _finish() -> void:
	_let_all_go()
	_ends += 1
	if _ends < 240:
		return
	say("END %s part %d halves %d blows %d downs %d" % [Gullet.Step.keys()[fight.step], fight.part,
			hearts.halves, fight.blows, _downs])
	get_tree().quit()


func _get_up() -> void:
	var over: GameOver = GameOver.find(get_tree())
	if over == null or has_meta(&"over"):
		return
	set_meta(&"over", true)
	_downs += 1
	say("DOWN")
	await get_tree().create_timer(3.0).timeout
	over.carry_on()
	remove_meta(&"over")


func _let(action: String, down: bool) -> void:
	if (_held.has(action) and _held[action]) == down:
		return
	_held[action] = down
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = down
	event.strength = 1.0 if down else 0.0
	Input.parse_input_event(event)


func _let_all_go() -> void:
	for action: String in _held:
		_let(action, false)


func _tap(action: String, seconds: float = 0.07) -> void:
	_let(action, false)
	_let(action, true)
	get_tree().create_timer(seconds, true, true).timeout.connect(_let.bind(action, false))


func _stop() -> void:
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		_let(action, false)


func _go(to: Vector3, near: float = 0.5) -> bool:
	var way: Vector3 = (to - player.global_position).slide(Vector3.UP)
	if way.length() < near:
		_stop()
		return true
	_steer(way)
	return false


func _steer(way: Vector3) -> void:
	var eye: Camera3D = player.camera_rig.camera
	var right: float = way.normalized().dot(eye.global_basis.x.slide(Vector3.UP).normalized())
	var ahead: float = way.normalized().dot(-eye.global_basis.z.slide(Vector3.UP).normalized())
	_let("move_right", right > 0.38)
	_let("move_left", right < -0.38)
	_let("move_up", ahead > 0.38)
	_let("move_down", ahead < -0.38)


func _process(_delta: float) -> void:
	if _close == null or player == null:
		return
	var chest: Vector3 = player.global_position + Vector3.UP * 1.0
	var ahead: Vector3 = player.facing.slide(Vector3.UP).normalized()
	var side: float = float(_arg("--close", "1"))
	_close.look_at_from_position(chest + ahead * 1.1 + ahead.cross(Vector3.UP) * 1.9 * side + Vector3.UP * 0.35,
			chest + ahead * 0.25)


# Turns the camera no faster than a thumb would.
func _look(at: Vector3, delta: float, fast: float = 4.0) -> float:
	var eye: Camera3D = player.camera_rig.camera
	var want: Vector3 = (at - eye.global_position).normalized()
	var now: Vector3 = -eye.global_basis.z
	var off: float = now.angle_to(want)
	var to: Vector3 = now.slerp(want, minf(1.0, fast * delta / off)) if off > 0.002 else want
	player.camera_rig.look_along(to)
	player.camera_rig.pitch = asin(clampf(to.y, -1.0, 1.0))
	return off


# Whether it has been looking at the same thing for long enough to do something about it.
func _sees(what: String, delta: float) -> bool:
	_seen_for = _seen_for + delta if _seen == what else 0.0
	_seen = what
	return _seen_for >= slow


func _think(delta: float) -> void:
	pressing -= delta
	if hook.state != _state:
		_state = hook.state
		say("hook " + str(Grapple.State.keys()[_state]))
	if not fight.is_on():
		_go(arena.to_global(Vector3(0, 0, 4)), 1.0)
		return
	var arm: GulletTendril = fight.tendril
	var me: Vector3 = player.global_position
	var near: Vector3 = arm.nearest(me)
	if hook.hangs_from() == null:
		if arm.act == GulletTendril.Act.SWEEPING and arm.clock > GulletTendril.SWEEP_TELL - 0.1:
			_let("lock_on", false)
			_stop()
			# It jumps for where the arm will be a quarter of a second on, as anyone would.
			var turn: float = (arm.rotation.y - _was_yaw) / delta
			_was_yaw = arm.rotation.y
			var soon: Vector3 = arm.global_position - arm.global_basis.z.rotated(Vector3.UP,
					turn * 0.25) * arm.global_position.distance_to(me)
			if soon.distance_to(me) < 3.0 and arm.clock > GulletTendril.SWEEP_TELL + 0.1 and pressing <= 0.0:
				pressing = 0.8
				_tap("jump", 0.3)
			return
		if arm.act == GulletTendril.Act.RAISED:
			_let("lock_on", false)
			if _sees("shadow", delta):
				if _way == Vector3.ZERO:
					_way = arm.global_basis.x
					if (arena.to_local(me) + _way * 3.0).length() > (arena.to_local(me) - _way * 3.0).length():
						_way = -_way
				_steer(_way)
			return
		_way = Vector3.ZERO
		if fight.step == Gullet.Step.TORRENT or fight.is_spitting():
			_let("lock_on", false)
			if fight.is_spitting() and _sees("mark", delta):
				# Round the middle, always moving.
				var out: Vector3 = arena.to_local(me)
				_steer(arena.global_basis * (Vector3(-out.z, 0, out.x).normalized() - out * 0.18))
			return
		if arm.can_be_cut():
			_let("lock_on", false)
			_look(near, delta)
			if _go(near, 1.5) and pressing <= 0.0:
				pressing = 0.42
				_tap("use_tool")
			return
	var plate: GulletPlate = _pick()
	if plate == null:
		_wait_about(delta)
	elif plate.is_gripped:
		_let("lock_on", false)
		_let("use_tool", not plate.is_braced)
		_stop()
	elif hook.hangs_from() != null:
		_aim_and_fire(plate.to_global(plate.rings[0].origin), delta)
	elif hook.state == Grapple.State.READY:
		var side: int = 0 if arena.to_local(plate.global_position).x < 0.0 else 1
		_aim_and_fire(arena.anchors[side].ring(), delta)


func _wait_about(delta: float) -> void:
	_let("lock_on", false)
	_let("use_tool", false)
	if hook.hangs_from() != null and pressing <= 0.0:
		pressing = 0.6
		_tap("jump")
	_go(arena.to_global(Vector3(0, 0, 2.5)), 1.5)
	# It lets itself be shown things, as anybody does who isn't busy.
	if not player.camera_rig.is_showing():
		_look(fight.lock_point(), delta, 1.5)


func _pick() -> GulletPlate:
	if fight.part == 3 and fight.step in [Gullet.Step.SLACK, Gullet.Step.INHALE]:
		return fight.body.iron
	for plate: GulletPlate in fight.body.plates:
		if plate.is_exposed:
			return plate
	return null


func _aim_and_fire(at: Vector3, delta: float) -> void:
	_let("use_tool", false)
	_let("lock_on", true)
	# It reads the prompt, and steps nearer when that says to.
	if hook.aim != null and hook.aim.is_too_far:
		_look(at, delta)
		_go(at, 9.0)
		return
	_stop()
	if _look(at, delta) < 0.02 and pressing <= 0.0 and _sees("ring", delta):
		pressing = 0.7
		_tap("use_tool")
