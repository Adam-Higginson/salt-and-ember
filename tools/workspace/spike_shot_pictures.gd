@tool
extends EditorScript
## Spike (a) for the Direct area (#351): a picture of every shot in the open
## scene (Marker3D or Camera3D in group "shots"), plus every other Camera3D.
## Says how long each took and what it costs, and keeps the pictures.
##
## Open a 3D scene (home_waters is the heavy one), then File > Run
## (Ctrl+Shift+X). The scene is only read: nothing is added to it or saved.
## Output: res://.godot/salt_ember/spike/<scene>/shot_pictures.log and *.png.


func _run() -> void:
	var root: Node3D = EditorInterface.get_edited_scene_root() as Node3D
	if root == null:
		printerr("Open a 3D scene first.")
		return
	var job: Job = Job.new()
	job.root = root
	EditorInterface.get_base_control().add_child(job)


## The work, as a node so it can wait for frames to be drawn.
class Job extends Node:
	signal finished

	const Report: GDScript = preload("res://tools/workspace/spike_report.gd")

	var root: Node3D
	var _report: RefCounted
	var _frame_started: float = 0.0
	var _worst: float = 0.0


	func _ready() -> void:
		_work()


	func _work() -> void:
		_report = Report.new("shot_pictures")
		var shots: Array[Node3D] = _shots()
		var world: World3D = root.get_world_3d()
		var editor_camera: Camera3D = EditorInterface.get_editor_viewport_3d(0).get_camera_3d()
		_say("scene %s, %d cameras and shots, editor camera at %s" % [
				root.scene_file_path, shots.size(), editor_camera.global_position])
		var picture: ShotPicture = ShotPicture.new()
		add_child(picture)
		RenderingServer.viewport_set_measure_render_time(picture.view_rid(), true)
		var idle: float = await _worst_frame_ms(20)
		_say("idle editor, worst of 20 frames: %.1f ms" % idle)
		# Every whole frame from here to after the last save, so no work is missed.
		await get_tree().process_frame
		_frame_started = Time.get_ticks_usec() / 1000.0
		_worst = 0.0
		get_tree().process_frame.connect(_count_frame)
		for shot: Node3D in shots:
			var pose: ShotPose = ShotPose.of(shot)
			if pose == null:
				continue
			var from: float = Time.get_ticks_usec() / 1000.0
			var image: Image = await picture.take(world, pose)
			var total: float = Time.get_ticks_usec() / 1000.0 - from
			await get_tree().process_frame
			var cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(
					picture.view_rid())
			var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(
					picture.view_rid())
			var name: String = String(root.get_path_to(shot)).replace("/", "_")
			_say("%s (%s, fov %.0f, %.0f m from the editor camera): %.1f ms in all, readback %.1f ms, cpu %.2f ms, gpu %.2f ms" % [
					name, shot.get_class(), pose.fov,
					editor_camera.global_position.distance_to(pose.transform.origin), total,
					picture.last_readback_usec / 1000.0, cpu, gpu])
			_report.call("keep", image, name)
		# One more, for the frame the last save is in.
		await get_tree().process_frame
		get_tree().process_frame.disconnect(_count_frame)
		_say("worst frame while taking pictures: %.1f ms" % _worst)
		if not shots.is_empty():
			await _compare_frames(picture, world, shots[0])
			await _gizmos(picture, world, shots[0])
			await _formats(picture, world, shots[0])
		_say("unsaved scenes after: %s" % [EditorInterface.get_unsaved_scenes()])
		_say("done")
		finished.emit()
		queue_free()


	# Only what the scene saved: Terrain3D and the HUD make cameras of their own.
	func _shots() -> Array[Node3D]:
		var found: Array[Node3D] = []
		for node: Node in root.find_children("*", "Node3D", true, true):
			if node is Camera3D or (node is Marker3D and node.is_in_group(ShotCues.GROUP)):
				found.append(node as Node3D)
		return found


	func _say(text: String) -> void:
		_report.call("note", text)


	# Each editor frame while pictures are taken, their saving included.
	func _count_frame() -> void:
		var now: float = Time.get_ticks_usec() / 1000.0
		_worst = maxf(_worst, now - _frame_started)
		_frame_started = now


	# The longest of [param count] editor frames, in milliseconds.
	func _worst_frame_ms(count: int) -> float:
		var worst: float = 0.0
		var last: float = Time.get_ticks_usec() / 1000.0
		for frame: int in count:
			await get_tree().process_frame
			var now: float = Time.get_ticks_usec() / 1000.0
			worst = maxf(worst, now - last)
			last = now
		return worst


	# Whether one frame is enough, or the picture still changes with more.
	func _compare_frames(picture: ShotPicture, world: World3D, shot: Node3D) -> void:
		var pose: ShotPose = ShotPose.of(shot)
		picture.frames_to_wait = 1
		var one: Image = await picture.take(world, pose)
		picture.frames_to_wait = 4
		var four: Image = await picture.take(world, pose)
		picture.frames_to_wait = 1
		_say("1 frame against 4: %.2f%% of pixels differ" % _differing(one, four))


	# What the editor's gizmo layers would add to a picture.
	func _gizmos(picture: ShotPicture, world: World3D, shot: Node3D) -> void:
		var pose: ShotPose = ShotPose.of(shot)
		picture.layers = ShotPicture.GAME_LAYERS
		var without: Image = await picture.take(world, pose)
		picture.layers = 0xFFFFFFFF
		var all: Image = await picture.take(world, pose)
		picture.layers = ShotPicture.GAME_LAYERS
		_say("all layers against the game's: %.2f%% of pixels differ" % _differing(without, all))
		_report.call("keep", all, "with_editor_layers")


	# Size and time of saving and loading each picture format.
	func _formats(picture: ShotPicture, world: World3D, shot: Node3D) -> void:
		var image: Image = await picture.take(world, ShotPose.of(shot))
		for format: String in ["png", "webp"]:
			var path: String = Report.FOLDER.path_join("format.%s" % format)
			var from: int = Time.get_ticks_usec()
			var error: Error = image.save_png(path) if format == "png" else image.save_webp(path)
			var saved: float = (Time.get_ticks_usec() - from) / 1000.0
			from = Time.get_ticks_usec()
			var back: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			var loaded: float = (Time.get_ticks_usec() - from) / 1000.0
			_say("%s: %d bytes, saved in %.2f ms, loaded in %.2f ms (%s, %s)" % [
					format, FileAccess.get_file_as_bytes(path).size(), saved, loaded,
					error_string(error), back.get_size() if back != null else Vector2i.ZERO])


	func _differing(one: Image, other: Image) -> float:
		var changed: int = 0
		var total: int = one.get_width() * one.get_height()
		for y: int in one.get_height():
			for x: int in one.get_width():
				var a: Color = one.get_pixel(x, y)
				var b: Color = other.get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.06:
					changed += 1
		return 100.0 * changed / total
