class_name Duellist
extends Node
## The player's side of a duel: their [Hearts], the knife strike, the
## frying-pan parry, and going down when the hearts run out.
##
## A child of the [Player3D]. It holds no rules of its own: [Hearts],
## [ParryWindow] and [KnifeCombo] do the deciding, and this
## connects them to the buttons, the toolbar, the lantern and the little
## knife and pan on the player's model. See Combat in docs/gdd/combat.md.
##
## - Use tool, with nothing here for a tool to work on, cuts with the knife
##   at whatever is in front (the [InteractionDetector3D] says when): taps
##   chain the chop, slice and cleave, and holding on charges a spinning
##   fillet, let go on release. Each cut is a [KnifeCut] in data/combat/.
##   It lands a moment into its swing ([member KnifeCut.hit_at]).
## - Parry raises the pan for a moment, if there's a frying pan anywhere on
##   the toolbar. A hit landing in that moment is turned away.
## - What all of this sounds like is [DuelSounds]' job, which listens to the
##   signals below.
## - With no hearts left the player goes down and stays down, and [GameOver]
##   takes them back to their last save. With no save to go back to, or no HUD
##   to show it, [method stand_up] starts the fight again, or puts them back at
##   the landing (a node in the [constant LANDING_GROUP] group).

## Emitted as a cut of the knife starts.
signal cut_started(cut: KnifeCut)
## Emitted when a cut reaches the moment it lands. [param hit] says whether
## it counted on anything.
signal struck(hit: bool)
## Emitted for each creature a cut counts on (or flips), whatever its kind.
## [param killed] says whether it was the cut that killed it.
signal strike_landed(foe: Node3D, killed: bool, cut: KnifeCut)
## Emitted when a swing reaches [param foe] but it isn't open, so it doesn't count.
signal glanced(foe: Node3D)
## Emitted when the pan goes up.
signal pan_raised
## Emitted when a hit is turned away by the pan.
signal parried
## Emitted, after [signal parried], when the pan went up just in time: a
## perfect parry.
signal parried_perfectly
## Emitted when a blow met nothing but the place they had just dodged from.
signal slipped
## Emitted when a hit lands, with the half-hearts it cost.
signal hurt(halves: int)
## Emitted as the last heart goes and you go down. You stay down until
## [method stand_up], or until the scene is left for a save.
signal beaten
## Emitted when you're up again after a defeat, with nothing lost.
signal defeated

## What became of a blow aimed at the player.
enum PanShown { WORN, IN_HAND, PUT_BY }
enum Hit {
	## It landed: hearts were lost.
	LANDED,
	## The pan turned it away.
	PARRIED,
	## The pan, raised just in time, turned it away: a perfect parry.
	PARRIED_PERFECTLY,
	## It came while they were still reeling from the last one, or just as they
	## dodged, and did nothing.
	IGNORED,
}

## The group the duellist is in, so creatures can find who to fight.
const GROUP: StringName = &"duellist"
## A node in this group is where a defeat puts the player back.
const LANDING_GROUP: StringName = &"landing"
## The clip of going down.
const FALL: StringName = &"Go_Down"
## The fall of anyone who has no clip of their own for it.
const PLAIN_FALL: StringName = &"Death01"
## How long after the last blow their eyes shut: as their head comes to rest.
const EYES_SHUT_AFTER: float = 0.95
const FLOORED: StringName = &"Hit_Knockback"
## The item that parries.
const PAN_ID: StringName = Toolbar.PAN_ID
const CHOP: KnifeCut = preload("res://data/combat/chop.tres")
const SLICE: KnifeCut = preload("res://data/combat/slice.tres")
const CLEAVE: KnifeCut = preload("res://data/combat/cleave.tres")
const FILLET: KnifeCut = preload("res://data/combat/fillet.tres")
const WEAK_SPIN: KnifeCut = preload("res://data/combat/weak_spin.tres")

