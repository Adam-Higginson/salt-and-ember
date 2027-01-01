extends Node
## The Stumpback fight shared by the shrine walk and the approach from the bay.
## The walk owns the film, companion, weapon, retry policy and rewards.

## How far from the middle the fight may go, in metres, and where Clem gets out of its way to:
## back up the path they came in by.
const ARENA: float = 9.0
## How many times you must do each thing the fight teaches before it stops telling you to.
const LESSONS: int = 2
## How long you may look elsewhere before Clem says something, in seconds.
const ASTRAY: float = 1.5
## How long it goes on counting as out of sight once it's back in the picture, in seconds.
const UNSEEN_HOLD: float = 0.4
## While it's doing one of these, what to say is how to get out of the way.
const COMING: Array[Stumpback.Phase] = [Stumpback.Phase.WIND, Stumpback.Phase.SWEEP,
		Stumpback.Phase.PAW, Stumpback.Phase.CHARGE]
const CUTS_LEARNT: int = 5


var enemy: Stumpback
var coach: FightCoach = FightCoach.new()
var centre: Vector3
var _player: Player3D
var _fighter: Duellist
var _ground: Terrain3D
## Blows that landed in this attempt at the duel. A lost attempt pays nothing,
## so a retry starts the count again.
var _blows: int = 0
## How often running you've got out of the way of each of its attacks, and how many cuts have
## counted. Being caught, or beaten, starts that lesson again.
var _learnt: Dictionary[Stumpback.Attack, int] = {}
var _cuts: int = 0
## Blows taken one after another, and swings that bounced off it: what Clem says more about.
var _caught_in_a_row: int = 0
var _glances: int = 0
# A swing has bounced and Clem has yet to say so.
var _glance_due: bool = false
# Whether you dodged before its eyes flashed, this time its fist is up.
var _early: bool = false
## Whether you've locked on and whether a cut has counted, in this attempt.
var _faced: bool = false
# How much longer the creature counts as out of the picture: held a moment, so that the word to
# face it doesn't flicker as it crosses the edge of the screen.
var _unseen_left: float = 0.0
var _struck: bool = false
var _hint_action: StringName = &""
# How long you have not been facing it, and what it last told you to do.
var _astray: float = 0.0
var _sign: LockOn.Sign = LockOn.Sign.WATCH
var _view: DuelView = DuelView.new()


func _in_duel() -> bool:
	return false


func _listen_for_blows() -> void:
	enemy.impact.connect(_shake.bind(0.05))
	enemy.rammed.connect(func(_at: Vector3) -> void: _shake(0.16))
	enemy.phase_changed.connect(_watch_it)
	enemy.answered.connect(_answered)
	if not _fighter.strike_landed.is_connected(_count_cut):
		_fighter.strike_landed.connect(_count_cut)
		_fighter.glanced.connect(_bounced)


func _start_lesson(mercy: int) -> void:
	_fighter.reset_woodland_duel(enemy)
	_blows = 0
	_sign = LockOn.Sign.WATCH
	_learnt.clear()
	_cuts = 0
	_caught_in_a_row = 0
	_glances = 0
	_glance_due = false
	_early = false
	if not _player.dodged.is_connected(_dodged):
		_player.dodged.connect(_dodged)
	_faced = false
	_unseen_left = 0.0
	_struck = false
	enemy.mercy = mini(mercy, Stumpback.MOST_MERCY)
	var dodge: Dodge = _player.get_node(^"Dodge") as Dodge
	dodge.ring_middle = centre
	dodge.ring = ARENA
	_astray = 0.0
	coach.start_over()
	enemy.begin()
	_view.start(_player, enemy, centre, ARENA + 2.4)
	var lock: LockOn = _player.get_node(^"LockOn") as LockOn
	lock.resume()


