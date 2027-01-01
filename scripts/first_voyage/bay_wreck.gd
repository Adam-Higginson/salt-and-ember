extends "res://scripts/first_voyage/bay_joinery.gd"
## Open on the seaward side. Slip behind, tempt the guard away, or let a slam open the bow.
const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const Salvage = preload("res://scripts/first_voyage/bay_salvage.gd")
const Guard = preload("res://scripts/first_voyage/bay_guard.gd")
const CRAB: PackedScene = preload("res://scenes/prototype/creatures/crab.tscn")
const BAIT: Item = preload("res://data/items/bait_pinch.tres")
const Art = preload("res://scripts/first_voyage/bay_carving.gd")
const SKIP: Array[AudioStream] = [
	preload("res://assets/audio/reef/splash_1.wav"),
	preload("res://assets/audio/reef/splash_2.wav"),
	preload("res://assets/audio/reef/splash_3.wav")]
const CRACK: Array[AudioStream] = [
	preload("res://assets/audio/reef/wood_step_1.wav"),
	preload("res://assets/audio/reef/wood_step_2.wav"),
	preload("res://assets/audio/reef/wood_step_3.wav")]
const CRATE := "res://assets/third_party/meshy/crate/model/model.glb"
var guard: Guard
var bow := Joinery.new()
var defeated: bool = false
var fed: bool = false
var salvaged: bool = false
var timber: Salvage
var _sand: Array[CPUParticles3D] = []
var _next_foot: int = 0
var _step: float = 0.0
var _sample: Node3D
var _wash: Tween
var _demonstrated: bool = false
var _watching := 0.0
var saw_bite := false
var _strand: Vector3
var broken: bool = false
var bait: Vector3
var stones: Vector3
var _hero: Player3D
var _thrower: Thrower
var _sneak: Sneaker
var _from: StringName
var _lob: MeshInstance3D
var _flying: bool = false
var _splashes: SeaSplashes
var _collapse: Tween
var _skip: Tween
var _winding: float = 0.0
var _body_model: CharacterModel
var _boards: Array[MeshInstance3D] = []
var _fixed: Array[Transform3D] = []


func setup(world: Node3D, hero: Player3D) -> void:
	_hero = hero
	_body_model = hero.get_node(^"Model/Character") as CharacterModel
	_splashes = world.get_node(^"SeaSpray/Splashes") as SeaSplashes
	_thrower = world.get_node(^"Thrower") as Thrower
	_from = _thrower.from_flag
	_sneak = world.get_node(^"Sneaker") as Sneaker
	_sneak.can_sneak = true
	global_transform = Transform3D(Basis(Vector3.UP, BayFrame.FACING), BayFrame.point(-3, -1, 0.2))
	var ribs := Joinery.new()
	add_child(ribs)
	ribs.position = Vector3(0.46, 0.03, 0.12)
	ribs.rotation.y = PI - 0.34
	Art.place(ribs, Art.WRECK)
	ribs.solid(Vector3(0, 0.42, -1.07), Vector3(3.7, 1.24, 0.28))
	for sign_x: float in [-1.0, 1.0]:
		ribs.solid(Vector3(sign_x * 1.92, 0.5, 0), Vector3(0.19, 1.24, 1.61))
		ribs.solid(Vector3(sign_x * 1.52, 0.45, 0.97), Vector3(0.91, 1.16, 0.19))
	ribs.solid(Vector3(0, -0.098, 0), Vector3(3.72, 0.18, 1.68))
	ribs.add_child(bow)
	bow.position = Vector3(-0.66, 0, 1.12)
	for i: int in 2:
		var board: MeshInstance3D = bow.box(Vector3(0, 0.23 + i * 0.18, 0),
				Vector3(1.66, 0.135, 0.085), faded if i == 0 else oak)
		board.rotation.z = -0.12 if i == 0 else 0.19
		var scar := ShaderMaterial.new()
		scar.shader = preload("res://shaders/wreck_planks.gdshader")
		scar.set_shader_parameter(&"timber", Art.GRAIN)
		scar.set_shader_parameter(&"tier", float(i))
		board.material_override = scar
		_boards.append(board)
		_fixed.append(board.transform)
		for x: float in [-0.73, 0.73]:
			var at: Vector3 = board.transform * Vector3(x, 0, 0.04)
			var pin := bow.rod(at, at + Vector3.BACK * 0.016, 0.019, brass)
			pin.reparent(board)
	bow.solid(Vector3(0, 0.28, 0), Vector3(1.55, 0.68, 0.17))
	bait = BayFrame.point(-4.9, 11.8, 0.23)
	stones = BayFrame.point(-2.4, 10.15, 0)
	var terrain: Terrain3D = world.get_node(^"Island/Terrain") as Terrain3D
	stones.y = GroundSnap.height_at(terrain, stones.x, stones.z)
	art(CRATE, to_local(bait) - Vector3.UP * 0.1, Vector3(0.86, 0.62, 0.64), -0.3)
	art("res://assets/placeholder/home_props/pebbles_clump.glb", to_local(stones),
			Vector3(0.74, 0.21, 0.48), 0.45, Color("96806b"))
	_lob = piece(Vector3.ZERO, SphereMesh.new(), STONE)
	_lob.scale = Vector3(0.16, 0.1, 0.14)
	_lob.hide()
	_spawn()


