class_name Clawshot
extends Grapple
## The chain launchers as a way of getting about (#1141): speed is kept from one chain to
## the next, and three ways of moving can be tried against each other ([ClawFeel.Model]).
## Only the experimental island uses it. The guns, chains, hands and sounds are [Grapple]'s.
##
## You are a weight at the end of a chain. Each tick you fall, the winch hauls (or not),
## and the chain stops you going further than its length. It is all moved with
## [method CharacterBody3D.move_and_slide], so nothing can take you through a wall.

## The chain took hold, and let go, with how fast you were going each time.
signal took_hold(speed: float)
signal left_chain(speed: float)

## What it says when nothing would catch, by why.
const WHY_NOT: Dictionary[ClawAim.Why, String] = {
	ClawAim.Why.NONE: "",
	ClawAim.Why.TOO_FAR: "Too far",
	ClawAim.Why.TOO_NEAR: "Too close",
	ClawAim.Why.BLOCKED: "Something's in the way",
	ClawAim.Why.SKIDS: "Won't hold",
}
## Sums a tick is split into, so a fast swing keeps its energy.
const STEPS: int = 4
## How far you may drift past the chain's reach while the hook is on its way, in metres.
const OUT_SLACK: float = 4.0
## The beat between biting and hauling, in seconds.
const SNAP: float = 0.05
## Feet dragging this long without the winch means you've landed.
const LANDED: float = 0.08
## The longest you're helped in over an edge after the top of the leap, in seconds.
const OVER_LONGEST: float = 0.5
## How high a lip in front of a top can be and still be climbed by hand, in metres.
const LIP: float = 0.3
## How much further on there must be ground for you to keep your speed over an edge, and
## how far down it can be, in metres. Otherwise you come down where you were going to stand.
const OVER_ROOM: float = 1.6
const OVER_DROP: float = 1.5
## Held for less than this it's a yank and no more, in seconds.
const YANK_ONLY: float = 0.2
## Still holding fire this long after the second claw bites, you mean it to haul you.
const MEANS_HAUL: float = 0.12
## How fast the claw keeps up with what it has hold of, in metres per second.
const CLAW_SLIPS: float = 40.0
## How long the heave of a yank takes, even if the claw has already let go, in seconds.
const HEAVE: float = 0.5
## Pulling at something steeper than this, the arm goes up to it, in degrees.
const STEEP_PULL: float = 24.0
## Going slower than this on a chain or a wall you're hanging about, not flying past, in
## metres a second, and how often people are told so, in seconds.
const HANGS_ABOUT: float = 6.0
const SEEN_EVERY: float = 0.4
## How long the body takes to straighten up from leaning on a chain, in seconds.
const STRAIGHTEN_UP: float = 0.3
## How wide the leaves thin out between the camera and you, and how near to it, in metres.
const LEAF_TUBE: float = 2.4
const LEAF_NEAR: float = 4.5
## Nearer than this your feet reach the wall you hang against, in metres from your chest, and
## going slower than this they can use it, in metres a second.
const FEET_REACH: float = 0.95
## The same for a wall you mean to climb beside, which may lean back from under the claw.
const BESIDE_WALL: float = 1.8
const FEET_KEEP_UP: float = 4.0
## How far the stick must be pushed at the wall, or away from it, to go up or down the chain.
const MEANS_UP: float = 0.6
## How far down to look for ground under a swing, in metres.
const DEPTH: float = 30.0

@export var feel: ClawFeel

## How long the chain is now, and how hard it pulls, for the measuring tools.
var length: float = 0.0
var tension: float = 0.0

var _grounded: float = 0.0
# What had you before the claw that has just bitten.
var _was_caught: HookCatch = null
# The speed being run off after a landing, and how much of it was added to your own last tick.
var _run: Vector3 = Vector3.ZERO
# How fast you were flying last tick, to tell when something stops you.
var _flew: Vector3 = Vector3.ZERO
var _added: Vector3 = Vector3.ZERO
var _winds: bool = false
# Hooked on from the ground: the winch lifts you clear by itself, held or not.
var _lifts: bool = false
# Going over an edge: how fast you're carried in over it, how high it is, and for how long yet.
var _over: Vector3 = Vector3.ZERO
var _over_top: float = 0.0
var _over_left: float = 0.0
# Whether there's ground past the spot, so you may keep your speed over it.
var _runs_on: bool = false
## The spot on top you're being carried in over, or INF.
var _over_stop: Vector3 = Vector3.INF
# How long the winch has been going since you last swung free.
var _wound: float = 0.0
var _reeled: bool = false
## Whether the winch has pulled you up against something and given up until you press again.
var _stalled: bool = false
# What a claw is pulling, and for how long it has.
var _tow: ClawPull = null
# Kept apart from it, as it may be gone while the claw is still out.
var _towing: bool = false
# Where the pull is, and how long the body still has to finish heaving at it.
var _pulls_at: Vector3 = Vector3.ZERO
var _heaving: float = 0.0
# When people below next hear that you're up there.
var _seen_in: float = 0.0
# How you were falling on the last tick you were in the air.
var _fell: Vector3 = Vector3.ZERO
var _tow_time: float = 0.0
# How long a press that came too soon still counts for.
var _wants: float = 0.0
# The first claw's hold, when both have you, how long its chain is, and whether the claw
# now in the air is to join it.
var _other: HookCatch = null
var _other_length: float = 0.0
var _joins: bool = false
## Whether fire has been let go since both claws bit: the next press throws you between them.
var _drawn: bool = false
# How fast you're going up the chain by hand (or down it, below 0).
var _shimmy: float = 0.0
# You let the chain out yourself, so it doesn't take itself back in.
var _let_out: bool = false
# Which way the wall you hang beside faces, or ZERO, and whether your feet are on it.
var _wall: Vector3 = Vector3.ZERO
var _feet_on: bool = false
# How fast you're really going at the end of the tick, apart from the straight move made for it.
var _going: Vector3 = Vector3.ZERO