## How many hearts the player has.
@export var max_hearts: int = 3
@export_group("Knife")
## The cuts that taps of Use tool chain, in order.
@export var chain: Array[KnifeCut] = [CHOP, SLICE, CLEAVE]
## The spin a full charge lets go.
@export var fillet: KnifeCut = FILLET
## The spin a charge let go too early gives.
@export var weak_spin: KnifeCut = WEAK_SPIN
## How long after a cut a tap still carries on the chain, in seconds.
@export var chain_window_seconds: float = 0.4
## How long Use tool must be held before it starts to charge, in seconds.
@export var charge_delay_seconds: float = 0.3
## How long Use tool must be held for a full charge, in seconds.
@export var charge_full_seconds: float = 1.0
## How much of their speed the player walks at while charging.
@export_range(0.0, 1.0) var charge_walk_factor: float = 0.5
@export_group("Pan")
## How long after the window before the pan can go up again, in seconds.
## (How long the window is, and how soon a blow must land to be parried
## perfectly, belong to the pan you carry: [member Item.parry_seconds].)
@export var parry_recovery_seconds: float = 0.4
@export_group("Blows taken")
## How long after a blow lands before another can, in seconds.
@export var invulnerable_seconds: float = 1.0
## How hard a blow throws the player back, in metres per second.
@export var knockback_speed: float = 7.0
## How long a blow leaves the player stumbling, deaf to the stick, in seconds.
@export var stumble_seconds: float = 0.3
## The same for a blow that throws the player clear (see [method receive_hit]).
@export var thrown_seconds: float = 0.66
## How long from the start of a dodge nothing can land, in seconds.
@export var slip_seconds: float = 0.25
## How soon after a dodge starts a blow must miss for it to count as just in time.
@export var just_in_time_seconds: float = 0.36
@export_group("Buttons")
## How near the end of a dodge a cut may be pressed and still follow it, in seconds.
@export var follow_up_seconds: float = 0.2
@export_group("Breath")
## Spend every bit of breath and the knife waits for this much of the ring to come back (#1207).
@export_range(0.0, 1.0, 0.01) var knife_breath: float = 0.33
@export_group("In hand")
## Where the knife sits in the character's right hand, when there's a
## character (not the greybox): scaled to fit a hand, the handle through the
## curled fingers and the blade out by the thumb. The hand bone starts at the
## wrist and runs along +Y to the knuckles; the right hand's fingers curl
## round towards -X. Turn the blade edge down about the handle, allowing
## for its centre sitting 1 cm off the model axis at this scale.
@export var knife_grip: Transform3D = Transform3D(
		Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * 0.35), Vector3(-0.006, 0.117, -0.16))
## Where the pan sits in the character's left hand, when there's a character:
## the handle through the curled fingers, the pan raised like a shield. The
## left hand mirrors the right: its fingers curl round towards +X.
@export var pan_grip: Transform3D = Transform3D(
		Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * 0.6), Vector3(0.035, 0.115, 0.36))

## The player's health. Created once and never replaced.
var hearts: Hearts = null
## Direction of the most recent hurt, away from the attacker or up for a fall.
var hurt_direction: Vector3 = Vector3.ZERO
## Whether the blow [signal hurt] is telling of has thrown the player off their feet.
var was_thrown: bool = false
## Whether the last hurt was the water, not a blow: nothing struck them, so nothing shows as if it had.
var hurt_by_water: bool:
	get:
		return _hurt_by == &"drowned"
## Whether something shows the end of a lost fight and calls [method stand_up]
## itself. The HUD sets it. Without it you're up again at once.
var has_an_ending: bool = false
## Whether this fight keeps your place: [GameOver] stands you up again in the part you lost,
## rather than going back to a save from before it all began.
var keeps_place: bool = false
## Takes up a fight again where it should be, for one that leaves the hook in their hand (the
## Gullet, #1180). A story duel's own retry keeps the chain launchers from firing.
var comes_back: Callable = Callable()
## Whether you've been beaten and are still down. Nothing more can hurt you.
var is_down: bool:
	get:
		return _down
## During the first duel Nell's loan is held independently of the toolbar.
var woodland_opponent: Stumpback
## Where a scene has your pan (#876): on your back as usual, in your hand to be looked at, or put
## by because it is somewhere else in the picture. The knife is away for the last two.
var pan_shown: PanShown = PanShown.WORN
## The timing of the pan. Created once and never replaced.
var parry: ParryWindow = ParryWindow.new()
## Which cut the knife makes. Created once and never replaced.
var combo: KnifeCombo = KnifeCombo.new()

## The knife on the player's model, wherever it's held (in the character's
## hand, or in front of the greybox).
var knife: Node3D:
	get:
		return _knife

## The frying pan on the player's model, wherever it's held, and the sling
## it hangs from.
var pan_prop: Node3D:
	get:
		return _pan
var sling: PanSling:
	get:
		return _sling

var _down: bool = false
# Off your feet: there's no cutting until you've landed.
var _flying: bool = false
# What the last hurt was, when it wasn't a blow: &"fall" or &"drowned".
var _hurt_by: StringName = &""
## The cut waiting to land, or null.
# Remember the weapon through contact even if the selected slot changes mid-swing.
var _wooden_blow: bool = false
var _stick: Node3D
var _blade_visible: bool = false
var _landing: KnifeCut = null
## Seconds until it lands.
var _land_left: float = 0.0
## Seconds left before another blow can land.
var _invulnerable_left: float = 0.0
## Seconds since the last dodge started.
var _since_dodge: float = INF
## Whether a cut was pressed as a dodge was ending.
var _cut_wanted: bool = false
# A story fight can use the normal knife targets but retry in place on defeat.
var _retry_duel: Callable
var chainkeeper: Chainkeeper
## Seconds left of showing the knife for something other than a fight: a cut
## at the chopping board (see [method show_knife]).
var _knife_shown_left: float = 0.0
## Whether the hands are needed for something else (cooking), so no knife is drawn in them.
var knife_put_by: bool = false
## The crab whose fight the lantern is showing, or null.
var _shown: Crab = null
## Whether the knife and pan are in the character's hands, rather than
## posed by code in front of the greybox.
var _in_hands: bool = false
var _pan_follow_through: float = 0.0
## Where the knife and pan sit on the greybox, to put them back.
var _knife_home: Transform3D
var _pan_home: Transform3D

