@tool
extends EditorScript
## Runs the three Direct spikes (#351) one after another on the open scene:
## shot pictures, performance preview, then looking through. About half a
## minute. Reads the scene only; never saves it.
## Output: res://.godot/salt_ember/spike/*.log and *.png.


func _run() -> void:
	var root: Node3D = EditorInterface.get_edited_scene_root() as Node3D
	if root == null:
		printerr("Open a 3D scene first.")
		return
	var job: Job = Job.new()
	job.root = root
	EditorInterface.get_base_control().add_child(job)


## Runs each spike's own job in turn.
class Job extends Node:
	const SPIKES: PackedStringArray = [
		"res://tools/workspace/spike_shot_pictures.gd",
		"res://tools/workspace/spike_performance.gd",
		"res://tools/workspace/spike_look_through.gd",
	]

	var root: Node3D


	func _ready() -> void:
		_work()


	func _work() -> void:
		for path: String in SPIKES:
			var spike: GDScript = load(path) as GDScript
			var inner: GDScript = spike.get_script_constant_map()["Job"]
			var job: Node = inner.new()
			job.set(&"root", root)
			var done: Signal = Signal(job, &"finished")
			add_child(job)
			await done
		print("SPIKE all done")
		queue_free()
