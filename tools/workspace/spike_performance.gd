@tool
extends EditorScript
## Spike (c) for the Direct area (#351): play a performance on every character
## in the open scene, through a double ([PerformancePreview]), then stop, and
## check the real one and the scene are as they were. Takes pictures along the
## way, as the monitor would see it.
##
## Open home_waters (you and your twin) or ship (the heron's borrowed clips),
## then File > Run. The scene is only read and never saved.
## Output: res://.godot/salt_ember/spike/<scene>/performance.log and *.png.


func _run() -> void:
	var root: Node3D = EditorInterface.get_edited_scene_root() as Node3D
	if root == null:
		printerr("Open a 3D scene first.")
		return
	var job: Job = Job.new()
	job.root = root
	EditorInterface.get_base_control().add_child(job)


## The work, as a node so it can wait while the clips play.
class Job extends Node:
	signal finished

	const Report: GDScript = preload("res://tools/workspace/spike_report.gd")
	## Clips to try, in order; the first two a character has are played. The
	## crew's own are lower case or numbered.
	const TRIED: Array[StringName] = [&"Sitting_Idle", &"walk", &"Walk", &"Idle_02",
			&"Idle_03", &"Idle"]

	var root: Node3D
	var _report: RefCounted


	func _ready() -> void:
		_work()


	func _work() -> void:
		_report = Report.new("performance")
		var found: Array[Node3D] = _figures()
		_say("scene %s, %d characters, unsaved before: %s" % [
				root.scene_file_path, found.size(), EditorInterface.get_unsaved_scenes()])
		var preview: PerformancePreview = PerformancePreview.new()
		add_child(preview)
		var picture: ShotPicture = ShotPicture.new(Vector2i(640, 360))
		add_child(picture)
		picture.frames_to_wait = 2
		for figure: Node3D in found:
			await _try(preview, picture, figure)
		_say("unsaved scenes after: %s" % [EditorInterface.get_unsaved_scenes()])
		_say("done")
		finished.emit()
		queue_free()


	func _try(preview: PerformancePreview, picture: ShotPicture, figure: Node3D) -> void:
		var name: String = String(root.get_path_to(figure)).replace("/", "_")
		var animator: Node = _animator_of(figure)
		var pose: ShotPose = _looking_at(figure)
		var world: World3D = root.get_world_3d()
		_report.call("keep", await picture.take(world, pose), "%s_before" % name)
		var from: int = Time.get_ticks_usec()
		var shown: bool = preview.show_on(figure, animator)
		_say("%s (%s): double %s in %.0f ms" % [name, figure.get_class(),
				"built" if shown else "NOT built", (Time.get_ticks_usec() - from) / 1000.0])
		if not shown:
			return
		var clips: PackedStringArray = preview.clips()
		_say("  %d clips: %s" % [clips.size(), ", ".join(clips)])
		var played: int = 0
		for clip: StringName in TRIED:
			if played == 2 or not preview.play(clip):
				continue
			played += 1
			await get_tree().create_timer(0.3).timeout
			var first: Array[Transform3D] = _bones(preview.double_node())
			await get_tree().create_timer(0.6).timeout
			_say("  %s: %d of %d bones moved in 0.6 s, current %s" % [clip,
					_moved(first, _bones(preview.double_node())), first.size(),
					_animator_state(preview.double_node())])
			_report.call("keep", await picture.take(world, pose), "%s_%s" % [name, clip])
		from = Time.get_ticks_usec()
		preview.stop()
		_say("  stopped in %.1f ms" % ((Time.get_ticks_usec() - from) / 1000.0))
		await get_tree().process_frame
		_report.call("keep", await picture.take(world, pose), "%s_after" % name)


	# Every CharacterModel, and the model of everyone else with an Animator (the
	# heron's is two nodes down, at Model/Meshy).
	func _figures() -> Array[Node3D]:
		var found: Array[Node3D] = []
		for node: Node in root.find_children("*", "Node3D", true, false):
			if node is CharacterModel:
				found.append(node as Node3D)
		for node: Node in root.find_children("Animator", "Node", true, false):
			var figure: Node3D = PerformancePreview.figure_in(node.get_parent())
			if figure != null and not found.has(figure):
				found.append(figure)
		return found


	# The Animator of the person the figure belongs to, if they have one.
	func _animator_of(figure: Node3D) -> Node:
		var person: Node = figure.get_parent()
		for level: int in 2:
			if person == null:
				break
			if person.has_node("Animator"):
				return person.get_node("Animator")
			person = person.get_parent()
		return null


	# A pose just in front of the character, looking at its chest.
	func _looking_at(figure: Node3D) -> ShotPose:
		var feet: Vector3 = figure.global_position
		var front: Vector3 = -figure.global_basis.z.normalized()
		var eye: Vector3 = feet + front * 2.6 + Vector3.UP * 1.3
		return ShotPose.new(Transform3D(Basis.looking_at(feet + Vector3.UP * 0.8 - eye),
				eye), 45.0)


	func _bones(double: Node3D) -> Array[Transform3D]:
		var poses: Array[Transform3D] = []
		var skeletons: Array[Node] = double.find_children("*", "Skeleton3D", true, false)
		if skeletons.is_empty():
			return poses
		var skeleton: Skeleton3D = skeletons[0] as Skeleton3D
		for bone: int in skeleton.get_bone_count():
			poses.append(skeleton.get_bone_pose(bone))
		return poses


	func _moved(first: Array[Transform3D], second: Array[Transform3D]) -> int:
		var moved: int = 0
		for i: int in mini(first.size(), second.size()):
			if not first[i].is_equal_approx(second[i]):
				moved += 1
		return moved


	func _animator_state(double: Node3D) -> String:
		for node: Node in double.find_children("*", "AnimationPlayer", true, false):
			var player: AnimationPlayer = node as AnimationPlayer
			if player.current_animation != "":
				return "%s at %.2f s, playing %s" % [player.current_animation,
						player.current_animation_position, player.is_playing()]
		return "nothing playing"


	func _say(text: String) -> void:
		_report.call("note", text)