## What [KeyHint] says in this fight: the button for what the moment wants, until you've shown you
## know it, and again if you keep being caught or have lost the fight before (#997).
func hud_hint() -> String:
	_hint_action = &""
	if not _in_duel() or _fighter.is_down or not _player.controls_enabled:
		return ""
	# Nothing else is any use while you can't see it, unless something is already coming.
	if _player.lock_target == null and _unseen_left > 0.0 and enemy.phase not in COMING:
		_hint_action = &"lock_on"
		return "Face it"
	var struggling: bool = enemy.mercy > 0 or _caught_in_a_row >= 2
	if enemy.lock_sign() == LockOn.Sign.STRIKE:
		# Caught by the blow, you've no time to use the little opening it leaves.
		if (_struck and not struggling) or (_caught_in_a_row > 0 \
				and enemy.phase == Stumpback.Phase.STUCK):
			return ""
		_hint_action = &"use_tool"
		return "Swing while it’s stuck" if _fighter.stick_selected() else "Cut now, while it can't move"
	if enemy.phase in [Stumpback.Phase.WIND, Stumpback.Phase.SWEEP]:
		if _learnt.get(Stumpback.Attack.PUNCH, 0) > 0 and not struggling:
			return ""
		_hint_action = &"interact"
		return "Dodge now!" if enemy.lock_sign() == LockOn.Sign.DODGE \
				else "Dodge when its eyes flash"
	# It has run you down: there's nothing left to dodge.
	if enemy.has_run_you_down():
		return ""
	if enemy.phase in [Stumpback.Phase.PAW, Stumpback.Phase.CHARGE]:
		if _learnt.get(Stumpback.Attack.CHARGE, 0) > 0 and not struggling:
			return ""
		_hint_action = &"interact"
		return "Dodge now!" if enemy.lock_sign() == LockOn.Sign.DODGE else "Dodge as it runs at you"
	if _glances >= 2:
		return "Wait until it’s stuck, then swing" if _fighter.stick_selected() else "Wait until it's stuck, then cut"
	if _player.lock_target == null and (not _faced or struggling) \
			and enemy.phase in [Stumpback.Phase.WATCH, Stumpback.Phase.HUNT]:
		_hint_action = &"lock_on"
		return "Face it"
	return ""


func hud_hint_action() -> StringName:
	return _hint_action


## Whether what it says wants acting on this instant, so the keycap jumps out.
func hud_hint_urgent() -> bool:
	return _in_duel() and enemy.lock_sign() == LockOn.Sign.DODGE


func _count_cut(_foe: Node3D, _killed: bool, _cut: KnifeCut) -> void:
	if not _in_duel():
		return
	_cuts += 1
	_struck = true
	_glances = 0
	_glance_due = false


# Swinging at it while it can't be hurt: say so, once it's clearly not an accident.
func _bounced(_foe: Node3D) -> void:
	# A cut still falling as it gets up isn't somebody who hasn't understood.
	if not _in_duel() or enemy.phase == Stumpback.Phase.RISE:
		return
	_glances += 1
	_glance_due = _glances >= 2


func _dodged(_move: DodgeMove) -> void:
	if _in_duel() and enemy.phase in [Stumpback.Phase.WIND, Stumpback.Phase.PAW] \
			and enemy.lock_sign() != LockOn.Sign.DODGE:
		_early = true


func _separate_fighters() -> void:
	var gap: float = LockOn.flat_distance(_player.global_position, enemy.global_position)
	if gap < 1.05:
		var away: Vector3 = Duellist.flat_direction(enemy.global_position, _player.global_position)
		if away.is_zero_approx():
			away = enemy.global_basis.z
		_player.global_position += away * (1.05 - gap)