func _ready() -> void:
	if feel == null:
		feel = ClawFeel.new()
	swing = feel
	super._ready()
	var claws: ClawAim = ClawAim.new(player)
	claws.climb_reach = feel.climb_reach
	_finder = claws
	_fit_chain()


## Not while the second claw is still in the air: there's no third to fire, and sending the
## same one somewhere else would leave it pulled both ways and never landing.
func can_fire() -> bool:
	return _second == null and _other == null and not _towing and super.can_fire()


## Whether a claw has hold of something you're pulling.
func is_pulling_something() -> bool:
	return _towing


## Whether you hang between two holds, with a claw in each.
func is_between() -> bool:
	return _other != null


func fire() -> bool:
	if super.fire():
		_wants = 0.0
		return true
	# Too soon: the other claw is still on its way.
	if state == State.OUT or state == State.TAUT or _second != null:
		_wants = feel.remember_press
	return false


func _fire_waiting(delta: float) -> void:
	if _wants <= 0.0:
		return
	_wants -= delta
	if not can_fire():
		return
	_wants = 0.0
	var next: HookCatch = _find()
	# Two quick presses at one place are one shot.
	if next != null and (not _held or next.point.distance_to(_caught.point) > 1.5):
		fire_at(next)


func _fire_second(caught: HookCatch) -> bool:
	# Nothing there to take: the button is for the winch, and the other claw stays home.
	if caught.kind == HookCatch.Kind.MISS:
		return false
	_joins = is_aiming()
	return super._fire_second(caught)


# A pot, a barrel or a crate gives way to it, where stone would ring (#1209).
func _clang() -> void:
	var from: Vector3 = _hand()
	var tip: Vector3 = _guns[_firing].tip
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, tip + from.direction_to(tip) * 0.2, HookAim.SOLID, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(look)
	if not hit.is_empty() and hit["collider"] is Breakable:
		var prop: Breakable = hit["collider"]
		if prop.smash(from):
			player.camera_rig.shake(Breakable.JOLT)
			return
	super._clang()


# What the claw would do there, or why it wouldn't.
func _prompt() -> String:
	if aim == null or state == State.FISHING or state == State.HANGING and not is_aiming():
		return super._prompt()
	if aim is ClawPull.Catch:
		return "Pull"
	if aim.kind == HookCatch.Kind.MISS:
		return WHY_NOT[(_finder as ClawAim).why]
	return super._prompt()


# The mark says it by its shape as well as its colour: whole where it holds you, broken
# where it pulls, with a peak over it where you'd end up on top, and struck through where
# it won't hold.
func _show() -> void:
	super._show()
	if aim == null:
		return
	var why: ClawAim.Why = (_finder as ClawAim).why
	var missed: bool = aim.kind == HookCatch.Kind.MISS
	var pulls: bool = aim is ClawPull.Catch
	if pulls:
		_mark_look.set_shader_parameter(&"ember", TO_YOU)
	_mark_look.set_shader_parameter(&"broken",
			1.0 if pulls or missed and why == ClawAim.Why.TOO_FAR else 0.0)
	_mark_look.set_shader_parameter(&"peak", 1.0 if not missed and not pulls \
			and (aim.kind == HookCatch.Kind.LAND or aim.has_top) else 0.0)
	_mark_look.set_shader_parameter(&"struck", 1.0 if missed \
			and why in [ClawAim.Why.SKIDS, ClawAim.Why.BLOCKED] else 0.0)


func _process(delta: float) -> void:
	super._process(delta)
	_see_through_leaves()
	_part_the_grass()


func _exit_tree() -> void:
	super._exit_tree()
	FoliageFade.clear_view()
	for grass: Node in get_tree().get_nodes_in_group(IslandGrass.GROUP):
		(grass as IslandGrass).part_near(0.0)
	var rig: CameraRig = player.camera_rig if is_instance_valid(player) else null
	if rig != null:
		rig.look_up = 0.0
		rig.head_tilt = 0.0
		rig.stand_back = 0.0


# Up among the branches the camera would sit inside the leaves. A duel has its own view.
func _see_through_leaves() -> void:
	if _detector.duelling:
		return
	var eye: Camera3D = player.camera_rig.camera
	if not eye.current or player.is_on_floor() and _looking_up() <= 0.0:
		FoliageFade.clear_view()
		return
	# Climbing, you look up at yourself, so the leaves in the way are below your feet too.
	var low: float = minf(eye.global_position.y, player.global_position.y) - LEAF_NEAR
	FoliageFade.set_view(eye.global_position, _chest(), low, LEAF_TUBE, LEAF_NEAR, 0.5)


