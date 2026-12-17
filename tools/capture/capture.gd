extends SceneTree
## Takes screenshots, and comparison sheets, of any scene with no editor, so
## any number of workers can run it at once. See "Seeing the game" in
## CLAUDE.md. It must run with rendering on: --headless draws nothing.
##
## Usage (Git Bash; everything after the lone "--" is this tool's):
##   C:\Godot\godot.exe --path . \
##       -s res://tools/capture/capture.gd -- \
##       --scene res://scenes/prototype/intro/home_waters.tscn \
##       --views HeroView,Camera --out C:/path/to/folder [options]
##
## Options:
##   --scene <res:// path>   the scene to load (required)
##   --out <folder>          absolute folder for the PNGs, outside the repo (required)
##   --views a,b,c           names (or paths) of Camera3D or Marker3D nodes in the scene.
##                           A Marker3D looks along its -Z axis; its "fov" metadata
##                           sets the field of view. "scene" means the scene's own camera.
##   --views-file <file>     a JSON file of views: [{"name": "x", "position": [0, 2, 5],
##                           "look_at": [0, 1, 0], "fov": 60}]. May be combined with --views.
##                           With neither, one shot is taken from the scene's own camera.
##   --settle <ticks>        physics ticks to wait before shooting (default 180)
##   --freeze                stop game time before shooting, so shots match each other
##   --toggle <node>:<prop>  a true/false property to shoot off, then on (repeatable).
##                           The sheet shows off as BEFORE and on as AFTER.
##   --sheet                 also build one labelled comparison sheet
##   --title <text>          the sheet's title
##   --reference <image|dir> a picture for the sheet's first column, or a folder of
##                           <view name>.png files, one per view
##   --size WxH              the size of the shots (default: the project's window,
##                           1440x810). Godot's own --resolution has no effect here:
##                           the project sets its own window size.
##   --set <node>:<prop>=<value>  set a property once, after the scene is ready and
##                           before settling (repeatable). The value is read as a
##                           Godot value (2, 0.5, true, Color(1, 0, 0)), else as text.
##   --vary <node>:<prop>=a,b,c  shoot every view at each value, one sheet column
##                           each (after settling; not with --toggle), 30 drawn
##                           frames after each value before its shots.
##   --hide-ui               hide every CanvasLayer (HUD, prompts, captions)
##   --fov <degrees>         the field of view for markers (default 60)
##   --cell-width <pixels>   how wide each picture is on the sheet (default 640)
##
## Prints one "CAPTURE: <path>" line per file. Exits 0 when done, 1 when a
## capture failed, 2 when the command line, scene or views were wrong.

const EXIT_FAILED: int = 1
const EXIT_USAGE: int = 2
## Frames drawn after each --vary value before its shots.
const VARY_FRAMES: int = 30
## Frames drawn after a view's camera is set, before its shot: for the
## terrain and the grass to be redrawn round it.
const TERRAIN_FRAMES: int = 40
## Nodes in this group draw themselves round the camera (the grass carpet):
## they keep running while the game is frozen.
const FOLLOWS_CAMERA_GROUP: StringName = &"follows_camera"

var _opts: CaptureOptions = null
var _scene: Node = null
## The node --vary changes, or null.
var _varied: Node = null


func _initialize() -> void:
	_run()