## The campaign still has a breakable bow and a crate of free scraps.
## Here the plank can only be recovered while Rockclaw is looking away.
func enable_salvage() -> void:
	if timber != null:
		return
	timber = Salvage.new()
	bow.add_child(timber)
	timber.build(_hero)
	timber.freed.connect(_freed)
	for i: int in 4:
		var grains := _hero._contact._emitter()
		add_child(grains)
		_sand.append(grains)
	# Extend ThrownFood's sheltered-water behaviour to the wreck. A herring
	# tossed just past the wet sand floats here instead of sinking out of sight.
	var shallows := FishingCove.new()
	shallows.terrain = get_parent().get_node(^"Island/Terrain") as Terrain3D
	# Wash up on the clear stretch between the boulders and the bow.
	_strand = BayFrame.point(-2.75, 2.05, 0)
	_strand.y = maxf(0.0, GroundSnap.height_at(shallows.terrain, _strand.x, _strand.z)) + .09
	shallows.position = to_local(BayFrame.point(-3, 3.25, 0))
	shallows.rotation.y = PI * 0.5
	shallows.half_width = 5.6
	shallows.reach = 4.6
	shallows.level = 0.0
	add_child(shallows)
	guard.guard_timber()
	restore_timber(false)


func restore_timber(taken: bool) -> void:
	salvaged = taken
	timber.cancel()
	timber.visible = not taken
	_open(taken)
	for board: MeshInstance3D in _boards:
		board.hide()


func _freed() -> void:
	restore_timber(true)
	_foley(CRACK[1], bow.global_position, 0, 0.82)


func _near_plank() -> bool:
	return timber != null and not salvaged and timber.nearby()


func _can_skip() -> bool:
	if timber != null and (salvaged or not _hero.toolbar.has_tool(NetFishing.TOOL.id)):
		return false
	return _hero.global_position.distance_to(stones) < 1.6 and not _flying


func _pull() -> String:
	if not guard.can_salvage():
		if guard.eating_sample():
			return "Gone in one bite. That barely slowed it down."
		if guard.is_eating():
			return "Still too close. I need it farther from the plank."
		return "It won’t leave those boards alone."
	timber.start(guard)
	_foley(CRACK[0], bow.global_position, -5, 0.72)
	return ""


func _scatter_sand(delta: float) -> void:
	var motion := guard.get_real_velocity().slide(Vector3.UP)
	if not guard.is_on_floor() or motion.length_squared() < 7.0 or not guard.visible:
		return
	_step -= delta
	if _step > 0:
		return
	_step = 0.13
	var lateral := motion.normalized().cross(Vector3.UP)
	var at := guard.global_position + lateral * (-0.32 if _next_foot % 2 == 0 else 0.32)
	if at.y < 0.07:
		_splashes.splash(at, SeaSplashes.Shape.SHEET, Vector2(-motion.x, -motion.z).normalized(),
				0.3, 0.37)
	else:
		_hero._contact._scatter(_sand[_next_foot], &"sand", at, motion, 1.0, false, false)
	_next_foot = (_next_foot + 1) % _sand.size()