# Looking up from the ground puts the camera down among the blades.
func _part_the_grass() -> void:
	var near: float = 0.0 if _detector.duelling else feel.grass_parts * _looking_up()
	for grass: Node in get_tree().get_nodes_in_group(IslandGrass.GROUP):
		(grass as IslandGrass).part_near(near)


# From 0, looking level, to 1, looking well up, with the launchers in your hands.
func _looking_up() -> float:
	var rig: CameraRig = player.camera_rig
	if not is_in_hand() or not rig.camera.current:
		return 0.0
	return smoothstep(deg_to_rad(8.0), deg_to_rad(28.0), rig.pitch)


## Whether the winch is hauling now.
func is_winding() -> bool:
	return state == State.PULLING and _winds


func _physics_process(delta: float) -> void:
	# Put somewhere else (out of the sea, say) while a hook is out: it can't have reached.
	if state == State.OUT and _chest().distance_to(_caught.point) > _finder.reach + OUT_SLACK:
		_wind_back()
	if _second != null and _chest().distance_to(_second.point) > _finder.reach + OUT_SLACK:
		_drop_second()
	(_finder as ClawAim).pulls = not _held and not _hanging
	super._physics_process(delta)
	_haul_it(delta)
	if not _held:
		_other = null
	_fire_waiting(delta)
	_carry_over(delta)
	_run_on(delta)
	_be_seen(delta)
	# The next hold is usually above you, so you can look for it without stopping to aim.
	var rig: CameraRig = player.camera_rig
	var ready: bool = is_in_hand()
	rig.look_up = move_toward(rig.look_up, feel.look_up if ready else 0.0, 90.0 * delta)
	rig.head_tilt = move_toward(rig.head_tilt, feel.head_tilt if ready else 0.0, 90.0 * delta)
	var off: bool = ready and (_held or _hanging) and not player.is_on_floor()
	rig.stand_back = move_toward(rig.stand_back, feel.stand_back if off else 0.0, 2.5 * delta)


# Landing at speed, you run it off: steer it with the stick, or pull back to brake. Your own
# legs are part of the speed, so this only ever adds what's left over.
func _run_on(delta: float) -> void:
	if _run.is_zero_approx():
		return
	var way: Vector3 = _run.normalized()
	var own: float = maxf(0.0, (player.velocity - _added).dot(way))
	var blocked: bool = player.is_on_wall() and player.get_wall_normal().dot(way) < -0.6
	if _held or _flying or blocked or not player.controls_enabled or player.is_dodging():
		_run = Vector3.ZERO
		return
	var stick: Vector3 = player.stick_direction()
	var along: float = stick.dot(way)
	var fade: float = feel.run_fade if along > 0.3 else \
			feel.run_brake if along < -0.3 else feel.run_stop
	if not player.is_on_floor():
		fade = 0.0 if along > -0.3 else feel.run_stop
	if along > 0.0:
		var turn: float = way.signed_angle_to(stick, Vector3.UP)
		_run = _run.rotated(Vector3.UP, clampf(turn, -feel.run_steer * delta,
				feel.run_steer * delta))
	_run = _run.move_toward(Vector3.ZERO, fade * delta)
	if _run.length() <= own:
		_run = Vector3.ZERO
		return
	_added = _run.normalized() * (_run.length() - own)
	player.lunge(_added)


# It has bitten something that comes to you, and you stay free to walk about.
func _take_hold(pull: ClawPull) -> void:
	_tow = pull
	_towing = true
	_tow_time = 0.0
	_guns[_firing].hold(_caught.point, true)
	_holding = _firing
	_sound(_taut, _hand(), 1.05)
	HookLauncher.rumble(0.5, 0.7, 0.12)
	player.camera_rig.shake(0.04, (_caught.point - _hand()).normalized())
	pull.bite(_caught.point)
	pull.yanked.emit(_hand())
	_pulls_at = _caught.point
	_heaving = HEAVE
	_enter(State.BACK)


# Feet planted and leaning back on it, or walking with the arm held out along the chain.
# These are the clips for fighting a big fish.
func _put_your_back_in(delta: float) -> void:
	var was: bool = _heaving > 0.0 or _towing or _clip in [&"Fish_Yank", &"Fish_Brace"]
	_character.backing = false
	if not was:
		return
	_heaving = maxf(0.0, _heaving - delta)
	if is_instance_valid(_tow):
		_pulls_at = _tow.bitten()
	var free: bool = player.controls_enabled and not _held and not player.is_dodging()
	if not free or not _towing and _heaving <= 0.0:
		_heaving = 0.0
		if _clip in [&"Fish_Yank", &"Fish_Brace"]:
			_stand_up()
		return
	player.face_towards(_pulls_at)
	if not _is_planted():
		if _towing:
			player.stride_factor *= AIM_PACE
			_character.backing = player.travel.dot(player.facing) < -0.2
		else:
			_heaving = 0.0
		if not _clip.is_empty():
			_stand_up()
		return
	var clip: StringName = &"Fish_Yank" if _heaving > 0.0 else &"Fish_Brace"
	if _clip != clip:
		_play(clip, &"hold" if clip == &"Fish_Yank" else &"loop")


