class_name Gullet
extends Node3D
## The Gullet, He Who Sleeps Beneath (#1180): the whole fight, over a [GulletArena].
## Three parts. It spits and slams, then gasps with its armour open, and a plate can be torn off.
## It goes under, comes up elsewhere, and a slam that misses leaves an arm to cut. Then it drinks
## the whole cistern, and the iron has to be pulled out of its throat from a pillar.
##
## [method take_up] starts it from any part, for a save or another try.

signal begun
## A plate came off: 0 for the left, 1 for the right.
signal plate_lost(which: int)
signal part_begun(part: int)
signal beaten(quality: float)
## The last iron is off and it is dying. This is when it is won: quitting before it has gone
## under doesn't take that back.
signal won(quality: float)
signal tried_again
## Something to hear, and where.
signal cue(title: StringName, at: Vector3)

enum Step { ASLEEP, WAKING, RESTING, TORRENT, SLAM, SWEEP, SUCTION, OPEN, DIVING, UNDER, RISING,
		INHALE, SLACK, DYING, GONE }

## The one jet of water in the last part: still to be thought about, coming, or over with.
enum Stray { NONE, COMING, OVER }

const GoldRing = preload("res://scripts/great_mooring/spaces/gold_ring.gd")
const NAME: String = "The Gullet"
const TITLE: String = "He Who Sleeps Beneath"
const FIRST_LOOK: float = 23.0
const TELL_FIRST: float = 1.7
const TELL: float = 1.25
## The mark stops following for this long before the water comes: long enough to run out of it.
const LOCKS: float = 0.85
const JET_RADIUS: float = 1.7
const WINDOW: float = 10.0
## How much longer it gapes each time nobody made anything of it, up to three times.
const MERCY: float = 2.0
const REST: float = 1.1
const PULL_TELL: float = 1.3
const PULL_TIME: float = 4.2
const MILD: float = 2.4
const STRONG: float = 2.5
const INHALES: float = 4.0
const SLACKS: float = 4.6
const QUIET: float = 3.6
## And how long every time after the first.
const QUIET_AGAIN: float = 2.0
## When it spits at somebody who is still on the floor, in the part when only the iron matters.
const STRAY_AT: float = 0.7
## How long a crack, and a plate coming off, hold everything still, in physics ticks.
const CRACK_HOLDS: int = 8
const TEAR_HOLDS: int = 14
## Where what is torn off falls in, as x and z in the arena, how long it is in the air, and how far
## above the straight way there it goes.
const ARMOUR_LANDS: Vector2 = Vector2(5.5, -8.5)
const IRON_LANDS: Vector2 = Vector2(6.0, -7.5)
const FLIES: float = 1.1
const RISES: float = 2.0
## Where it comes up the second time, by the pillar it pulled under: degrees round from the north.
const ELSEWHERE: float = 128.0
const FURTHER: float = 4.0
## The way home, which it never lies across.
const CAUSEWAY: Vector2 = Vector2(0, 14)
## How long the view is held after a pull, in seconds.
const LINGERS: float = 1.1
## How far the camera stands off for all of it, so that an arm overhead is in the picture.
const BACK: float = 2.4
## Further for the last of it, when its whole face is the picture.
const BACK_AT_LAST: float = 4.0
## And close in at their shoulder while they pull, with the ring over their head and the chain in front.
const BACK_AT_WORK: float = 1.4
## How far up the view looks while they pull at the last, and how far round to one side of them it
## comes, so that the ring they hang from isn't between it and them. In degrees.
const LEVEL: float = -6.0
const ROUND: float = 40.0
const DIES: float = 9.5
## How long it leaves somebody alone who has just got up to try again, in seconds.
const BREATHER: float = 1.5
## How much longer it stays slack for somebody who is pulling the iron through its last stretch:
## it must come away out of a held breath and not out of a new one.
const LAST_STRETCH: float = 1.8
## A sweep straight after water has to wait for the water to be over.
const AFTER_WATER: float = 1.1
## A stuck arm this near is the knife's, and this much further off the hook comes back.
const KNIFE_NEAR: float = 2.6
const KNIFE_SLACK: float = 1.4
## It tires of being stuck after this many times, cut or not, and has to lie open.
const TIRES: int = 3

@export var player: Player3D
@export var launcher: Grapple
@export var arena: GulletArena

