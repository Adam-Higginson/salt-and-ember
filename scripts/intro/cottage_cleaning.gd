extends Node
## A flag per surface keeps the jobs independent of their order and of Nell's whereabouts.
## The same water does them all, getting dirtier. When they're done it's tipped out in
## the river and the bucket filled again (#951, #1062).
const Wash = preload("res://scripts/cleaning/wash_activity.gd")
const Night = preload("res://scripts/night/night.gd")
const WINDOWS: Dictionary[StringName, NodePath] = {
	&"home_clean_kitchen": ^"Window",
	&"home_clean_front_left": ^"Upstairs/Windows/FrontWindow0",
	&"home_clean_front_right": ^"Upstairs/Windows/FrontWindow1",
}
const FLOORS: Dictionary[StringName, Vector3] = {
	&"home_clean_door": Vector3(.45, .006, -2.04),
	&"home_clean_landing": Vector3(.95, 3.637, -2.05),
}
const BUCKET: StringName = &"home_clean_bucket"
const BAG: StringName = &"cleaning_bag"
var _targets: Dictionary[StringName, MeshInstance3D] = {}
var _areas: Dictionary[StringName, Interactable3D] = {}
var _markers: Dictionary[StringName, Label3D] = {}
var _mud: ImageTexture
var _damp: ImageTexture
var _salt: ImageTexture
var _activity: Wash
var _chest: TreasureChest
## Where the bucket is emptied: the NellsBucketSpot mark, in the river by Nell's.
var _spot: Interactable3D
var _spot_marker: Label3D
var _ground: MeshInstance3D
var _player: Player3D
var _room: Node3D


static func remaining(state: DialogueState, ids: Array) -> int:
	var count: int = 0
	for id: StringName in ids:
		if not state.is_set(id):
			count += 1
	return count


## Every window and floor is clean.
static func washed(state: DialogueState) -> bool:
	return remaining(state, WINDOWS.keys()) + remaining(state, FLOORS.keys()) == 0


## Clean, and the water poured away. A house Nell had already praised stays done:
## older voyages emptied the bucket after each job.
static func finished(state: DialogueState) -> bool:
	return washed(state) and (state.is_set(BUCKET) or state.is_set(&"home_clean_praised")
			or state.is_set(&"home_clean_reward"))


## From the night the twins fall asleep at Nell's there is nothing left to clean: the
## storm's rain has the windows, and the house shows no dirt and asks for nothing (#1021).
## What you did or didn't wash stays as the flags have it.
static func over(state: DialogueState) -> bool:
	return state.is_set(&"home_twins_asleep")


static func favour(state: DialogueState) -> String:
	if state.is_set(&"home_clean_reward"):
		return "The house is spotless, and the coins from the chest are in with our passage money."
	var glass: int = remaining(state, WINDOWS.keys())
	var mud: int = remaining(state, FLOORS.keys())
	if over(state) and not finished(state):
		if washed(state):
			return "We got Nell's house clean."
		return "Nell offered us a little money to clean her house. That was before the storm."
	if washed(state) and not finished(state):
		return "Everything's clean, and the water's filthy. Tip it in the river by Nell's and fill it again."
	if glass + mud == 0:
		return "All clean. Nell left us some coins in the chest by the front door."
	return "Nell offered us a little money if we give the house a clean.\nWindows left: %d\nMuddy patches left: %d" % [glass, mud]


func _ready() -> void:
	_room = get_parent() as Node3D
	_player = _room.get_node_or_null(^"../Player") as Player3D
	if _player == null:
		return
	_chest = _room.get_node(^"Dressing/Entrance/SeaChest") as TreasureChest
	_make_spot(_room.get_node_or_null(^"../NellsBucketSpot") as Marker3D)
	Game.dialogue.flag_changed.connect(_changed)
	Game.dialogue.restored.connect(_refresh)
	_room.visibility_changed.connect(_refresh)
	_refresh()


func _changed(id: StringName, _value: int) -> void:
	if id in _targets or id in [&"has_cleaning_bag", &"home_cottage_visit", BUCKET,
			&"home_clean_praised", &"home_twins_asleep"]:
		_refresh()


