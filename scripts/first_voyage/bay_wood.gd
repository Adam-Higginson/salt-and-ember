extends "res://scripts/combat/woodland_lesson.gd"
## First Voyage reuses the shrine duel. Free practice in the bay still uses the sapling.
## Players may leave the clearing or put the stick away at any time.

signal won
signal left_duel

const Litter = preload("res://scripts/first_voyage/stump_litter.gd")
const TURN := 54.0 * PI / 180.0
const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
const Finds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const Glade = preload("res://scripts/first_voyage/woodland_glade.gd")
const Encounters = preload("res://scripts/night/night_encounters.gd")
const STICK: HandTool = preload("res://data/tools/bay_stick.tres")
const INVITE: float = 6.0
const RING: float = 3.5

var filming: bool = false
var given: bool = false
var defeated: bool = false
var _lunch: Lunch
var _glade: Glade
var litter: Litter
var revealed := false
var _fall_time: float = 0.0
var _losses: int = 0
var _stood: Vector3
var _kept_place: bool = false


func _ready() -> void:
	add_child(coach)
	add_child(_view)


func setup(world: Node3D, hero: Player3D) -> void:
	_player = hero
	_fighter = hero.get_node(^"Duellist") as Duellist
	_ground = world.get_node(^"Island/Terrain") as Terrain3D
	centre = BayFrame.point(5.4, 48.2, 0.0)
	centre.y = GroundSnap.height_at(_ground, centre.x, centre.z)
	enemy = Stumpback.new()
	enemy.name = "YoungStumpback"
	enemy.sapling = true
	enemy.mercy = 2
	enemy.home = centre
	enemy.ring = RING
	add_child(enemy)
	enemy.rig.scale = Vector3.ONE * 0.82
	enemy.answered.connect(_count_blows)
	enemy.felled.connect(_win)
	restore(false, false)


## In the lantern opening the net is on the far side of the little guardian.
## Keep the net itself, including the pickup and its saved state, with lunch.
func guard_net(lunch: Lunch, finds: Finds) -> void:
	add_to_group(KeyHint.GROUP)
	_lunch = lunch
	centre = Encounters.CLEARING
	centre.y = GroundSnap.height_at(_ground, centre.x, centre.z)
	enemy.home = centre
	enemy.sapling = false
	enemy.rig.scale = Vector3.ONE
	enemy.ring = ARENA - .4
	enemy.retry_requested.connect(_retry)
	_listen_for_blows()
	var patch := GrassPath.new()
	patch.points = PackedVector3Array([centre - Vector3.RIGHT, centre + Vector3.RIGHT])
	patch.width = 3.1
	patch.density_factor = 0.18
	patch.height_factor = 0.15
	patch.edge_fade = 0.8
	add_child(patch)
	_rest()
	_lunch.net_available = defeated
	litter = Litter.new()
	add_child(litter)
	litter.setup(_ground, centre, TURN)
	_glade = Glade.new()
	add_child(_glade)
	_glade.setup(_ground, lunch, finds, _player, _fighter)
	_player.toolbar.changed.connect(_check_stick)
	_check_stick()


func _check_stick() -> void:
	given = _player.toolbar.has_tool(STICK.id)
	_glade.stick.visible = not given


func guards_net() -> bool:
	return _glade != null


func stick_at() -> Vector3:
	return _glade.stick.global_position


func by_stick() -> bool:
	return _glade != null and not given \
			and _player.global_position.distance_to(_glade.stick.global_position) < 1.85


func nearby() -> bool:
	if _glade:
		return LockOn.flat_distance(_player.global_position, centre) <= ARENA
	return not defeated and _player.global_position.distance_to(centre) <= INVITE


func active() -> bool:
	return is_instance_valid(enemy) and _fighter.woodland_opponent == enemy


func give() -> bool:
	if _player.toolbar.is_carrying() or not _player.toolbar.add_tool(STICK):
		return false
	given = true
	return _select_stick()


func _select_stick() -> bool:
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == STICK:
			_player.toolbar.select(i)
			return _fighter.stick_selected()
	return false


func _in_duel() -> bool:
	return active() and _glade != null


## Called by the film on handover or on coming back after a retreat.
func begin_duel() -> void:
	if not _glade or defeated or active() or not _select_stick():
		return
	set_revealed(true)
	_stood = _player.global_position
	_kept_place = _fighter.keeps_place
	_fighter.keeps_place = true
	enemy.show()
	_face_player()
	_start_lesson(_losses)


func _face_player() -> void:
	enemy.global_position = centre
	var direction := _stood - centre
	enemy.rotation.y = atan2(direction.x, direction.z)
	enemy.reset_physics_interpolation()


func _retry() -> void:
	if not _in_duel():
		return
	_losses += 1
	_player.global_position = _stood
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.face_towards(centre)
	_player.camera_rig.look_along(centre - _stood)
	_player.camera_rig.reframe()
	_face_player()
	_start_lesson(_losses)
	coach.tell(&"briar_again")


func _stop_duel() -> void:
	if not active():
		return
	if _glade:
		_fighter.keeps_place = _kept_place
		(_player.get_node(^"Dodge") as Dodge).ring = 0.0
		coach.start_over()
		_view.stop()
	_fighter.reset_woodland_duel(null)


