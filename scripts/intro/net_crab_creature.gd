extends Crab
## The net holds it in place. The player's cut frees it without killing it.

signal released

var player: Player3D

var _lock: LockOn
var _dodge: Dodge
var _fighter: Duellist
var _dodged: bool = false

@onready var _coach: FightCoach = FightCoach.new()
@onready var _detector: InteractionDetector3D = player.get_node("InteractionDetector") \
		as InteractionDetector3D


func _ready() -> void:
	super()
	add_child(_coach)
	_lock = player.get_node("LockOn") as LockOn
	_dodge = player.get_node("Dodge") as Dodge
	_fighter = player.get_node("Duellist") as Duellist
	player.dodged.connect(_on_dodged)


func _physics_process(delta: float) -> void:
	_time += delta
	var distance: float = LockOn.flat_distance(player.global_position, global_position)
	_detector.duel_prompts = {}
	if not player.controls_enabled:
		return
	_fight(delta)
	if distance > notice_range:
		return
	if _lock.target != self:
		_detector.duel_prompts = {&"lock_on": "Face it"}
		_coach.tell(&"crab_face")
	elif not _dodged:
		_detector.duel_prompts = {&"interact": "Dodge"}
		if cycle.state == CrabCycle.State.WINDUP:
			_coach.tell(&"crab_dodge")
	elif not cycle.is_open():
		if not _coach.is_busy():
			_coach.tell(&"crab_wait")
	else:
		_detector.duel_prompts = {&"use_tool": "Cut the net"}
		_coach.tell(&"crab_cut")


# While focused, take priority over nearby talk prompts. Kit's borrowed
# knife uses the normal cut, reach and impact without occupying a slot.
func _input(event: InputEvent) -> void:
	if not player.controls_enabled or _lock.target != self or is_queued_for_deletion():
		return
	if not InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		return
	if event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		_dodge.try_dodge()
	elif event.is_action_pressed(&"use_tool"):
		get_viewport().set_input_as_handled()
		if not player.is_dodging() and not player.is_stumbling() and not _fighter.is_striking():
			_fighter.combo.press()
			_fighter.combo.release()


func _on_dodged(_move: DodgeMove) -> void:
	if _lock.target == self:
		_dodged = true


func _on_attacked() -> void:
	# The claws hit the net, so there is no damage or knockback.
	pass


func take_strike(_push: Vector3 = Vector3.ZERO, _damage_done: int = 1,
		_flips_lunging: bool = false) -> bool:
	if _lock.target != self or not _dodged or not cycle.is_open() or not player.controls_enabled:
		return false
	released.emit()
	return true


func dismiss() -> void:
	if _lock.target == self:
		_lock.release()
	# It may still have a tick to come, and would ask for a button again.
	set_physics_process(false)
	_detector.duel_prompts = {}
	remove_from_group(GROUP)
	queue_free()
