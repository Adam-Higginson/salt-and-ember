extends Node
## One trip through the wood, from the scattering seeds to the twins’ flag.
## A restored unfinished trip picks up on the path, never halfway through a shot.

enum Beat { OFF, PATH, FILM, DUEL, AFTER, CLEARING, MARKS, HIDEOUT, FLAG, ADDRESS, HOME, ASIDE }

## How long the ambush waits for you to be free to save, in seconds.
const SAVE_WAIT: float = 2.0
const LandingScene = preload("res://scripts/intro/landing.gd")
const DOT_CALL: String = "res://assets/third_party/audio/voice/dot_hey.mp3"
const CALL: String = "res://assets/third_party/audio/voice/vale_hey.mp3"
const FLAG_CLOTH: AudioStream = preload("res://assets/audio/combat/cloth1.ogg")
const Quay = preload("res://scripts/intro/quay_gathering.gd")
const Step = preload("res://scripts/player/step_sound.gd")
const Film = preload("res://scripts/intro/briar_film.gd")
const Memory = preload("res://scripts/intro/old_shrine.gd")
const FlagWave = preload("res://scripts/intro/flag_wave.gd")
## The Combat source the duel pays into (#743).
const XP_SOURCE: StringName = &"stumpback"
## How many blows taken in the winning attempt make it the poorest fight: a
## third would have sent you back to try again.
const WORST_BLOWS: int = 2
## How far from the middle the fight may go, in metres, and where Clem gets out of its way to:
## back up the path they came in by.
const ARENA: float = 9.0
## How near the middle of the glade you come before the fight begins.
const NOTICED: float = 8.4
const REFUGE: int = 13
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


## Whether you've just lost this duel and are coming back to it from a save, so
## there's no film to sit through again. One use.
static var lost: bool = false
## How many times running you've lost this duel. Each makes it warn you a little sooner and stay
## open a little longer (#997). Kept out of the save, which going back to would rewind.
static var losses: int = 0
static var _losses_in: int = -1

var beat: Beat = Beat.OFF
var enemy: Stumpback
var film: Film
var coach: FightCoach = FightCoach.new()
var _memory: Memory
var centre: Vector3
var _player: Player3D
var _fighter: Duellist
var _ground: Terrain3D
var _path: PackedVector3Array
var _speed: float
var _space: float
var _hud_visible: bool
var _runners: Dictionary[Crewmate, Transform3D] = {}
var _exits: Dictionary[Crewmate, Vector3] = {}
var _run_time: float = 0.0
var _steps: Dictionary[Crewmate, int] = {}
var _turns: Dictionary[Crewmate, float] = {}
var _curtain: CanvasLayer
var _wave: FlagWave
var _crossing: Tween
var _later: bool = false
var _call: AudioStreamPlayer
var _arrived: bool = false
var _reveal: Camera3D
var _previous: Camera3D
var _hushed: Array[Node] = []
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
## Where you stood as it began, to begin again from.
var _stood: Vector3
var _view: DuelView = DuelView.new()
# Whether Clem still has to call to you, once a duel gone back to can be seen.
var _greet: bool = false
var _save_wait: float = 0.0
var _unsaved: bool = false

@onready var _landing_scene: LandingScene = $"../../Landing"
@onready var _beacon: Camera3D = $"../../../Shots/BeaconFar"
@onready var _walk: HomeWalk = $"../../../Walk"
@onready var _wood: Node3D = $"../../../ShrineWood"
@onready var _hut: Node3D = $"../../../ShrineWood/Hideout"
@onready var _flag: Find = $"../../../ShrineWood/Hideout/Shelter/OurFlag"
@onready var _reach: Interactable3D = $"../../../ShrineWood/Hideout/Shelter/OurFlag/Reach"
@onready var _stone: Node3D = $"../../../ShrineWood/ShrineStone"
@onready var _look: Interactable3D = $"../../../ShrineWood/LookAtStone/Reach"
@onready var _way: Path3D = $"../../../ShrineWood/WayToTheShrine"
@onready var _twin: Crewmate = $"../../Twin"
@onready var _walker: GroundWalker = $"../../Twin/Walker"
@onready var _actor: CrewAnimator = $"../../Twin/Animator"


func _ready() -> void:
	add_child(_view)
	add_child(coach)
	add_to_group(HomeKeeper.BUSY)
	add_to_group(KeyHint.GROUP)
	_flag.inspect_first = _take_flag
	Game.dialogue.restored.connect(_sync_flag)
	Game.dialogue.flag_changed.connect(func(flag: StringName, _value: int) -> void:
		if flag == &"home_bedtime":
			_sync_flag())
	_sync_flag()
	Game.dialogue.restored.connect(_engrave)
	_engrave.call_deferred()


func _engrave() -> void:
	if not is_instance_valid(_stone) or not _stone.is_inside_tree():
		return
	# The stone they knew as small children, and the one they come back to at night.
	Memory.stand_boulder(_stone)
	# The inland stone can be glimpsed through the trees on the way in.
	# Older saves record only the completed discovery.
	var marks: ShaderMaterial
	if Game.dialogue.is_set(&"home_stumpback_defeated") \
			or Game.dialogue.is_set(&"home_briar_cleared"):
		marks = ShaderMaterial.new()
		marks.shader = preload("res://scripts/intro/shrine_marks.gdshader")
		marks.set_shader_parameter(&"stone", _stone.global_position)
	for child: Node in _stone.get_children(true):
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_overlay = marks


