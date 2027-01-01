extends "res://scripts/first_voyage/bay_joinery.gd"
## Tom left his net leaning against the south stump of the shrine clearing.
## The children can try a first swing on the verge before they meet its guard.
const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
const Finds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const Plants = preload("res://scripts/first_voyage/bay_planting.gd")
const Lookout = preload("res://scripts/first_voyage/lookout_finds.gd")
const LOG := "res://assets/third_party/tripo/fallen_log/fallen_log.fbx"
const BASKET := "res://assets/third_party/tripo/log_basket/log_basket.fbx"


var stick: Node3D
var _player: Player3D
var _fighter: Duellist
var _terrain: Terrain3D
var _berries: Finds.Source
var _on_bush: Transform3D
var _branch: Vector3
var _dropped: bool = false
var _fall: Tween
var _tufts: Array[Node3D] = []
var _brush := OptionalSound3D.new()
var _cut: KnifeCut


func setup(terrain: Terrain3D, lunch: Lunch, finds: Finds,
		hero: Player3D, fighter: Duellist) -> void:
	_terrain = terrain
	_player = hero
	_fighter = fighter
	# Prop the loose branch against the windfall just before the clearing.
	art(LOG, _at(-26.7, 89.24) - Vector3.UP * .21, Vector3(.86, .88, 2.48), .94,
			Color(.72, .79, .59))
	for foot: Vector2 in [Vector2(-27.91, 88.96), Vector2(-27.61, 89.03),
			Vector2(-27.31, 89.41), Vector2(-27.85, 88.54)]:
		art(Plants.CLUMPS[0], _at(foot.x, foot.y) - Vector3.UP * .08,
				Vector3(.65, .47, .5), foot.x * 13.0)
	stick = art("res://assets/placeholder/home_props/driftwood.glb",
			_at(-26.65, 89.82) + Vector3.UP * .55, Vector3(1.37, .18, .18), 2.15,
			Color(1.15, .93, .61))
	stick.rotation.z = 1.04
	light_at(_at(-27.18, 90.18) + Vector3.UP * 1.58, 1.42, 1.9)
	_rack(lunch)
	_verge()
	_bramble(finds)
	_brush.recording = Plants.LEAFY[0]
	_brush.max_distance = 14.0
	_brush.volume_db = -6.0
	_brush.pitch_scale = 1.25
	add_child(_brush)
	fighter.cut_started.connect(_start)
	fighter.struck.connect(_strike)


func _at(x: float, z: float) -> Vector3:
	var at := Vector3(x, 0, z)
	at.y = GroundSnap.height_at(_terrain, at.x, at.z)
	return at


func _rack(lunch: Lunch) -> void:
	var stand := lunch._rack.get_parent() as Node3D
	lunch.net = _at(-17.56, 97.91)
	stand.global_position = lunch.net
	stand.rotation.y = -2.25
	lunch._rack.scale = Vector3.ONE * 1.16
	lunch._rack.position = Vector3(0.24, 0.25, 0.58)
	light_at(lunch.net + Vector3(-.7, 1.95, -.55), 1.22, 3.0)
	lunch._rack.rotation = Vector3(1.34, 0.0, 0.13)
	art(BASKET, _at(-18.2, 98.62) - Vector3.UP * 0.04, Vector3(0.73, 0.62, 0.73), 0.58)


func _verge() -> void:
	# Leave the sightline to the old stone clear between the three stumps.
	for bank: Vector2 in [Vector2(-18.6, 99.2), Vector2(-16.16, 98.11),
			Vector2(-18.94, 89.25), Vector2(-24.18, 97.71), Vector2(-24.88, 90.0),
			Vector2(-28.56, 88.69), Vector2(-24.8, 87.12)]:
		var at := _at(bank.x, bank.y) - Vector3.UP * 0.10
		art(Plants.FOXGLOVE, at, Vector3(0.59, 1.05, 0.59), bank.x)
		art(Plants.COW_PARSLEY, _at(bank.x + 0.39, bank.y + 0.1) - Vector3.UP * 0.08,
				Vector3(0.56, 0.52, 0.56), bank.y)
		art(Plants.FERN_BANK, _at(bank.x - 0.46, bank.y + 0.16) - Vector3.UP * 0.11,
				Vector3(1.32, 0.48, 1.18), bank.x + bank.y)
	for clump: Vector2 in [Vector2(-22.7, 90.03), Vector2(-23.18, 90.35),
			Vector2(-23.62, 97.19), Vector2(-18.16, 97.32), Vector2(-19.5, 90.31)]:
		for i: int in 5:
			var foot := clump + Vector2.from_angle(i * 2.4) * (0.19 * sqrt(float(i)))
			var size := Vector3(0.51, 0.62 + 0.19 * sin(i * 1.4), 0.51)
			var tuft := art(Plants.TUFTS[i % 3], _at(foot.x, foot.y) - Vector3.UP * 0.04,
					size, i * 2.1, Color("a0be53"))
			_tufts.append(tuft)


