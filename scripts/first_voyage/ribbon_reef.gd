extends Node3D
## The blue fish run between the jetty and an open-ended arch. No gate at either end.
const CHEST = preload("res://scenes/prototype/props/treasure_chest.tscn")
const REWARD := 3
const CENTRE := Vector2(15.6, 14.0)
const CACHE := Vector2(27.15, 14.0)
const SPLIT := preload("res://assets/audio/reef/bubbles_3.wav")
const SHINE := preload("res://assets/audio/reef/shimmer.wav")
const WOOD := preload("res://assets/audio/ship/hull_creak_2.ogg")

var chest: TreasureChest
var _lamp := OmniLight3D.new()
var _school := ReefSchool.new()
var _surface_wake: bool = false
var _splashes: SeaSplashes
var _watch := ReefWatcher.new()
var _shoal_plan := ReefSchoolPlan.new()
var _hero: Player3D
var _ground: Terrain3D
var _sky: Callable
var _clearance := PhysicsShapeQueryParameters3D.new()
var _time: float = 0.0


func setup(hero: Player3D, terrain: Terrain3D) -> void:
	_hero = hero
	_ground = terrain
	_splashes = get_parent().get_node(^"SeaSpray/Splashes") as SeaSplashes
	# Overlapping vaults descend with the bed. The last one opens onto the drop.
	for mark: Vector3 in [Vector3(15.6, -4.17, 0.615), Vector3(18.6, -5.56, 0.78),
			Vector3(21.6, -6.78, 0.87), Vector3(24.6, -8.55, 1.01),
			Vector3(27.6, -11.5, 1.25)]:
		var arch: MeshInstance3D = _place("rock_arch", Vector2(mark.x, CENTRE.y),
				Vector3(0.82, mark.z, 1.38), 0)
		arch.position.y = mark.y
		_solid(arch)
	var swimmer: ReefSwimmer = (get_parent() as ReefWaters).swimmer
	var body := SphereShape3D.new()
	body.radius = ReefSwimmer.SWIM_RADIUS
	_clearance.shape = body
	_clearance.collision_mask = IslandPiece.SOLID_LAYER
	_clearance.exclude = [_hero.get_rid()]
	_sky = swimmer.open_above
	swimmer.open_above = _open_above
	var rng := RandomNumberGenerator.new()
	rng.seed = 1154
	for side: float in [-1.0, 1.0]:
		for i: int in 13:
			var x: float = 10.0 + i * 1.32
			var p := Vector2(x, 14.0 + side * rng.randf_range(2.8, 4.2))
			var tall: float = rng.randf_range(0.6, 1.4)
			if i in [3, 4, 5]:
				tall *= 1.55
			var rock: MeshInstance3D = _place("rock_lump_b" if i % 2 else "rock_lump_a",
					p, Vector3(0.95, tall, 0.9), rng.randf_range(-PI, PI))
			rock.position.y -= 0.35
			for j: int in 6:
				var kind: String = ["coral_fan", "coral_antler", "coral_tubes", "kelp_low",
						"ribbon_weed", "coral_ruffle"][(j + i) % 6]
				var gap := Vector2(rng.randf_range(-0.75, 0.75), -side * rng.randf_range(0.6, 1.37))
				var growth: MeshInstance3D = _place(kind, p + gap,
						Vector3.ONE * rng.randf_range(0.5, 0.95), rng.randf_range(-1.1, 1.1))
				growth.position.y += 0.15
	for p: Vector2 in [Vector2(8, 15.65), Vector2(10.8, 12.4), Vector2(13, 15.4)]:
		_place("starfish", p, Vector3.ONE * 1.3, p.x)
	_place("coral_fan", CACHE + Vector2(0.6, 0.91), Vector3.ONE * 0.83, -0.65)
	_place("coral_antler", CACHE + Vector2(0.2, -1.87), Vector3.ONE * 0.92, 1.3)
	_grow_passage()
	_shoal()
	add_child(_lamp)
	_lamp.light_color = Color("ffae57")
	_lamp.omni_range = 3.8
	_lamp.omni_attenuation = 1.63
	restore(false)