@onready var _player: Player3D = get_parent() as Player3D
@onready var _detector: InteractionDetector3D = $"../InteractionDetector"
@onready var _lock_on: LockOn = $"../LockOn"
@onready var _spirit: LanternSpirit = $"../LanternSpirit"
@onready var _eater: Eater = get_node_or_null(^"../Eater") as Eater
@onready var _knife: Node3D = $"../Model/Knife"
@onready var _trail: KnifeTrail = get_node_or_null("../KnifeTrail") as KnifeTrail
@onready var _pan: Node3D = $"../Model/Pan"
@onready var _sling: PanSling = $"../Model/PanSling"
@onready var _model: Node3D = $"../Model"
@onready var _character: CharacterModel = get_node_or_null("../Model/Character") as CharacterModel


func _ready() -> void:
	add_to_group(HomeKeeper.BUSY)
	add_to_group(GROUP)
	hearts = Hearts.new(max_hearts)
	_player.landed.connect(_on_landed)
	_player.dodged.connect(func(_move: DodgeMove) -> void: _since_dodge = 0.0)
	parry.recovery_seconds = parry_recovery_seconds
	combo.chain = chain
	combo.fillet = fillet
	combo.weak_spin = weak_spin
	combo.chain_window_seconds = chain_window_seconds
	combo.charge_delay_seconds = charge_delay_seconds
	combo.charge_full_seconds = charge_full_seconds
	combo.cut_started.connect(_on_cut_started)
	_detector.tool_missed.connect(press_knife)
	_lock_on.target_changed.connect(_on_target_changed)
	_knife.hide()
	_pan.hide()
	_knife_home = _knife.transform
	_pan_home = _pan.transform
	_wear_sling()
	_sling.hide()
	if _character != null:
		_character.dressed.connect(_hold)
		_character.rigged.connect(_fit_handles)
		_hold(_character.character != null)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_in_story_duel():
		combo.cancel_charge()


func _physics_process(delta: float) -> void:
	parry.tick(delta)
	_pan_follow_through = maxf(0.0, _pan_follow_through - delta)
	combo.tick(delta)
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_flying = _flying and _player.is_stumbling()
	_since_dodge += delta
	if _cut_wanted and (not _player.is_dodging() or _player.break_dodge()):
		_cut_wanted = false
		if press_knife() and not Input.is_action_pressed(&"use_tool"):
			release_knife()
	if _landing != null:
		_land_left -= delta
		if _land_left <= 0.0:
			var cut: KnifeCut = _landing
			_landing = null
			_land(cut)
	_player.stride_factor = charge_walk_factor if combo.is_charging() else 1.0
	if _eater != null and _eater.is_eating():
		_player.stride_factor = 0.0


func _process(delta: float) -> void:
	_knife_shown_left = maxf(_knife_shown_left - delta, 0.0)
	_pose_knife_and_pan()


func _unhandled_input(event: InputEvent) -> void:
	# With no pan to raise, the key is left for the journal, which shares it.
	if event.is_action_pressed("parry") and has_pan():
		get_viewport().set_input_as_handled()
		raise_pan()
	elif PadPress.released(event, &"use_tool"):
		# The press went to the detector, which says when it's the knife's.
		release_knife()


## Where the player is, for whatever is fighting them.
func position() -> Vector3:
	return _player.global_position


## A spent parry still shows through contact. Only ParryWindow can block a hit.
func showing_pan() -> bool:
	return parry.is_active() or _pan_follow_through > 0.0


## Shows the knife in the hand for [param seconds], outside a fight: a cut at
## the chopping board.
func show_knife(seconds: float) -> void:
	_knife_shown_left = maxf(_knife_shown_left, seconds)


## Use tool going down with nothing here for a tool to work on: the next cut
## of the chain, or if one is being made, the next once it ends. Held on, it
## charges. Pressed as a dodge is ending, it follows on from it. Returns
## whether the knife took the press: not without a tool, or while the player
## can't act.
func press_knife() -> bool:
	if _is_too_winded():
		if _player.controls_enabled and is_knife_out():
			_player.stamina.refused.emit()
		return false
	if is_knife_out():
		_player.break_dodge()
	if not _can_cut():
		_cut_wanted = _dodge_is_ending()
		return _cut_wanted
	combo.press()
	if stick_selected():
		combo.release()
	return true