var body: GulletBody
var tendril: GulletTendril
var step: Step = Step.ASLEEP
var clock: float = 0.0
## 1 to 3.
var part: int = 1
var torn: Array[bool] = [false, false]
var blows: int = 0
var is_first_look: bool = true
## How long the water it is about to spit takes to come.
var jet_tell: float = TELL
var _lingers: float = 0.0
var _thinned: Array[float] = [0.0, 0.0]
var _fighter: Duellist
var _list: Array[StringName] = []
var _jets: int = 0
var _aim: Vector3 = Vector3.ZERO
var _warned: bool = false
var _missed_windows: int = 0
var _window: float = WINDOW
var _waking: int = 0
var _went_first: int = 0
var _pulls: float = 0.0
var _mark: MeshInstance3D
var _jet: MeshInstance3D
var _side: int = 1
var _wet: float = 0.0
var _was_kept: bool = false
var _put_by: int = -1
var _got_free: int = 0
var _dives: int = 0
var _swept_last: bool = false
var _explained: int = 0
var _has_hauled: bool = false
var _told_ease: int = 0
var _buzz: float = 0.0
var _loose: Grip
var _stray: Stray = Stray.NONE


func _ready() -> void:
	body = GulletBody.new()
	body.name = "Body"
	add_child(body)
	body.position = GulletArena.MOUTH
	body.watches = player
	tendril = GulletTendril.new()
	tendril.name = "Tendril"
	tendril.player = player
	tendril.strikes = _struck_by
	add_child(tendril)
	tendril.cue.connect(func(title: StringName, at: Vector3) -> void: cue.emit(title, at))
	tendril.landed.connect(_on_slam)
	tendril.cut_loose.connect(_on_cut_loose)
	tendril.pulled_free.connect(_on_pulled_free)
	_fighter = player.get_node(^"Duellist") as Duellist
	for plate: GulletPlate in body.all_plates():
		plate.cracked.connect(_on_cracked.bind(plate))
		plate.torn.connect(_on_torn.bind(plate))
		plate.gripped.connect(_on_gripped.bind(plate))
		plate.refused.connect(_on_refused.bind(plate))
		plate.anchor_gave.connect(_on_anchor_gave)
	_shade_from_lantern(true)
	_build_marks()
	var voice: GulletVoice = GulletVoice.new()
	voice.name = "Voice"
	voice.gullet = self
	add_child(voice)
	var stage: GulletStage = GulletStage.new()
	stage.name = "Stage"
	stage.gullet = self
	add_child(stage)


func is_on() -> bool:
	return step not in [Step.ASLEEP, Step.GONE]


## The player has come in: it wakes, slowly the first time and at once on another try.
func begin() -> void:
	if step != Step.ASLEEP:
		return
	_take_fighter()
	_shut_in()
	_waking = 0
	_enter(Step.WAKING)
	begun.emit()


## Starts from [param from], with what was torn off before already gone. It is up in
## [param rises] seconds.
func take_up(from: int, gone: Array[bool], rises: float = 0.1) -> void:
	_clear()
	part = clampi(from, 1, 3)
	for side: int in 2:
		torn[side] = gone[side]
		if torn[side]:
			body.plates[side].be_gone()
		else:
			body.plates[side].mend()
	body.iron.mend()
	body.bare_iron(part == 3)
	body.position = GulletArena.MOUTH
	body.rotation = Vector3.ZERO
	body.keep_off(CAUSEWAY)
	arena.mend()
	_list.clear()
	_got_free = 0
	_missed_windows = 0
	_window = WINDOW
	_went_first = 0
	if part == 1:
		body.sleep()
		step = Step.ASLEEP
		return
	body.sleep()
	body.rise(rises)
	player.camera_rig.stand_back = BACK
	_take_fighter()
	_shut_in()
	part_begun.emit(part)
	_enter(Step.RESTING if part == 2 else Step.SLACK)
	# Time to see where they are, with the screen still clearing.
	clock = -BREATHER


## Beaten long ago: an empty pool, and the way home open.
func be_gone() -> void:
	_clear()
	step = Step.GONE
	body.hide()
	body.process_mode = Node.PROCESS_MODE_DISABLED
	for plate: GulletPlate in body.all_plates():
		plate.be_gone()
	arena.shut(false)


func lock_point() -> Vector3:
	var at: Vector3 = body.mouth()
	# While it is under, they watch the water over it and not the floor.
	at.y = maxf(at.y, arena.to_global(Vector3.UP * 2.0).y)
	return at


## Whether water is about to come down on them.
func is_spitting() -> bool:
	return step == Step.TORRENT and clock > 0.0 or _stray == Stray.COMING


## How near the ring they hang from is to coming out, from 0 to 1.
func wear() -> float:
	return body.iron.wear if body.iron.is_braced and body.iron.is_gripped else 0.0


func _shut_in() -> void:
	if arena.shut(true):
		cue.emit(&"gate_rises", arena.way_home())


## How strongly everything is being drawn in, in metres a second.
func draws() -> float:
	return _pulls