func _run() -> void:
	_opts = CaptureOptions.parse(OS.get_cmdline_user_args())
	var problems: PackedStringArray = _opts.errors.duplicate()
	if problems.is_empty():
		_check_environment(problems)
	if not problems.is_empty():
		_quit_with(EXIT_USAGE, problems)
		return
	var run_problems: PackedStringArray = []
	_scene = (load(_opts.scene) as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	var views: Array[CaptureView] = _read_views(run_problems)
	var toggles: Array[CaptureToggle] = CaptureToggle.resolve(_scene, _opts.toggles, run_problems)
	_apply_sets(run_problems)
	if not _opts.vary.is_empty():
		var varied_path: String = _opts.vary["path"]
		_varied = CaptureToggle.find_node(_scene, varied_path)
		if _varied == null:
			run_problems.append("--vary: no node '%s' in the scene." % varied_path)
	if not run_problems.is_empty():
		_quit_with(EXIT_USAGE, run_problems)
		return
	if _opts.size != Vector2i.ZERO:
		DisplayServer.window_set_size(_opts.size)
		# The project scales by whole multiples of 480x270; this lets the
		# picture be exactly the size asked for.
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if _opts.hide_ui:
		for layer: Node in _scene.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = false
	await _settle()
	var shots: Dictionary = await _shoot_all(views, toggles, run_problems)
	if run_problems.is_empty():
		_write(views, toggles, shots, run_problems)
	_quit_with(EXIT_FAILED if not run_problems.is_empty() else 0, run_problems)


func _apply_sets(problems: PackedStringArray) -> void:
	for assignment: Dictionary in _opts.sets:
		var path: String = assignment["path"]
		var found: Node = CaptureToggle.find_node(_scene, path)
		if found == null:
			problems.append("--set: no node '%s' in the scene." % path)
			continue
		var text: String = assignment["value"]
		var property: String = assignment["property"]
		found.set(property, CaptureToggle.value_of(text))


func _check_environment(problems: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		problems.append("Rendering is off (--headless draws nothing). Run without --headless.")
	_opts.out_dir = CaptureNaming.normalise_dir(_opts.out_dir)
	var project: String = ProjectSettings.globalize_path("res://")
	if CaptureNaming.is_inside(_opts.out_dir, project):
		problems.append("--out is inside the repo (%s). Use a folder outside it." % project)
	if not ResourceLoader.exists(_opts.scene, "PackedScene"):
		problems.append("Scene not found: %s" % _opts.scene)
	elif not load(_opts.scene) is PackedScene:
		problems.append("Could not load scene: %s" % _opts.scene)


func _read_views(problems: PackedStringArray) -> Array[CaptureView]:
	var views: Array[CaptureView] = CaptureViews.from_nodes(_scene, _opts.view_names,
			_opts.fov, problems)
	if not _opts.views_file.is_empty():
		views.append_array(CaptureViews.from_file(_opts.views_file, _opts.fov, problems))
	var dup: String = CaptureViews.duplicate_error(views)
	if not dup.is_empty():
		problems.append(dup)
	return views


func _settle() -> void:
	for _tick: int in _opts.settle:
		await physics_frame
	if _opts.freeze:
		paused = true
		Engine.time_scale = 0.0
		# What draws itself round the camera has to keep doing so while the
		# game is frozen, or every view but the game's own shows it as it was
		# drawn for somewhere else: a Terrain3D's ground coarse (a slope
		# bulges metres out of place and hides what stands on it), the grass
		# carpet missing. Frozen time means nothing else about them moves.
		for terrain: Node in _terrains(root):
			terrain.process_mode = Node.PROCESS_MODE_ALWAYS
		for follower: Node in get_nodes_in_group(FOLLOWS_CAMERA_GROUP):
			follower.process_mode = Node.PROCESS_MODE_ALWAYS


## Takes every view in every state. Returns {state: {view name: Image}}.
func _shoot_all(views: Array[CaptureView], toggles: Array[CaptureToggle],
		problems: PackedStringArray) -> Dictionary:
	var scene_camera: Camera3D = root.get_camera_3d()
	var camera: Camera3D = Camera3D.new()
	# The project smooths cameras between physics ticks; with time stopped
	# that would leave the shot at the previous view.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(camera)
	for view: CaptureView in views:
		if view.use_scene_camera and scene_camera == null:
			problems.append("The scene has no current Camera3D for view 'scene'. "
					+ "Name a camera or marker, or use --views-file.")
			return {}
	var states: PackedStringArray = ["off", "on"] if not toggles.is_empty() else [""]
	if _varied != null:
		states = _opts.vary["values"]
	var shots: Dictionary = {}
	for state: String in states:
		for toggle: CaptureToggle in toggles:
			toggle.apply(state == "on")
		if _varied != null:
			var varied_property: String = _opts.vary["property"]
			_varied.set(varied_property, CaptureToggle.value_of(state))
			# Let lights, the sky's radiance and anything easing catch up.
			for _frame: int in VARY_FRAMES:
				await process_frame
		var taken: Dictionary = {}
		for view: CaptureView in views:
			var image: Image = await _shoot(view, camera, scene_camera)
			if image == null or image.is_empty():
				problems.append("No picture came back for view '%s'." % view.view_name)
				continue
			taken[view.view_name] = image
		shots[state] = taken
	return shots


func _shoot(view: CaptureView, camera: Camera3D, scene_camera: Camera3D) -> Image:
	if view.use_scene_camera:
		if scene_camera != null and is_instance_valid(scene_camera):
			scene_camera.make_current()
	else:
		camera.global_transform = view.world_transform()
		camera.fov = view.fov
		camera.near = view.near
		camera.far = view.far
		camera.make_current()
		# A Terrain3D draws its ground in full detail only round the camera
		# it follows, the game's own, so every terrain is told to follow
		# this one.
		for terrain: Node in _terrains(root):
			terrain.call(&"set_camera", camera)
			terrain.call(&"set_clipmap_target", camera)
			terrain.call(&"snap")
		for frame: int in TERRAIN_FRAMES:
			await process_frame
	# A couple of frames so the new view is drawn, then the one we want.
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## Every Terrain3D under [param node].
func _terrains(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	if node.is_class("Terrain3D"):
		found.append(node)
	for child: Node in node.get_children():
		found.append_array(_terrains(child))
	return found


func _write(views: Array[CaptureView], toggles: Array[CaptureToggle], shots: Dictionary,
		problems: PackedStringArray) -> void:
	var made: Error = DirAccess.make_dir_recursive_absolute(_opts.out_dir)
	if made != OK:
		problems.append("Could not create %s (error %d)." % [_opts.out_dir, made])
		return
	var run: String = CaptureNaming.run_id(Time.get_datetime_dict_from_system(),
			OS.get_process_id())
	var index: int = 0
	for state: String in shots:
		var taken: Dictionary = shots[state]
		# Varied values can slug to the same text (-1 and 1): number them.
		var label: String = "%d-%s" % [index, state] if _varied != null else state
		index += 1
		for view_name: String in taken:
			var image: Image = taken[view_name]
			var path: String = _opts.out_dir.path_join(
					CaptureNaming.image_name(_opts.scene, run, view_name, label))
			var saved: Error = image.save_png(path)
			if saved != OK:
				problems.append("Could not save %s (error %d)." % [path, saved])
			else:
				print("CAPTURE: ", path)
	if _opts.sheet:
		_write_sheet(views, toggles, shots, run, problems)


func _write_sheet(views: Array[CaptureView], toggles: Array[CaptureToggle], shots: Dictionary,
		run: String, problems: PackedStringArray) -> void:
	var states: Array = shots.keys()
	var headers: PackedStringArray = []
	var has_reference: bool = not _opts.reference.is_empty()
	if has_reference:
		headers.append("REFERENCE")
	for state: String in states:
		if _varied != null:
			headers.append("%s = %s" % [_opts.vary["property"], state])
		else:
			headers.append("SHOT" if state.is_empty() else ("BEFORE (OFF)" if state == "off"
					else "AFTER (ON)"))
	var names: PackedStringArray = []
	var rows: Array = []
	var shot_size: Vector2i = Vector2i.ZERO
	for view: CaptureView in views:
		names.append(view.view_name)
		var row: Array = []
		if has_reference:
			row.append(_load_reference(view.view_name))
		for state: String in states:
			var by_view: Dictionary = shots[state]
			var image: Variant = by_view.get(view.view_name, null)
			if image is Image and shot_size == Vector2i.ZERO:
				var found: Image = image
				shot_size = found.get_size()
			row.append(image)
		rows.append(row)
	var sheet: CaptureSheet = CaptureSheet.new()
	sheet.row_count = views.size()
	sheet.column_count = headers.size()
	sheet.cell_size = CaptureSheet.cell_for(shot_size, _opts.cell_width)
	for label: String in names:
		sheet.label_width = maxi(sheet.label_width,
				mini(CaptureFont.text_width(label, sheet.text_scale), 260))
	var image_out: Image = sheet.build(_title(), _caption(toggles, shot_size), headers,
			names, rows)
	var path: String = _opts.out_dir.path_join(CaptureNaming.sheet_name(_opts.scene, run))
	var saved: Error = image_out.save_png(path)
	if saved != OK:
		problems.append("Could not save %s (error %d)." % [path, saved])
	else:
		print("CAPTURE: ", path)


func _title() -> String:
	return _opts.title if not _opts.title.is_empty() else _opts.scene.get_file()


func _caption(toggles: Array[CaptureToggle], shot_size: Vector2i) -> String:
	var parts: PackedStringArray = [_opts.scene.get_file(), "%dx%d" % [shot_size.x, shot_size.y],
			"settle %d" % _opts.settle]
	if _opts.freeze:
		parts.append("frozen")
	for toggle: CaptureToggle in toggles:
		parts.append("toggle " + toggle.describe())
	for assignment: Dictionary in _opts.sets:
		parts.append("set %s:%s=%s" % [assignment["path"], assignment["property"],
				assignment["value"]])
	if _varied != null:
		parts.append("vary %s:%s" % [_opts.vary["path"], _opts.vary["property"]])
	return " | ".join(parts)


## Returns the reference picture for [param view_name], or null.
func _load_reference(view_name: String) -> Image:
	var ref: String = _opts.reference
	if DirAccess.dir_exists_absolute(ref):
		for ext: String in ["png", "jpg", "jpeg", "webp"]:
			var candidate: String = ref.path_join("%s.%s" % [view_name, ext])
			if FileAccess.file_exists(candidate):
				return Image.load_from_file(candidate)
		# A folder this tool wrote holds names like
		# capture_home-waters_20261217-110556-p30388_from-deck.png, so take any
		# file whose name ends with the view's, hyphens or underscores.
		# Match the way the names were written: CaptureNaming.slug lowercases
		# and hyphenates, so a view called HeroView is written ..._heroview.png
		# and comparing the raw name would never find it.
		var wanted: String = CaptureNaming.slug(view_name)
		for name: String in DirAccess.get_files_at(ref):
			var stem: String = CaptureNaming.slug(name.get_basename())
			if stem == wanted or stem.ends_with("-" + wanted):
				return Image.load_from_file(ref.path_join(name))
		return null
	if FileAccess.file_exists(ref):
		return Image.load_from_file(ref)
	return null


func _quit_with(code: int, problems: PackedStringArray) -> void:
	for problem: String in problems:
		printerr("CAPTURE ERROR: ", problem)
	quit(code)