## Use tool coming up: lets go a charged spin, if it was charging.
func release_knife() -> void:
	if not _can_cut():
		combo.cancel_charge()
		return
	combo.release()


## A tap of the knife: pressed and let go at once. Returns whether a cut
## started now (a tap mid-cut waits for it, and returns false).
func strike() -> bool:
	if _is_too_winded() or not _can_cut():
		return false
	var started: bool = combo.press()
	combo.release()
	return started


## Whether the knife is mid-cut.
func is_striking() -> bool:
	return combo.is_cutting()


## Whether the knife is on its way to landing: from there on, a cut can be
## broken off.
func is_swinging() -> bool:
	return _landing != null


## Whether the knife is charging.
func is_charging() -> bool:
	return combo.is_charging()


## Whether a frying pan is anywhere on you, back or slots, so a parry can work.
func has_pan() -> bool:
	return _player.toolbar.has_item(PAN_ID)


## How hard the knife you carry cuts: its [member HandTool.damage], or 1
## without one.
func knife_damage() -> float:
	for tool: HandTool in _player.toolbar.get_tools():
		if tool.element != null and tool.element.id == &"cut":
			return tool.damage
	return 1.0


## Raises the pan to parry. Returns whether it went up: not without a pan,
## too soon after the last time, while the player can't act, or while they carry
## something in that hand (a candle).
func raise_pan() -> bool:
	if is_instance_valid(chainkeeper) and chainkeeper.holding_player():
		return false
	if not _player.controls_enabled or not has_pan() or _player.toolbar.is_carrying():
		return false
	_fit_parry_to_pan()
	if not parry.press():
		return false
	combo.cancel_charge()
	pan_raised.emit()
	return true


## Whether a blow would do nothing right now, because the last one landed
## too recently.
func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


## Whether they are so far into nothing but a dodge that no blow can land.
func is_slipping() -> bool:
	return _since_dodge < slip_seconds


## A creature's blow has just come to nothing. If they had only just got out of its way, says so
## ([signal slipped]) and returns true.
func slip_past() -> bool:
	if _since_dodge > just_in_time_seconds:
		return false
	slipped.emit()
	return true


## A blow of [param halves] half-hearts arriving from [param from], a place in
## the world. Says what became of it (see [enum Hit]). One that lands throws
## the player back away from [param from]; losing the last heart is a defeat.
## One too heavy for a pan, [param unstoppable], can only be got out of the way of.
func receive_hit(halves: int, from: Vector3, unstoppable: bool = false,
		thrown: Vector3 = Vector3.ZERO) -> Hit:
	if parry.is_active() and has_pan() and not unstoppable:
		var perfect: bool = parry.is_perfect()
		parry.spend()
		_pan_follow_through = 0.085
		_spirit.excite()
		parried.emit()
		if perfect:
			parried_perfectly.emit()
			return Hit.PARRIED_PERFECTLY
		return Hit.PARRIED
	if is_invulnerable() or is_slipping() or _down:
		return Hit.IGNORED
	_hurt_by = &""
	hearts.hurt(halves)
	_invulnerable_left = invulnerable_seconds
	# A blow breaks a cut, its chain and a charge.
	combo.reset()
	_landing = null
	_cut_wanted = false
	hurt_direction = flat_direction(from, _player.global_position)
	was_thrown = not thrown.is_zero_approx()
	_flying = was_thrown
	if was_thrown:
		hurt_direction = flat_direction(Vector3.ZERO, thrown)
	_player.knock_back(thrown if was_thrown else hurt_direction * knockback_speed,
			thrown_seconds if was_thrown else stumble_seconds)
	hurt.emit(halves)
	if hearts.is_empty():
		_fall()
	was_thrown = false
	return Hit.LANDED


## A sting: half a heart, with no blow behind it to throw you back or stop your hand.
func sting() -> void:
	_lose_half(&"")


## Half a heart to the water, for want of air.
func drown() -> void:
	_lose_half(&"drowned")


func _lose_half(hurt_by: StringName) -> void:
	if _down:
		return
	_hurt_by = hurt_by
	hearts.hurt(1)
	hurt_direction = Vector3.ZERO
	hurt.emit(1)
	if hearts.is_empty():
		_fall()


## The flat direction from [param from] to [param to], ignoring height: the
## way a blow pushes. Zero if they're in the same spot.
static func flat_direction(from: Vector3, to: Vector3) -> Vector3:
	var away: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	return away.normalized() if away.length() > 0.001 else Vector3.ZERO