## Whether everything has gone quiet: it is under the water, or only just dead.
func is_hushed() -> bool:
	return step == Step.UNDER or step == Step.DYING and clock > 2.5


func _shade_from_lantern(on: bool) -> void:
	for node: Node in player.get_node(^"LanternSpirit").find_children("*", "Light3D", true, false):
		var light: Light3D = node as Light3D
		light.light_cull_mask = (light.light_cull_mask & ~GulletBody.HIDE) if on \
				else (light.light_cull_mask | GulletBody.HIDE)


func _take_fighter() -> void:
	if _fighter.comes_back.is_valid():
		return
	_was_kept = _fighter.keeps_place
	_fighter.keeps_place = true
	_fighter.comes_back = _try_again


func _free_fighter() -> void:
	if not _fighter.comes_back.is_valid():
		return
	_fighter.comes_back = Callable()
	_fighter.keeps_place = _was_kept


func _exit_tree() -> void:
	if is_instance_valid(launcher):
		launcher.is_hurried = false
	if is_instance_valid(_fighter):
		_free_fighter()
	if is_instance_valid(player):
		_shade_from_lantern(false)
		player.camera_rig.stand_back = 0.0
		for post: StaticBody3D in arena.posts if is_instance_valid(arena) else ([] as Array[StaticBody3D]):
			player.camera_rig.see_through(post, false)
		player.camera_rig.climbs = true
		player.camera_rig.held_shoulder = 0.0


func _try_again() -> void:
	is_first_look = false
	launcher.release(0.0)
	var so_far: Array[int] = []
	for plate: GulletPlate in body.all_plates():
		so_far.append(plate.times_cracked())
	player.global_position = arena.to_global(Vector3(0, 0.05, 5.5))
	player.reset_motion()
	player.reset_physics_interpolation()
	player.camera_rig.look_along(arena.global_basis * Vector3.FORWARD)
	(player.get_node(^"LanternSpirit") as LanternSpirit).snap_to_player()
	take_up(part, torn.duplicate())
	# What they broke stays broken.
	for i: int in 3:
		if not body.all_plates()[i].is_torn:
			body.all_plates()[i].set_cracked(so_far[i])
	if part == 1:
		begin()
	tried_again.emit()


func _clear() -> void:
	tendril.leave(true)
	_hand_over()
	_mark.hide()
	_jet.hide()
	_stray = Stray.NONE
	_pulls = 0.0
	_warned = false
	player.camera_rig.stand_back = 0.0
	for plate: GulletPlate in body.all_plates():
		plate.is_exposed = false
		plate.is_braced = false
		plate.drop()


func _enter(next: Step) -> void:
	step = next
	clock = 0.0
	_warned = false


func _here() -> Vector3:
	return arena.to_local(player.global_position)


# Beside a pillar there is no room behind them. Rather than run up their back, or go and look down
# from the roof, the camera stays at their shoulder until what they pulled has come away.
func _hold_the_view(delta: float) -> void:
	var rig: CameraRig = player.camera_rig
	var in_it: bool = step not in [Step.ASLEEP, Step.GONE]
	rig.climbs = not in_it
	if is_on() and part == 3:
		rig.stand_back = move_toward(rig.stand_back, BACK_AT_WORK if _lingers > 0.0 else BACK_AT_LAST, delta * 3.0)
	_lingers = LINGERS if in_it and launcher.state == Grapple.State.HEAVING else _lingers - delta
	rig.held_shoulder = move_toward(rig.held_shoulder, 1.0 if _lingers > 0.0 else 0.0,
			delta * (6.0 if _lingers > 0.0 else 1.4))
	# From one side, so that they, the chain and its eye are all seen. Their own hand on the view wins.
	if part == 3 and _lingers > 0.0 and _hangs() and not rig.is_steered():
		var way: Vector3 = body.mouth() - player.global_position
		var ease_in: float = 1.0 - exp(-delta * 3.0)
		rig.yaw = lerp_angle(rig.yaw, atan2(-way.x, -way.z) - deg_to_rad(ROUND), ease_in)
		rig.pitch = lerp_angle(rig.pitch, deg_to_rad(LEVEL), ease_in)
	_see_past_the_pillar(delta)


# With your back to the pillar there is no room for the camera, so it goes back through it.
func _see_past_the_pillar(delta: float) -> void:
	var on: int = arena.anchors.find(launcher.hangs_from()) if _hangs() and _lingers > 0.0 else -1
	for i: int in arena.posts.size():
		var was: float = _thinned[i]
		_thinned[i] = move_toward(was, 1.0 if i == on else 0.0, delta * 4.0)
		if _thinned[i] == was:
			continue
		# All of it: what was left was a grid of dots over the water.
		arena.thin_out(i, _thinned[i])
		if was == 0.0 or _thinned[i] == 0.0:
			player.camera_rig.see_through(arena.posts[i], was == 0.0)


