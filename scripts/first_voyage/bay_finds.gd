extends "res://scripts/first_voyage/bay_joinery.gd"
## A thing can only be in one place. Move each find from the shore to its new home.
signal viewing(active: bool)

const Prize = preload("res://scripts/first_voyage/voyage_prize.gd")
const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const Art = preload("res://scripts/first_voyage/bay_carving.gd")
const SECTIONS: Array[StringName] = [&"shell", &"glass", &"compass"]
const TITLES: Array[String] = ["a pearl shell", "a piece of sea glass", "a brass compass"]
# The Tideglass in the wrack adds up to Jo’s clockwork crab. The chest is last in this
# table, but finding it first is just as good. Decorating never costs any of it.
const TIDEGLASS_FOUND: Array[int] = [1, 2, 3, 4]
const LABELS: Array[String] = ["pearl shell", "sea glass", "compass", "moon shell"]
const TALES: Array[String] = ["It’s still got both halves!", "Hold it up to the light!",
		"Look where it’s pointing. That’s Gull’s Rest!"]
const Treasures = preload("res://scripts/first_voyage/den_treasures.gd")
const PROJECT := ["Hang our shell chime", "Finish our sea-glass window",
		"Mount our compass by the telescope", "Light our moon shell"]
const PLACES: Array[Vector2] = [Vector2(-1.9, 23.6), Vector2(0.42, 31.5), Vector2(-2.66, -1.05)]
var _pearl := MeshInstance3D.new()
var _home := Treasures.new()
var _surf := AudioStreamPlayer.new()
var carried: int = 0
var displayed: int = 0
var ledge: Node3D
var needle: MeshInstance3D
var _models: Array[Node3D] = []
var _lights: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var close_up := Camera3D.new()
var _view_time: float = 0.0
var _focus: int = 1
var _settling: float = 0.0
var _back: Camera3D
var _reach: Tween
var _time: float = 0.0


func setup(den: Node3D, terrain: Terrain3D) -> void:
	add_child(_home)
	_home.global_transform = den.global_transform
	_home.observer = (den.get_parent() as HomeWaters).walk.player
	_home.build()
	ledge = _home.spot("WorkingPlace", Vector3(-0.51, 1.04, -1.06))
	_pearl.mesh = ReefKit.mesh("sea_pearl_shell")
	_pearl.material_override = Prize.nacre()
	_pearl.scale = Vector3.ONE * 0.32
	_pearl.position = Vector3(0, 0.07, 0.0)
	_pearl.hide()
	_home.pearl.add_child(_pearl)
	_surf.stream = preload("res://assets/audio/sea/open_swell.wav")
	_surf.volume_db = -22.0
	add_child(_surf)
	_home.add_child(close_up)
	close_up.near = 0.04
	for i: int in PLACES.size():
		var p: Vector2 = PLACES[i]
		var at: Vector3 = BayFrame.point(p.x, p.y, 0)
		at.y = GroundSnap.height_at(terrain, at.x, at.z) + 0.038
		if i == 2:
			at.y = 0.247
		var model := Joinery.new()
		add_child(model)
		model.global_position = at
		model.rotation.y = BayFrame.FACING
		match i:
			0:
				Art.place(model, Art.SHELL)
				model.rotation.y += 2.68
			1:
				Art.place(model, Art.GLASS)
			2:
				Art.place(model, Art.MARINER)
				model.rotation.y += PI
				# The red hand extends from the pivot towards the island.
				needle = model.box(Vector3.UP * 0.059, Vector3(0.018, 0.008, 0.125), red)
		_shade(model, 0.0)
		_models.append(model)
		_rest.append(model.transform)
		var glint := Joinery.new()
		add_child(glint)
		glint.position = at + Vector3.UP * 0.4
		var white: Material = colour("fff1ae", 3.2)
		for axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:
			glint.rod(-axis * 0.088, axis * 0.088, 0.009, white)
		glint.light_at(Vector3.ZERO, 0.85, 1.3)
		_lights.append(glint)


func _shade(on: Node3D, x: float) -> MeshInstance3D:
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.41, 0.31)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/keepsake_shade.gdshader")
	shadow.mesh = plane
	shadow.material_override = ink
	shadow.position = Vector3(x, 0.009, -0.002)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(shadow)
	return shadow


func lower() -> void:
	_surf.stop()
	if close_up.current and is_instance_valid(_back):
		_back.make_current()
		viewing.emit(false)
	_view_time = 0.0


func _reveal(player: Player3D, placed: int) -> void:
	# Walking away during the reach still deposits the finds, but keeps the camera.
	if player.is_walking or not player.controls_enabled or player.global_position.distance_to(
			ledge.global_position) > 1.96:
		return
	_focus = 1
	for i: int in 4:
		if placed == 1 << i:
			_focus = i
	_settling = 0.0
	_frame_work(0.0)
	_back = get_viewport().get_camera_3d()
	close_up.make_current()
	viewing.emit(true)
	_view_time = 3.1
	if displayed & 1 and placed in [0, 1]:
		_surf.play()