# Clem calls out what to do as it comes, and nothing about a thing you've shown you can do. The
# word to dodge comes when it's time to, never sooner. The buttons are in the corner until then.
func _guide(delta: float) -> void:
	if _fighter.is_down:
		coach.hush()
		return
	var locked: bool = _player.lock_target != null
	_faced = _faced or locked
	_look_for_it(delta)
	var now: LockOn.Sign = enemy.lock_sign()
	var sizing_up: bool = enemy.phase in [Stumpback.Phase.WATCH, Stumpback.Phase.HUNT]
	_astray = _astray + delta if sizing_up and not locked else 0.0
	if sizing_up and not coach.is_busy():
		# What its eyes mean comes first: nothing else is any use without it.
		if enemy.life == enemy.whole() and _learning(Stumpback.Attack.PUNCH):
			coach.tell(&"briar_watch")
		if _astray > ASTRAY and not coach.is_busy():
			coach.tell(&"briar_face")
	# Never across a warning: it waits until nothing is coming.
	if sizing_up and _glance_due and not coach.is_busy():
		_glance_due = false
		coach.tell(&"briar_glance")
	if now != _sign:
		if _sign == LockOn.Sign.STRIKE:
			# Too late to cut it now, so don't go on saying so.
			coach.drop([&"briar_stuck", &"briar_stunned"])
		_sign = now
		if now == LockOn.Sign.DODGE:
			if enemy.phase in [Stumpback.Phase.WIND, Stumpback.Phase.SWEEP]:
				if _learning(Stumpback.Attack.PUNCH):
					coach.tell(&"briar_punch")
			elif _learning(Stumpback.Attack.CHARGE):
				coach.tell(&"briar_charge")
	var prompts: Dictionary[StringName, String] = {}
	# There's room for two. While it's open, cutting is one of them, facing it or not.
	if not locked and now == LockOn.Sign.STRIKE and _cuts < CUTS_LEARNT:
		prompts[&"use_tool"] = "Swing" if _fighter.stick_selected() else "Cut"
	# Once, not in the corner and above the toolbar both.
	if not locked and (hud_hint().is_empty() or hud_hint_action() != &"lock_on"):
		prompts[&"lock_on"] = "Face it"
	if _learning(Stumpback.Attack.PUNCH) or _learning(Stumpback.Attack.CHARGE):
		prompts[&"interact"] = "Dodge"
	if now == LockOn.Sign.STRIKE and _cuts < CUTS_LEARNT:
		prompts[&"use_tool"] = "Swing" if _fighter.stick_selected() else "Cut"
	(_player.get_node(^"InteractionDetector") as InteractionDetector3D).duel_prompts = prompts


# Whether the creature is off the screen, for [method hud_hint].
func _look_for_it(delta: float) -> void:
	var lens: Camera3D = _player.camera_rig.camera
	if lens != null and not lens.is_position_in_frustum(enemy.lock_point()):
		_unseen_left = UNSEEN_HOLD
	else:
		_unseen_left = maxf(0.0, _unseen_left - delta)


func _learning(attack: Stumpback.Attack) -> bool:
	return _learnt.get(attack, 0) < LESSONS


func _watch_it(phase: Stumpback.Phase) -> void:
	if phase in [Stumpback.Phase.WIND, Stumpback.Phase.PAW]:
		_early = false
	if phase == Stumpback.Phase.PAW and _learning(Stumpback.Attack.CHARGE):
		coach.tell(&"briar_paw")


# Caught or not, there is something to say about it.
func _answered(attack: Stumpback.Attack, caught: bool) -> void:
	_learnt[attack] = 0 if caught else _learnt.get(attack, 0) + 1
	_caught_in_a_row = _caught_in_a_row + 1 if caught else 0
	if caught:
		# Still being hit, so nothing about getting out of the way has been said enough (#997).
		coach.again([&"briar_punch", &"briar_charge", &"briar_hit", &"briar_run_down",
				&"briar_now", &"briar_late"])
	if attack == Stumpback.Attack.PUNCH:
		if caught:
			# "Not too soon" is only for somebody who was.
			var told: StringName = &"briar_now" if _caught_in_a_row >= 2 else &"briar_hit"
			coach.tell(&"briar_late" if _early else told)
		elif _cuts < CUTS_LEARNT:
			coach.tell(&"briar_stuck")
	elif caught:
		coach.tell(&"briar_late" if _early else &"briar_run_down")
	elif enemy.phase == Stumpback.Phase.STUNNED:
		coach.tell(&"briar_stunned")
	else:
		coach.tell(&"briar_missed")


func _shake(amount: float) -> void:
	if _in_duel():
		_player.camera_rig.shake(amount)
