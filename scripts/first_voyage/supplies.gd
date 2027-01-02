extends Node3D
## Optional stops. All three work before the boat has been seen.
signal picked_up(item: StringName)
signal acquired
signal changed

const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const FRUIT: Item = preload("res://data/items/blackberries.tres")
const POT: Vector3 = Vector3(38.45, 1.6, 16.7)
const BASKET: Vector3 = Vector3(32.0, 24.8, 100.8)

const DIRS: Array[StringName] = [&"move_left", &"move_up", &"move_right"]
const SIDES: Array[Vector3] = [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT]
const ARROWS: Array[String] = ["←", "↑", "→"]
const SURFACE: Vector3 = POT + Vector3.UP * 0.55

## No errands or claims about Clem's whereabouts before the twins see the leak.
const BEFORE_LEAK: Dictionary[StringName, String] = {
	&"Fisherman": "Mind your sleeves. This stuff never comes out.",
	&"Kit": "I like those two lanterns you hung up past the garden gate.",
	&"Otis": "I saw bees carrying yellow dust over the ridge.",
	&"Vale": "You can hear the mill wheel all the way down here.",
	&"Orrin": "That wood path of yours goes uphill from the mill, doesn’t it?",
}

## What people say once the boat is sound. There's nothing left to send you for.
const AFLOAT: Dictionary[StringName, String] = {
	&"Fisherman": "She sits level now. That was good pitch.",
	&"Kit": "Your boat came past my nets. Not a drop in her.",
	&"Otis": "The bees keep to the same road, whatever the weather.",
}

var mixing: bool = false
var _book: Logbook
var _notes: Notes
var _player: Player3D
var _swarm: BeeSwarm
var _slide: HookLine
var _stick: MeshInstance3D
var _comb: MeshInstance3D
var _drops: Array[MeshInstance3D] = []
var _scoop: int = -1
var _folded: Array[int] = []
var _pitch: StandardMaterial3D
var _lumps: Array[MeshInstance3D] = []
var _view: Camera3D = Camera3D.new()
var _controls: int
var _stroke: Tween
var _green: BeeLine
var _by_hive: bool = false
var _folk: Array[Crewmate] = []
var _nearby: Crewmate
var _fruit: Node3D
var _waiting_for_release: bool = false
var _tom: Crewmate
var _grapple: Grapple


func _physics_process(_delta: float) -> void:
	if _comb == null or _notes.page.visible or _notes.lens != null:
		return
	if _waiting_for_release:
		for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
			if Input.is_action_pressed(action):
				return
		_waiting_for_release = false
		mixing = false
		_player.give_back_controls(_controls)
	if not _player.controls_enabled:
		return
	var here: Vector3 = _player.global_position
	if _nearby != null and here.distance_to(_nearby.global_position) > 6.0:
		_nearby = null
	if _nearby == null and absf(here.y - POT.y) < 2.0:
		_nearby = _nearest(here, 4.5)
		if _nearby != null:
			_greet(_nearby)
	var distance: float = here.distance_to(_green.global_position)
	if distance < 6.0 and not _by_hive and _comb.visible and _green.is_visible_in_tree() \
			and not _notes.is_telling():
		_by_hive = true
		_green.send_off()
		_notes.tell("The green hive’s bees are flying over the brow.")
	elif distance > 11.0:
		_by_hive = false


func _nearest(here: Vector3, reach: float) -> Crewmate:
	var closest: Crewmate = null
	for who: Crewmate in _folk:
		var distance: float = who.global_position.distance_to(here)
		if who.is_present() and distance < reach:
			closest = who
			reach = distance
	return closest


func _greet(who: Crewmate) -> void:
	VillageDay.stop_for_a_word(who, _player.global_position)
	if not _book.leak_seen.call():
		var greeting: String = BEFORE_LEAK.get(who.name, "Taking the long way round?")
		who.head.say_now(greeting)
	elif not _book.boat_leaks.call():
		var words: String = AFLOAT.get(who.name, "I saw the two of you out on the water.")
		who.head.say_now(words)
	elif who == _tom and who.global_position.distance_to(POT) > 4.0:
		who.head.say_now("You’ve got your pitch, then? Press it in warm."
				if "pitch" in _book.stores else
				"There’s pitch in the pot by my door. Help yourself.")
	elif who == _tom:
		who.head.say_now("Mind your sleeves." if "pitch" in _book.stores else
				"Give me a hand with this pitch?")
	elif who.name == &"Kit":
		who.head.say_now("I can mend a net. For a boat, you want Tom’s pitch.")
	elif who.name == &"Otis":
		who.head.say_now("I saw bees carrying yellow dust over the ridge.")
	else:
		who.head.say_now("Clem’s always down at the fishing cove by day.")


