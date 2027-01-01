extends SceneTree
## Photographs the way from the Maw's teeth to the cistern and back, in the whole dungeon (#1180):
##   py tools/quiet/godot.py --path . --resolution 1280x720 --fixed-fps 30 \
##       -s res://tools/gullet/route_shots.gd -- --out <folder outside the repo>

const SCENE: String = "res://scenes/prototype/great_mooring/expedition.tscn"

var _out: String = ""
var _player: CharacterBody3D
var _rig: Node3D


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[args.find("--out") + 1]
	_shoot.call_deferred()


func _shoot() -> void:
	var trial: Node = (load(SCENE) as PackedScene).instantiate()
	trial.set(&"preview", "swallow")
	root.add_child(trial)
	current_scene = trial
	_player = trial.get_node(^"Player") as CharacterBody3D
	_rig = _player.find_child("CameraRig", true, false) as Node3D
	await _wait(60)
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


func _from(title: String, at: Vector3, way: Vector3, frames: int = 45) -> void:
	_player.global_position = at
	_player.call(&"reset_motion")
	_player.reset_physics_interpolation()
	_player.call(&"face_towards", at + way)
	_rig.call(&"look_along", way)
	await _wait(frames)
	await _keep(title)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _keep(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