# However the chain came off: they jumped, or fell, or were hit. Or the button alone would go on
# tearing at it from the floor.
func _let_go_with_the_hook() -> void:
	if launcher.state == Grapple.State.HEAVING:
		return
	for plate: GulletPlate in body.all_plates():
		plate.drop()


func _hangs() -> bool:
	return launcher.hangs_from() != null


func _physics_process(delta: float) -> void:
	_let_go_with_the_hook()
	_watch_water(delta)
	_hold_the_view(delta)
	_feel_the_ring(delta)
	launcher.is_hurried = is_spitting() or tendril.act in [GulletTendril.Act.RAISED, GulletTendril.Act.SWEEPING]
	if not is_on():
		return
	clock += delta
	_hand_over()
	if _fighter.is_down:
		_pulls = 0.0
		return
	match step:
		Step.WAKING:
			_wake()
		Step.RESTING:
			if clock >= REST and not launcher.is_flying():
				_next()
		Step.TORRENT:
			_torrent()
		Step.SLAM, Step.SWEEP:
			if tendril.is_away():
				_enter(Step.RESTING)
		Step.SUCTION:
			_suck(delta, MILD, PULL_TIME)
		Step.OPEN:
			_gasp()
		Step.DIVING:
			if clock >= 0.0 and not _warned:
				_warned = true
				body.dive(2.4)
				cue.emit(&"goes_down", body.mouth())
			if clock >= 2.4:
				_go_under()
		Step.UNDER:
			_creep()
		Step.RISING:
			if clock >= 2.0:
				_enter(Step.RESTING)
		Step.INHALE:
			_suck(delta, STRONG, INHALES)
		Step.SLACK:
			_slacken()
		Step.DYING:
			_die()


# What it does, in order. Each thing is met by itself before it is mixed with another.
func _plan() -> void:
	match part:
		1:
			match _went_first:
				0:
					_list.assign([&"torrent", &"open"])
				1:
					_list.assign([&"slam", &"suction", &"slam", &"torrent", &"open"])
				_:
					_list.assign([&"torrent", &"suction", &"slam", &"open"])
		2:
			match _went_first:
				0:
					_list.assign([&"sweep", &"limb"])
				1:
					_list.assign([&"sweep", &"sweep", &"limb"])
				_:
					_list.assign([&"torrent", &"sweep", &"limb"])
	_went_first += 1


func _next() -> void:
	if part == 3:
		_enter(Step.INHALE)
		return
	if _list.is_empty():
		_plan()
	var what: StringName = _list.pop_front()
	_swept_last = _swept_last and what == &"sweep"
	match what:
		&"torrent":
			_jets = 1 if _went_first == 1 and is_first_look else 3
			jet_tell = TELL_FIRST if _went_first == 1 else TELL
			_enter(Step.TORRENT)
			_take_aim()
		&"slam", &"limb":
			_throw_limb(what == &"limb")
		&"sweep":
			_throw_sweep()
		&"suction":
			_enter(Step.SUCTION)
		&"open":
			_lie_open()


func _wake() -> void:
	var beats: Array[float] = [4.0, 7.0, 10.0, 11.3, 12.4, 13.2, 15.5, 19.5]
	var quick: Array[float] = [0.0, 0.0, 0.1, 0.25, 0.4, 0.55, 0.3, 1.9]
	var at: Array[float] = beats if is_first_look else quick
	while _waking < at.size() and clock >= at[_waking]:
		match _waking:
			0:
				cue.emit(&"water_turns", body.mouth())
			1:
				cue.emit(&"pebbles", arena.global_position)
			2, 3, 4, 5:
				body.open_eye(_waking - 2)
				cue.emit(&"eye_opens", body.eyes[_waking - 2].global_position)
			6:
				body.rise(3.4 if is_first_look else 1.5)
				player.camera_rig.stand_back = BACK
				cue.emit(&"heaves_up", body.mouth())
				_shake(0.08)
			7:
				body.roar()
				cue.emit(&"first_roar", body.mouth())
				_shake(0.1)
		_waking += 1
	if _waking >= at.size() and clock >= (FIRST_LOOK if is_first_look else 2.6):
		part = 1
		part_begun.emit(1)
		_enter(Step.RESTING)


