extends Node
## A young Stumpback near the path. Selecting the stick opts into practice.
## Players may leave the clearing or put the stick away at any time.

signal won

const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
const Finds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const Glade = preload("res://scripts/first_voyage/woodland_glade.gd")
const Encounters = preload("res://scripts/night/night_encounters.gd")
const STICK: HandTool = preload("res://data/tools/bay_stick.tres")
const INVITE: float = 6.0
const RING: float = 3.5

var centre: Vector3
var given: bool = false
var defeated: bool = false
var enemy: Stumpback
var _fighter: Duellist
var _hero: Player3D
var _ground: Terrain3D
var _lunch: Lunch
var _glade: Glade
var _blows: int = 0
var _fall_time: float = 0.0


func setup(world: Node3D, hero: Player3D) -> void:
	_hero = hero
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
	enemy.answered.connect(_answered)
	enemy.felled.connect(_win)
	restore(false, false)


## In the lantern opening the net is on the far side of the little guardian.
## Keep the net itself, including the pickup and its saved state, with lunch.
func guard_net(lunch: Lunch, finds: Finds) -> void:
	_lunch = lunch
	centre = Encounters.CLEARING
	centre.y = GroundSnap.height_at(_ground, centre.x, centre.z)
	enemy.home = centre
	var patch := GrassPath.new()
	patch.points = PackedVector3Array([centre - Vector3.RIGHT, centre + Vector3.RIGHT])
	patch.width = 3.1
	patch.density_factor = 0.18
	patch.height_factor = 0.15
	patch.edge_fade = 0.8
	add_child(patch)
	_rest()
	_lunch.net_available = defeated
	_glade = Glade.new()
	add_child(_glade)
	_glade.setup(_ground, lunch, finds, _hero, _fighter)
	_hero.toolbar.changed.connect(_check_stick)
	_check_stick()


func _check_stick() -> void:
	given = _hero.toolbar.has_tool(STICK.id)
	_glade.stick.visible = not given


func by_stick() -> bool:
	return _glade != null and not given \
			and _hero.global_position.distance_to(_glade.stick.global_position) < 1.85


func nearby() -> bool:
	return _hero.global_position.distance_to(centre) <= INVITE and (not defeated or _lunch != null)


func active() -> bool:
	return is_instance_valid(enemy) and _fighter.woodland_opponent == enemy


func give() -> bool:
	if _hero.toolbar.is_carrying() or not _hero.toolbar.add_tool(STICK):
		return false
	for i: int in Toolbar.SLOT_COUNT:
		if _hero.toolbar.get_tool(i) == STICK:
			_hero.toolbar.select(i)
			break
	given = true
	return true


func hint() -> String:
	if not active():
		return ""
	if enemy.is_open():
		if not Duellist.in_reach(_hero.global_position, _hero.facing, enemy.global_position,
				Duellist.CHOP.reach, Duellist.CHOP.arc_degrees):
			return "Step in and face the Stumpback"
		return "%s  Swing while its fist is stuck" % InputGlyphs.name_of(&"use_tool")
	if enemy.lock_sign() == LockOn.Sign.DODGE:
		return "%s  Dodge the punch" % InputGlyphs.name_of(&"interact")
	if _hero.lock_target != enemy:
		return "%s  Face the little Stumpback" % InputGlyphs.name_of(&"lock_on")
	return "Watch for its raised fist"


func restore(had_stick: bool, won_already: bool) -> void:
	# A missing tool can always be requested again. A fight in progress starts
	# afresh so a load cannot leave the player under a descending fist.
	defeated = won_already
	if _lunch:
		_lunch.net_available = defeated
		_glade.reset_fruit()
	given = _hero.toolbar.has_tool(STICK.id) or (had_stick and _hero.toolbar.add_tool(STICK))
	if _glade:
		_glade.stick.visible = not given
	_fall_time = 0.0
	enemy.visible = not defeated
	_rest()


func _rest(reset_position: bool = true) -> void:
	if active():
		_fighter.reset_woodland_duel(null)
	if enemy.is_in_group(LockOn.GROUP):
		enemy.remove_from_group(LockOn.GROUP)
	enemy.phase = Stumpback.Phase.SLEEP
	if reset_position:
		enemy.global_position = centre
		enemy.rotation.y = -2.1 if _lunch else BayFrame.FACING + PI
	enemy.rig.hush()
	enemy.rig.act(&"stand", 0.0, 0.0, 0.0)
	enemy.reset_physics_interpolation()


func _unhandled_input(event: InputEvent) -> void:
	# In the bay the ordinary interaction detector is disabled. Leave every
	# other tool's input to its usual owner, including cooking and netting.
	if not given or not _hero.controls_enabled or not _fighter.stick_selected():
		return
	if not InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		return
	if active() and event.is_action_pressed(&"interact"):
		(_hero.get_node(^"Dodge") as Dodge).ask()
		get_viewport().set_input_as_handled()
	elif PadPress.pressed(event, &"use_tool") and _fighter.press_knife():
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(enemy):
		return
	if defeated:
		if enemy.visible:
			_fall_time += delta
			enemy.rig.act(&"fall", _fall_time, delta)
			if _fall_time > enemy.rig.length_of(&"fall") + 0.55:
				enemy.hide()
		return
	if not _hero.controls_enabled:
		return
	var gap: float = _hero.global_position.distance_to(centre)
	if active():
		if gap > INVITE or not _fighter.stick_selected():
			_rest(false)
			return
		enemy.advance(delta, _hero, _fighter, _ground)
	elif given and _fighter.stick_selected() and gap <= RING and not _fighter.is_in_story_duel():
		_blows = 0
		enemy.begin()
		_fighter.reset_woodland_duel(enemy)
	elif gap < 18.0:
		# Two knocks draw attention without sending the creature after a passer-by.
		if not given and gap < 10.0 and enemy.elapsed == 0.0:
			enemy.rig.sound_here(&"crack", -12.0, 1.15)
			create_tween().tween_interval(0.34).finished.connect(
					enemy.rig.sound_here.bind(&"crack", -14.0, 1.28))
		if not given and gap >= 10.0 and enemy.elapsed == 0.0:
			return
		enemy.elapsed += delta
		enemy.rig.act(&"stand", enemy.elapsed, delta)


func _answered(_attack: Stumpback.Attack, caught: bool) -> void:
	if caught:
		_blows += 1


func _win() -> void:
	if defeated:
		return
	defeated = true
	if _lunch:
		_lunch.net_available = true
	_fighter.reset_woodland_duel(null)
	var quality: float = maxf(0.0, 1.0 - _blows * 0.25)
	Game.crafts.grant(Crafts.COMBAT, &"bay_sapling", quality, enemy.global_position + Vector3.UP)
	won.emit()