func _build() -> void:
	var tracks: Wash.Mud = Wash.Mud.new()
	_mud = ImageTexture.create_from_image(tracks.mask)
	_damp = ImageTexture.create_from_image(tracks.damp)
	_salt = ImageTexture.create_from_image(Wash.Surface.new().mask)
	for id: StringName in WINDOWS:
		var window: PortalWindow = _room.get_node(WINDOWS[id]) as PortalWindow
		var glass: ShaderMaterial = window.material_override as ShaderMaterial
		if id != &"home_clean_kitchen":
			var outside: Variant = glass.get_shader_parameter("view")
			glass.shader = preload("res://assets/placeholder/materials/nells_glass.gdshader")
			glass.set_shader_parameter("view", outside)
			glass.set_shader_parameter("rows", 1.0)
		_register(id, window)
	for id: StringName in FLOORS:
		var patch: MeshInstance3D = Wash.make_floor(_room, FLOORS[id])
		if id != &"home_clean_door":
			patch.scale = Vector3(.8, .82, .8)
		_register(id, patch)


func _register(id: StringName, target: MeshInstance3D) -> void:
	_targets[id] = target
	var area: Interactable3D = Interactable3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.38, 1.0, 1.1) if id in FLOORS else Vector3(1.1, 1.2, 1.25)
	shape.shape = box
	area.add_child(shape)
	_room.add_child(area)
	var offset: Vector3 = Vector3.UP * .75 if id in FLOORS else target.global_basis.z * .64 - Vector3.UP * .48
	area.global_position = target.global_position + offset
	area.focus_height = .38 if id in FLOORS else .95
	area.describe_interact = func(player: Player3D) -> String:
		return "" if _equipped(player) else "Equip cleaning bag"
	area.interacted.connect(_equip)
	area.describe_tool = func(_who: Player3D, tool: HandTool) -> String:
		if tool.id != BAG:
			return ""
		return "Scrub boards" if id in FLOORS else "Wash window"
	area.tool_used.connect(_use.bind(id))
	_areas[id] = area
	_markers[id] = _make_marker(area)


func _make_spot(mark: Marker3D) -> void:
	if mark == null:
		return
	_spot = Interactable3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.5, 1.6, 1.5)
	shape.shape = box
	shape.position.y = 0.8
	_spot.add_child(shape)
	_spot.focus_height = 0.6
	_spot.describe_interact = func(_who: Player3D) -> String: return "Empty and refill the bucket"
	_spot.interacted.connect(_pour_away)
	mark.add_child(_spot)
	_spot_marker = _make_marker(_spot)
	# Nothing to draw: the close-up's camera looks down at the ground from it.
	_ground = MeshInstance3D.new()
	_ground.rotation_degrees.x = -90.0
	mark.add_child(_ground)


func _make_marker(area: Interactable3D) -> Label3D:
	var marker: Label3D = Label3D.new()
	marker.text = "✦"
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.modulate = Color("ffda79")
	marker.outline_modulate = Color("634222")
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.font_size = 58
	marker.visible = false
	area.add_child(marker)
	return marker


func _equipped(player: Player3D) -> bool:
	var tool: HandTool = player.toolbar.selected_tool()
	return tool != null and tool.id == BAG


func _equip(player: Player3D) -> void:
	player.give_owned_tools()
	for i: int in Toolbar.SLOT_COUNT:
		var tool: HandTool = player.toolbar.get_tool(i)
		if tool != null and tool.id == BAG:
			player.toolbar.select(i)
			return


func _refresh() -> void:
	var inside: bool = _room.is_visible_in_tree()
	var owns: bool = Game.dialogue.is_set(&"has_cleaning_bag")
	# Saves already at the ridge can predate the cottage visit flag.
	var visited: bool = owns or Game.dialogue.is_set(&"home_cottage_visit")
	if inside and _targets.is_empty() and visited:
		_build()
	for id: StringName in _targets:
		var dirty: bool = visited and not over(Game.dialogue) and not Game.dialogue.is_set(id)
		_areas[id].enabled = inside and dirty and owns
		_markers[id].hide()
		var film: ShaderMaterial = _targets[id].material_override as ShaderMaterial
		film.set_shader_parameter("contact", Vector3(-1, -1, 0))
		if id in FLOORS:
			_targets[id].visible = dirty
			film.set_shader_parameter("wash_map", _mud)
			film.set_shader_parameter("damp_map", _damp)
		else:
			film.set_shader_parameter("wash_map", _salt)
			film.set_shader_parameter("washing", dirty)
	_chest.locked = not finished(Game.dialogue)
	var pouring: bool = owns and washed(Game.dialogue) and not finished(Game.dialogue) \
			and not over(Game.dialogue)
	if _spot != null:
		_spot.enabled = _may_pour()
		_spot_marker.hide()
	set_process(owns and not over(Game.dialogue) and (inside or pouring))