## Whether it's at a part that can't be picked up halfway.
func is_busy() -> bool:
	return beat in [Beat.FILM, Beat.DUEL, Beat.AFTER, Beat.MARKS, Beat.FLAG, Beat.ADDRESS]


func follow() -> void:
	if beat != Beat.OFF or Game.dialogue.is_set(&"home_notice"):
		return
	_player = _walk.player
	_fighter = _player.get_node(^"Duellist") as Duellist
	if not _fighter.hurt.is_connected(_on_hurt):
		_fighter.hurt.connect(_on_hurt)
		_fighter.beaten.connect(_on_beaten)
	_ground = GroundSnap.terrain_in(get_tree())
	centre = (_wood.get_node(^"Glade/Middle") as Node3D).global_position
	centre = at(0, 0)
	_speed = _walker.speed
	_space = _walker.personal_space
	if Game.dialogue.is_set(&"home_briar_cleared"):
		if not _flag.is_found():
			_to_hideout(true)
		return
	if Game.dialogue.is_set(&"home_stumpback_defeated"):
		_to_clearing(true)
		return
	_walker.speed = 3.6
	_walker.personal_space = 0.0
	_path.clear()
	# The middle loop visits the hideout. Stay on the shrine path here. It ends well inside
	# the glade, so that whoever is a few steps behind Clem has walked into it too.
	for index: int in [2, 3, 10, 11, 12, 13, 14, 15]:
		_path.append(_way.to_global(_way.curve.get_point_position(index)))
	var nearest: int = 0
	for i: int in _path.size():
		if _player.global_position.distance_to(_path[i]) < \
				_player.global_position.distance_to(_path[nearest]):
			nearest = i
	_path = _path.slice(nearest)
	if _twin.global_position.distance_to(_path[0]) > 8.0 or (
			_twin.global_position.distance_to(_player.global_position) > 7.0
			and _player.global_position.distance_to(_path[0]) < 6.0):
		_twin.global_position = _path[0]
		_twin.reset_physics_interpolation()
	beat = Beat.PATH
	_twin.head.hush()
	for node: Node in _wood.find_children("*", "Node3D", true, false):
		if node is Driftseed:
			var seed: Driftseed = node as Driftseed
			if not seed.startled.is_connected(_scatter):
				seed.startled.connect(_scatter)


func _scatter() -> void:
	if beat != Beat.PATH or not _player.controls_enabled or Game.dialogue.is_set(&"home_driftseeds"):
		return
	Game.dialogue.set_flag(&"home_driftseeds")
	_twin.head.say_now("Oh! Driftseeds!")
	_twin.head.say("I thought they were pinecones till one ran away.")


func at(x: float, z: float) -> Vector3:
	var spot: Vector3 = centre + Vector3(x, 0, z)
	spot.y = GroundSnap.height_or_sea(_ground, spot.x, spot.z)
	return spot


func _physics_process(delta: float) -> void:
	match beat:
		Beat.PATH:
			_follow_path()
		Beat.FILM:
			if film.opening(delta):
				_begin_duel()
		Beat.DUEL:
			_duel(delta)
		Beat.AFTER:
			if film.afterwards(delta):
				_leave_fight()
		Beat.CLEARING:
			_follow_path()
		Beat.HIDEOUT:
			_follow_path()
		Beat.FLAG:
			if _curtain == null and not is_instance_valid(_wave):
				if not _walk.conversation.is_active():
					_depart()
				elif _walk.conversation.section() == &"runners":
					_rush_in(delta)
		Beat.ADDRESS:
			if _curtain != null:
				return
			if not _walk.conversation.is_active():
				_pack_flag()
			else:
				_frame_speech(_walk.conversation.section())
				if _walk.conversation.section() == &"crossing_on":
					_time_cut()
		Beat.HOME:
			_walk_home()
		Beat.ASIDE:
			if not _walker.is_walking and not _twin.head.is_busy():
				cancel()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"skip_cutscene"):
		return
	if beat in [Beat.FILM, Beat.AFTER, Beat.MARKS, Beat.FLAG, Beat.ADDRESS]:
		get_viewport().set_input_as_handled()
		if beat == Beat.FILM:
			_begin_duel()
		elif beat == Beat.AFTER:
			_leave_fight()
		elif beat in [Beat.FLAG, Beat.ADDRESS]:
			_pack_flag()
		else:
			_finish()