func _be_seen(delta: float) -> void:
	if not player.is_on_floor():
		_fell = Vector3.ZERO if _held else player.velocity
	elif not _fell.is_zero_approx():
		Commotion.landed(get_tree(), player.global_position, _fell)
		_fell = Vector3.ZERO
	_seen_in = maxf(0.0, _seen_in - delta)
	if _held and _seen_in <= 0.0 and not player.is_on_floor() \
			and player.velocity.length() < HANGS_ABOUT:
		_seen_in = SEEN_EVERY
		Commotion.aloft(get_tree(), player.global_position)


func _stand_up() -> void:
	_clip = &""
	_character.release_pose(STRAIGHTEN_UP)


func _is_planted() -> bool:
	return player.is_on_floor() and player.stick_direction().is_zero_approx() \
			and player.travel.length() < 0.2 and not _is_steep_pull()


func _is_steep_pull() -> bool:
	var way: Vector3 = _hand().direction_to(_pulls_at)
	return absf(rad_to_deg(asin(clampf(way.y, -1.0, 1.0)))) > STEEP_PULL


func _is_arm_up() -> bool:
	if _towing or _heaving > 0.0:
		# Still holding the button you aimed with: the pull comes first.
		return not _is_planted()
	return super._is_arm_up()


func _sight_line() -> Vector3:
	if _towing and state != State.OUT and _second == null:
		return _pulls_at - _hand()
	return super._sight_line()


func _aiming_gun() -> int:
	return _firing if _towing else super._aiming_gun()


func _haul_it(delta: float) -> void:
	_put_your_back_in(delta)
	if not _towing:
		return
	_tow_time += delta
	var held: bool = Input.is_action_pressed(&"use_tool")
	if not is_instance_valid(_tow) or not is_in_hand() or not player.controls_enabled \
			or _detector.duelling or player.is_stumbling() \
			or not held and _tow_time > YANK_ONLY \
			or _hand().distance_to(_tow.bitten()) > _finder.reach + OUT_SLACK:
		_tow = null
		_towing = false
		_guns[_firing].reel()
		return
	var gun: HookLauncher = _guns[_firing]
	gun.tip = gun.tip.move_toward(_tow.bitten(), CLAW_SLIPS * delta)
	if held and _tow_time > YANK_ONLY and _hand().distance_to(_tow.bitten()) > _tow.near:
		_tow.hauled.emit(_hand(), delta)
		HookLauncher.rumble(0.25, 0.1, 0.05)


func _take_player() -> void:
	var loose: ClawPull.Catch = _caught as ClawPull.Catch
	if loose != null:
		if is_instance_valid(loose.pull):
			_take_hold(loose.pull)
		else:
			_wind_back()
		return
	var first: HookCatch = _anchor if _hanging else _was_caught
	var keeps: bool = _joins and _held and _is_apart(first, _caught)
	_joins = false
	super._take_player()
	_other = first if keeps else null
	_drawn = false
	if keeps:
		_other_length = _chest().distance_to(first.point)
	_was_caught = _caught
	_wound = 1.0
	_reeled = false
	_stalled = false
	_let_out = false
	_shimmy = 0.0
	# The hook has just stopped you being thrown about: carry on from the same speed.
	_time = TAUT_SECONDS - SNAP
	_grounded = 0.0
	_lifts = player.is_on_floor()
	length = _chest().distance_to(_caught.point)
	took_hold.emit(player.velocity.length())


# Far enough apart, as you see them, to hang between.
func _is_apart(one: HookCatch, two: HookCatch) -> bool:
	if one == null or one.kind != HookCatch.Kind.HANG or two.kind != HookCatch.Kind.HANG:
		return false
	return _spread(one, two) >= feel.between_from


func _spread(one: HookCatch, two: HookCatch) -> float:
	return rad_to_deg((one.point - _chest()).angle_to(two.point - _chest()))


func _drop_first() -> void:
	if _other == null:
		super._drop_first()


func _drift(delta: float) -> void:
	if not player.is_on_floor():
		player.velocity += Vector3.DOWN * feel.gravity * delta
	player.move_and_slide()