## Whether [param point] is within a swing from [param from], facing
## [param facing]: no further than [param reach] metres along the ground,
## and inside an arc [param arc_degrees] wide centred on the facing.
static func in_reach(from: Vector3, facing: Vector3, point: Vector3, reach: float,
		arc_degrees: float) -> bool:
	var away: Vector2 = Vector2(point.x - from.x, point.z - from.z)
	if away.length() > reach:
		return false
	var ahead: Vector2 = Vector2(facing.x, facing.z)
	# Standing on top of it, or facing nowhere, there's no angle to miss by;
	# and a swing all round misses nothing. (Straight behind is an angle of pi,
	# which in the vectors' single precision comes out a hair over half of 360.)
	if away.length() < 0.01 or ahead.length() < 0.01 or arc_degrees >= 360.0:
		return true
	return absf(ahead.angle_to(away)) <= deg_to_rad(arc_degrees) / 2.0


## Half-hearts lost on a landing. Beyond 18 m the lantern intervenes directly.
static func fall_cost(drop: float) -> int:
	if drop >= 12.0:
		return 4
	if drop >= 8.0:
		return 2
	return 1 if drop >= 5.0 else 0


func _on_landed(drop: float, takeoff: Vector3) -> void:
	if drop < 3.0 or _down:
		return
	_player.camera_rig.shake(clampf(drop * 0.006, 0.02, 0.07))
	var cost: int = fall_cost(drop)
	if cost == 0:
		return
	combo.reset()
	_landing = null
	if drop <= 18.0:
		hurt_direction = Vector3.UP
		hearts.hurt(cost)
		hurt.emit(cost)
		if not hearts.is_empty():
			return
	_player.reset_motion()
	_hurt_by = &"fall"
	if is_in_story_duel() or not is_instance_valid(_player.shore):
		_fall()
		return
	# A fall at home must never remove an ingredient needed for the errand.
	_lock_on.release()
	_player.global_position = takeoff
	_player.reset_physics_interpolation()
	hearts.refill()
	_spirit.snap_to_player()
	_spirit.excite()
	_spirit.remark(&"pulled_out")


## Start, retry or leave the woodland duel without carrying a buffered attack across.
func reset_woodland_duel(opponent: Stumpback, retry: Callable = Callable()) -> void:
	woodland_opponent = opponent
	_retry_duel = retry
	_detector.duelling = opponent != null or retry.is_valid()
	_detector.duel_prompts = {}
	_lock_on.release()
	combo.reset()
	_landing = null
	_cut_wanted = false
	_invulnerable_left = 0.0
	_player.knock_back(Vector3.ZERO, 0.0)


## Whether you're in a fight, which stops you saving.
func is_busy() -> bool:
	return _down or is_in_story_duel() or is_instance_valid(_shown) or comes_back.is_valid()


## Whether anything is after you, locked on to or not.
func is_threatened() -> bool:
	if is_busy():
		return true
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP):
		var crab: Crab = node as Crab
		if crab != null and crab.is_after_you():
			return true
	return false


## What beat you, for what's said about it: &"stumpback", &"hollow", &"crab",
## &"fall", &"drowned", or &"" for anything else.
func foe() -> StringName:
	if not _hurt_by.is_empty():
		return _hurt_by
	if is_instance_valid(woodland_opponent):
		return &"stumpback"
	if is_instance_valid(chainkeeper):
		return &"chainkeeper"
	if _retry_duel.is_valid():
		return &"hollow"
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP):
		var crab: Crab = node as Crab
		if crab != null and crab.is_fighting():
			return &"crab"
	return &""


## Whether this is one of the story's fights, where Use always swings the knife.
func is_in_story_duel() -> bool:
	return is_instance_valid(woodland_opponent) or _retry_duel.is_valid()


func _fall() -> void:
	combo.reset()
	_landing = null
	if not has_an_ending:
		stand_up()
		return
	_down = true
	_lock_on.release()
	_player.controls_enabled = false
	if _character != null:
		# In the water it is the swimming that shows them go. Thrown, you land flat and stay there.
		if _hurt_by != &"drowned" and not (was_thrown and _character.direct(FLOORED, &"hold")):
			_character.direct(FALL if _character.clip_length(FALL) > 0.0 else PLAIN_FALL, &"hold")
		var closing: Tween = create_tween()
		closing.tween_interval(EYES_SHUT_AFTER)
		closing.tween_callback(func() -> void: _character.eyes_shut = _down)
	beaten.emit()