func _follow_path() -> void:
	var gap: float = LockOn.flat_distance(_player.global_position, _twin.global_position)
	# After the duel she knows where to meet us, even if we run ahead.
	if not _player.controls_enabled or (beat in [Beat.PATH, Beat.HIDEOUT] and gap > 7.0):
		if _walker.is_walking:
			_path = _walker.remaining()
			_walker.stop()
			_actor.release_pose()
			_twin.face_towards(_player.global_position)
		if not _player.controls_enabled:
			return
	elif not _walker.is_walking and not _path.is_empty():
		_walker.walk_via(_path)
		_path = PackedVector3Array()
		_actor.direct(&"Walk" if beat == Beat.CLEARING else &"Jog_Fwd", &"loop")
	elif not _walker.is_walking:
		_actor.release_pose()
	if beat == Beat.HIDEOUT:
		return
	if beat == Beat.CLEARING:
		if _player.is_on_floor() and _player.global_position.distance_to(_stone.global_position) < 4.8 \
				and _twin.global_position.distance_to(_stone.global_position) < 5.2:
			_notice_marks()
		return
	if _player.global_position.distance_to(centre) > NOTICED or not _player.is_on_floor() \
			or (VoyageCover.is_up() and not lost):
		return
	# A lost duel goes back to the last save: have one here, not at the wood's edge.
	var keeper: VoyageKeeper = get_tree().get_first_node_in_group(VoyageKeeper.GROUP) as VoyageKeeper
	if _save_wait <= 0.0:
		_unsaved = keeper != null and VoyageSlots.being_played and not _is_saved_here()
	if _unsaved:
		if keeper.why_not().is_empty():
			keeper.save(VoyageSlots.Kind.AUTO)
		elif _save_wait < SAVE_WAIT:
			# Mid-dodge, say, or landing: it can wait a moment.
			_save_wait += get_physics_process_delta_time() if Engine.is_in_physics_frame() \
					else get_process_delta_time()
			return
	_save_wait = 0.0
	_stop_walk()
	beat = Beat.FILM
	_previous = get_viewport().get_camera_3d()
	_hud_visible = _walk.hud.visible
	_walk.hud.hide()
	_player.controls_enabled = false
	_player.reset_motion()
	_twin.directed = true
	Chatter.hush_all(get_tree())
	for chatter: Node in get_tree().get_nodes_in_group(Chatter.GROUP):
		if chatter.is_processing():
			chatter.set_process(false)
			_hushed.append(chatter)
	# Cut with the camera. A normal fade would carry the bubble into the wide shot.
	_twin.head.hush()
	_twin.head.bubble.shown = 0.0
	enemy = Stumpback.new()
	add_child(enemy)
	enemy.global_position = centre
	enemy.rotation.y = PI + Film.TURN
	enemy.home = centre
	enemy.ring = ARENA - 0.4
	enemy.retry_requested.connect(_retry)
	enemy.felled.connect(_win)
	film = Film.new()
	add_child(film)
	film.stage(enemy, _player, _twin, _actor.character, _wood, _ground,
			_walk.conversation)
	enemy.impact.connect(film.impact)
	enemy.impact.connect(_shake.bind(0.05))
	enemy.rammed.connect(func(_at: Vector3) -> void: _shake(0.16))
	enemy.phase_changed.connect(_watch_it)
	enemy.answered.connect(_answered)
	if not _fighter.strike_landed.is_connected(_count_cut):
		_fighter.strike_landed.connect(_count_cut)
		_fighter.glanced.connect(_bounced)
	if lost:
		lost = false
		_begin_duel(true)
		_greet = true


# Whether the last save already goes back to here, so coming back from it needn't
# use up another autosave.
func _is_saved_here() -> bool:
	var here: Dictionary = HomeKeeper.part_of(SaveGame.read(), HomeKeeper.HERE)
	return here.has("at") and HomeKeeper.vector_of(here["at"]).distance_to(centre) <= NOTICED


func _stop_walk() -> void:
	_walker.stop()
	_actor.release_pose()
	_walker.speed = _speed
	_walker.personal_space = _space


func _begin_duel(again: bool = false) -> void:
	_twin.head.hush()
	beat = Beat.DUEL
	film.hand_over(not again)
	_previous.make_current()
	_walk.hud.visible = _hud_visible
	_player.controls_enabled = true
	# You may walk in with the launchers still up (#1060).
	_player.toolbar.select_knife()
	_fighter.reset_woodland_duel(enemy)
	_blows = 0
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
	if _losses_in != VoyageSlots.current:
		losses = 0
	enemy.mercy = mini(losses, Stumpback.MOST_MERCY)
	var dodge: Dodge = _player.get_node(^"Dodge") as Dodge
	dodge.ring_middle = centre
	dodge.ring = ARENA
	_astray = 0.0
	coach.start_over()
	_stood = _player.global_position
	enemy.begin()
	_view.start(_player, enemy, centre, ARENA + 2.4)
	var lock: LockOn = _player.get_node(^"LockOn") as LockOn
	lock.resume()
	if again:
		_already_clear()
	else:
		_get_clear()


## What [KeyHint] says in this fight: the button for what the moment wants, until you've shown you
## know it, and again if you keep being caught or have lost the fight before (#997).
func hud_hint() -> String:
	_hint_action = &""
	if beat != Beat.DUEL or _fighter.is_down or not _player.controls_enabled:
		return ""
	# Nothing else is any use while you can't see it, unless something is already coming.
	if _player.lock_target == null and _unseen_left > 0.0 and enemy.phase not in COMING:
		_hint_action = &"lock_on"
		return "Face it"
	var struggling: bool = losses > 0 or _caught_in_a_row >= 2
	if enemy.lock_sign() == LockOn.Sign.STRIKE:
		# Caught by the blow, you've no time to use the little opening it leaves.
		if (_struck and not struggling) or (_caught_in_a_row > 0 \
				and enemy.phase == Stumpback.Phase.STUCK):
			return ""
		_hint_action = &"use_tool"
		return "Cut now, while it can't move"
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
		return "Wait until it's stuck, then cut"
	if _player.lock_target == null and (not _faced or struggling) \
			and enemy.phase in [Stumpback.Phase.WATCH, Stumpback.Phase.HUNT]:
		_hint_action = &"lock_on"
		return "Face it"
	return ""


func hud_hint_action() -> StringName:
	return _hint_action


## Whether what it says wants acting on this instant, so the keycap jumps out.
func hud_hint_urgent() -> bool:
	return beat == Beat.DUEL and enemy.lock_sign() == LockOn.Sign.DODGE