func _pull(delta: float) -> void:
	if _caught.kind == HookCatch.Kind.LINE:
		super._pull(delta)
		return
	if _other != null:
		_drawn = _drawn or not Input.is_action_pressed(&"use_tool")
		if _drawn or _time < TAUT_SECONDS - SNAP + MEANS_HAUL:
			_pull_between(delta)
			return
		# Climbing hand over hand: on up the new chain, and the old one comes away.
		_other = null
	var held: bool = feel.model == ClawFeel.Model.ASSISTED or Input.is_action_pressed(&"use_tool")
	_lifts = _lifts and not _is_clear_of_ground()
	# Pressing for the next hold isn't asking this one to haul.
	if _second != null and not feel.haul_on and feel.model != ClawFeel.Model.ASSISTED:
		held = false
	if not Input.is_action_pressed(&"use_tool"):
		_stalled = false
	_winds = (held or _lifts) and not _stalled
	_wound = _wound + delta if _winds else 0.0
	var before: Vector3 = player.global_position
	if _winds and _has_arrived():
		return
	_look_for_a_wall()
	_let_out = _let_out and not _winds
	_shimmy = _asked_to_shimmy()
	if _shimmy > 0.0 and _at_the_top():
		return
	_climb_chain(delta)
	var was: Vector3 = player.velocity
	_step_chain(delta)
	player.move_and_slide()
	if player.get_slide_collision_count() == 0:
		player.velocity = _going
	else:
		player.velocity = _up_the_face(was, player.velocity)
		length = maxf(length, _chest().distance_to(_caught.point))
	tension = maxf(0.0, ((player.velocity - was) / delta + Vector3.UP * feel.gravity).dot(
			_chest().direction_to(_caught.point)))
	_lie_along(delta)
	sneaker.burst(FLY_NOISE)
	# Head first while the winch has you, hanging by the hand while you swing.
	var clip: StringName = &"Hook_Fly" if _winds else \
			&"Hook_Shimmy" if _shimmy > 0.0 else &"Hook_Hang"
	if _clip != clip and _time > 0.085:
		_play(clip, &"loop")
	var moved: float = before.distance_to(player.global_position)
	_skim(moved)
	_mind_the_ground(moved, delta)


# Arrived, you hang still until you push: then it's up to the chain and your feet again.
func _hang(delta: float) -> void:
	super._hang(delta)
	if state != State.HANGING or _weight != null or is_aiming() or _time <= SETTLE:
		return
	if player.stick_direction().length() < 0.3:
		return
	_hanging = false
	_anchor = null
	_winds = false
	# Or the winch takes you straight back up, and you hang there whatever you press.
	_lifts = false
	_wound = 0.0
	_blocked = 0.0
	_grounded = 0.0
	length = _chest().distance_to(_caught.point)
	player.velocity = Vector3.ZERO
	_enter(State.PULLING)


# At a wall the stick is enough: at it to go up, away from it to go down. Hanging free the
# stick swings you, so there you hold sprint and push up or down.
func _asked_to_shimmy() -> float:
	if _winds or _lifts or _second != null or is_aiming() or player.is_on_floor():
		return 0.0
	var way: float = 0.0
	if Input.is_action_pressed(&"sprint"):
		way = Input.get_axis(&"move_down", &"move_up")
	elif not _wall.is_zero_approx() and absf(player.velocity.dot(_wall)) < FEET_KEEP_UP:
		way = player.stick_direction().dot(-_wall)
	if absf(way) < MEANS_UP:
		return 0.0
	return feel.shimmy_up if way > 0.0 else -feel.shimmy_down


# Up as far as the claw, with an edge there: over it.
func _at_the_top() -> bool:
	if not _caught.has_top or _chest().distance_to(_caught.point) > feel.arrive_at \
			or player.stick_direction().dot(-_caught.out) < MEANS_UP:
		return false
	player.velocity = Vector3.ZERO
	_start_climb()
	return true


func _climb_chain(delta: float) -> void:
	if _shimmy > 0.0:
		var from: float = minf(length, _chest().distance_to(_caught.point))
		length = maxf(minf(from, feel.shimmy_least), from - _shimmy * delta)
	elif _shimmy < 0.0:
		_let_out = true
		length = minf(length - _shimmy * delta, maxf(length, _finder.reach))


# The wall in reach, as you hang: the one the claw is in, or else whatever is right in front of
# the way you push, or behind it.
func _look_for_a_wall() -> void:
	_wall = Vector3.ZERO
	_feet_on = false
	if _winds:
		return
	var stick: Vector3 = player.stick_direction()
	var out: Vector3 = _caught.out.slide(Vector3.UP)
	var clear: bool = stick.length() >= MEANS_UP
	if out.length() >= 0.5 and _is_wall_towards(-out.normalized()):
		# With your feet on it, sideways is for running along it, whatever is in the way.
		clear = clear and not _feet_on and absf(stick.normalized().dot(_wall)) < MEANS_UP
	if not clear:
		return
	var known: Vector3 = _wall
	var on: bool = _feet_on
	if not _is_wall_towards(stick.normalized()) and not _is_wall_towards(-stick.normalized()):
		_wall = known
		_feet_on = on


func _is_wall_towards(way: Vector3) -> bool:
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_chest(),
			_chest() + way * BESIDE_WALL, HookAim.SOLID, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(look)
	if hit.is_empty():
		return false
	var face: Vector3 = hit["normal"]
	face = face.slide(Vector3.UP)
	# Glancing past something isn't being up against it.
	if face.length() < 0.5 or face.normalized().dot(-way) < MEANS_UP:
		return false
	_wall = face.normalized()
	var at: Vector3 = hit["position"]
	_feet_on = at.distance_to(_chest()) <= FEET_REACH
	return true