# The mark follows them, stops, and then the water comes down on it.
func _torrent() -> void:
	if clock < 0.0:
		return
	if not _warned:
		_warned = true
		_mark.show()
		cue.emit(&"torrent_warns", body.mouth())
	if clock < jet_tell:
		if clock < jet_tell - LOCKS:
			_take_aim()
		body.draw_breath(smoothstep(0.0, 0.9, clock / jet_tell))
		_show_mark(clock / jet_tell)
		return
	_let_fly()
	_jets -= 1
	if _jets > 0:
		_enter(Step.TORRENT)
		jet_tell = TELL
		clock = -0.35
		return
	_enter(Step.RESTING)
	clock = REST - (AFTER_WATER if not _list.is_empty() and _list[0] == &"sweep" else 0.5)


func _let_fly() -> void:
	body.spit()
	_mark.hide()
	_show_jet()
	cue.emit(&"torrent_hits", _aim)
	_shake(0.05)
	if player.global_position.distance_to(_aim) < JET_RADIUS + 0.25:
		_hurt(1, body.mouth())


func _take_aim() -> void:
	_aim = player.global_position
	if not _hangs():
		var local: Vector3 = _here()
		_aim = arena.to_global(Vector3(local.x, 0.0, local.z))


func _throw_limb(sticks: bool) -> void:
	_side = -1 if _here().x > 0.0 else 1
	tendril.position = _limb_root(_side)
	_enter(Step.SLAM)
	tendril.slam(player.global_position, sticks)
	body.heft(&"slam")


# The arms come out of the water either side of its mouth, wherever that is.
func _limb_root(side: int) -> Vector3:
	var round_it: Basis = Basis(Vector3.UP, body.rotation.y)
	return round_it * Vector3(side * 7.5, 0, 2.5) + body.position.limit_length(14.0)


func _throw_sweep() -> void:
	_enter(Step.SWEEP)
	# The second of two comes back the other way.
	_side = -_side if _swept_last else (-1 if _here().x > 0.0 else 1)
	_swept_last = true
	var facing: float = rad_to_deg(body.rotation.y) + 180.0
	tendril.position = body.position.limit_length(12.5)
	tendril.sweep(facing - 80.0 * _side, 160.0 * _side)
	body.heft(&"sweep")


func _on_slam(hit: bool) -> void:
	_shake(0.09)
	HookLauncher.rumble(0.6, 0.9, 0.2)
	if hit and part == 2:
		# Another go: it only sticks when it hits nobody.
		_list.push_front(&"limb")
	elif tendril.may_stick and not hit:
		body.heft(&"stuck")


# Next to a stuck arm the button is the knife's, and then the hook is back in their hand.
func _hand_over() -> void:
	var bar: Toolbar = player.toolbar
	var near: float = KNIFE_NEAR + (KNIFE_SLACK if _put_by >= 0 else 0.0)
	var wanted: bool = tendril.can_be_cut() and not _hangs() and not launcher.is_flying() \
			and not _fighter.is_down and tendril.nearest(player.global_position).distance_to(player.global_position) < near
	if wanted and _put_by < 0 and launcher.is_in_hand() and not launcher.is_aiming():
		var held: int = bar.selected_index
		bar.select_knife()
		if bar.selected_index != held:
			_put_by = held
	elif not wanted and _put_by >= 0:
		if _fighter.is_knife_out() and not _fighter.combo.is_cutting():
			bar.select(_put_by)
			_put_by = -1
		elif not _fighter.is_knife_out():
			# They chose something else themselves.
			_put_by = -1


func _on_pulled_free() -> void:
	_got_free += 1
	if _got_free >= TIRES:
		_on_cut_loose()


func _on_cut_loose() -> void:
	_got_free = 0
	_shake(0.08)
	player.camera_rig.show_point(tendril.along(0.3) + Vector3.UP * 2.0)
	body.roar()
	cue.emit(&"hurt_roar", body.mouth())
	_list.assign([&"open"])
	if body.position.z > 0.0:
		_enter(Step.DIVING)
		clock = -1.0


# Everything loose goes towards the mouth, and so do you. An anchor holds.
func _suck(delta: float, hard: float, seconds: float) -> void:
	if not _warned:
		_warned = true
		cue.emit(&"suction_warns" if step == Step.SUCTION else &"inhales", body.mouth())
		body.drink(true)
	var t: float = clock - PULL_TELL
	_pulls = hard * smoothstep(0.0, 0.7, t) * (1.0 - smoothstep(seconds - 0.4, seconds, t))
	body.iron.is_braced = step == Step.INHALE and t > 0.0
	_drag(delta)
	if t < seconds:
		return
	_pulls = 0.0
	body.drink(false)
	body.iron.is_braced = false
	_enter(Step.SLACK if step == Step.INHALE else Step.RESTING)


func _drag(delta: float) -> void:
	if _pulls <= 0.0 or _hangs() or not player.controls_enabled or player.is_dodging():
		return
	var way: Vector3 = (body.mouth() - player.global_position).slide(Vector3.UP).normalized()
	player.move_and_collide(way * _pulls * delta)


