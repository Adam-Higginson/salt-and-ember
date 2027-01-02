extends Node
## Drive the packaged opening from outside the pack. No test code ships with the game.

## Seconds of play allowed to reach the beach, loading included.
const PATIENCE: float = 240.0
const Watch = preload("res://scripts/first_voyage/lantern_watch.gd")

var _stage: String = "boot"


func _ready() -> void:
	var tree: SceneTree = get_tree()
	tree.create_timer(PATIENCE).timeout.connect(_timeout)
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
	_stage = "loading the first voyage"
	while flow.current != &"first_voyage" or not flow.scene is Watch:
		await tree.process_frame
	var film: Watch = flow.scene as Watch
	_stage = "the opening film"
	film.cards.skip()
	# The player's first control: the spyglass.
	while not film.looking:
		await tree.process_frame
	_stage = "the lantern going over the reef"
	film._lower()
	var voyage: Watch.Morning = film.voyage as Watch.Morning
	while not voyage.shoal.glass.current:
		await tree.process_frame
	var skip: InputEventAction = InputEventAction.new()
	skip.action = &"skip_cutscene"
	skip.pressed = true
	film._input(skip)
	_stage = "the twins' talk in the den"
	while not voyage._ready_to_play:
		if film.departure.talk.choices_waiting() > 0:
			film.departure.talk.press()
		elif film.departure.talk.is_cutscene():
			film.departure.talk.skip()
		await tree.process_frame
	print("Reached play in the first voyage")
	tree.quit()


func _timeout() -> void:
	push_error("Export stalled at %s" % _stage)
	get_tree().quit(1)