# ReefRoof ends near the pier. Trace this ceiling so a spent swimmer follows
# their trail out instead of trying to rise through the vault.
func _open_above(at: Vector3) -> bool:
	var local: Vector2 = BayFrame.seen(at)
	if local.x < 11.0 or local.x > 32.0 or absf(local.y - CENTRE.y) > 6.0:
		var clear: bool = _sky.call(at) if _sky.is_valid() else true
		return clear
	# A slit of daylight narrower than the swimmer is not an exit.
	_clearance.transform = Transform3D(Basis.IDENTITY, at)
	_clearance.motion = Vector3.UP * maxf(0.1, 0.5 - at.y)
	var travel: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(_clearance)
	return travel.size() == 2 and travel[0] >= 1.0


func _solid(arch: MeshInstance3D) -> void:
	var stone := StaticBody3D.new()
	stone.collision_layer = IslandPiece.SOLID_LAYER
	add_child(stone)
	stone.position = arch.position
	stone.rotation = arch.rotation
	var collider := CollisionShape3D.new()
	var cave := ConcavePolygonShape3D.new()
	var faces: PackedVector3Array = arch.mesh.get_faces()
	for i: int in faces.size():
		faces[i] *= arch.scale
	cave.set_faces(faces)
	cave.backface_collision = true
	collider.shape = cave
	stone.add_child(collider)


func _floor_at(p: Vector2) -> Vector3:
	var at: Vector3 = BayFrame.point(p.x, p.y, 0)
	at.y = GroundSnap.height_at(_ground, at.x, at.z)
	return at


func _place(kind: String, p: Vector2, size: Vector3, turn: float) -> MeshInstance3D:
	var reef := MeshInstance3D.new()
	reef.mesh = ReefKit.mesh(kind)
	reef.material_override = ReefKit.paint(kind)
	reef.position = _floor_at(p)
	reef.rotation.y = BayFrame.FACING - PI / 2 + turn
	reef.scale = size
	add_child(reef)
	return reef


func _grow_passage() -> void:
	# Leave the swimmer's line through the arch empty. Fans face the approaching lens.
	for side: float in [-1.0, 1.0]:
		for i: int in 12:
			var rock_at := Vector2(10.4 + i * 1.42, 14.0 + side * (1.92 + 0.27 * sin(i * 3.5)))
			var frond: String = "eelgrass" if i % 3 else "kelp_low"
			var fern: MeshInstance3D = _place(frond, rock_at, Vector3.ONE * (0.88 + 0.22 * sin(i)), i * 1.31)
			fern.position.y -= 0.06
			if i % 2 == 1:
				var bank: MeshInstance3D = _place("rock_lump_b", rock_at + Vector2(0.3, side * 0.4),
						Vector3(0.71, 0.65, 0.64), i * 1.23)
				bank.position.y -= 0.31
	for ledge: Vector3 in [Vector3(13.8, 12.32, 0.94), Vector3(15.3, 15.89, 1.02),
			Vector3(17.34, 12.48, 0.93), Vector3(20.2, 16.3, 1.17)]:
		var fan: MeshInstance3D = _place("coral_fan", Vector2(ledge.x, ledge.y),
				Vector3.ONE * ledge.z, 0.43 * sin(ledge.x))
		fan.position.y -= 0.08


