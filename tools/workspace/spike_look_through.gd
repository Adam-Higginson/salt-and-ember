@tool
extends EditorScript
## Spike (b) for the Direct area (#351): looking through a shot in the 3D view
## at the game's 16:9 shape. Tries steering the editor's own camera, a frame
## drawn over the view, and Godot's own Preview (with its Pilot mode) on a
## Camera3D, and says what holds and what moves the view back.
##
## Open home_waters, then File > Run. It reads the scene, moves only the view
## and the Preview box, puts them back, and never saves.
## Output: res://.godot/salt_ember/spike/look_through.log and *.png.


func _run() -> void:
	var root: Node3D = EditorInterface.get_edited_scene_root() as Node3D
	if root == null:
		printerr("Open a 3D scene first.")
		return
	var job: Job = Job.new()
	job.root = root
	EditorInterface.get_base_control().add_child(job)


## The work, as a node so it can wait for frames.
class Job extends Node:
	signal finished

	const Report: GDScript = preload("res://tools/workspace/spike_report.gd")

	var root: Node3D
	var _report: RefCounted
	var _view: SubViewport
	var _camera: Camera3D
	var _panel: Control
	var _surface: Control
	var _frame: Control = null


	func _ready() -> void:
		_work()


	func _work() -> void:
		_report = Report.new("look_through")
		EditorInterface.set_main_screen_editor("3D")
		await _wait(0.5)
		_view = EditorInterface.get_editor_viewport_3d(0)
		_camera = _view.get_camera_3d()
		_panel = _view.get_parent().get_parent() as Control
		_surface = _find_surface(_panel)
		_say("view %s px, panel %s (%s), surface %s" % [_view.size, _panel.get_class(),
				_panel.size, _surface.get_path() if _surface != null else NodePath()])
		_describe_controls(_panel)
		var shot: Node3D = _a_shot()
		if shot == null:
			_say("no shot in this scene")
		else:
			await _steer(shot)
		var lens: Camera3D = _a_camera()
		if lens != null:
			await _preview(lens)
		if _frame != null:
			_frame.queue_free()
		if not EditorInterface.get_unsaved_scenes().is_empty():
			_say("the scene was marked unsaved, reloading it without saving")
			EditorInterface.reload_scene_from_path(root.scene_file_path)
		_say("done")
		finished.emit()
		queue_free()


	# 1. Point the editor's own camera through the shot and see whether it holds.
	func _steer(shot: Node3D) -> void:
		var pose: ShotPose = ShotPose.of(shot)
		var was: Transform3D = _camera.global_transform
		var was_fov: float = _camera.fov
		var seen: float = GameFrame.view_fov(pose.fov, Vector2(_view.size))
		_say("steer to %s (%s), shot fov %.1f, view fov %.1f for the 16:9 frame in %s" % [
				shot.name, shot.get_class(), pose.fov, seen, _view.size])
		_camera.global_transform = pose.transform
		_camera.fov = seen
		await _wait(1.0)
		_say("  after 1 s: held %s, fov %.1f" % [_at(pose), _camera.fov])
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(shot)
		await _wait(0.5)
		_say("  after selecting the shot: held %s, fov %.1f" % [_at(pose), _camera.fov])
		_draw_frame()
		await _wait(0.5)
		_keep_window("steer_with_frame")
		_report.call("keep", _view.get_texture().get_image(), "steer_view")
		# The first nudge a user would make: one notch of the mouse wheel.
		var wheel: InputEventMouseButton = InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = _surface.size / 2.0
		_surface.gui_input.emit(wheel)
		await _wait(1.0)
		var back: float = _camera.global_position.distance_to(was.origin)
		var from_shot: float = _camera.global_position.distance_to(pose.transform.origin)
		_say("  after one wheel notch: %.2f m from the shot, %.2f m from where the view was before (fov %.1f)" % [
				from_shot, back, _camera.fov])
		_keep_window("steer_after_wheel")
		_frame.queue_free()
		_frame = null
		_camera.global_transform = was
		_camera.fov = was_fov


	# 2. Godot's own Preview box, on a Camera3D, and its Pilot mode.
	func _preview(lens: Camera3D) -> void:
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(lens)
		await _wait(0.8)
		var box: CheckBox = _find_preview_box(_panel)
		if box == null:
			_say("no Preview box found")
			return
		_say("Preview box found, visible %s, text '%s'" % [box.is_visible_in_tree(), box.text])
		box.button_pressed = true
		await _wait(1.0)
		_say("  previewing %s: the view's camera node is %s" % [lens.name,
				_view.get_camera_3d().name])
		_keep_window("preview")
		_report.call("keep", _view.get_texture().get_image(), "preview_view")
		var original: Transform3D = lens.transform
		lens.position += lens.basis.x * 1.5
		await _wait(0.8)
		_keep_window("preview_camera_moved")
		lens.transform = original
		await _wait(0.5)
		var pilot: BaseButton = _find_pilot(_panel)
		if pilot == null:
			_say("  no Pilot button found")
		else:
			await _pilot(lens, pilot)
		box.button_pressed = false
		await _wait(0.5)
		_say("  Preview off again")


	func _pilot(lens: Camera3D, pilot: BaseButton) -> void:
		var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
		var history: UndoRedo = undo.get_history_undo_redo(undo.get_object_history_id(lens))
		var action: int = history.get_current_action()
		var before: Transform3D = lens.transform
		pilot.button_pressed = true
		await _wait(0.5)
		var wheel: InputEventMouseButton = InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = _surface.size / 2.0
		_surface.gui_input.emit(wheel)
		await _wait(1.0)
		_say("  piloting: camera moved %.2f m, %d undo actions added, unsaved %s" % [
				lens.position.distance_to(before.origin), history.get_current_action() - action,
				EditorInterface.get_unsaved_scenes()])
		_keep_window("pilot")
		pilot.button_pressed = false
		await _wait(0.3)
		while history.get_current_action() > action and history.has_undo():
			history.undo()
			await _wait(0.3)
		_say("  after undo: camera %.4f m from where it was" % lens.position.distance_to(
				before.origin))
		lens.transform = before


	func _at(pose: ShotPose) -> bool:
		return _camera.global_transform.origin.is_equal_approx(pose.transform.origin) \
				and _camera.global_transform.basis.is_equal_approx(pose.transform.basis)


	func _wait(seconds: float) -> void:
		await get_tree().create_timer(seconds).timeout


	func _say(text: String) -> void:
		_report.call("note", text)


	func _keep_window(name: String) -> void:
		var window: Viewport = EditorInterface.get_base_control().get_viewport()
		_report.call("keep", window.get_texture().get_image(), name)


	# A shot in the open scene: a Camera3D one if there is one.
	func _a_shot() -> Node3D:
		var marker: Node3D = null
		for node: Node in root.find_children("*", "Node3D", true, false):
			if not node.is_in_group(ShotCues.GROUP):
				continue
			if node is Camera3D:
				return node as Node3D
			if node is Marker3D and marker == null:
				marker = node as Node3D
		return marker


	func _a_camera() -> Camera3D:
		for node: Node in root.find_children("*", "Camera3D", true, false):
			if node.name == "OverYourShoulder":
				return node as Camera3D
		var cameras: Array[Node] = root.find_children("*", "Camera3D", true, false)
		return cameras[0] as Camera3D if not cameras.is_empty() else null


	# The game frame drawn over the view, without a plugin: a Control on the
	# viewport's panel.
	func _draw_frame() -> void:
		_frame = Control.new()
		_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(_frame)
		_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var area: Control = _frame
		_frame.draw.connect(func() -> void:
			var frame: Rect2 = GameFrame.rect_in(area.size)
			var shade: Color = Color(0.0, 0.0, 0.0, 0.55)
			area.draw_rect(Rect2(0.0, 0.0, area.size.x, frame.position.y), shade)
			area.draw_rect(Rect2(0.0, frame.end.y, area.size.x, area.size.y - frame.end.y), shade)
			area.draw_rect(Rect2(0.0, frame.position.y, frame.position.x, frame.size.y), shade)
			area.draw_rect(Rect2(frame.end.x, frame.position.y,
					area.size.x - frame.end.x, frame.size.y), shade)
			area.draw_rect(frame, Color(0.91, 0.54, 0.24), false, 2.0))
		_frame.queue_redraw()


	# The control the viewport gets its mouse input on.
	func _find_surface(panel: Control) -> Control:
		for child: Node in panel.get_children(true):
			var control: Control = child as Control
			if control != null and not control is SubViewportContainer \
					and not control.gui_input.get_connections().is_empty():
				return control
		return panel


	func _all_under(node: Node) -> Array[Node]:
		var found: Array[Node] = []
		for child: Node in node.get_children(true):
			found.append(child)
			found.append_array(_all_under(child))
		return found


	func _describe_controls(panel: Control) -> void:
		for node: Node in _all_under(panel):
			var button: BaseButton = node as BaseButton
			if button != null:
				var text: String = (button as Button).text if button is Button else ""
				_say("  button %s '%s' tooltip '%s'" % [button.get_class(), text,
						button.tooltip_text.replace("\n", " ")])


	func _find_preview_box(panel: Control) -> CheckBox:
		for node: Node in _all_under(panel):
			if node is CheckBox and (node as CheckBox).text.containsn("preview"):
				return node as CheckBox
		return null


	func _find_pilot(panel: Control) -> BaseButton:
		for node: Node in _all_under(panel):
			var button: BaseButton = node as BaseButton
			if button != null and button.tooltip_text.containsn("pilot"):
				return button
		return null
