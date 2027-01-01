extends SceneTree
## Frames of one of the long arm's blows as the player sees it (#1180):
##   py tools/quiet/godot.py --path . --resolution 960x540 --fixed-fps 60 \
##       -s res://tools/gullet/arm_shots.gd -- --out <folder> --do slam|stuck|sweep

const TRIAL: String = "res://scenes/prototype/great_mooring/gullet_trial.tscn"


func _initialize() -> void:
	_shoot.call_deferred()


func _shoot() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[args.find("--out") + 1]
	var what: String = args[args.find("--do") + 1]
	var trial: Node = (load(TRIAL) as PackedScene).instantiate()
	root.add_child(trial)
	current_scene = trial
	trial.set_physics_process(false)
	var player: Node3D = trial.get_node(^"Player") as Node3D
	var fight: Node = trial.get_node(^"Gullet")
	player.global_position = Vector3(0, 0.05, 3.0)
	for i: int in 60:
		await process_frame
	var gone: Array[bool] = [true, false]
	fight.call(&"take_up", 2, gone)
	fight.set_physics_process(false)
	for i: int in 150:
		await process_frame
	if what == "sweep":
		fight.call(&"_throw_sweep")
	else:
		fight.call(&"_throw_limb", what == "stuck")
	var shot: int = 0
	for i: int in 190:
		# Out of the way just before it lands.
		if i == 62 and what == "stuck":
			player.global_position += Vector3(3.5, 0, 0)
		await process_frame
		if i % 10 == 5:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, what, shot])
			shot += 1
	quit()