func _show_fish(delta: float) -> void:
	if _demonstrated or salvaged or fed or defeated or not _hero.controls_enabled:
		return
	var gap := _hero.global_position.distance_to(guard.global_position)
	var lens := get_viewport().get_camera_3d()
	if gap > 9.0 or _has_bait() or guard.is_distracted() or guard.investigate > 0 \
			or lens == null or not lens.is_position_in_frustum(guard.global_position + Vector3.UP * .5) \
			or not lens.is_position_in_frustum(_strand):
		_watching = 0.0
		return
	# A runner sees the crab charge first. A cautious observer can learn
	# the trick from outside its reach without having to take a hit.
	if not guard.challenged and (gap > 8.2 or _hero.is_walking):
		_watching = 0.0
		return
	_watching += delta
	if _watching < (.65 if guard.challenged else 3.0):
		return
	_watching = 0.0
	_demonstrated = true
	if _wash != null:
		_wash.kill()
	var item := ItemInstance.new(NetFishing.HERRING)
	_sample = Smell.show_food(item)
	_sample.scale *= 1.38
	add_child(_sample)
	var start := BayFrame.point(.45, 3.6, .08)
	_sample.global_position = start
	_splashes.splash(start, SeaSplashes.Shape.CROWN, -BayFrame.RIGHT, .8, 1.15)
	_foley(SKIP[0], start, -5, 1.08)
	_wash = create_tween()
	_wash.tween_method(func(t: float) -> void:
		_sample.global_position = start.lerp(_strand, t) + Vector3.UP * (4.0 * t * (1.0 - t)) * 1.17
		_sample.rotation.z = .82 * cos(t * PI)
	, 0.0, 1.0, .96)
	_wash.tween_callback(func() -> void:
		_splash(_strand, 1)
		guard.washed = Smell.on(_sample, item)
		guard.washed.shows = false
		guard.washed.taken.connect(_sample.queue_free)
		guard.washed.taken.connect(func() -> void:
			_demonstrated = saw_bite))
	# Two weakening flops. The normal eating animation takes over on contact.
	_wash.tween_method(func(t: float) -> void:
		if not is_instance_valid(_sample) or guard.eating_sample():
			return
		var hop := absf(sin(t * TAU)) * (1.0 - t)
		_sample.global_position = _strand + Vector3.UP * .36 * hop
		_sample.rotation.z = sin(t * TAU) * 1.15 * (1.0 - t)
	, 0.0, 1.0, .9)
	_wash.tween_interval(6.1)
	_wash.tween_callback(func() -> void:
		if is_instance_valid(_sample) and not guard.eating_sample():
			_sample.queue_free()
			_demonstrated = false)


func _spawn() -> void:
	var base: Node3D = CRAB.instantiate() as Node3D
	base.set_script(Guard)
	base.get_node(^"Sounds").set_script(Guard.RockclawSounds)
	guard = base as Guard
	guard.sneaker = _sneak
	# The crab aims in world space. Its patrol yaw must share that frame.
	guard.top_level = true
	guard.position = BayFrame.point(-4.68, 3.25, 0.48)
	guard.rotation.y = BayFrame.FACING
	guard.boards = bow.global_position
	guard.health_override = 40
	guard.windup_seconds = 1.6
	guard.commit_seconds = 0.43
	guard.opening_seconds = 2.6
	guard.flip_seconds = 4.0
	guard.chase_speed = 2.1
	guard.leash = 6.8
	guard.sight = 6.1
	guard.notice_seconds = 1.5
	guard.splintered.connect(_break)
	guard.fish_taken.connect(func() -> void: fed = true)
	guard.died.connect(func() -> void: defeated = true)
	add_child(guard)
	if timber != null:
		guard.guard_timber()
	(guard._dial.mesh as QuadMesh).size = Vector2.ONE * 0.55


func _process(delta: float) -> void:
	if timber != null:
		if guard.eating_sample() and not saw_bite:
			var view := get_viewport().get_camera_3d()
			saw_bite = view != null and view.is_position_in_frustum(guard.global_position + Vector3.UP * .5)
		_show_fish(delta)
		_scatter_sand(delta)
	if _winding > 0.0:
		_winding = maxf(0.0, _winding - delta)
		if _winding == 0.0:
			_release()
	var hand: ItemInstance = _hero.toolbar.top()
	var bait_in_hand: bool = hand != null and hand.item in [BAIT, NetFishing.HERRING]
	_thrower.from_flag = &"" if bait_in_hand else _from


func _break() -> void:
	if broken:
		return
	_open(true)
	# Drop collision on impact. Each loose board pivots away from the opening.
	bow.show()
	_collapse = create_tween().set_parallel()
	for i: int in _boards.size():
		var side: float = -1.0 if i == 0 else 1.0
		var board: MeshInstance3D = _boards[i]
		var to: Vector3 = board.position + Vector3(side * 0.77, 0.17, -0.38)
		_collapse.tween_property(board, "position", to, 0.17) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_collapse.tween_property(board, "rotation", Vector3(0.7, side * 1.38, 0.06), 0.38)
		_collapse.tween_property(board, "position:y", 0.02, 0.26).set_delay(0.17) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_collapse.chain().tween_callback(bow.hide)
	_foley(preload("res://assets/audio/ui/wood.wav"), bow.global_position, 0, 0.54)
	await get_tree().create_timer(0.08, false).timeout
	_foley(CRACK[randi() % CRACK.size()], bow.global_position, -6, randf_range(0.82, 0.92))