# Not once the night has come: nobody stops for a bucket with that at the door.
func _may_pour() -> bool:
	var night: Night = _room.get_node_or_null(^"../Night") as Night
	return Game.dialogue.is_set(&"has_cleaning_bag") and washed(Game.dialogue) \
			and not finished(Game.dialogue) and not over(Game.dialogue) \
			and (night == null or night.part == Night.Part.DAY)


func _process(_delta: float) -> void:
	var show_marks: bool = _player.controls_enabled and _equipped(_player)
	for id: StringName in _areas:
		var area: Interactable3D = _areas[id]
		var marker: Label3D = _markers[id]
		var gap: Vector3 = _player.global_position - area.global_position
		marker.visible = show_marks and area.enabled and absf(gap.y) < 2.0 and gap.length() < 5.5
		if marker.visible:
			marker.position.y = .05 * sin(Time.get_ticks_msec() * .003) + (.45 if id in WINDOWS else -.42)
	if _spot != null:
		_spot.enabled = _may_pour()
		_spot_marker.visible = _player.controls_enabled and _spot.enabled \
				and _player.global_position.distance_to(_spot.global_position) < 40.0
		_spot_marker.position.y = 1.0 + .05 * sin(Time.get_ticks_msec() * .003)


func _use(player: Player3D, tool: HandTool, id: StringName) -> void:
	if tool.id != BAG or _activity != null or not _areas[id].enabled or get_tree().paused:
		return
	var left: int = remaining(Game.dialogue, _targets.keys())
	_activity = Wash.new()
	_activity.pane = _targets[id]
	_activity.brush = id in FLOORS
	_activity.introductory = id in [&"home_clean_kitchen", &"home_clean_door"]
	_activity.keeps_water = true
	_activity.dirt_per_job = 1.0 / _targets.size()
	_activity.dirt_before = 1.0 - float(left) / _targets.size()
	_activity.closing_note = "Filthy! To the river." if left == 1 \
			else "The water's murky now."
	if await _close_up(player):
		Game.dialogue.set_flag(id)
		# Paid here, as the job is done: a load sets the flag and pays nothing.
		Game.crafts.grant(Crafts.CLEANING, id, 1.0, _targets[id].global_position + Vector3.UP * 0.5)
	else:
		_refresh()


func _pour_away(player: Player3D) -> void:
	if _activity != null or not _spot.enabled or get_tree().paused:
		return
	_activity = Wash.new()
	_activity.pane = _ground
	_activity.brush = true
	_activity.emptying = true
	_activity.dirt_before = 1.0
	_activity.closing_note = "Clean water again."
	if await _close_up(player):
		Game.dialogue.set_flag(BUCKET)
		Game.crafts.grant(Crafts.CLEANING, BUCKET, 1.0, _spot.global_position + Vector3.UP * 0.5)


## Runs [member _activity] with everything else paused. True when the job was finished.
func _close_up(player: Player3D) -> bool:
	var previous: Camera3D = get_viewport().get_camera_3d()
	var mouse: Input.MouseMode = Input.mouse_mode
	var hud: CanvasLayer = (_room.get_node(^"../Walk") as HomeWalk).hud
	var hud_visible: bool = hud != null and hud.visible
	if hud_visible:
		hud.hide()
	player.controls_enabled = false
	player.hide()
	# Close-ups pause supper. Keep a passing foot out of the wash area.
	var present: Array[Node3D] = []
	for path: NodePath in [^"../Islanders/Twin", ^"../Islanders/Neighbours/Nell"]:
		var actor: Node3D = _room.get_node_or_null(path) as Node3D
		if actor != null and actor.visible:
			present.append(actor)
			actor.hide()
	_process(0.0)
	_activity.layer = 70
	_activity.process_mode = Node.PROCESS_MODE_ALWAYS
	var mode: ProcessMode = _activity.pane.process_mode
	_activity.pane.process_mode = Node.PROCESS_MODE_ALWAYS
	_activity.in_game = true
	add_child(_activity)
	get_tree().paused = true
	_activity.begin()
	_activity.release_tool = true
	var success: bool = await _activity.finished
	_activity.pane.process_mode = mode
	_activity.camera.queue_free()
	_activity.queue_free()
	_activity = null
	previous.make_current()
	Input.mouse_mode = mouse
	for actor: Node3D in present:
		actor.show()
	player.show()
	player.controls_enabled = true
	if hud_visible:
		hud.show()
	get_tree().paused = false
	return success