## Up again with full hearts, to try the fight again from its start, or back at the
## landing if it wasn't one the story set.
func stand_up() -> void:
	_player.stamina.refill()
	if _down:
		_down = false
		_player.controls_enabled = true
		if _character != null:
			_character.eyes_shut = false
			_character.release_pose()
	if _retry_duel.is_valid():
		hearts.refill()
		_retry_duel.call()
		return
	if is_instance_valid(woodland_opponent):
		hearts.refill()
		woodland_opponent.retry_requested.emit()
		return
	if comes_back.is_valid():
		hearts.refill()
		_lock_on.release()
		comes_back.call()
		return
	_lock_on.release()
	var landing: Node3D = get_tree().get_first_node_in_group(LANDING_GROUP) as Node3D
	if landing != null:
		_player.global_position = landing.global_position
		_player.velocity = Vector3.ZERO
		_player.knock_back(Vector3.ZERO, 0.0)
		# A jump, not a move: draw them there at once rather than gliding over.
		_player.reset_physics_interpolation()
	hearts.refill()
	_spirit.snap_to_player()
	_spirit.remark(&"pulled_out")
	defeated.emit()


## The hook traps the knife arm without causing a damaging hit.
func snagged() -> void:
	combo.reset()
	_landing = null
	_cut_wanted = false


func _can_cut() -> bool:
	if is_instance_valid(chainkeeper) and chainkeeper.holding_player():
		return false
	return _player.controls_enabled and not _player.is_dodging() and not _flying \
			and is_knife_out()


func _dodge_is_ending() -> bool:
	return _player.controls_enabled and _player.is_dodging() and is_knife_out() \
			and (1.0 - _player.dodge_progress()) * _player.dodge_move.seconds <= follow_up_seconds


## A stick uses the same swing and reach, but cannot chop food or charge a fillet.
func stick_selected() -> bool:
	var held: HandTool = _player.toolbar.selected_tool()
	return held != null and held.id == &"bay_stick"


## Whether a knife is the player's selected slot (#207): it only swings then,
## never while they hold a tomato, the book or nothing at all.
func is_knife_out() -> bool:
	if _eater != null and _eater.has_food_in_hand():
		return false
	if is_in_story_duel() or stick_selected():
		return true
	var tool: HandTool = _player.toolbar.selected_tool()
	return tool != null and tool.element != null and tool.element.id == &"cut"


# A cut starting: the step forward with it, and its landing a moment later.
func _on_cut_started(cut: KnifeCut) -> void:
	_pan_follow_through = 0.0
	if cut.step > 0.0:
		_player.lunge(_player.facing * cut.step)
	_wooden_blow = stick_selected()
	_landing = cut
	_land_left = cut.hit_at
	cut_started.emit(cut)
	Commotion.swing(get_tree(), _player.global_position)


# Whether they have swung themselves out of breath. Only with something after them: nobody is kept
# from swinging at the air.
func _is_too_winded() -> bool:
	return _player.stamina.is_winded and _player.stamina.left < knife_breath and is_threatened()


# A cut that hurt nothing, in a fight, costs breath. One that counts is free, and so is a stick,
# which can't hurt anything. Dodges and parries never cost, so they always answer.
func _tire(cut: KnifeCut, hit: bool) -> void:
	if hit or _wooden_blow or not is_threatened():
		return
	_player.stamina.tire(cut.wasted_breath)
	if _player.stamina.left <= 0.0:
		# No cut waiting its turn, and no charge, on no breath.
		combo.cancel_charge()


# Takes the parry window's length and its perfect part from the pan you carry.
func _fit_parry_to_pan() -> void:
	var pans: Array[ItemInstance] = _player.toolbar.get_items()
	# The one on your back first.
	if _player.toolbar.off_hand != null:
		pans.push_front(_player.toolbar.off_hand)
	for item: ItemInstance in pans:
		if item.item.id == PAN_ID:
			parry.window_seconds = item.item.parry_seconds
			parry.perfect_seconds = item.item.perfect_parry_seconds
			return