# Start close enough to see the colours in a shard or the compass needle settling.
func _frame_work(age: float) -> void:
	var detail: float = smoothstep(0.38, 2.48, age)
	var point: Vector3 = Treasures.STATIONS[_focus]
	var offset := Vector3(-0.23, 0.14, 1.14)
	if _focus == 0:
		offset = Vector3(0.32, -0.09, 1.34)
	elif _focus == 2:
		offset = Vector3(0.1, 0.72, -0.47)
	elif _focus == 1:
		offset.x = 0.39
	close_up.position = point + offset * (1.0 + 0.74 * detail)
	close_up.look_at(_home.to_global(point))
	close_up.fov = 40.0 + detail * 12.0


func _process(delta: float) -> void:
	_time += delta
	if _view_time > 0:
		_view_time -= delta
		_frame_work(3.1 - _view_time)
		if _view_time <= 0:
			lower()
	for i: int in _lights.size():
		var star: Node3D = _lights[i]
		if star.visible:
			star.rotation.y += delta
			star.scale = Vector3.ONE * (0.08 + pow(maxf(0, cos(_time * 2.8 + i)), 6) * 0.95)
	if needle != null:
		# Keep the same bearing even when the case is turned to sit on the rail.
		_settling += delta
		var compass := needle.get_parent() as Node3D
		var toward: Vector3 = (DayRowing.ISLAND - compass.global_position).slide(Vector3.UP)
		var local: Vector3 = compass.global_basis.inverse() * toward
		var swing: float = 0.92 * exp(-2.2 * _settling) * sin(10.0 * _settling)
		needle.rotation.y = atan2(local.x, local.z) + swing + 0.026 * sin(_time * 3.0)
		needle.position = Vector3.UP * 0.059 + needle.basis.z * 0.0625


func target(feet: Vector3) -> int:
	for i: int in _models.size():
		var reach: float = 1.08 if i == 2 else 1.65
		if not ((carried | displayed) & (1 << i)) and feet.distance_to(_models[i].position) < reach:
			return i
	if feet.distance_to(ledge.global_position) < 1.96:
		return TITLES.size()
	return -1


# Match the prompt to the piece the player is about to install.
func _nearest_slot(feet: Vector3) -> int:
	var closest: int = -1
	var distance: float = INF
	for i: int in LABELS.size():
		if not (carried & (1 << i)):
			continue
		var gap: float = _home.to_local(feet).distance_to(Treasures.STATIONS[i])
		if gap < distance:
			closest = i
			distance = gap
	return closest


func action(index: int, feet: Vector3 = Vector3.ZERO) -> String:
	if index < 0:
		return ""
	if index < TITLES.size():
		return "Pick up " + TITLES[index]
	var slot: int = _nearest_slot(feet)
	if slot >= 0:
		return PROJECT[slot]
	return "Look through our window" if displayed & 2 else "Look at Clem’s sea glass"


func take(index: int) -> void:
	if index < 0 or index >= TIDEGLASS_FOUND.size() or (carried | displayed) & (1 << index):
		return
	# The voyage saves these bits and the purse together, before showing the prize.
	carried |= 1 << index
	Game.pockets.earn(TIDEGLASS_FOUND[index])
	_arrange()


func display(player: Player3D) -> void:
	if _reach != null:
		return
	var slot: int = _nearest_slot(player.global_position)
	var placed: int = 1 << slot if slot >= 0 else 0
	player.turn_towards(ledge.global_position, 0.14)
	player.reach_out()
	_reach = create_tween()
	_reach.tween_interval(0.4)
	if placed:
		displayed |= placed
		carried &= ~placed
		_reach.tween_callback(_play.bind("res://assets/audio/ui/wood.wav", 0.0))
	_reach.tween_callback(_settle)
	_reach.tween_callback(_reveal.bind(player, placed))


func _play(file: String, volume: float) -> void:
	if ResourceLoader.exists(file):
		var cue := AudioStreamPlayer.new()
		add_child(cue)
		cue.stream = load(file) as AudioStream
		cue.volume_db = volume
		cue.finished.connect(cue.queue_free)
		cue.play()


func _settle() -> void:
	_reach = null
	_arrange()


func restore(bag: int, shelf: int) -> void:
	lower()
	if _reach != null:
		_reach.kill()
		_reach = null
	displayed = shelf
	carried = bag & ~shelf
	_arrange()


func _arrange() -> void:
	_pearl.visible = (displayed & 8) != 0
	_home.decorate(displayed)
	for i: int in _models.size():
		var model: Node3D = _models[i]
		model.visible = not (carried & (1 << i))
		_lights[i].visible = not ((displayed | carried) & (1 << i))
		model.transform = _rest[i]
		if displayed & (1 << i):
			model.global_transform = _home.global_transform.translated_local(Treasures.STATIONS[i])
			match i:
				0:
					model.global_position = _home.to_global(Treasures.HALF)
					model.rotate_object_local(Vector3.RIGHT, 1.16)
					model.scale = Vector3.ONE * 0.66
				1:
					# The polished glass is the window now.
					model.hide()
				2:
					model.rotate_object_local(Vector3.UP, PI)
					model.scale = Vector3.ONE * 1.15


func progress(flower: bool, planks: bool, sail: bool, net: bool, bought: bool) -> void:
	_home.progress(flower, planks, sail, net, bought)


func at_workbench(feet: Vector3) -> bool:
	return _home.at_workbench(feet)


func at_hammock(feet: Vector3) -> bool:
	return _home.at_hammock(feet)