func _step_chain(delta: float) -> void:
	var tick: float = delta / STEPS
	var at: Vector3 = _chest()
	var going: Vector3 = player.velocity
	var stick: Vector3 = Vector3.ZERO if is_aiming() else player.stick_direction()
	var push: Vector3 = stick * feel.steer
	var steady: float = 0.0
	if Input.is_action_pressed(&"sprint") and not _winds:
		push = Vector3.ZERO
	elif not is_zero_approx(_shimmy):
		push = push.slide(_wall)
	elif _feet_on:
		# Running along it. Away from it and at it are for going down and up the chain.
		var along_wall: Vector3 = stick.slide(_wall)
		if going.length() < FEET_KEEP_UP:
			push = along_wall * feel.wall_push
			steady = feel.wall_steady if along_wall.length() < 0.3 else 0.0
		else:
			push += along_wall * (feel.wall_push - feel.steer)
	# Lifting you clear is gentle, and leaves you the speed you ran in with.
	var slow: bool = feel.model == ClawFeel.Model.PHYSICAL \
			or _lifts and not Input.is_action_pressed(&"use_tool")
	var most: float = feel.slow_winch_speed if slow else feel.winch_speed
	var hauling: float = feel.slow_haul if slow else feel.haul
	var wanted: float = length if slow or _let_out else minf(length, _clear_length())
	var across: Vector3 = going.slide(at.direction_to(_caught.point))
	_reeled = _winds and not _lifts and feel.model == ClawFeel.Model.HYBRID \
			and _wound < feel.reel_for and (_reeled or across.length() > feel.reel_from)
	for i: int in STEPS:
		var to: Vector3 = _caught.point - at
		var way: Vector3 = to.normalized()
		if _reeled:
			# Less chain, so round you go faster: what a skater does with their arms.
			var now: float = minf(length, to.length())
			length = maxf(minf(now, 2.5), now - feel.reel_speed * tick)
			going = going.slide(way) * (now / length)
		going += Vector3.DOWN * feel.gravity * tick
		going += (push - way * push.dot(way)) * tick
		going *= exp(-steady * tick)
		going -= going * going.length() * feel.air_drag * tick
		if _winds and not _reeled:
			var along: float = going.dot(way)
			if along < most:
				going += way * minf(hauling * tick, most - along)
			if not slow:
				# The winch takes you there and nowhere else. Let go of it to swing wide.
				var astray: Vector3 = going - way * going.dot(way)
				# It comes on gradually after a swing, so pressing a little long costs little.
				var grip: float = smoothstep(feel.reel_for, feel.reel_for + 0.3, _wound)
				going -= astray * (1.0 - exp(-feel.straighten * grip * tick))
		elif not _reeled:
			length = move_toward(length, wanted, feel.take_in * tick)
		going = going.limit_length(feel.top_speed)
		at += going * tick
		var out: Vector3 = at - _caught.point
		if _winds and not _reeled:
			length = minf(length, out.length())
		if out.length() > length:
			var outward: Vector3 = out.normalized()
			at = _caught.point + outward * length
			going -= outward * maxf(0.0, going.dot(outward))
	# One straight move for the tick, then the speed it really ends with.
	var step: Vector3 = (at - _chest()) / delta
	player.velocity = step if step.length() < going.length() * 1.5 + 2.0 else going
	_going = going


# Held between two holds. Pull back to let the chains out, then press and both winches throw
# you through the gap, letting go as you pass between them.
func _pull_between(delta: float) -> void:
	_winds = _drawn and Input.is_action_pressed(&"use_tool") and _time > SNAP
	_wound = _wound + delta if _winds else 0.0
	var tick: float = delta / STEPS
	var at: Vector3 = _chest()
	var going: Vector3 = player.velocity
	var middle: Vector3 = (_caught.point + _other.point) * 0.5
	var stick: Vector3 = Vector3.ZERO if is_aiming() else player.stick_direction()
	if not _winds and stick.dot((middle - at).slide(Vector3.UP).normalized()) < -0.3:
		var longest: float = _finder.reach
		length = maxf(length, minf(length + feel.draw_back * delta, longest))
		_other_length = maxf(_other_length, minf(_other_length + feel.draw_back * delta, longest))
	for i: int in STEPS:
		going += (Vector3.DOWN * feel.gravity + stick * feel.steer) * tick
		going -= going * going.length() * feel.air_drag * tick
		if _winds:
			going += (at.direction_to(_caught.point) + at.direction_to(_other.point)) \
					* feel.sling_haul * tick
			going = going.limit_length(feel.sling_speed)
		at += going * tick
		if _winds:
			length = minf(length, at.distance_to(_caught.point))
			_other_length = minf(_other_length, at.distance_to(_other.point))
		# Each chain in turn, more than once, or the last always wins.
		for k: int in 3:
			for one: bool in [true, false]:
				var hold: Vector3 = _caught.point if one else _other.point
				var most: float = length if one else _other_length
				var out: Vector3 = at - hold
				if out.length() > most:
					var outward: Vector3 = out.normalized()
					at = hold + outward * most
					going -= outward * maxf(0.0, going.dot(outward))
	var before: Vector3 = player.global_position
	var step: Vector3 = (at - _chest()) / delta
	player.velocity = step if step.length() < going.length() * 1.5 + 2.0 else going
	player.move_and_slide()
	if player.get_slide_collision_count() == 0:
		player.velocity = going
	else:
		length = maxf(length, _chest().distance_to(_caught.point))
		_other_length = maxf(_other_length, _chest().distance_to(_other.point))
	_lie_along(delta)
	if _clip != &"Hook_Hang" and _time > 0.085:
		_play(&"Hook_Hang", &"loop")
	var moved: float = before.distance_to(player.global_position)
	_skim(moved)
	var through: bool = (middle - _chest()).dot(player.velocity) <= 0.0
	if _winds and _wound > 0.08 and (through or _spread(_caught, _other) > 150.0):
		_look_to_the_next()
		_throw(player.velocity)
		return
	_blocked = _blocked + delta if _winds and moved < 1.0 * delta else 0.0
	if _blocked > BLOCKED_SECONDS:
		_throw(Vector3.UP * 2.0)