# [param cut] meeting every crab in its reach: each that's open takes
# its damage and is knocked back; a fillet flips one that's mid-lunge.
func _land(cut: KnifeCut) -> void:
	Breakable.swept(_player, cut)
	var hit: bool = false
	var reached: bool = false
	var turned: Crab = null
	if is_instance_valid(chainkeeper):
		var keeper: Chainkeeper = chainkeeper
		reached = _player.controls_enabled and absf(_player.global_position.y
				- keeper.global_position.y) < 1.25 and in_reach(_player.global_position,
				_player.facing, keeper.global_position, cut.reach + 0.5, cut.arc_degrees)
		var exposed: bool = keeper.takes_full_damage()
		if reached:
			keeper.cut(cut.damage)
			hit = exposed or keeper.life == 0
		if hit:
			strike_landed.emit(keeper, keeper.life == 0, cut)
		elif reached:
			glanced.emit(keeper)
		struck.emit(hit)
		return
	if is_instance_valid(woodland_opponent):
		reached = _player.controls_enabled and absf(_player.global_position.y
				- woodland_opponent.global_position.y) < 1.25 and in_reach(_player.global_position,
				_player.facing, woodland_opponent.global_position, cut.reach, cut.arc_degrees)
		var opponent: Stumpback = woodland_opponent
		hit = reached and opponent.cut(cut.damage)
		if hit:
			strike_landed.emit(opponent, opponent.life == 0, cut)
		struck.emit(hit)
		if reached and not hit:
			glanced.emit(opponent)
		_tire(cut, hit)
		return
	for crab: Crab in _crabs():
		if not in_reach(_player.global_position, _player.facing, crab.global_position,
				cut.reach, cut.arc_degrees):
			continue
		turned = crab if turned == null else turned
		if _wooden_blow:
			continue
		var push: Vector3 = flat_direction(_player.global_position, crab.global_position) \
				* cut.push
		if crab.take_strike(push, roundi(cut.damage * knife_damage()), cut.flips_lunging):
			hit = true
			strike_landed.emit(crab, crab.is_dead(), cut)
			if crab.is_dead() and crab.victory_remark != &"":
				_spirit.remark(crab.victory_remark)
	if not _wooden_blow and _player.controls_enabled:
		for node: Node in get_tree().get_nodes_in_group(MooringFoe.GROUP):
			var foe: MooringFoe = node as MooringFoe
			if not foe or not foe.active or foe.dead or not foe.is_in_group(LockOn.GROUP):
				continue
			var at: Vector3 = foe.global_position
			if absf(at.y - _player.global_position.y) > 1.5 or not in_reach(
					_player.global_position, _player.facing, at, cut.reach, cut.arc_degrees):
				continue
			var shove: Vector3 = flat_direction(_player.global_position, at) * cut.push
			if foe.take_strike(shove, roundi(cut.damage * knife_damage()), cut.flips_lunging):
				hit = true
				strike_landed.emit(foe, foe.dead, cut)
		var arm: GulletTendril = GulletTendril.swept(_player, cut)
		if arm != null:
			hit = true
			strike_landed.emit(arm, not arm.can_be_cut(), cut)
	struck.emit(hit)
	if turned != null and not hit:
		glanced.emit(turned)
	_tire(cut, hit)


func _crabs() -> Array[Crab]:
	var found: Array[Crab] = []
	for node: Node in get_tree().get_nodes_in_group(Crab.GROUP):
		var crab: Crab = node as Crab
		if crab != null:
			found.append(crab)
	return found


# Sends the lantern to hover over what's locked on to, and has his light
# follow that crab's fight: flickering as it rears up, bright when it's open.
func _on_target_changed(target: Node3D) -> void:
	if is_instance_valid(_shown):
		_shown.cycle.state_changed.disconnect(_on_crab_state_changed)
	_shown = target as Crab
	_spirit.watch(_shown)
	if _shown == null:
		_spirit.set_mood(LanternSpirit.Mood.CALM)
		return
	_shown.cycle.state_changed.connect(_on_crab_state_changed)
	_on_crab_state_changed(_shown.cycle.state)


func _on_crab_state_changed(state: CrabCycle.State) -> void:
	_spirit.set_mood(mood_for(state))


## What the lantern's light should say while a crab is in [param state].
static func mood_for(state: CrabCycle.State) -> LanternSpirit.Mood:
	match state:
		CrabCycle.State.WINDUP:
			return LanternSpirit.Mood.WARNING
		CrabCycle.State.OPENING, CrabCycle.State.STAGGERED, CrabCycle.State.FLIPPED:
			return LanternSpirit.Mood.OPEN
	return LanternSpirit.Mood.CALM


# Handle centres in the fitted props' hand space. Keep the original
# transforms as the fallback for characters without articulated fingers.
func _fit_handles() -> void:
	if not _in_hands:
		return
	var right: Vector3 = _character.knife_contact()
	if not right.is_zero_approx():
		_knife.position = knife_grip.origin + right - Vector3(-0.006, 0.107, 0.0)
	if _pan.get_parent() == _character.left_hand:
		_pan.transform = _pan_in_hand()


## Roll the handle in the fingers for a level cutting edge with a relaxed wrist, its middle at
## [param pivot] in the hand.
func board_grip(turn: Basis, pivot: Vector3) -> void:
	if not _in_hands:
		return
	if pivot.is_zero_approx():
		pivot = Vector3(-0.006, 0.107, 0.0)
	var offset: Vector3 = knife_grip.origin - Vector3(-0.006, 0.107, 0.0)
	_knife.transform = Transform3D(turn * knife_grip.basis, pivot + turn * offset)


func _pan_in_hand() -> Transform3D:
	var held: Transform3D = pan_grip
	var left: Vector3 = _character.pan_contact()
	if not left.is_zero_approx():
		held.origin += left - Vector3(0.036, 0.072, 0.067)
	return held