func _count_cut(_foe: Node3D, _killed: bool, _cut: KnifeCut) -> void:
	_cuts += 1
	_struck = true
	_glances = 0
	_glance_due = false


# Swinging at it while it can't be hurt: say so, once it's clearly not an accident.
func _bounced(_foe: Node3D) -> void:
	# A cut still falling as it gets up isn't somebody who hasn't understood.
	if beat != Beat.DUEL or enemy.phase == Stumpback.Phase.RISE:
		return
	_glances += 1
	_glance_due = _glances >= 2


func _dodged(_move: DodgeMove) -> void:
	if beat == Beat.DUEL and enemy.phase in [Stumpback.Phase.WIND, Stumpback.Phase.PAW] \
			and enemy.lock_sign() != LockOn.Sign.DODGE:
		_early = true


func _retry() -> void:
	_player.global_position = _stood
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.face_towards(centre)
	_player.camera_rig.look_along(centre - _stood)
	enemy.global_position = centre
	enemy.rotation.y = PI + Film.TURN
	enemy.reset_physics_interpolation()
	_begin_duel(true)
	coach.tell(&"briar_again")


func _duel(delta: float) -> void:
	# Going back to a lost duel, it's set up under the cover, and the Stumpback waits
	# for that to clear.
	if not _player.controls_enabled:
		_fighter.combo.cancel_charge()
		return
	var pos: Vector3 = _player.global_position
	# Keep the combatants on the open path. A backflip at its edge must
	# never reset damage or drop a held lock.
	var outward: Vector3 = Duellist.flat_direction(centre, pos)
	var radius: float = LockOn.flat_distance(centre, pos)
	if radius > ARENA:
		_player.global_position -= outward * (radius - ARENA)
	if VoyageCover.is_up() and not _fighter.is_down:
		return
	if _greet:
		_greet = false
		coach.tell(&"briar_again")
	enemy.advance(delta, _player, _fighter, _ground)
	if not _walker.is_walking and beat == Beat.DUEL and _walker.speed > 4.0:
		_walker.speed = _speed
		_actor.release_pose()
	_twin.face_towards(enemy.global_position)
	var gap: float = LockOn.flat_distance(_player.global_position, enemy.global_position)
	if gap < 1.05:
		var away: Vector3 = Duellist.flat_direction(enemy.global_position, _player.global_position)
		if away.is_zero_approx():
			away = enemy.global_basis.z
		_player.global_position += away * (1.05 - gap)
	_guide(delta)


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
		prompts[&"use_tool"] = "Cut"
	# Once, not in the corner and above the toolbar both.
	if not locked and (hud_hint().is_empty() or hud_hint_action() != &"lock_on"):
		prompts[&"lock_on"] = "Face it"
	if _learning(Stumpback.Attack.PUNCH) or _learning(Stumpback.Attack.CHARGE):
		prompts[&"interact"] = "Dodge"
	if now == LockOn.Sign.STRIKE and _cuts < CUTS_LEARNT:
		prompts[&"use_tool"] = "Cut"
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


# On a retry Clem has no run to make again: they are where they got to.
func _already_clear() -> void:
	_walker.stop()
	_actor.release_pose()
	_twin.global_position = _refuge()
	_twin.reset_physics_interpolation()
	_twin.face_towards(centre)


func _refuge() -> Vector3:
	return _way.to_global(_way.curve.get_point_position(REFUGE))


# Clem is no fighter: out of its way, to where they came in, and shouting.
func _get_clear() -> void:
	var refuge: Vector3 = _refuge()
	if LockOn.flat_distance(_twin.global_position, refuge) < 1.0:
		return
	_actor.character.shown_clip = &""
	_walker.speed = 4.2
	_walker.personal_space = 0.0
	# Round behind the lens, not through it.
	_walker.walk_via(PackedVector3Array([at(-6.5, 1.0), at(-7.6, -2.0), refuge]))
	_actor.direct(&"Jog_Fwd", &"loop")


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
	if beat == Beat.DUEL:
		_player.camera_rig.shake(amount)


func _win() -> void:
	beat = Beat.AFTER
	losses = 0
	# Clean play pays more: every blow taken costs part of the XP.
	var quality: float = 1.0 - float(mini(_blows, WORST_BLOWS)) / WORST_BLOWS
	Game.crafts.grant(Crafts.COMBAT, XP_SOURCE, quality, enemy.global_position + Vector3.UP * 1.2)
	_fighter.reset_woodland_duel(null)
	(_player.get_node(^"Dodge") as Dodge).ring = 0.0
	_stop_walk()
	_player.reset_motion()
	_player.controls_enabled = false
	_walk.hud.hide()
	coach.start_over()
	film.begin_afterwards()
	_view.stop()


func _on_beaten() -> void:
	lost = beat == Beat.DUEL and VoyageSlots.being_played
	if beat == Beat.DUEL:
		losses = losses + 1 if _losses_in == VoyageSlots.current else 1
		_losses_in = VoyageSlots.current


func _on_hurt(_halves: int) -> void:
	if beat == Beat.DUEL:
		_blows += 1


func _end_of_path() -> Vector3:
	return _way.to_global(_way.curve.get_point_position(_way.curve.point_count - 1))


func _leave_fight() -> void:
	cancel()
	Game.dialogue.set_flag(&"home_stumpback_defeated")
	_engrave()
	_to_clearing(false)
	_player.camera_rig.look_along(_end_of_path() - _player.global_position)