func _foley(clip: AudioStream, at: Vector3, db: float, pitch: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	add_child(sound)
	sound.global_position = at
	sound.stream = clip
	sound.volume_db = db
	sound.pitch_scale = pitch
	sound.finished.connect(sound.queue_free)
	sound.play()


func _open(value: bool) -> void:
	if _collapse != null:
		_collapse.kill()
	for i: int in _boards.size():
		_boards[i].transform = _fixed[i]
	broken = value
	bow.visible = not value
	bow._body.set_deferred("collision_layer", 0 if broken else IslandPiece.SOLID_LAYER)


func restore(open: bool, dead: bool, morning: bool) -> void:
	if timber != null:
		timber.cancel()
		_demonstrated = false
		_watching = 0.0
		saw_bite = false
		if _wash != null:
			_wash.kill()
		if is_instance_valid(_sample):
			_sample.queue_free()
	if _skip != null:
		_skip.kill()
	_flying = false
	_winding = 0.0
	_detach()
	_lob.hide()
	_open(open)
	remove_child(guard)
	guard.queue_free()
	_spawn()
	guard.armed_day = morning
	defeated = dead
	if dead:
		guard.process_mode = Node.PROCESS_MODE_DISABLED
		guard.hide()
		guard.remove_from_group(Crab.GROUP)
		guard.collision_layer = 0
		guard._shape.set_deferred("disabled", true)


func _has_bait() -> bool:
	return _hero.toolbar.has_item(BAIT.id) or _hero.toolbar.has_item(NetFishing.HERRING.id)


func action() -> String:
	if _near_plank():
		return "Pull the sound plank free"
	if not guard.visible or guard.is_dead():
		return ""
	if timber == null and _hero.global_position.distance_to(bait) < 1.65 and not _has_bait():
		return "Take fish scraps"
	if _can_skip():
		return "Skim a stone past the crab"
	return ""


func use() -> String:
	if _near_plank():
		return _pull()
	if timber == null and _hero.global_position.distance_to(bait) < 1.65 and not _has_bait():
		if _hero.toolbar.add(ItemInstance.new(BAIT)):
			return "%s  Aim the scraps. Release to throw." % InputGlyphs.name_of(&"use_tool")
		return "Your hands are full."
	if not _can_skip():
		return ""
	_flying = true
	_lob.show()
	_hero.turn_towards(BayFrame.point(0.35, 5.32, 0.04), 0.27)
	_body_model.act(&"Reach_Use", 0.0, 0.0, 0.96, CharacterModel.Pose.IDLE, 0.23)
	# Follow the rendered hand through the wind-up. Sampling last frame's
	# skeleton from _process leaves a gap when the arm accelerates.
	if _body_model.right_hand != null:
		_lob.reparent(_body_model.right_hand)
		_lob.position = _body_model.palm_contact(false)
	else:
		_lob.global_position = _hero.global_position + Vector3.UP
	_winding = 0.34
	return ""


func _detach() -> void:
	if _lob.get_parent() != self:
		_lob.reparent(self)
		_lob.rotation = Vector3.ZERO
		_lob.scale = Vector3(0.16, 0.1, 0.14)


func _release() -> void:
	_detach()
	_foley(preload("res://assets/audio/ui/linen.wav"), _lob.global_position, -3, 1.0)
	# First contact must be beyond the sand, even at low tide. The last
	# ring stays in wading depth inside the guard's patrol.
	var skips: Array[Vector3] = BayFrame.line([Vector3(0.35, 5.32, 0.04),
			Vector3(1.03, 4.91, 0.04), Vector3(1.48, 4.64, 0.04)])
	_skip = create_tween()
	var previous: Vector3 = _lob.global_position
	for i: int in skips.size():
		var hit: Vector3 = skips[i]
		var rise: float = [1.26, 0.22, 0.12][i]
		var apex: Vector3 = (previous + hit) * 0.5 + Vector3.UP * rise
		previous = hit
		var half: float = [0.34, 0.12, 0.09][i]
		_skip.tween_property(_lob, "global_position", apex, half) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_skip.tween_property(_lob, "global_position", hit, half) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_skip.tween_callback(_splash.bind(hit, i))
	_skip.tween_callback(_land.bind(skips[-1]))


func _splash(at: Vector3, hop: int) -> void:
	_splashes.splash(at, SeaSplashes.Shape.CROWN, BayFrame.RIGHT, 0.35, 0.58 - hop * 0.1)
	if hop < 2:
		_foley(SKIP[hop], at, -12, 1.12 + hop * 0.17)


func _land(at: Vector3) -> void:
	_flying = false
	_lob.hide()
	guard.distract(at)
	var file := "res://assets/third_party/elevenlabs/woodland_bay/plop.ogg"
	if ResourceLoader.exists(file):
		var sound := AudioStreamPlayer3D.new()
		add_child(sound)
		sound.global_position = at
		sound.stream = load(file) as AudioStream
		sound.finished.connect(sound.queue_free)
		sound.play(0.04)
	else:
		_foley(SKIP[2], at, -9, 1.0)