# It lies there getting its breath, with its armour off its skin.
func _lie_open() -> void:
	_enter(Step.OPEN)
	_set_open(true)
	cue.emit(&"gasps", body.mouth())
	if not _hangs() and not launcher.is_aiming():
		player.camera_rig.show_point(arena.anchors[0 if _here().x < 0.0 else 1].ring())


func _set_open(open: bool) -> void:
	for side: int in 2:
		body.plates[side].is_exposed = open and not torn[side]
	body.gape(open)


func _gasp() -> void:
	var held: bool = false
	for side: int in 2:
		held = held or body.plates[side].is_gripped
	# It can't shut on somebody in the middle of it, for a while.
	if clock < _window or held and clock < _window + 4.0:
		return
	_set_open(false)
	cue.emit(&"shuts", body.mouth())
	_missed_windows = mini(_missed_windows + 1, 3)
	_window = WINDOW + MERCY * _missed_windows
	if not _has_hauled:
		_explain()
	_enter(Step.RESTING)


func _slacken() -> void:
	if not _warned:
		_warned = true
		body.iron.is_exposed = true
		body.show_rings()
		cue.emit(&"slackens", body.mouth())
		_stray = Stray.NONE if clock < STRAY_AT else Stray.OVER
	_spit_at_idlers()
	var iron: GulletPlate = body.iron
	var nearly: bool = iron.is_pulled and iron.times_cracked() >= iron.cracks - 1
	if clock >= SLACKS + (LAST_STRETCH if nearly else 0.0):
		_enter(Step.INHALE)


# Nobody who is up on a ring is spat at. Anybody still on the floor has to keep moving.
func _spit_at_idlers() -> void:
	if clock < STRAY_AT or _stray == Stray.OVER:
		return
	if _stray == Stray.NONE:
		_stray = Stray.OVER if _hangs() else Stray.COMING
		if _stray == Stray.OVER:
			return
		_mark.show()
		jet_tell = TELL_FIRST
		cue.emit(&"torrent_warns", body.mouth())
	var t: float = clock - STRAY_AT
	if t < TELL_FIRST:
		if t < TELL_FIRST - LOCKS and not _hangs():
			_take_aim()
		_show_mark(t / TELL_FIRST)
		return
	_stray = Stray.OVER
	_let_fly()


# How the ring they hang from is bearing up: in their hands, and to be seen.
func _feel_the_ring(delta: float) -> void:
	var worn: float = wear()
	var ring: Grip = launcher.hangs_from() if worn > 0.0 else null
	if _loose != null and _loose != ring:
		(_loose as GoldRing).work_loose(0.0)
	_loose = ring
	if ring == null:
		return
	(ring as GoldRing).work_loose(worn)
	_buzz -= delta
	if _buzz <= 0.0 and body.iron.is_pulled:
		_buzz = 0.1
		HookLauncher.rumble(0.2 + 0.8 * worn, worn, 0.15)
	if worn > 0.3 and _told_ease == 0:
		_tell_to_ease()


func _tell_to_ease() -> void:
	if _told_ease < 2:
		(player.get_node(^"LanternSpirit") as LanternSpirit).remark(&"gullet_ease", &"gullet")
	_told_ease += 1


# They have seen the green ring and can't think what to do about it.
func _explain() -> void:
	player.camera_rig.show_point(arena.anchors[0 if _here().x < 0.0 else 1].ring())
	if _explained < 2:
		(player.get_node(^"LanternSpirit") as LanternSpirit).remark(&"gullet_hang", &"gullet")
	_explained += 1


func _on_gripped(plate: GulletPlate) -> void:
	_has_hauled = true
	cue.emit(&"chain_takes", plate.global_position)


func _hold_still(ticks: int) -> void:
	(player.get_node(^"HitStop") as HitStop).freeze(ticks)


func _on_cracked(times: int, plate: GulletPlate) -> void:
	cue.emit(&"stone_cracks", plate.global_position)
	body.flinch(plate)
	_shake(0.05 + 0.03 * times)
	HookLauncher.rumble(0.5, 0.9, 0.16)
	_hold_still(CRACK_HOLDS)
	if plate != body.iron:
		_shrug_off(plate)


# Each crack hurts, and it wrenches itself off the hook: one to each time it lies open.
func _shrug_off(plate: GulletPlate) -> void:
	plate.drop()
	_set_open(false)
	cue.emit(&"hurt_roar", body.mouth())
	_missed_windows = 0
	_window = WINDOW
	_enter(Step.RESTING)
	clock = -1.2


