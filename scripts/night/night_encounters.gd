extends Node3D
## The trees below the shrine, then the knocking at Nell's: go near and it looks at
## you, and comes for you ([NightStalk]), and you are somewhere else ([NightCrossing]).
## The controller owns story checkpoints. Defeat retries only the current foe.

signal cleared
## The mask has fallen, though you are still a long way from home: worth keeping at once.
signal beaten
## Back on Nell's step after the last of it, while the fog still hides everything.
signal landed

enum Phase { OFF, BRIAR, LISTEN, TURN, AWAY, AFTER }

const Hollow = preload("res://hollow/hollow.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const FOE: PackedScene = preload("res://hollow/foe.tscn")
## Where the way home leaves the clearing (#902): it comes up across it, and shuts you in the
## ground you learnt to fight it on.
const BRIAR: Vector3 = Vector3(-25.2, 24.0, 90.6)
## The middle of that ground, and how far from there it may be fought.
const CLEARING: Vector3 = Vector3(-20.5, 24.0, 94.5)
const BRIAR_RING: float = 9.0
## Where Clem gets out of its way to: past the ring, beside the stone.
const BEHIND_THE_STONE: Vector3 = Vector3(-12.0, 24.05, 99.4)
const DOOR: Vector3 = Vector3(-24.98, 14.35, 32.56)
## How near a waiting Hollow is before Clem should hang back.
const UNEASY: float = 11.0
## The same for the briarthorn, which lies between the shrine and the way home: you must still be
## able to save where the night leaves you, by the stone.
const BRIAR_UNEASY: float = 8.0
const KNOCKS: Array[float] = [0.25, 0.68, 1.11]
## Near enough for it to know, once it has knocked again; and near enough not to wait for that.
const HEARD: float = 9.0
const HEARD_NOW: float = 7.0
## How many blows in all make the last fight a poor one.
const POOR: float = 6.0

var phase: Phase = Phase.OFF
var briar: Stumpback
var hollow: Hollow
var crossing: NightCrossing = NightCrossing.new()
var stalk: NightStalk = NightStalk.new()
## The lantern, at your shoulder.
var coach: FightCoach = FightCoach.new()

var _ground: Terrain3D
var _player: Player3D
var _fighter: Duellist
var _lock: LockOn
var _here: Vector3
var _spawn: Vector3
var _blows: int
var _time: float
var _tap: AudioStreamPlayer3D
var _warned: bool = false
var _voice: Voice
var _view: DuelView = DuelView.new()
var _down: bool = false


func setup(world: Node3D, player: Player3D) -> void:
	_ground = GroundSnap.terrain_in(world.get_tree())
	_player = player
	_fighter = player.get_node(^"Duellist") as Duellist
	_lock = player.get_node(^"LockOn") as LockOn
	if not _fighter.hurt.is_connected(_hurt):
		_fighter.hurt.connect(_hurt)
	if not is_instance_valid(_voice):
		_voice = Voice.new()
		add_child(_voice)
		add_child(_view)
		add_child(coach)
		add_child(crossing)
		add_child(stalk)
		stalk.took.connect(_cross)
		stalk.set_off.connect(crossing.clear_the_view)
		crossing.won.connect(_won)
		crossing.landed.connect(_landed)
		crossing.returned.connect(_returned)
	crossing.setup(world, player)
	stalk.setup(player, _ground, world.get_node_or_null(^"IslandStorm") as IslandStorm)


func start_briar() -> void:
	reset()
	_spawn = BRIAR
	_spawn.y = GroundSnap.height_or_sea(_ground, BRIAR.x, BRIAR.z)
	_here = _inside_the_ring(_player.global_position)
	briar = Stumpback.new()
	briar.meaner = true
	briar.home = CLEARING
	briar.ring = BRIAR_RING - 0.3
	add_child(briar)
	briar.impact.connect(func() -> void: _player.camera_rig.shake(0.06))
	briar.rammed.connect(func(_at: Vector3) -> void: _player.camera_rig.shake(0.17))
	briar.retry_requested.connect(_begin_briar)
	briar.felled.connect(_won)
	briar.phase_changed.connect(_call_out)
	_begin_briar()


func start_hollow() -> void:
	reset()
	_spawn = DOOR
	phase = Phase.LISTEN
	_time = 0.0
	hollow = FOE.instantiate() as Hollow
	add_child(hollow)
	hollow.set_physics_process(false)
	hollow.remove_from_group(LockOn.GROUP)
	hollow.global_position = _spawn
	hollow.rotation.y = deg_to_rad(-145.0)
	hollow.hand_raised = 1.0
	# Both hands to the door: behind its back they would hide the mask as it comes round.
	hollow.thrown_hands[0] = Vector3(0.0, -0.4, -1.05)
	hollow.reset_physics_interpolation()
	_tap = hollow.get_node(^"Tap") as AudioStreamPlayer3D
	_tap.unit_size = 13.0
	_tap.max_distance = 35.0
	crossing.prepare(DOOR)


func reset() -> void:
	if phase == Phase.TURN:
		stalk.stop()
		crossing.give_up()
	_view.stop()
	coach.start_over()
	if phase != Phase.OFF:
		_fighter.reset_woodland_duel(null)
		_voice.hush()
	# Variant: a typed list of freed nodes kills a release build (#1063).
	for thing: Variant in [briar, hollow]:
		if is_instance_valid(thing):
			var foe: Node3D = thing
			if foe.is_in_group(LockOn.GROUP):
				foe.remove_from_group(LockOn.GROUP)
			foe.queue_free()
	briar = null
	hollow = null
	phase = Phase.OFF


## Whether there's a fight on, or one close enough to walk into. One that is
## only waiting further down the hill doesn't count.
func is_near() -> bool:
	if phase == Phase.LISTEN:
		return _player.global_position.distance_to(_spawn) < UNEASY
	return phase != Phase.OFF


# An older save can leave you outside the clearing, where the ground is lower: come in onto it.
func _inside_the_ring(pos: Vector3) -> Vector3:
	if LockOn.flat_distance(CLEARING, pos) <= BRIAR_RING + 1.0:
		return pos
	var at: Vector3 = CLEARING + Duellist.flat_direction(CLEARING, pos) * (BRIAR_RING - 0.5)
	at.y = GroundSnap.height_or_sea(_ground, at.x, at.z) + 0.1
	return at


## Whether [param pos] is where the briarthorn comes up: close to it, or on the way out of its
## clearing towards home by any other gap in the trees.
static func wakes_the_briar(pos: Vector3) -> bool:
	if pos.distance_to(BRIAR) < 5.0:
		return true
	var out: Vector3 = Vector3(pos.x - CLEARING.x, 0, pos.z - CLEARING.z)
	return out.length() > BRIAR_RING - 0.5 \
			and out.dot(Vector3(BRIAR.x - CLEARING.x, 0, BRIAR.z - CLEARING.z)) > 0.0


func _begin_briar() -> void:
	phase = Phase.BRIAR
	_blows = 0
	_down = false
	briar.global_position = _spawn
	briar.rotation.y = atan2(_here.x - _spawn.x, _here.z - _spawn.z)
	briar.reset_physics_interpolation()
	briar.begin()
	briar.rig.sound(&"roots")
	_fighter.reset_woodland_duel(briar)
	_view.start(_player, briar, CLEARING, BRIAR_RING + 2.4)
	_face_enemy()
	coach.start_over()


# Only what's new since the first one: you know the rest.
func _call_out(doing: Stumpback.Phase) -> void:
	match doing:
		Stumpback.Phase.WATCH, Stumpback.Phase.HUNT:
			if not coach.is_busy():
				coach.tell(&"night_briar")
		Stumpback.Phase.WIND:
			if briar.is_feinting():
				coach.tell(&"night_feint")
		Stumpback.Phase.PLUNGE:
			coach.tell(&"night_roots")
		Stumpback.Phase.PAW:
			coach.tell(&"night_paw")
		Stumpback.Phase.STUNNED:
			coach.tell(&"night_stunned")


func _face_enemy() -> void:
	_player.global_position = _here
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.face_towards(_spawn)
	_player.camera_rig.look_along(_spawn - _here)
	_lock.resume()


func _physics_process(delta: float) -> void:
	if phase == Phase.OFF:
		return
	var pos: Vector3 = _player.global_position
	var distance: float = pos.distance_to(_spawn)
	match phase:
		Phase.BRIAR:
			if not _player.controls_enabled:
				_fighter.combo.cancel_charge()
				return
			var radius: float = LockOn.flat_distance(CLEARING, pos)
			if radius > BRIAR_RING:
				_player.global_position -= Duellist.flat_direction(CLEARING, pos) \
						* (radius - BRIAR_RING)
			# Going back to a lost fight, it waits for the picture to clear.
			if VoyageCover.is_up() and not _fighter.is_down:
				return
			briar.advance(delta, _player, _fighter, _ground)
			# It isn't pretending any more.
			if briar.is_feinting() and briar.lock_sign() == LockOn.Sign.DODGE:
				coach.drop([&"night_feint"])
			var gap: float = LockOn.flat_distance(pos, briar.global_position)
			if gap < 1.05:
				var away: Vector3 = Duellist.flat_direction(briar.global_position, pos)
				if away.is_zero_approx():
					away = briar.global_basis.z
				_player.global_position += away * (1.05 - gap)
		Phase.LISTEN:
			_knock(delta)
			# Not through a wall: it has to be there to be seen.
			var in_sight: bool = distance < 16.0 and stalk.can_see(hollow, pos)
			stalk.show_through(hollow, NightStalk.GLIMPSE if in_sight else 0.0, delta)
			if not _warned and in_sight and distance < UNEASY and _fighter.has_pan() \
					and _player.controls_enabled:
				_warned = true
				_voice.cue(&"closer", 1.95)
			if in_sight and _player.controls_enabled and (distance < HEARD_NOW \
					or (distance < HEARD and _time > KNOCKS[1] and _time < KNOCKS[2])):
				_hear()
		Phase.AFTER:
			_time += delta
			if is_instance_valid(briar):
				_go_down()
			if _time > 2.6:
				reset()
				cleared.emit()


func _knock(delta: float) -> void:
	hollow.knock = 0.0
	for stamp: float in KNOCKS:
		if _time < stamp and _time + delta >= stamp:
			_tap.play()
		hollow.knock += 1.0 - smoothstep(0.0, 0.15, absf(_time - stamp))
	_time = fmod(_time + delta, 4.9)


# It stops in the middle of a knock, and so does everything else.
func _hear() -> void:
	phase = Phase.TURN
	hollow.knock = 0.0
	_voice.hush()
	crossing.hush()
	stalk.begin(hollow)


func _cross() -> void:
	_blows = 0
	phase = Phase.AWAY
	crossing.clear_the_view()
	await crossing.go()
	if not is_instance_valid(crossing.reckoning):
		return
	# Being beaten costs the try and nothing else: only the blows of the run that won count.
	var before: Array[int] = [_blows]
	crossing.reckoning.stage_reached.connect(func(_stage: Reckoning.Act) -> void:
		before[0] = _blows)
	crossing.reckoning.fell.connect(func() -> void: _blows = before[0])


func _hurt(_halves: int) -> void:
	if phase in [Phase.BRIAR, Phase.AWAY]:
		_blows += 1


# Behind the fog: whatever was at Nell's door has gone, and so has the storm that hid it.
func _landed() -> void:
	reset()
	landed.emit()


func _returned() -> void:
	cleared.emit()


# Over it goes, and back into the ground it came out of.
func _go_down() -> void:
	var sinking: float = smoothstep(1.5, 2.5, _time)
	briar.rig.act(&"fall", _time, 0.0, 0.0, 1.0 - smoothstep(0.3, 1.1, _time))
	briar.rig.position.y = -sinking * 1.3
	if not _down and _time >= 1.12:
		_down = true
		briar.rig.dust.thump(briar.global_position - briar.global_basis.z * 0.5, 1.0)
		briar.rig.sound(&"land", -3.0)
		briar.rig.sound(&"mist")
		_player.camera_rig.shake(0.1)


func _won() -> void:
	if phase == Phase.AWAY:
		# Paid first: the win is saved as it is told, and the save has to hold the pay.
		Game.crafts.grant(Crafts.COMBAT, &"hollow_door", 1.0 - minf(1.0, _blows / POOR),
				crossing.foe.global_position + Vector3.UP)
		beaten.emit()
		return
	phase = Phase.AFTER
	_time = 0.0
	_view.stop()
	coach.start_over()
	var quality: float = 1.0 - minf(1.0, _blows / 3.0)
	Game.crafts.grant(Crafts.COMBAT, &"night_briar", quality, briar.global_position + Vector3.UP)
	_fighter.reset_woodland_duel(null)