func _to_clearing(restoring: bool) -> void:
	beat = Beat.CLEARING
	_walker.speed = 1.65
	_walker.personal_space = 0.0
	_path.clear()
	for i: int in range(15, _way.curve.point_count):
		_path.append(_way.to_global(_way.curve.get_point_position(i)))
	if restoring:
		var nearest: int = 0
		for i: int in _path.size():
			if _player.global_position.distance_to(_path[i]) < \
					_player.global_position.distance_to(_path[nearest]):
				nearest = i
		_path = _path.slice(nearest)
		_twin.global_position = _path[0]
		_twin.reset_physics_interpolation()


func _notice_marks() -> void:
	if _walk.conversation.is_active():
		return
	beat = Beat.MARKS
	_stop_walk()
	_memory = Memory.new()
	add_child(_memory)
	_memory.finished.connect(_finish)
	_memory.begin(_walk, _twin, _stone)


func _finish() -> void:
	cancel()
	Game.dialogue.set_flag(&"home_briar_cleared")
	_to_hideout(false)


func _sync_flag() -> void:
	var gone: bool = _flag.is_found() or Game.dialogue.is_set(&"home_notice")
	_flag.taken_node.visible = not gone
	_reach.enabled = not gone and Game.dialogue.is_set(&"home_briar_cleared")
	# Not until Clem has knocked, and not on the night he wakes.
	_look.enabled = Game.dialogue.is_set(&"home_briar_cleared") \
			and not Game.dialogue.is_set(&"home_bedtime")


func _to_hideout(restoring: bool) -> void:
	_sync_flag()
	beat = Beat.HIDEOUT
	_walker.speed = 2.7
	_walker.personal_space = 0.0
	_path.clear()
	# Retrace the familiar path as far as the fork, then take the short spur.
	for i: int in range(_way.curve.point_count - 1, 5, -1):
		_path.append(_way.to_global(_way.curve.get_point_position(i)))
	_path.append(_hut.to_global(Vector3(-2.0, 0, 2.5)))
	_path.append(_landing())
	if restoring:
		var nearest: int = 0
		for i: int in _path.size():
			if _player.global_position.distance_to(_path[i]) < \
					_player.global_position.distance_to(_path[nearest]):
				nearest = i
		_path = _path.slice(nearest)
		_twin.global_position = _path[0]
		_twin.reset_physics_interpolation()
	else:
		_twin.head.say_now("Wait. Our flag!")
		_twin.head.say("Back to the fork. Follow me!")
		_player.camera_rig.look_along(_path[1] - _player.global_position)


func _landing() -> Vector3:
	return _hut.to_global(Vector3(-1.3, 0, 2.3))


func _take_flag(who: Player3D) -> bool:
	if beat != Beat.HIDEOUT or not _reach.enabled:
		return true
	if not _walk.conversation.begin(&"twin", who, null, &"take_flag"):
		return true
	_stop_walk()
	_sound(FLAG_CLOTH, -7.0)
	beat = Beat.FLAG
	_run_time = 0.0
	_steps.clear()
	_arrived = false
	_later = false
	_previous = get_viewport().get_camera_3d()
	_hud_visible = _walk.hud.visible
	_player.hide()
	_twin.hide()
	_reveal = Camera3D.new()
	add_child(_reveal)
	_reveal.global_position = _flag.to_global(Vector3(-0.26, 0.1, 1.54))
	_reveal.look_at(_flag.global_position - Vector3.UP * 0.12)
	_reveal.fov = 40.0
	_reveal.make_current()
	return true


func _rush_in(delta: float) -> void:
	if _runners.is_empty():
		_call_out(DOT_CALL, 1.22, 1.5)
		for id: String in ["Dot", "Otis"]:
			var child: Crewmate = get_node("../../Neighbours/" + id) as Crewmate
			_runners[child] = child.global_transform
			child.directed = true
			(child.get_node(^"Walker") as GroundWalker).stop()
			_steps[child] = 0
		_twin.global_position = _hut.to_global(Vector3(0.1, 0.02, 1.94))
		_twin.reset_physics_interpolation()
		_twin.show()
		_player.show()
		_twin.face_towards(_landing())
		_player.face_towards(_landing())
		_reveal.global_position = _hut.to_global(Vector3(1.85, 1.75, 3.37))
		_reveal.look_at(_hut.to_global(Vector3(-1.45, 0.87, 2.42)))
		_reveal.fov = 42.0
		_reveal.reset_physics_interpolation()
	_run_time += delta
	for child: Crewmate in _runners:
		var dot: bool = child.name == &"Dot"
		var elapsed: float = _run_time - (0.0 if dot else 0.57)
		var duration: float = 1.37 if dot else 1.23
		var animator: CrewAnimator = child.get_node(^"Animator") as CrewAnimator
		if elapsed < duration:
			_stride(child, animator, elapsed)
			if _run_time <= delta and animator.character != null:
				animator.character.settle_direct(0.08 if dot else 0.25)
		elif elapsed >= duration and animator.is_directed():
			animator.release_pose()
		# Run at a steady speed, then shorten the last step to a stop.
		var left: float = clampf(duration - elapsed, 0.0, duration)
		var braking: float = 0.28
		var distance: float = left - braking * 0.5
		if left < braking:
			distance = left * left / (2.0 * braking)
		var remaining: float = distance / (duration - braking * 0.5)
		var x: float = lerpf(-1.26 if dot else -1.62, -4.71, remaining) + minf(0.0, elapsed) * 2.8
		var z: float = _runner_lane(x, dot)
		child.global_position = _hut.to_global(Vector3(x, _deck_height(x), z))
		var forward: Vector3 = Vector3(x + 0.32, _deck_height(x), _runner_lane(x + 0.32, dot))
		var face: Vector3 = Vector3(0.5, _deck_height(x), 2.4)
		child.look_at(_hut.to_global(forward.lerp(face, 1.0 - smoothstep(0.0, 0.3, left))))
		child.rest()
		if _run_time <= delta:
			child.reset_physics_interpolation()