func _on_refused(plate: GulletPlate) -> void:
	cue.emit(&"strains", plate.global_position)
	if not _hangs() and _explained < 2:
		_explain()


func _on_anchor_gave() -> void:
	var ring: Grip = launcher.hangs_from()
	arena.slip(maxi(arena.anchors.find(ring), 0))
	cue.emit(&"anchor_gives", player.global_position)
	_shake(0.1)
	launcher.release(0.0)
	_tell_to_ease()


func _on_torn(plate: GulletPlate) -> void:
	cue.emit(&"plate_tears", plate.global_position)
	_shake(0.16)
	HookLauncher.rumble(1.0, 1.0, 0.4)
	_hold_still(TEAR_HOLDS)
	body.flinch(plate)
	if plate == body.iron:
		_throw_off(plate)
		_pulls = 0.0
		_mark.hide()
		_stray = Stray.OVER
		_jet.hide()
		tendril.leave()
		_enter(Step.DYING)
		won.emit(_quality())
		return
	var side: int = body.plates.find(plate)
	torn[side] = true
	_set_open(false)
	_throw_off(plate)
	player.camera_rig.show_point(plate.global_position)
	plate_lost.emit(side)
	_list.clear()
	_went_first = 0
	_missed_windows = 0
	_window = WINDOW
	if part == 1:
		part = 2
		part_begun.emit(2)
		cue.emit(&"great_wave", body.mouth())
		_enter(Step.DIVING)
		clock = -1.7
	else:
		part = 3
		body.bare_iron(true)
		part_begun.emit(3)
		cue.emit(&"great_wave", body.mouth())
		_enter(Step.SLACK)
		clock = SLACKS - 1.6


# Off it comes, turning over, up and then down into the water. An armour plate goes in towards the
# mouth, clear of whoever hangs beside it. The iron comes along the chain at whoever pulled it.
func _throw_off(plate: GulletPlate) -> void:
	var flung: Node3D = Node3D.new()
	add_child(flung)
	flung.global_transform = plate.global_transform
	for child: Node in plate.get_children():
		# Its model is a scene of its own, with the stone further in.
		if child is Node3D and not child is CollisionShape3D:
			flung.add_child(child.duplicate())
	plate.be_gone()
	var side: float = signf(plate.position.x)
	var lands: Vector3 = Vector3(side * ARMOUR_LANDS.x, GulletArena.WATER, ARMOUR_LANDS.y)
	if plate == body.iron:
		side = -1.0 if _here().x < 0.0 else 1.0
		lands = Vector3(side * IRON_LANDS.x, GulletArena.WATER, IRON_LANDS.y)
	var from: Transform3D = flung.transform
	var to: Vector3 = to_local(arena.to_global(lands))
	var goes: Tween = flung.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	goes.tween_method(_fly.bind(flung, from, to, side), 0.0, 1.0, FLIES)
	goes.tween_callback(func() -> void:
		WaterSplash.make(self, arena.to_global(lands), 2.6)
		cue.emit(&"falls_in", arena.to_global(lands)))
	# And on down, until the last of it is under.
	goes.tween_method(_fly.bind(flung, from, to, side), 1.0, 1.4, FLIES * 0.4)
	goes.tween_callback(flung.queue_free)


func _fly(share: float, flung: Node3D, from: Transform3D, to: Vector3, side: float) -> void:
	flung.position = from.origin.lerp(to, share) + Vector3.UP * RISES * 4.0 * share * (1.0 - share)
	flung.basis = Basis.from_euler(Vector3(2.4, 0.8, side * -3.0) * share) * from.basis


func _go_under() -> void:
	_enter(Step.UNDER)
	body.be_under()
	cue.emit(&"silence", body.mouth())
	_dives += 1


# Under the water, with nothing to see but a shadow. The first time it takes a pillar with it and
# comes up there; after that it comes back to where it was.
func _creep() -> void:
	var elsewhere: bool = _list.is_empty()
	var quiet: float = QUIET if _dives == 1 else QUIET_AGAIN
	if not _warned and clock > quiet * 0.55:
		_warned = true
		if elsewhere:
			_side = -1 if _here().x > 0.0 else 1
		var goes: int = 0 if _side < 0 else 1
		if elsewhere and arena.stands(goes):
			arena.pull_under(goes)
			player.camera_rig.show_point(arena.foot_of(goes) + Vector3.UP * 5.0)
			cue.emit(&"pillar_goes", arena.foot_of(goes))
			_shake(0.06)
	if clock < quiet:
		return
	var turn: float = deg_to_rad(ELSEWHERE) * -_side if elsewhere else 0.0
	body.rotation.y = turn
	body.position = Basis(Vector3.UP, turn) * (GulletArena.MOUTH + Vector3.FORWARD * (FURTHER if elsewhere else 0.0))
	body.keep_off(CAUSEWAY)
	body.rise(1.6)
	cue.emit(&"comes_up", body.mouth())
	if elsewhere:
		# Where its eyes will be. They are still under the water.
		player.camera_rig.show_point(body.global_position + Vector3.UP * 6.5)
	_enter(Step.RISING)


