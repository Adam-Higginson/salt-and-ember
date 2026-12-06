extends SceneTree

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	await process_frame
	var scene: Node = (load("res://scenes/prototype/islands/duel_arena.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i: int in 150:
		await physics_frame
	root.get_node("Game").call("set_look", 1)
	for i: int in 60:
		await physics_frame
	var face: Node = scene.get_node("Player/Model/ShapeFace")
	print("FACE meshes=", face.get("_meshes"), " rig=", face.get("_rig") != null)
	var cam: Camera3D = Camera3D.new()
	root.add_child(cam)
	cam.fov = 14.0
	cam.global_position = Vector3(0.5, 1.45, 11.0)
	cam.look_at(Vector3(0, 1.33, 14))
	cam.make_current()
	for mood: String in ["", "joy", "angry", "surprised", "sorrow"]:
		face.call("express", StringName(mood))
		for i: int in 40:
			await process_frame
		if mood == "":
			face.call("blink")
			for i: int in 5:
				await process_frame
		var name: String = "blink" if mood == "" else mood
		root.get_viewport().get_texture().get_image().save_png("%s/fg_%s.png" % ["$SCRATCH", name])
		print("FACE ", name, " lid=", face.get("lid"), " w=", face.get("weights"))
	quit()