# One line through the gate. Only separate once clear of both posts.
func _runner_lane(x: float, dot: bool) -> float:
	if x < -4.71:
		return lerpf(1.5, 2.6, smoothstep(-6.4, -4.71, x))
	return lerpf(2.6, 2.05 if dot else 3.0, smoothstep(-2.76, -1.62, x))


func _deck_height(x: float) -> float:
	if x < -4.71:
		var path: Vector3 = _hut.to_global(Vector3(x, 0, _runner_lane(x, false)))
		var ground: float = GroundSnap.height_or_sea(_ground, path.x, path.z) - _hut.global_position.y
		return lerpf(ground, -0.575, smoothstep(-5.1, -4.71, x))
	# Top of the sloping gangplank where it meets the boards.
	return minf(0.02, -0.36 + 0.06 / cos(0.31) + (x + 3.84) * tan(0.31))


func _stride(child: Crewmate, animator: CrewAnimator, elapsed: float) -> void:
	if not animator.is_directed():
		if not animator.direct(&"Jog_Fwd", &"loop"):
			animator.direct(&"Walk", &"loop")
	var step: int = _steps[child]
	var period: float = 0.33
	if animator.character != null:
		period = animator.character.clip_length(&"Jog_Fwd") * 0.5
	if elapsed >= 0.09 + step * maxf(period, 0.28):
		var take: int = step + (0 if child.name == &"Dot" else 1)
		_sound(Step.clip(&"wood", take % Step.TAKES), -23.0)
		_steps[child] += 1


func _return_children() -> void:
	for child: Crewmate in _runners:
		(child.get_node(^"Animator") as CrewAnimator).release_pose()
		child.global_transform = _runners[child]
		child.reset_physics_interpolation()
		child.directed = false
		child.rest()
	_runners.clear()
	_exits.clear()
	_turns.clear()
	_steps.clear()


func _sound(stream: AudioStream, volume: float) -> void:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = stream
	sound.bus = Ambience.BUS
	sound.volume_db = volume
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func _blackout() -> ColorRect:
	_curtain = CanvasLayer.new()
	_curtain.layer = 100 # Keep the pause menu above both fades.
	add_child(_curtain)
	var black: ColorRect = ColorRect.new()
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.color = Color.BLACK
	black.modulate.a = 0.0
	_curtain.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return black


func _depart() -> void:
	_player.controls_enabled = false
	_walk.hud.hide()
	var black: ColorRect = _blackout()
	for runner: Crewmate in _runners:
		_exits[runner] = _hut.to_local(runner.global_position)
		_turns[runner] = runner.global_rotation.y
		(runner.get_node(^"Animator") as CrewAnimator).release_pose()
		_steps[runner] = -1
	_crossing = create_tween()
	_crossing.tween_method(_run_out, 0.0, 1.86, 1.86)
	_crossing.parallel().tween_property(black, "modulate:a", 1.0, 0.58).set_delay(1.28)
	_crossing.tween_callback(_to_quay)
	_crossing.tween_interval(0.69)
	_crossing.tween_property(black, "modulate:a", 0.0, 0.92)
	_crossing.parallel().tween_callback(_call_out).set_delay(1.2)
	_crossing.tween_callback(_wave_them_in)


# You hold the flag up all through the speech, free to look about and wave it.
func _wave_them_in() -> void:
	_address()
	if beat != Beat.ADDRESS:
		return
	_raise_flag()


func _raise_flag() -> void:
	# The view you wave from starts behind you, facing Vale, whatever the mouse did in
	# the dark on the way here.
	_player.camera_rig.look_along(Quay.FRONT - Quay.START)
	_player.camera_rig.pitch = deg_to_rad(-26.0)
	_wave = FlagWave.new()
	add_child(_wave)
	_wave.begin(_landing_scene, _player, _twin)


func _call_out(path: String = CALL, pitch: float = 1.0, volume: float = -2.0) -> void:
	if not ResourceLoader.exists(path):
		return
	_call = AudioStreamPlayer.new()
	_call.stream = load(path) as AudioStream
	_call.pitch_scale = pitch
	_call.volume_db = volume
	add_child(_call)
	_call.finished.connect(_call.queue_free)
	_call.play()


func _time_cut() -> void:
	var black: ColorRect = _blackout()
	_crossing = create_tween()
	_crossing.tween_interval(1.7)
	_crossing.tween_property(black, "modulate:a", 1.0, 1.45)
	_crossing.parallel().tween_method(_landing_scene.fade_chatter, 0.0, 45.0, 1.45)
	_crossing.tween_callback(_regroup)
	_crossing.tween_interval(0.8)
	_crossing.tween_property(black, "modulate:a", 0.0, 1.05)
	_crossing.tween_callback(_evening_chat)


func _regroup() -> void:
	if is_instance_valid(_wave):
		_wave.finish()
	_walk.conversation.stop()
	_player.controls_enabled = false
	_walk.hud.hide()
	_later = true
	_landing_scene.after_speech()
	(get_node(^"../../../EveningLight") as EveningLight).show_lamplit_quay()
	_twin.face_towards(_player.global_position)
	_player.face_towards(_twin.global_position)
	_frame_speech(&"later")