func _shoal() -> void:
	_school.watcher = _watch
	var plan: ReefSchoolPlan = _shoal_plan
	plan.species = "res://assets/placeholder/reef/fish_ribbon.glb"
	plan.home = BayFrame.point(12, 14, -1.6)
	# Pass close enough to see the stripes from the pier, then dive in a line
	# a swimmer can follow. The shallows under the last two piles are dry at ebb.
	plan.route = BayFrame.line([Vector3(1.38, 17.68, -0.38), Vector3(3.26, 17.2, -0.32),
			Vector3(6.2, 16.2, -0.54), Vector3(10, 14, -1.55),
			Vector3(15.6, 14, -2.51), Vector3(19.2, 14.2, -3.47),
			Vector3(22, 14, -4.67), Vector3(25, 14, -6.2),
			Vector3(27.4, 14, -7.9), Vector3(31.5, 14, -7.35),
			Vector3(32, 10, -3.2), Vector3(26, 8, -1.45), Vector3(21, 9, -1.26), Vector3(18.5, 10.9, -1.52),
			Vector3(15.6, 11.65, -1.05), Vector3(10.4, 12.4, -1.32),
			Vector3(4.15, 14.22, -0.83), Vector3(1.54, 16.3, -0.52)])
	plan.band = Vector2(-9.0, -0.27)
	plan.spread = 0.75
	plan.count = 13
	plan.size = 0.55
	plan.cruise = 1.65
	_school.plan = plan
	add_child(_school)


func _process(delta: float) -> void:
	if not is_instance_valid(_hero):
		return
	var at: Vector3 = _hero.global_position
	_watch.see(delta, at, _hero.get_real_velocity(), at.y < 0.2, at.y < -1.2)
	# Use the shoal’s existing obstacle steering to keep the view of the swimmer open.
	_shoal_plan.obstacles.clear()
	var lens: Camera3D = get_viewport().get_camera_3d()
	if lens != null and at.y < 0.2 and at.distance_squared_to(chest.position) < 324.0:
		for i: int in 5:
			var point: Vector3 = lens.global_position.lerp(at + Vector3.UP * 0.65, i / 4.0)
			_shoal_plan.obstacles.append(Vector4(point.x, point.y, point.z, 1.5 - 0.17 * i))
	# One small surface break per pass, tied to the school rather than a timer.
	if _school.centre.y < -0.65:
		_surface_wake = false
	elif not _surface_wake and _school.centre.y > -0.39 and at.distance_to(_school.centre) < 18:
		_surface_wake = true
		var crest: Vector3 = _school.centre
		crest.y = 0.04
		_splashes.splash(crest, SeaSplashes.Shape.LIP, BayFrame.RIGHT, 0.17, 0.4)
	_time += delta
	if not chest.is_opened():
		_lamp.light_energy = 1.36 + 0.48 * sin(_time * 2.9)


func restore(opened: bool) -> void:
	if chest != null:
		remove_child(chest)
		chest.queue_free()
	chest = CHEST.instantiate() as TreasureChest
	chest.locked = true
	chest.position = _floor_at(CACHE)
	chest.rotation.y = BayFrame.FACING + PI / 2
	chest.scale *= 1.12
	add_child(chest)
	_lamp.position = chest.position + Vector3.UP * 0.92 \
			- Vector3(BayFrame.RIGHT.x, 0, BayFrame.RIGHT.y) * 0.35
	_lamp.light_energy = 0.0
	if opened:
		chest.swing_open(true)
		chest.settle(true)


func can_open(swimmer: ReefSwimmer) -> bool:
	return swimmer.is_under() and not chest.is_opened() and \
			swimmer.middle().distance_to(chest.position + Vector3.UP * 0.65) < 2.45


func open() -> void:
	chest.swing_open()
	var fade: Tween = chest.create_tween()
	fade.tween_property(_lamp, "light_energy", 4.5, 0.35)
	fade.tween_property(_lamp, "light_energy", 0.0, 1.15)
	fade.tween_callback(chest.settle.bind(true))
	for clip: AudioStream in [WOOD, SPLIT, SHINE]:
		var cue := AudioStreamPlayer3D.new()
		chest.add_child(cue)
		cue.stream = clip
		cue.position = Vector3.UP * 0.56
		cue.pitch_scale = 0.88 if clip == WOOD else 1.0
		cue.volume_db = -13.0 if clip != SPLIT else -5.0
		cue.finished.connect(cue.queue_free)
		cue.play()