# Running into something at speed carries you up its face, rather than stopping you dead.
# Going [param was] before it and [param now] after, this is how fast you go instead.
func _up_the_face(was: Vector3, now: Vector3) -> Vector3:
	if was.length() < feel.scramble_from or now.length() > was.length() * 0.5:
		return now
	var face: Vector3 = Vector3.ZERO
	for i: int in player.get_slide_collision_count():
		face += player.get_slide_collision(i).get_normal()
	if face.is_zero_approx():
		# Whatever stopped you pushed straight back.
		face = now - was
	face = face.normalized()
	var up: Vector3 = Vector3.UP.slide(face)
	# Flat ground has no face to run up, and an overhang throws nobody upwards.
	if up.length() < 0.25 or face.y < -0.2:
		return now
	var pace: float = was.length() * feel.scramble
	return (was.slide(face) + up.normalized() * pace).limit_length(pace)


# Whether you'd swing from here without your feet touching down. There's no swinging from
# something low, so then it's never clear, and the winch takes you all the way.
func _is_clear_of_ground() -> bool:
	return not player.is_on_floor() and _caught.point.y > _chest().y + 1.0 \
			and length <= _clear_length() + 0.05


# The longest the chain can be and still keep your feet off the ground.
func _clear_length() -> float:
	if _caught.point.y < _chest().y + 1.0:
		return length
	var from: Vector3 = _caught.point + _caught.out * 0.6
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
			from + Vector3.DOWN * DEPTH, HookAim.SOLID, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(look)
	if hit.is_empty():
		return length
	var ground: Vector3 = hit["position"]
	return maxf(2.0, _caught.point.y - ground.y - HookAim.HEAD - feel.ground_clear)


# Up to where it bit: over the edge if there's one to go over, or hanging from it.
func _has_arrived() -> bool:
	var to: Vector3 = _caught.point - _chest()
	if to.length() > feel.arrive_at:
		return false
	var pushing: bool = player.stick_direction().dot(-_caught.out) > 0.5
	if _caught.kind == HookCatch.Kind.LAND or _caught.has_top:
		var spot: Vector3 = _caught.goal if _caught.kind == HookCatch.Kind.LAND else _caught.top
		if pushing or _caught.kind == HookCatch.Kind.LAND:
			_vault(spot)
			return true
	if _caught.kind == HookCatch.Kind.HANG:
		_arrive()
		return true
	return false


# A cliff that leans is under your feet too, but it's no place to stand.
func _has_ground_below() -> bool:
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	return player.test_move(player.global_transform, Vector3.DOWN * STANDS, hit) \
			and hit.get_normal().angle_to(Vector3.UP) <= player.floor_max_angle


# Over the edge in one go, with what speed you had going into the run.
func _vault(spot: Vector3) -> void:
	var fall: float = maxf(feel.gravity, player.get_gravity().length())
	var crest: float = _crest(spot)
	var rise: float = maxf(0.35, crest + 0.35 - player.global_position.y)
	var up: float = sqrt(2.0 * fall * rise)
	var flat: Vector3 = (spot - player.global_position).slide(Vector3.UP)
	var along: Vector3 = player.velocity.slide(Vector3.UP)
	var pace: float = clampf(maxf(along.length(), flat.length() / (up / fall)), 2.5, 9.0)
	_look_to_the_next()
	_throw(flat.normalized() * pace + Vector3.UP * up)
	_over = flat.normalized() * pace
	_over_top = crest
	_over_left = up / fall + OVER_LONGEST
	_over_stop = spot
	_runs_on = _goes_on(spot, flat.normalized())


# How high you must go to get in to [param spot]: rock often has a lip in front of its top.
func _crest(spot: Vector3) -> float:
	var highest: float = spot.y
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var above: float = maxf(spot.y, _caught.point.y) + HookAim.HEAD
	for i: int in 5:
		var at: Vector3 = _caught.point.lerp(spot, i / 5.0)
		at.y = above
		var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at,
				Vector3(at.x, spot.y, at.z), HookAim.SOLID, [player.get_rid()])
		var hit: Dictionary = space.intersect_ray(look)
		if not hit.is_empty():
			var lip: Vector3 = hit["position"]
			highest = maxf(highest, lip.y)
	return highest


# Whether there's ground to run on over past [param spot].
func _goes_on(spot: Vector3, way: Vector3) -> bool:
	var from: Vector3 = spot + way * OVER_ROOM + Vector3.UP * HookAim.HEAD
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
			from + Vector3.DOWN * (HookAim.HEAD + OVER_DROP), HookAim.SOLID, [player.get_rid()])
	return not player.get_world_3d().direct_space_state.intersect_ray(look).is_empty()