func _bramble(finds: Finds) -> void:
	var lookout := Lookout.new()
	add_child(lookout)
	_branch = _at(-23.5, 89.7)
	_berries = Finds.Source.new("glade_bramble", &"blackberries", _branch,
			"Pick the blackberries", "Ripe all the way through.", true)
	_berries.shown = lookout.bramble(_branch)
	_on_bush = _berries.shown.transform
	finds.add_source(_berries)
	finds.picked_up.connect(_collected)


func _collected(item: StringName) -> void:
	if item == &"blackberries" and not _berries.shown.visible:
		reset_fruit()


## Picking is saved by IslandFinds. Loose fruit still unclaimed on loading
## is back on the cane. Clipping grass never spends or awards anything.
func reset_fruit() -> void:
	if _fall and _fall.is_valid():
		_fall.kill()
	_dropped = false
	_berries.at = _branch
	_berries.shown.transform = _on_bush


func _knock() -> void:
	_dropped = true
	var landing := _branch + Duellist.flat_direction(_branch, _player.global_position) * 0.76
	landing.y = GroundSnap.height_at(_terrain, landing.x, landing.z)
	_berries.at = landing
	var fruit := _berries.shown
	_fall = create_tween().set_parallel(true)
	_fall.tween_property(fruit, "scale", _on_bush.basis.get_scale() * 0.38, 0.22)
	_fall.tween_property(fruit, "global_position", landing + Vector3.UP * 0.34, 0.16)
	_fall.chain().tween_property(fruit, "global_position", landing, 0.32) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _start(cut: KnifeCut) -> void:
	_cut = cut if _fighter.stick_selected() else null


func _reaches(point: Vector3) -> bool:
	var here := _player.global_position
	return absf(here.y - point.y) < 1.1 and Duellist.in_reach(
			here, _player.facing, point, _cut.reach, _cut.arc_degrees)


func _strike(_hit: bool) -> void:
	if not _cut or not _player.controls_enabled:
		return
	var rustle := false
	if not _dropped and _berries.shown.visible and _reaches(_branch):
		_knock()
		rustle = true
	for i: int in range(_tufts.size() - 1, -1, -1):
		var blade := _tufts[i]
		if _reaches(blade.global_position):
			blade.scale.y = 0.15
			_tufts.remove_at(i)
			rustle = true
	if rustle:
		var at := _player.global_position + _player.facing + Vector3.UP * 0.32
		if _brush.stream:
			_brush.global_position = at
			_brush.play()
		_scatter(at)
	_cut = null


func _scatter(at: Vector3) -> void:
	var leaves := CPUParticles3D.new()
	leaves.mesh = preload("res://assets/placeholder/shrine_wood/copper_leaf.res")
	leaves.amount = 10
	leaves.one_shot = true
	leaves.explosiveness = 1.0
	leaves.lifetime = 0.64
	leaves.gravity = Vector3.DOWN * 5.2
	leaves.initial_velocity_min = 1.2
	leaves.initial_velocity_max = 2.6
	leaves.direction = Vector3.UP
	leaves.spread = 75.0
	leaves.particle_flag_rotate_y = true
	leaves.angular_velocity_min = -380.0
	leaves.angular_velocity_max = 380.0
	leaves.scale_amount_min = 0.08
	leaves.scale_amount_max = 0.16
	add_child(leaves)
	leaves.global_position = at
	leaves.finished.connect(leaves.queue_free)
	leaves.emitting = true