func hint() -> String:
	if not active():
		return ""
	if _glade:
		var cue := hud_hint()
		if cue.is_empty():
			return "Get a stump behind you" if enemy.phase == Stumpback.Phase.PAW else "Watch the Stumpback"
		var action := hud_hint_action()
		return cue if action.is_empty() else "%s  %s" % [InputGlyphs.name_of(action), cue]
	if enemy.is_open():
		if not Duellist.in_reach(_player.global_position, _player.facing, enemy.global_position,
				Duellist.CHOP.reach, Duellist.CHOP.arc_degrees):
			return "Step in and face the Stumpback"
		return "%s  Swing while its fist is stuck" % InputGlyphs.name_of(&"use_tool")
	if enemy.lock_sign() == LockOn.Sign.DODGE:
		return "%s  Dodge the punch" % InputGlyphs.name_of(&"interact")
	if _player.lock_target != enemy:
		return "%s  Face the little Stumpback" % InputGlyphs.name_of(&"lock_on")
	return "Watch for its raised fist"


func restore(had_stick: bool, won_already: bool) -> void:
	# A missing tool can always be requested again. A fight in progress starts
	# afresh so a load cannot leave the player under a descending fist.
	filming = false
	_losses = 0
	defeated = won_already
	if _lunch:
		_lunch.net_available = defeated
		_glade.reset_fruit()
	given = _player.toolbar.has_tool(STICK.id) or (had_stick and _player.toolbar.add_tool(STICK))
	if _glade:
		_glade.stick.visible = not given
	_fall_time = 0.0
	enemy.visible = not defeated
	_rest()


# The net guard stays planted until the leaf scene, including after loading.
func set_revealed(awake: bool) -> void:
	revealed = awake
	if litter:
		litter.awaken(18.0 if awake else 0.0)
	enemy.rig.position = Vector3.ZERO
	enemy.rig.rotation.z = 0
	if not revealed:
		enemy.rotation.y = PI + TURN
		enemy.rig.position.y = -.19
		enemy.rig.pose(0, 0, 0, 0, 0, 1, 0)
	else:
		enemy.rig.act(&"stand", 0, 0, 0)


func _rest(reset_position: bool = true) -> void:
	_stop_duel()
	if enemy.is_in_group(LockOn.GROUP):
		enemy.remove_from_group(LockOn.GROUP)
	enemy.phase = Stumpback.Phase.SLEEP
	if reset_position:
		enemy.global_position = centre
		enemy.rotation.y = -2.1 if _lunch else BayFrame.FACING + PI
	enemy.rig.hush()
	if _lunch:
		set_revealed(revealed or defeated)
	else:
		enemy.rig.act(&"stand", 0.0, 0.0, 0.0)
	enemy.reset_physics_interpolation()


func _unhandled_input(event: InputEvent) -> void:
	# In the bay the ordinary interaction detector is disabled. Leave every
	# other tool's input to its usual owner, including cooking and netting.
	if filming or not given or not _player.controls_enabled or not _fighter.stick_selected():
		return
	if not InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		return
	if active() and event.is_action_pressed(&"interact"):
		(_player.get_node(^"Dodge") as Dodge).ask()
		get_viewport().set_input_as_handled()
	elif PadPress.pressed(event, &"use_tool") and _fighter.press_knife():
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if filming or not is_instance_valid(enemy):
		return
	if defeated:
		if enemy.visible:
			_fall_time += delta
			enemy.rig.act(&"fall", _fall_time, delta)
			if _fall_time > enemy.rig.length_of(&"fall") + 0.55:
				enemy.hide()
		return
	if not _player.controls_enabled:
		return
	var gap: float = _player.global_position.distance_to(centre)
	if _in_duel():
		if not _fighter.stick_selected() or LockOn.flat_distance(centre, _player.global_position) > ARENA + .5:
			_rest()
			left_duel.emit()
			return
		if not VoyageCover.is_up():
			enemy.advance(delta, _player, _fighter, _ground)
			if active():
				_separate_fighters()
				_guide(delta)
		return
	if active():
		if gap > INVITE or not _fighter.stick_selected():
			_rest(false)
			return
		enemy.advance(delta, _player, _fighter, _ground)
	elif not _glade and given and _fighter.stick_selected() and gap <= RING and not _fighter.is_in_story_duel():
		_blows = 0
		enemy.begin()
		_fighter.reset_woodland_duel(enemy)
	elif gap < 18.0 and (not _glade or revealed):
		# Two knocks draw attention without sending the creature after a passer-by.
		if not given and gap < 10.0 and enemy.elapsed == 0.0:
			enemy.rig.sound_here(&"crack", -12.0, 1.15)
			create_tween().tween_interval(0.34).finished.connect(
					enemy.rig.sound_here.bind(&"crack", -14.0, 1.28))
		if not given and gap >= 10.0 and enemy.elapsed == 0.0:
			return
		enemy.elapsed += delta
		enemy.rig.act(&"stand", enemy.elapsed, delta)


func _count_blows(_attack: Stumpback.Attack, caught: bool) -> void:
	if caught:
		_blows += 1


func _win() -> void:
	if defeated:
		return
	defeated = true
	if _lunch:
		_lunch.net_available = true
	_stop_duel()
	var quality: float = maxf(0.0, 1.0 - _blows * 0.25)
	Game.crafts.grant(Crafts.COMBAT, &"bay_sapling", quality, enemy.global_position + Vector3.UP)
	won.emit()
