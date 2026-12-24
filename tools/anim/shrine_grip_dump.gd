extends Node
## Writes where every arm and finger bone is, through the pull at the old stone, for
## tools/anim/shrine_grip.py to close the hands on (#977). Run once with each twin as the player:
##
##     godot_console.exe --headless --path . res://tools/anim/shrine_grip_dump.tscn -- FOLDER boy
##
## It plays the night up to the pull, so it takes a minute or so.

const Night = preload("res://scripts/night/night.gd")
const Pull = preload("res://scripts/night/shrine_pull.gd")
const Shrine = preload("res://scripts/night/night_shrine.gd")

var _out: String
var _world: HomeWaters
var _night: Night
var _bones: PackedStringArray = []
var _now: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0]
	Engine.max_fps = 60
	LivePreview.protect_saves()
	_run.call_deferred(args[1])


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _run(body: String) -> void:
	_world = (load("res://scenes/prototype/intro/home_waters.tscn") as PackedScene).instantiate() \
			as HomeWaters
	_world.title.enabled = true
	_world.title.settle_seconds = 0.1
	_world.title.pullback_seconds = 0.4
	_world.title.lettering_fade = 0.05
	var walk: HomeWalk = _world.get_node(^"Walk") as HomeWalk
	walk.hold_seconds = 0.5
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	add_child(_world)
	_night = _world.get_node(^"Night") as Night
	_night.shrine.rescued.disconnect(_night._rescued)
	await _frames(4)
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.GIRL if body == "girl" else PlayerLook.Body.BOY)
	await walk.came_ashore
	await _frames(4)
	_night.shrine.begin()
	for i: int in 6000:
		if _night.shrine.stage == Shrine.ShrineBeat.PULL:
			break
		if i % 12 == 0:
			_tap(true)
		elif i % 12 == 6:
			_tap(false)
		await get_tree().process_frame
	_tap(false)
	print("stage ", _night.shrine.stage)
	if _night.shrine.stage != Shrine.ShrineBeat.PULL:
		get_tree().quit(1)
		return
	var pull: Pull = _night.shrine._pull
	pull.set_process(false)
	# The poses as recorded, without the grip laid over them.
	pull.gripping = false
	var rigs: Dictionary[String, Skeleton3D] = {}
	for who: String in ["Hero", "Clem"]:
		var body_of: CharacterModel = pull._bodies[who]
		rigs[who] = body_of.skeleton
	var first: Skeleton3D = rigs["Hero"]
	for bone: int in first.get_bone_count():
		var called: String = first.get_bone_name(bone)
		for part: String in ["Shoulder", "Arm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]:
			if called.contains(part):
				_bones.append(called)
				break
	var binds: Dictionary = {}
	for who: String in rigs:
		var rig: Skeleton3D = rigs[who]
		var mesh: MeshInstance3D = preload("res://scripts/night/shirt_seam.gd").body_of(rig)
		var skin: Skin = mesh.skin
		var bound: Dictionary = {}
		for i: int in skin.get_bind_count():
			var called: String = String(skin.get_bind_name(i))
			if called.is_empty():
				called = rig.get_bone_name(skin.get_bind_bone(i))
			bound[called] = _flat(skin.get_bind_pose(i))
		var parents: Dictionary = {}
		var rests: Dictionary = {}
		for called: String in _bones:
			var at: int = rig.find_bone(called)
			parents[called] = rig.get_bone_name(rig.get_bone_parent(at))
			rests[called] = _flat(rig.get_bone_rest(at))
		binds[who] = {"bind": bound, "parent": parents, "rest": rests}
		rig.skeleton_updated.connect(_see.bind(who, rig, pull))
	var shots: Dictionary = {}
	for shot: StringName in [&"catch", &"brace", &"hold", &"free"]:
		for loose: int in (1 if shot == &"free" else 2):
			pull.rest_on(shot)
			pull.give = float(loose)
			var frames: Array = []
			var length: float = pull._take.length
			for i: int in roundi(length * 30.0) + 1:
				pull.wind(minf(i / 30.0, length))
				await _frames(2)
				frames.append(_now.duplicate(true))
			shots[String(shot) + ("_loose" if loose == 1 else "")] = frames
	var file: FileAccess = FileAccess.open("%s/dump_%s.json" % [_out, body], FileAccess.WRITE)
	file.store_string(JSON.stringify({"bones": _bones, "who": binds, "shots": shots}))
	file.close()
	print("DUMPED ", body)
	get_tree().quit()


func _tap(down: bool) -> void:
	var press: InputEventAction = InputEventAction.new()
	press.action = &"interact"
	press.pressed = down
	Input.parse_input_event(press)


func _see(who: String, rig: Skeleton3D, pull: Pull) -> void:
	var home: Transform3D = pull._home
	var into: Transform3D = home.affine_inverse() * rig.global_transform
	var posed: Dictionary = {}
	for called: String in _bones:
		posed[called] = _flat(rig.get_bone_global_pose(rig.find_bone(called)))
	if not _now.has(who):
		_now[who] = {}
	_now[who] = {"rig": _flat(into), "pose": posed}


func _flat(at: Transform3D) -> Array:
	var b: Basis = at.basis
	var o: Vector3 = at.origin
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, o.x, o.y, o.z]
