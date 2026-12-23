extends Node
## A flag per surface keeps the jobs independent of their order and of Nell's whereabouts.
const Wash = preload("res://scripts/cleaning/wash_activity.gd")
const WINDOWS: Dictionary[StringName, NodePath] = {
	&"home_clean_kitchen": ^"Window",
	&"home_clean_front_left": ^"Upstairs/Windows/FrontWindow0",
	&"home_clean_front_right": ^"Upstairs/Windows/FrontWindow1",
	&"home_clean_rear_left": ^"Upstairs/Windows/RearWindow0",
	&"home_clean_rear_right": ^"Upstairs/Windows/RearWindow1",
}
const FLOORS: Dictionary[StringName, Vector3] = {
	&"home_clean_door": Vector3(.45, .006, -2.04),
	&"home_clean_stair": Vector3(-2.98, .006, -3.31),
	&"home_clean_landing": Vector3(-3.19, 3.637, 3.2),
}
const BAG: StringName = &"cleaning_bag"
var _targets: Dictionary[StringName, MeshInstance3D] = {}
var _areas: Dictionary[StringName, Interactable3D] = {}
var _markers: Dictionary[StringName, Label3D] = {}
var _mud: ImageTexture
var _damp: ImageTexture
var _salt: ImageTexture
var _activity: Wash
var _chest: TreasureChest
var _player: Player3D
var _room: Node3D


static func remaining(state: DialogueState, ids: Array) -> int:
	var count: int = 0
	for id: StringName in ids:
		if not state.is_set(id):
			count += 1
	return count


static func favour(state: DialogueState) -> String:
	if state.is_set(&"home_clean_reward"):
		return "The house is spotless, and the coins from the chest are in with our passage money."
	var glass: int = remaining(state, WINDOWS.keys())
	var mud: int = remaining(state, FLOORS.keys())
	if glass + mud == 0:
		return "All clean. Nell left us some coins in the chest by the front door."
	return "Nell offered us a little money if we finish the house.\nUpstairs windows left: %d\nMuddy patches by the stairs left: %d" % [glass, mud]


func _ready() -> void:
	_room = get_parent() as Node3D
	_player = _room.get_node_or_null(^"../Player") as Player3D
	if _player == null:
		return
	_chest = _room.get_node(^"Dressing/Entrance/SeaChest") as TreasureChest
	Game.dialogue.flag_changed.connect(_changed)
	Game.dialogue.restored.connect(_refresh)
	_room.visibility_changed.connect(_refresh)
	_refresh()


func _changed(id: StringName, _value: int) -> void:
	if id in [&"has_cleaning_bag", &"home_island_map", &"home_cottage_visit"] or id in _targets:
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
	var marker: Label3D = Label3D.new()
	marker.text = "✦"
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.modulate = Color("ffda79")
	marker.outline_modulate = Color("634222")
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.font_size = 58
	marker.visible = false
	area.add_child(marker)
	_markers[id] = marker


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
		var dirty: bool = visited and not Game.dialogue.is_set(id)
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
	_chest.locked = not Game.dialogue.is_set(&"home_island_map") \
			or remaining(Game.dialogue, WINDOWS.keys()) + remaining(Game.dialogue, FLOORS.keys()) > 0
	set_process(inside and owns)


func _process(_delta: float) -> void:
	var show_marks: bool = _player.controls_enabled and _equipped(_player)
	for id: StringName in _areas:
		var area: Interactable3D = _areas[id]
		var marker: Label3D = _markers[id]
		var gap: Vector3 = _player.global_position - area.global_position
		marker.visible = show_marks and area.enabled and absf(gap.y) < 2.0 and gap.length() < 5.5
		if marker.visible:
			marker.position.y = .05 * sin(Time.get_ticks_msec() * .003) + (.45 if id in WINDOWS else -.42)


func _use(player: Player3D, tool: HandTool, id: StringName) -> void:
	if tool.id != BAG or _activity != null or not _areas[id].enabled or get_tree().paused:
		return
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
	_activity = Wash.new()
	_activity.layer = 70
	_activity.process_mode = Node.PROCESS_MODE_ALWAYS
	_activity.pane = _targets[id]
	var mode: ProcessMode = _activity.pane.process_mode
	_activity.pane.process_mode = Node.PROCESS_MODE_ALWAYS
	_activity.brush = id in FLOORS
	_activity.introductory = id in [&"home_clean_kitchen", &"home_clean_door"]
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
	if success:
		Game.dialogue.set_flag(id)
		# Paid here, as the job is done: a load sets the flag and pays nothing.
		Game.crafts.grant(Crafts.CLEANING, id, 1.0, _targets[id].global_position + Vector3.UP * 0.5)
	else:
		_refresh()