func _evening_chat() -> void:
	_curtain.queue_free()
	_curtain = null
	_walk.hud.visible = _hud_visible
	if not _walk.conversation.begin(&"vale", _player, null, &"later"):
		_pack_flag()


func _harbour_view(t: float) -> void:
	_reveal.global_position = Vector3(35.0, 6.2, -3.8).lerp(Vector3(29.5, 5.0, 0.55), t)
	_reveal.fov = lerpf(41.0, 32.0, t)
	_reveal.look_at(Vector3(27, 1.6, 8.1).lerp(Vector3(23, 2.44, 8.91), t))


## A reload can restore the flag before the bedtime objective. Replay the
## address from the promenade without awarding the flag a second time.
func resume_address() -> void:
	if beat != Beat.OFF or _walk.player == null or _walk.conversation.is_active():
		return
	_player = _walk.player
	_speed = _walker.speed
	_space = _walker.personal_space
	_previous = get_viewport().get_camera_3d()
	_hud_visible = _walk.hud.visible
	_arrived = true
	_later = false
	_reveal = Camera3D.new()
	add_child(_reveal)
	_reveal.make_current()
	_player.global_position = Quay.START
	_player.reset_motion()
	_player.face_towards(Quay.FRONT)
	_player.reset_physics_interpolation()
	_address()
	if beat == Beat.ADDRESS:
		_raise_flag()


func _address() -> void:
	beat = Beat.ADDRESS
	_player.face_towards(Quay.FRONT)
	_twin.face_towards(Quay.FRONT)
	_player.reset_physics_interpolation()
	_walk.hud.visible = _hud_visible
	if _curtain != null:
		_curtain.queue_free()
		_curtain = null
	_frame_speech(&"town")
	if not _walk.conversation.begin(&"vale", _player, null, &"town"):
		_pack_flag()


func _frame_speech(section: StringName) -> void:
	var eye: Vector3 = Vector3(26.85, 3.88, 9.03)
	var focus: Vector3 = Quay.FRONT + Vector3.UP * 1.08
	var lens: float = 33.0
	match section:
		&"brightest":
			eye = _beacon.global_position
			focus = eye - _beacon.global_basis.z
			lens = _beacon.fov * 0.74
		&"signal", &"names", &"islands":
			eye = Vector3(22.7, 3.11, 7.8)
			focus = Quay.FRONT + Vector3.UP * 1.48
			lens = 25.5
		&"muster", &"why", &"test":
			# Down at the twins' height, now that Vale is talking to them.
			eye = Vector3(23.3, 2.62, 9.75)
			focus = Quay.FRONT + Vector3.UP * 1.36
			lens = 27.0
		&"arch", &"answer", &"ours", &"call":
			eye = Vector3(18.15, 3.52, 7.1)
			focus = Vector3(23.4, 2.77, 9.14)
			lens = 38.0
	var speaker: StringName = _walk.conversation.shown_speaker()
	if _later:
		eye = Vector3(29.27, 3.02, 10.91)
		focus = Vector3(27.78, 2.68, 9.98)
		lens = 36.0
		if speaker == &"nell":
			_twin.face_towards(Quay.NELL)
			_player.face_towards(Quay.NELL)
			eye = Vector3(28.15, 3.21, 11.32)
			focus = Quay.NELL + Vector3.UP * 1.25
			lens = 32.0
	elif speaker == &"dot":
		eye = Vector3(21.36, 2.91, 8.84)
		focus = Vector3(22.83, 2.54, 9.16)
		lens = 29.0
	elif speaker == &"twin":
		eye = Vector3(25.96, 2.95, 10.55)
		focus = Quay.TWIN + Vector3.UP * 1.10
		lens = 30.0
	elif section == &"muster" and speaker == &"":
		eye = Vector3(26.12, 2.2, 10.98)
		focus = Quay.TWIN + Vector3(0.0, -0.06, 0.03)
		lens = 41.0
	elif section == &"crossing_on":
		eye = Vector3(22.85, 3.15, 7.9)
		focus = Quay.FRONT + Vector3.UP * 1.44
		lens = 29.0
	# With the flag up the view is yours, but for the look at the beacon.
	if is_instance_valid(_wave):
		if section == &"brightest":
			_reveal.make_current()
		else:
			_wave.take_view()
	if not _reveal.global_position.is_equal_approx(eye):
		_reveal.global_position = eye
		_reveal.look_at(focus)
		_reveal.fov = lens
		_reveal.reset_physics_interpolation()


func _run_out(seconds: float) -> void:
	for runner: Crewmate in _exits:
		var elapsed: float = seconds - (0.35 if runner.name == &"Dot" else 0.0)
		if elapsed < 0.0:
			continue
		var animator: CrewAnimator = runner.get_node(^"Animator") as CrewAnimator
		var yaw: float = _hut.global_rotation.y + PI * 0.5
		runner.global_rotation.y = lerp_angle(_turns[runner], yaw, smoothstep(0.0, 0.37, elapsed))
		if elapsed < 0.32:
			if not animator.is_directed():
				animator.direct(&"Walk", &"loop")
			continue
		if _steps[runner] < 0:
			_steps[runner] = 0
			animator.release_pose()
		var run: float = elapsed - 0.32
		_stride(runner, animator, run)
		var spot: Vector3 = _exits[runner]
		spot.x -= 2.85 * run * smoothstep(0.0, 0.2, run)
		spot.z = _runner_lane(spot.x, runner.name == &"Dot")
		var ahead: float = _runner_lane(spot.x - 0.2, runner.name == &"Dot")
		runner.global_rotation.y = yaw - atan2(spot.z - ahead, 0.2)
		spot.y = _deck_height(spot.x)
		runner.global_position = _hut.to_global(spot)