# Gives the pan its home: the sling while it is on the back and no parry is
# showing, otherwise the left hand (in front of the greybox without one).
# Moves it only when the home changes.
func _place_pan(slung: bool) -> void:
	var home: Node3D = _model
	var at: Transform3D = _pan_home
	if slung:
		home = _sling
		at = _sling.pan_transform()
	elif _in_hands:
		home = _character.left_hand
		at = _pan_in_hand()
	if _pan.get_parent() != home:
		_pan.reparent(home, false)
	if not _pan.transform.is_equal_approx(at):
		_pan.transform = at


# Puts the sling on the character's back, or behind the greybox's capsule.
func _wear_sling() -> void:
	var mount: Node3D = _character.back if _in_hands else null
	var home: Node3D = _model if mount == null else mount
	if _sling.get_parent() != home:
		_sling.reparent(home, false)
	_sling.transform = Transform3D.IDENTITY if mount != null \
			else Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.25))


# Puts the knife and pan in the character's hands when [param in_hands],
# or back on the greybox.
func _hold(in_hands: bool) -> void:
	_in_hands = in_hands and _character.right_hand != null
	# Off the old hands and back first: they're freed with the old character.
	if _pan.get_parent() != _model:
		_pan.reparent(_model, false)
	if _sling.get_parent() != _model:
		_sling.reparent(_model, false)
	if _in_hands:
		_knife.reparent(_character.right_hand, false)
		_knife.transform = knife_grip
		_fit_handles()
	else:
		if _knife.get_parent() != _model:
			_knife.reparent(_model, false)
		_knife.transform = _knife_home
	_wear_sling()
	_place_pan(_player.toolbar.off_hand != null)


# Share the calibrated grip and animation. The driftwood runs along X. Its narrow
# handle, 1.2 m left of the model origin, must land at the knife's palm point.
func _fit_stick(wood: bool) -> void:
	if wood and _stick == null:
		var branch: PackedScene = preload("res://assets/placeholder/home_props/driftwood.glb")
		_stick = branch.instantiate() as Node3D
		_stick.name = "ClemStick"
		# Raw driftwood imports white. Keep its grain visible in the hand, too.
		var timber := preload("res://assets/placeholder/materials/weathered_wood.tres").duplicate() as StandardMaterial3D
		timber.albedo_color = Color("ffdda4")
		timber.uv1_scale = Vector3(.42, 1.8, 1.8)
		for part: MeshInstance3D in _stick.find_children("*", "MeshInstance3D", true, false):
			part.material_override = timber
		_knife.add_child(_stick)
		var turn := Basis(Vector3.UP, PI * 0.5).scaled(Vector3(0.55, 0.4, 0.4))
		var grip := Vector3(0.0, 0.01, -0.16) / 0.35
		_stick.transform = Transform3D(turn, grip - turn * Vector3(-1.2, 0.12, 0.03))
		_stick.hide()
	if _stick == null or _stick.visible == wood:
		return
	var blade := _knife.get_node(^"Blade") as MeshInstance3D
	if wood:
		_blade_visible = blade.visible
	blade.visible = not wood and _blade_visible
	(_knife.get_node(^"KnifeModel") as Node3D).visible = not wood
	_stick.visible = wood


# Shows the knife during a swing and the pan held up while a parry would
# work. In the character's hands the animation moves them; on the greybox,
# the knife sweeps across in front.
func _pose_knife_and_pan() -> void:
	var fighting: bool = combo.is_cutting() or combo.is_charging()
	# In the hand whenever it's the selected slot too (#207), when there's a
	# hand to hold it.
	# A cutscene holding the body in a pose puts the knife away: you should not
	# sit through the opening with a blade in your lap.
	var posed: bool = _character != null \
			and (_character.is_directed() or _character.is_reaching_out() or _character.hold_up > 0.0
				or _character.both_hands_taken())
	_knife.visible = not posed and not knife_put_by and pan_shown == PanShown.WORN and (fighting or _knife_shown_left > 0.0
			or (_in_hands and is_knife_out()))
	var wood: bool = _wooden_blow if fighting else stick_selected() and _knife_shown_left <= 0.0
	_fit_stick(wood)
	if _trail != null:
		_trail.quiet = not fighting or wood
	if combo.is_cutting() and not _in_hands:
		var through: float = combo.cut_progress()
		_knife.rotation.y = lerpf(deg_to_rad(70.0), deg_to_rad(-70.0), through)
	# Slung, it stays on through a cutscene: it's part of what they wear.
	var parrying: bool = not posed and (showing_pan() or pan_shown == PanShown.IN_HAND)
	var carried: bool = _player.toolbar.off_hand != null
	# The strap stays on while the pan is out parrying.
	_sling.visible = carried
	var slung: bool = carried and not parrying
	_place_pan(slung)
	_pan.visible = (parrying or slung) and pan_shown != PanShown.PUT_BY