func _die() -> void:
	if not _warned:
		_warned = true
		body.dive(4.0)
		cue.emit(&"last_call", body.mouth())
		cue.emit(&"great_wave", body.mouth())
		_shake(0.2)
	if clock < DIES:
		return
	body.hide()
	step = Step.GONE
	player.camera_rig.stand_back = 0.0
	if arena.shut(false):
		cue.emit(&"gate_falls", arena.way_home())
	player.camera_rig.show_point(arena.way_home())
	_free_fighter()
	beaten.emit(_quality())


func _quality() -> float:
	return clampf(1.0 - 0.1 * blows, 0.0, 1.0)


# Out of the water and back on the stone, with half a heart gone.
func _watch_water(delta: float) -> void:
	_wet = maxf(0.0, _wet - delta)
	var at: Vector3 = _here()
	if at.y > GulletArena.DROWNS or at.y < GulletArena.DROWNS - 9.0 or _wet > 0.0 or _fighter.is_down:
		return
	_wet = 1.0
	WaterSplash.make(self, arena.to_global(Vector3(at.x, GulletArena.WATER, at.z)), 1.2)
	cue.emit(&"goes_in", player.global_position)
	player.global_position = arena.to_global(arena.safe_spot(at))
	player.reset_motion()
	player.reset_physics_interpolation()
	(player.get_node(^"LanternSpirit") as LanternSpirit).snap_to_player()
	if is_on() and step != Step.DYING:
		blows += 1
		_fighter.sting()


func _struck_by(what: GulletTendril, halves: int) -> bool:
	return _hurt(halves, what.nearest(player.global_position) - what.global_basis.x * 0.1)


func _hurt(halves: int, from: Vector3) -> bool:
	if step == Step.DYING:
		return false
	if _fighter.is_slipping():
		_fighter.slip_past()
		return false
	if _fighter.receive_hit(halves, from, true) != Duellist.Hit.LANDED:
		return false
	blows += 1
	return true


func _shake(metres: float) -> void:
	player.camera_rig.shake(metres, Vector3.UP)


func _build_marks() -> void:
	_mark = MeshInstance3D.new()
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2.ONE * JET_RADIUS * 2.3
	_mark.mesh = sheet
	var danger: ShaderMaterial = ShaderMaterial.new()
	danger.shader = preload("res://shaders/great_mooring/maw_tell.gdshader")
	_mark.material_override = danger
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mark)
	_jet = MeshInstance3D.new()
	var rope: CylinderMesh = CylinderMesh.new()
	rope.top_radius = 1.1
	rope.bottom_radius = 0.5
	rope.height = 1.0
	rope.cap_top = false
	rope.cap_bottom = false
	_jet.mesh = rope
	var wet: ShaderMaterial = ShaderMaterial.new()
	wet.shader = preload("res://shaders/great_mooring/maw_jet.gdshader")
	_jet.material_override = wet
	_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_jet)
	for look: ShaderMaterial in [danger, wet]:
		var noise: NoiseTexture2D = NoiseTexture2D.new()
		noise.noise = FastNoiseLite.new()
		noise.seamless = true
		look.set_shader_parameter(&"noise", noise)
	_mark.hide()
	_jet.hide()


func _show_mark(share: float) -> void:
	_mark.global_position = _aim + Vector3.UP * 0.06
	var look: ShaderMaterial = _mark.material_override as ShaderMaterial
	look.set_shader_parameter(&"share", share)
	# It brightens as it stops: that is the moment to go.
	look.set_shader_parameter(&"fixed", smoothstep(0.0, 0.1, share * jet_tell - (jet_tell - LOCKS)))


func _show_jet() -> void:
	var from: Vector3 = body.mouth()
	var way: Vector3 = _aim - from
	_jet.global_position = from + way * 0.5
	_jet.global_basis = Basis(Quaternion(Vector3.UP, -way.normalized())) * Basis.from_scale(Vector3(1, way.length(), 1))
	_jet.show()
	var look: ShaderMaterial = _jet.material_override as ShaderMaterial
	look.set_shader_parameter(&"strength", 1.0)
	var fades: Tween = create_tween()
	fades.tween_interval(0.12)
	fades.tween_method(func(much: float) -> void: look.set_shader_parameter(&"strength", much), 1.0, 0.0, 0.35)
	fades.tween_callback(_jet.hide)