func _to_quay() -> void:
	if _arrived:
		return
	_arrived = true
	_return_children()
	_player.global_position = Quay.START
	_player.reset_motion()
	_player.face_towards(Quay.FRONT)
	_player.reset_physics_interpolation()
	_twin.global_position = Quay.TWIN
	_twin.face_towards(Quay.FRONT)
	_twin.reset_physics_interpolation()
	_player.show()
	_twin.show()
	_player.camera_rig.look_along(Quay.FRONT - Quay.START)
	_flag.complete(_player)
	var light: EveningLight = get_node(^"../../../EveningLight") as EveningLight
	light.snap_to(EveningLight.LAST_LIGHT)
	_harbour_view(0.0)
	_reveal.reset_physics_interpolation()
	_sound(preload("res://assets/audio/sea/gull_2.wav"), -17.0)
	_sound(preload("res://assets/audio/water/paddles.ogg"), -24.0)
	if Ambience.has_sound(Film.CREAK):
		_sound(load(Film.CREAK) as AudioStream, -16.0)


func _pack_flag() -> void:
	_to_quay()
	if not _later:
		(get_node(^"../../../EveningLight") as EveningLight).show_lamplit_quay()
	Game.dialogue.set_flag(&"home_quay_heard")
	Game.dialogue.set_flag(&"home_bedtime")
	# Vale gives the news in person. There is no letter to collect from Nell.
	if Game.quests.is_active(&"home_sail"):
		Game.dialogue.set_flag(Quest.stage_flag(&"home_sail", &"notice"))
	cancel()
	if not _later:
		_come_up_from_black()
	# Give Clem a short head start. Wait for the player before the aside.
	beat = Beat.HOME
	_walker.speed = 2.6
	_walker.personal_space = 0.45
	_walker.walk_via(PackedVector3Array([
			Vector3(29.25, 1.62, 10.32), Vector3(30.85, 1.62, 10.86)]))


# The sun has set while they listened: come up on the evening, don't snap to it.
func _come_up_from_black() -> void:
	var black: ColorRect = _blackout()
	var over: CanvasLayer = _curtain
	_curtain = null
	black.modulate.a = 1.0
	# The new objective waits for the evening it belongs to.
	var shown: bool = _walk.hud.visible
	_walk.hud.hide()
	var lift: Tween = over.create_tween()
	lift.tween_interval(0.5)
	lift.tween_callback(func() -> void: _walk.hud.visible = shown)
	lift.tween_property(black, "modulate:a", 0.0, 1.3)
	lift.tween_callback(over.queue_free)


func _walk_home() -> void:
	if not Game.dialogue.is_set(&"home_bedtime") \
			or _player.global_position.distance_to(Quay.START) > 12.0:
		cancel()
		return
	if not _player.controls_enabled or _walk.conversation.is_active() or _walker.is_walking:
		return
	if _player.global_position.x < Quay.START.x + 0.75 or not _twin.head.is_seen():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not camera.is_position_in_frustum(_twin.head.global_position):
		return
	beat = Beat.ASIDE
	_twin.head.say_now("Ours has always been the brightest.")
	_walker.walk_via(PackedVector3Array([
			Vector3(32.4, 1.62, 12.8), Vector3(33.7, 1.62, 15.45)]))


func cancel() -> void:
	if beat == Beat.OFF:
		return
	_view.stop()
	coach.start_over()
	if is_instance_valid(_call):
		_call.stop()
		_call.queue_free()
	if beat == Beat.ASIDE:
		_twin.head.hush()
	if beat in [Beat.FLAG, Beat.ADDRESS]:
		if beat == Beat.ADDRESS and _walk.conversation.talking == &"vale":
			_walk.conversation.drop()
		_player.controls_enabled = true
		_return_children()
		if is_instance_valid(_wave):
			_wave.finish()
		if _curtain != null:
			_crossing.kill()
			_curtain.queue_free()
			_curtain = null
	var talk: Conversation = _walk.conversation
	if is_instance_valid(_memory):
		_memory.stop()
		_memory = null
	if beat in [Beat.FLAG, Beat.ADDRESS]:
		if talk.talking == &"twin" and talk.section() in [&"take_flag", &"runners"]:
			talk.drop()
		_player.show()
		_twin.show()
		_reveal.queue_free()
		_previous.make_current()
		_walk.hud.visible = _hud_visible
	_stop_walk()
	for chatter: Node in _hushed:
		if is_instance_valid(chatter):
			chatter.set_process(true)
	_hushed.clear()
	if is_instance_valid(_player):
		(_player.get_node(^"Dodge") as Dodge).ring = 0.0
	if is_instance_valid(film):
		film.clear()
		film.queue_free()
		film = null
		_fighter.reset_woodland_duel(null)
		_player.reset_motion()
		_player.controls_enabled = true
		_walk.hud.visible = _hud_visible
		if is_instance_valid(_previous):
			_previous.make_current()
		_twin.directed = false
	if is_instance_valid(enemy):
		if enemy.is_in_group(LockOn.GROUP):
			enemy.remove_from_group(LockOn.GROUP)
		enemy.queue_free()
		enemy = null
	beat = Beat.OFF
