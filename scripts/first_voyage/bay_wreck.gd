extends "res://scripts/first_voyage/bay_joinery.gd"
## Open on the seaward side. Slip behind, tempt the guard away, or let a slam open the bow.
const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const Guard = preload("res://scripts/first_voyage/bay_guard.gd")
const CRAB: PackedScene = preload("res://scenes/prototype/creatures/crab.tscn")
const BAIT: Item = preload("res://data/items/bait_pinch.tres")
const Art = preload("res://scripts/first_voyage/bay_carving.gd")
const CRACK: Array[AudioStream] = [
	preload("res://assets/audio/reef/wood_step_1.wav"),
	preload("res://assets/audio/reef/wood_step_2.wav"),
	preload("res://assets/audio/reef/wood_step_3.wav")]
const CRATE := "res://assets/third_party/meshy/crate/model/model.glb"
var guard: Guard
var bow := Joinery.new()
var defeated: bool = false
var broken: bool = false
var bait: Vector3
var stones: Vector3
var _hero: Player3D
var _thrower: Thrower
var _sneak: Sneaker
var _from: StringName
var _lob: MeshInstance3D
var _flying: bool = false


func setup(world: Node3D, hero: Player3D) -> void:
	_hero = hero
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
		for x: float in [-0.73, 0.73]:
			var at: Vector3 = board.transform * Vector3(x, 0, 0.04)
			bow.rod(at, at + Vector3.BACK * 0.016, 0.019, brass)
	bow.solid(Vector3(0, 0.28, 0), Vector3(1.55, 0.68, 0.17))
	bait = BayFrame.point(-4.9, 11.8, 0.23)
	stones = BayFrame.point(-7.78, 10.15, 0)
	var terrain: Terrain3D = world.get_node(^"Island/Terrain") as Terrain3D
	stones.y = GroundSnap.height_at(terrain, stones.x, stones.z)
	art(CRATE, to_local(bait) - Vector3.UP * 0.1, Vector3(0.86, 0.62, 0.64), -0.3)
	art("res://assets/placeholder/home_props/pebbles_clump.glb", to_local(stones),
			Vector3(0.74, 0.21, 0.48), 0.45, Color("96806b"))
	_lob = piece(Vector3.ZERO, SphereMesh.new(), STONE)
	_lob.scale = Vector3(0.16, 0.1, 0.14)
	_lob.hide()
	_spawn()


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
	guard.died.connect(func() -> void: defeated = true)
	add_child(guard)
	(guard._dial.mesh as QuadMesh).size = Vector2.ONE * 0.55


func _process(_delta: float) -> void:
	var hand: ItemInstance = _hero.toolbar.top()
	_thrower.from_flag = &"" if hand != null and hand.item == BAIT else _from


func _break() -> void:
	if broken:
		return
	_open(true)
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
	broken = value
	bow.visible = not value
	bow._body.set_deferred("collision_layer", 0 if broken else IslandPiece.SOLID_LAYER)


func restore(open: bool, dead: bool, morning: bool) -> void:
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


func action() -> String:
	if not guard.visible or guard.is_dead():
		return ""
	if _hero.global_position.distance_to(bait) < 1.65 and not _hero.toolbar.has_item(BAIT.id):
		return "Take fish scraps"
	if _hero.global_position.distance_to(stones) < 1.6 and not _flying:
		return "Skim a stone past the crab"
	return ""


func use() -> String:
	if _hero.global_position.distance_to(bait) < 1.65 and not _hero.toolbar.has_item(BAIT.id):
		if _hero.toolbar.add(ItemInstance.new(BAIT)):
			return "%s  Aim the scraps. Release to throw." % InputGlyphs.name_of(&"use_tool")
		return "Your hands are full."
	_foley(preload("res://assets/audio/ui/linen.wav"), _hero.global_position + Vector3.UP, -3, 1.0)
	_flying = true
	_lob.show()
	_lob.global_position = _hero.global_position + Vector3.UP
	var end: Vector3 = BayFrame.point(-0.7, 4.8, 0.06)
	var arc: Tween = create_tween()
	arc.tween_property(_lob, "global_position", (_lob.global_position + end) * 0.5 + Vector3.UP, 0.3)
	arc.tween_property(_lob, "global_position", end, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	arc.tween_callback(_land.bind(end))
	return ""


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
