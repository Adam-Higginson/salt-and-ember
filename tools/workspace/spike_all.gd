@tool
extends EditorScript
## Runs the Direct spikes (#351): on home_waters, shot pictures, performance
## preview and looking through; on the ship, the first two (the heron's
## borrowed clips). About two minutes. It opens the scenes itself, only reads
## them and never saves them.
##
## Open this script, then File > Run (Ctrl+Shift+X), and leave the editor alone
## until the Output says "SPIKE all done".
## Output: res://.godot/salt_ember/spike/<scene>/*.log and *.png.


func _run() -> void:
	print("SPIKE starting")
	EditorInterface.get_base_control().add_child(Job.new())


## Opens each scene and runs its spikes' own jobs in turn.
class Job extends Node:
	const PICTURES: String = "res://tools/workspace/spike_shot_pictures.gd"
	const PERFORMANCE: String = "res://tools/workspace/spike_performance.gd"
	const LOOKING: String = "res://tools/workspace/spike_look_through.gd"
	const RUNS: Dictionary[String, Array] = {
		"res://scenes/prototype/intro/home_waters.tscn": [PICTURES, PERFORMANCE, LOOKING],
		"res://scenes/prototype/ship.tscn": [PICTURES, PERFORMANCE],
	}


	func _ready() -> void:
		_work()


	func _work() -> void:
		for scene: String in RUNS:
			EditorInterface.open_scene_from_path(scene)
			# A heavy scene takes a while to settle: terrain, grass, models.
			await get_tree().create_timer(8.0).timeout
			var root: Node3D = EditorInterface.get_edited_scene_root() as Node3D
			if root == null or root.scene_file_path != scene:
				printerr("SPIKE could not open ", scene)
				continue
			for path: String in RUNS[scene]:
				await _run_one(path, root)
		print("SPIKE all done")
		queue_free()


	func _run_one(path: String, root: Node3D) -> void:
		var spike: GDScript = load(path) as GDScript
		var inner: GDScript = spike.get_script_constant_map()["Job"]
		var job: Node = inner.new()
		job.set(&"root", root)
		var done: Signal = Signal(job, &"finished")
		# Deferred, so a spike that finishes at once isn't missed.
		add_child.call_deferred(job)
		await done
