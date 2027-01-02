extends SceneTree
## Photographs the way from the Maw's teeth to the cistern and back, in the whole dungeon (#1180):
##   py tools/quiet/godot.py --path . --resolution 1280x720 --fixed-fps 30 \
##       -s res://tools/gullet/route_shots.gd -- --out <folder outside the repo> [--signs]
## --signs photographs instead what stirs before anybody has met it.

const SCENE: String = "res://scenes/prototype/great_mooring/expedition.tscn"

var _lens: Camera3D
var _out: String = ""
var _player: CharacterBody3D
var _rig: Node3D


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[args.find("--out") + 1]
	_shoot.call_deferred()


func _shoot() -> void:
	var trial: Node = (load(SCENE) as PackedScene).instantiate()
	var signs: bool = args_have("--signs")
	trial.set(&"preview", "vault" if signs else "swallow")
	root.add_child(trial)
	current_scene = trial
	_player = trial.get_node(^"Player") as CharacterBody3D
	_rig = _player.find_child("CameraRig", true, false) as Node3D
	await _wait(60)
	if signs:
		await _signs(trial)
		quit()
		return
	await _from("passage", Vector3(-15.5, -8.95, 107.5), Vector3(0, 0, 1))
	await _from("grille", Vector3(-14.9, -8.95, 103.5), Vector3(-1, 0, -0.7))
	await _from("well", Vector3(-16.6, -8.95, 114.5), Vector3(-1, 0, 0))
	await _from("aboard", Vector3(-21.3, -8.9, 114.5), Vector3(-1, 0, -0.5), 20)
	for i: int in 5:
		await _wait(58)
		await _keep("ride_%d" % i)
	await _wait(60)
	await _from("foot", _player.global_position, Vector3(0, 0, -1))
	await _from("causeway", Vector3(-21.5, -49.95, 101.0), Vector3(0, 0, -1))
	await _from("gate", Vector3(-21.5, -49.95, 90.5), Vector3(0, 0, -1))
	await _from("back", Vector3(-21.5, -49.95, 94.0), Vector3(0, 0, 1))
	quit()


func args_have(what: String) -> bool:
	return OS.get_cmdline_user_args().has(what)


func _signs(trial: Node) -> void:
	var flags: Dictionary = trial.get(&"flags")
	# The black stair first, since it is only ever once.
	await _from("stair_0", Vector3(11.2, -1.0, 92.0), Vector3(0, -0.5, 1), 10)
	# From over their head, where whoever is walking down will have it in front of them.
	_eye(Vector3(11.3, -2.6, 97.0), Vector3(10.6, -8.4, 106.0))
	_player.global_position = Vector3(11.9, -2.2, 95.2)
	for i: int in 6:
		await _wait(24)
		await _keep("stair_%d" % (i + 1))
	_eye()
	flags.erase("stair")
	flags.erase("culvert")
	await _from("pool_0", Vector3(31.0, -2.5, 85.6), Vector3(-0.1, -0.55, -1), 50)
	for i: int in 4:
		await _wait(32)
		await _keep("pool_%d" % (i + 1))
	flags["culvert"] = true
	await _from("chain_0", Vector3(-19.0, 6.05, 86.0), Vector3(-0.1, 0.5, -1), 20)
	_eye(Vector3(-18.0, 8.0, 87.0), Vector3(-20.7, 15.0, 75.4))
	await _wait(65)
	for i: int in 3:
		await _wait(8)
		await _keep("chain_%d" % (i + 1))


# A lens of its own at [param at], or the player's again.
func _eye(at: Vector3 = Vector3.ZERO, to: Vector3 = Vector3.ZERO) -> void:
	if _lens == null:
		_lens = Camera3D.new()
		_lens.fov = 65
		root.add_child(_lens)
	_lens.current = at != to
	if at != to:
		_lens.look_at_from_position(at, to)


func _from(title: String, at: Vector3, way: Vector3, frames: int = 45) -> void:
	_player.global_position = at
	_player.call(&"reset_motion")
	_player.reset_physics_interpolation()
	_player.call(&"face_towards", at + way)
	_rig.call(&"look_along", way)
	_rig.set(&"pitch", asin(way.normalized().y) if way.y != 0.0 else -0.2)
	await _wait(frames)
	await _keep(title)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _keep(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
