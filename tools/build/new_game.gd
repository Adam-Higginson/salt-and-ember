extends Node
## Drive the packaged opening from outside the pack. No test code ships with the game.

var _stage: String = "boot"


func _ready() -> void:
	var tree: SceneTree = get_tree()
	tree.create_timer(120.0).timeout.connect(_timeout)
	# Check the actual pack before the public fallback can hide a missing mix.
	for id: String in FoleyPreview.MIXES:
		var mix: AudioStream = FoleyPreview.recording(id)
		if mix == null or mix.get_length() <= 0.0:
			push_error("Missing or empty playtest sound: " + id)
			tree.quit(1)
			return
	print("Loaded %d playtest sounds" % FoleyPreview.MIXES.size())
	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	if tree.change_scene_to_file(main) != OK:
		tree.quit(1)
		return
	_stage = "loading the title"
	while not tree.current_scene is OpeningFlow:
		await tree.process_frame
	var flow: OpeningFlow = tree.current_scene as OpeningFlow
	while flow.current != &"title":
		await tree.process_frame
	var title: HomeTitle = (flow.scene as TitleWaters).title
	_stage = "New Game"
	var menu: VoyageMenu = title.voyage_menu
	var start: Button = menu.find_child("NewGame", true, false) as Button
	if start == null or start.disabled or not start.is_visible_in_tree():
		push_error("New Game is unavailable")
		tree.quit(1)
		return
	start.pressed.emit()
	_stage = "character choice"
	while not title.choice.is_open():
		await tree.process_frame
	title.choice.choose(PlayerLook.Body.BOY)
	_stage = "the legend"
	while flow.overture == null or flow.overture.part != &"legend":
		await tree.process_frame
	_stage = "making the island"
	while not flow.scene is HomeWaters:
		await tree.process_frame
	var home: HomeWaters = flow.scene as HomeWaters
	flow.overture.skip()
	_stage = "opening conversation"
	await home.title.started
	await tree.physics_frame
	if not home.walk.conversation.is_active():
		push_error("New Game did not reach the opening conversation")
		tree.quit(1)
		return
	print("Reached the opening conversation")
	tree.quit()


func _timeout() -> void:
	push_error("Export stalled at %s" % _stage)
	get_tree().quit(1)
