extends SceneTree
## Photographs the Gullet's trial from the two places its paintings were made from (#1180), beside
## the play camera's own view:
##   py tools/quiet/godot.py --path . --resolution 1254x626 --fixed-fps 30 \
##       -s res://tools/gullet/shots.gd -- --out <folder outside the repo> [--only awake] [--hud]

const TRIAL: String = "res://scenes/prototype/great_mooring/gullet_trial.tscn"

var _out: String = ""
var _lens: Camera3D


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[args.find("--out") + 1]
	_shoot.call_deferred(args)


func _shoot(args: PackedStringArray) -> void:
	var trial: Node = (load(TRIAL) as PackedScene).instantiate()
	root.add_child(trial)
	current_scene = trial
	var player: CharacterBody3D = trial.get_node(^"Player") as CharacterBody3D
	var fight: Node = trial.get_node(^"Gullet")
	trial.set_physics_process(false)
	if not args.has("--hud"):
		for layer: Node in trial.find_children("*", "CanvasLayer", true, false):
			if layer.get_parent() == trial.get_node(^"Hud3D") or layer.name == &"Hud3D":
				(layer as CanvasLayer).hide()
	player.global_position = Vector3(0, 0.05, 3.0)
	await _wait(5)
	var play: Camera3D = root.get_camera_3d()
	_lens = Camera3D.new()
	trial.add_child(_lens)
	_lens.fov = 47.0
	_lens.look_at_from_position(Vector3(0, 0.95, 8.0), Vector3(0, 0.95 + 20 * tan(deg_to_rad(8.4)), -12))
	await _wait(150)
	_lens.make_current()
	await _wait(20)
	await _keep("dormant")
	play.make_current()
	await _wait(20)
	await _keep("dormant_play")
	fight.set(&"is_first_look", false)
	fight.call(&"begin")
	_lens.look_at_from_position(Vector3(0, 0.95, 8.0), Vector3(0, 0.95 + 20 * tan(deg_to_rad(11.0)), -12))
	_lens.make_current()
	for i: int in 6:
		await _wait(13)
		await _keep("rise_%d" % i)
	# Held in its waiting pose for the picture.
	fight.set_physics_process(false)
	await _wait(75)
	await _keep("awake")
	play.make_current()
	await _wait(20)
	await _keep("awake_play")
	quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _keep(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