# Climbs by hand if the edge is in arm's reach, and otherwise throws you up over it.
func _start_climb() -> void:
	var top: Vector3 = _caught.top
	if top.y - player.global_position.y <= HookAim.CLIMB + HookAim.HANG \
			and _crest(top) - top.y < LIP:
		super._start_climb()
	if state != State.CLIMBING:
		_vault(top)


# A narrow top is no place to arrive at speed: you come down on it and go no further, unless
# you pull back.
func _carry_over(delta: float) -> void:
	if _over_left <= 0.0:
		return
	_over_left -= delta
	if not _flying or _held or not player.controls_enabled or player.is_on_floor() \
			or player.stick_direction().dot(_over.normalized()) < -0.3:
		_over_left = 0.0
	elif _over_stop != Vector3.INF and player.global_position.y > _over_top - 0.4:
		# No further than you can get in this tick, so you stop over it and drop.
		var left: Vector3 = (_over_stop - player.global_position).slide(Vector3.UP)
		if _runs_on:
			# Once you're over the edge, where you go is up to you.
			if left.dot(_over) <= 0.0:
				_over_left = 0.0
			else:
				player.fly_along(left.normalized() * _over.length())
			return
		player.fly_along((left / delta).limit_length(_over.length()))
		# Nor any further by running on once you land.
		_flat_speed = Vector3.ZERO


# On the ground with no winch running you're simply standing, or running, again.
func _mind_the_ground(moved: float, delta: float) -> void:
	_grounded = _grounded + delta if player.is_on_floor() and not _winds else 0.0
	if _grounded > LANDED:
		_throw(player.velocity)
		return
	_blocked = _blocked + delta if _winds and moved < 1.0 * delta else 0.0
	if _blocked > BLOCKED_SECONDS:
		if _chest().distance_to(_caught.point) < feel.arrive_at * 1.6 \
				and _caught.kind == HookCatch.Kind.HANG:
			_arrive()
		elif player.is_on_floor():
			_throw(Vector3.UP * 2.0)
		else:
			# Never dropped for getting caught on a corner: you swing until you say otherwise.
			_stalled = true
			_lifts = false
			_blocked = 0.0


func _lie_along(delta: float) -> void:
	var flat: Vector3 = player.velocity.slide(Vector3.UP)
	if is_aiming():
		flat = -player.camera_rig.camera.global_basis.z
	var turning: float = _ahead.signed_angle_to(_flat(flat, _ahead), Vector3.UP)
	if flat.length() > 1.5:
		_ahead = _ahead.rotated(Vector3.UP, turning * (1.0 - exp(-7.0 * delta)))
	if _clip != &"Hook_Hang":
		# The flying pose lies along the chain by itself.
		ChainSwing.lean(_model, Vector3.UP, _ahead, 12.0, delta)
		_model.position = _model.position.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
		return
	var way: Vector3 = _chest().direction_to(_caught.point)
	if _other != null:
		way = (way + _chest().direction_to(_other.point)).normalized()
	if way.y < 0.15:
		way = (way + Vector3.UP * (0.15 - way.y)).normalized()
	ChainSwing.lean(_model, way, _ahead, 12.0, delta)
	_hang_by_hand(way, delta)


# Swinging, the whole body already lies along the chain, so the pose mustn't tilt it too.
func _strike_pose(delta: float) -> void:
	super._strike_pose(delta)
	if is_instance_valid(_pose) and state == State.PULLING and _clip == &"Hook_Hang":
		_pose.tilt = 0.0


func _leap() -> void:
	if state == State.PULLING:
		_throw(player.velocity + Vector3.UP * feel.jump_rise * 0.6)
	else:
		super._leap()


func _throw(speed: Vector3) -> void:
	# Swinging straight on to the ground, there's no flight to remember the speed from.
	_flat_speed = speed.slide(Vector3.UP)
	_flew = speed
	left_chain.emit(speed.length())
	super._throw(speed)


func _glide() -> void:
	if not _held and player.controls_enabled and player.is_on_floor():
		if player.is_on_wall():
			# Touching down against a face: up it, rather than running on into it.
			var up: Vector3 = _up_the_face(_flew, player.velocity)
			if up != player.velocity:
				player.launch(up)
				_flew = up
				return
		_flying = false
		_run = _flat_speed.limit_length(feel.run_most) * feel.run_on
		# None of it is your own legs yet.
		_added = player.velocity.slide(Vector3.UP)
		sneaker.burst(LAND_NOISE)
		return
	super._glide()
	if _flying:
		# The same weight in the air as on the chain, so letting go isn't floating off.
		player.velocity.y -= maxf(0.0, feel.gravity - player.get_gravity().length()) \
				* get_physics_process_delta_time()
		player.velocity = player.velocity.limit_length(feel.top_speed)
		var onward: Vector3 = _up_the_face(_flew, player.velocity)
		if onward != player.velocity:
			player.launch(onward)
		_flew = player.velocity


func _chest() -> Vector3:
	return player.global_position + Vector3.UP * HookAim.HEAD