func setup(world: HomeWaters, book: Logbook, notes: Notes) -> void:
	_book = book
	_grapple = world.get_node("Grapple") as Grapple
	_notes = notes
	_player = world.walk.player
	_tom = world.get_node("Islanders/Fisherman") as Crewmate
	_folk.append(_tom)
	for path: String in ["Neighbours/Kit", "Neighbours/Otis", "Landing/Vale", "Landing/Orrin"]:
		_folk.append(world.get_node("Islanders/" + path) as Crewmate)
	for who: Crewmate in _folk:
		who.head.keeps_out_of_chatter = true
	var bees: AskTheBees = world.get_node("AskTheBees") as AskTheBees
	_swarm = bees.swarm
	_green = bees.get_node("GreenLine") as BeeLine
	_green.bustle = 1.0
	_green.flying = 35
	_green.bee_size = 0.21
	_green.pollen = Color("ffbf37")
	var heather: BeeLine = bees.get_node("YellowLine") as BeeLine
	heather.bustle = 0.65
	heather.bee_size = 0.17
	# The prologue has its own thyme lesson and faint sequence.
	for event: Signal in [_swarm.lifted, _swarm.stung]:
		for link: Dictionary in event.get_connections():
			var callback: Callable = link["callable"]
			event.disconnect(callback)
	_swarm.stung.connect(_shoo)
	_swarm.guards = true
	_slide = world.get_node("Launchers/Slides/ToTheHives") as HookLine
	_slide.let_go.connect(_released)
	_cylinder(POT + Vector3.UP * 0.26, 0.36, 0.52, Color("743f29"))
	var pool: MeshInstance3D = _cylinder(SURFACE - Vector3.UP * 0.015, 0.315, 0.03,
			Color("301f24"))
	_pitch = pool.mesh.surface_get_material(0) as StandardMaterial3D
	_stick = _cylinder(SURFACE, 0.028, 0.51, Color("d19b59"))
	for side: Vector3 in SIDES:
		_lumps.append(_cylinder(SURFACE + side * 0.22, 0.066, 0.07, Color("ffac36"), 7))
	add_child(_view)
	_view.global_position = SURFACE + Vector3(0, 1.28, 0.58)
	_view.fov = 44.0
	_view.look_at(SURFACE)
	_comb = _cylinder(_swarm.global_position + Vector3(0.65, -0.3, 0), 0.21, 0.12, Color("ffba32"), 6)
	_comb.rotation.x = 1.2
	_fruit = Smell.show_food(ItemInstance.new(FRUIT))
	add_child(_fruit)
	_fruit.global_position = BASKET
	_fruit.global_position.y = GroundSnap.height_at(world.get_node("Island/Terrain") as Terrain3D,
			BASKET.x, BASKET.z) + 0.25
	for t: float in [0.43, 0.52, 0.61]:
		var drop: MeshInstance3D = _cylinder(_slide.point(t) + Vector3.DOWN * 0.35,
				0.15, 0.34, Color("ffa12b"), 6)
		_drops.append(drop)
	refresh()


func refresh() -> void:
	_comb.visible = "wax" not in _book.stores
	_swarm.guards = _comb.visible
	_fruit.visible = _comb.visible and not _book.berries
	_reset_pot()
	for drop: MeshInstance3D in _drops:
		drop.visible = "resin" not in _book.stores


func _talk_to(here: Vector3) -> Crewmate:
	var who: Crewmate = _nearest(here, 2.4)
	return who if here.distance_to(POT) > 1.25 else null


func _at_pot(here: Vector3) -> bool:
	return here.distance_to(POT) < 2.7


func _tom_is_by() -> bool:
	return _tom.is_present() and _tom.global_position.distance_to(POT) < 4.0


# At night they are asleep in the hive, and nobody minds the comb.
func _bees_let_you() -> bool:
	return _swarm.lets_you_pick() or not _swarm.is_visible_in_tree()


func prompt() -> String:
	var here: Vector3 = _player.global_position
	if _at_pot(here) and "pitch" not in _book.stores:
		return "Mix a little pitch with Tom" if _tom_is_by() else "Mix a little pitch"
	var who: Crewmate = _talk_to(here)
	if who != null:
		return "Talk to %s" % who.person.display_name
	if here.distance_to(BASKET) < 2.6 and not _book.berries and _comb.visible:
		return "Pick blackberries for the bees"
	if here.distance_to(_swarm.global_position) < 4.5 and _comb.visible:
		if _bees_let_you():
			return "Take the wax" if here.distance_to(_swarm.global_position) < 2.1 else ""
		return "Set berries beside the flowers" if _book.berries else "Look for berries up the path"
	if _grapple.is_in_hand() and here.distance_to(_slide.top.global_position) < 3.7 and _slide.can_join():
		return "Hook the line to the hives" if not _drops[0].visible else "Hook the line through the resin"
	return ""


func use() -> void:
	var here: Vector3 = _player.global_position
	if mixing or prompt().is_empty():
		return
	var who: Crewmate = _talk_to(here)
	if _at_pot(here) and "pitch" not in _book.stores:
		mixing = true
		_controls = _player.take_controls()
		_player.hide()
		_view.make_current()
		_tom.head.hush(true)
		_notes.tell("Scrape the amber lumps from the rim, then fold each one in.")
	elif who != null:
		_greet(who)
	elif here.distance_to(BASKET) < 2.6 and not _book.berries:
		_book.berries = true
		picked_up.emit(&"blackberries")
		_fruit.hide()
		_notes.tell("A handful of sweet berries. The bees are just downhill.")
		changed.emit()
	elif here.distance_to(_swarm.global_position) < 4.5:
		if _bees_let_you() and here.distance_to(_swarm.global_position) < 2.1:
			_gather("wax")
		elif _book.berries:
			var lure: Vector3 = _swarm.global_position + Vector3(-1.8, -0.4, 0)
			Smell.lay(self, lure, ItemInstance.new(FRUIT))
			_book.berries = false
			_fruit.show()
			changed.emit()
			_notes.tell("Give them a moment to find the juice.")
		else:
			_notes.tell("There’s a punnet just uphill.")
	elif _grapple.is_in_hand():
		var hook: HookCatch = HookCatch.new()
		hook.kind = HookCatch.Kind.LINE
		hook.line = _slide
		hook.along = 0.28
		hook.point = _slide.point(hook.along)
		hook.goal = hook.point + Vector3.DOWN * HookLine.HANG
		_grapple.fire_at(hook)


func _reset_pot() -> void:
	_scoop = -1
	_folded.clear()
	if _stroke != null:
		_stroke.kill()
	for lump: MeshInstance3D in _lumps:
		lump.visible = "pitch" not in _book.stores
		lump.scale = Vector3.ONE
	_set_gloss()
	_stick.global_position = SURFACE + Vector3(0, 0.18, 0.1)
	_stick.rotation = Vector3(-0.52, 0, 0)


func _set_gloss() -> void:
	var amount: float = float(_folded.size()) / _lumps.size()
	if "pitch" in _book.stores:
		amount = 1.0
	_pitch.albedo_color = Color("96512b").lerp(Color("241f2e"), amount)
	_pitch.roughness = lerpf(0.95, 0.12, amount)


func stir_prompt() -> String:
	if _waiting_for_release:
		return "Let go to walk"
	var task: String = "Fold in  ↓ %s" % InputGlyphs.name_of(&"move_down")
	if _scoop < 0:
		task = "Scrape"
		for i: int in _lumps.size():
			if i not in _folded:
				task += "   %s %s" % [ARROWS[i], InputGlyphs.name_of(DIRS[i])]
	return "%s       %s  Leave" % [task, InputGlyphs.name_of(&"interact")]


func stir(event: InputEvent) -> void:
	if not mixing or _waiting_for_release:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("menu_back"):
		_finish()
		return
	if _scoop >= 0:
		if event.is_action_pressed("move_down"):
			_folded.append(_scoop)
			_lumps[_scoop].hide()
			_scoop = -1
			_swing(Vector3.BACK)
			_set_gloss()
			if _folded.size() == DIRS.size():
				_finish()
				_gather("pitch")
		return
	for i: int in _lumps.size():
		if i not in _folded and event.is_action_pressed(DIRS[i]):
			_scoop = i
			_swing(SIDES[i])
			_lumps[i].scale.y = 1.7
			return


func _swing(side: Vector3) -> void:
	if _stroke != null:
		_stroke.kill()
	_stroke = create_tween().set_parallel()
	var tilt: Vector3 = Vector3(-side.z, 0, side.x) * 0.47
	var target: Vector3 = SURFACE + side * 0.13 + Vector3.UP * 0.19
	_stroke.tween_property(_stick, "rotation", tilt, 0.14)
	_stroke.tween_property(_stick, "global_position", target, 0.14)


func _finish() -> void:
	_waiting_for_release = true
	_player.show()
	_player.camera_rig.camera.make_current()
	_notes.tell("")
	_reset_pot()


func _released(_spot: Vector3) -> void:
	if _slide.along >= 0.62 and "resin" not in _book.stores:
		_gather("resin")


func _gather(item: String) -> void:
	if _book.collect(item):
		refresh()
		_notes.tell(_book.kept_words(item))
		picked_up.emit(StringName(item))
		acquired.emit()


func _shoo() -> void:
	_notes.tell("The bees want some room. Try the berries up the path.")


func _cylinder(at: Vector3, radius: float, height: float, tint: Color,
		sides: int = 16) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	var shape: CylinderMesh = CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = sides
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = tint
	shape.material = paint
	part.mesh = shape
	add_child(part)
	part.global_position = at
	return part
