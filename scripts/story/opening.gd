class_name Opening
extends Node
## How the game begins: with a cutscene (the script [member cutscene],
## [code]data/dialogue/intro.dlg[/code]). It opens on the title over the
## dark sea, and waits for a button.
##
## A new voyage then asks who you are, a boy or a girl (the script's
## [code]@who_are_you[/code], see [ChoiceCues]), and goes under: the rescue,
## and you wake by your bunk at night with the storm outside, the lantern
## across the room and the captain standing over you. Then the ship is yours.
##
## With a saved voyage, the title asks whether to carry it on or start a new
## one (the script can tell there's one by asking [constant SAVED_FACT]).
## Carried on, it's as whoever you were: the lantern welcomes you back, then
## its day ("Day 3. Morning"). The save is only loaded once that's chosen
## ([VoyageCues] hears the script's [code]@continue_voyage[/code]), in the
## dark after the cutscene, so a new voyage has nothing to undo. A new
## voyage leaves the old save until you next sleep, which replaces it.
##
## A voyage saved after reaching the island (#187) carries on there: the
## title, then the cove, on deck at anchor.
##
## Set [member skip] to start straight on deck instead (tests and tools do).
## Or open on the dark deck, the ship asleep, with [member awakening]'s
## Start Here (#249), or in the water as the ship finds you, with
## [member ship_finds_you]'s (#231): the opening stands aside for either.

## Emitted when the opening's over and you can move.
signal finished
## Emitted when a voyage saved at the island carries on there, just before
## the game goes to [member island_scene].
signal went_ashore

## What a script asks to know whether a saved voyage is being carried on:
## [code]? saved_voyage[/code].
const SAVED_FACT: StringName = &"saved_voyage"

## Where a voyage saved after reaching the island carries on.
const ISLAND_SCENE: String = "res://scenes/prototype/islands/cove.tscn"

## The scene a voyage saved at the island carries on in. Empty stays here
## (tests hear [signal went_ashore] instead).
@export var island_scene: String = ISLAND_SCENE
## Start straight away, with no opening.
@export var skip: bool = false
## The player who wakes.
@export var player: Player3D
## The ship they wake aboard.
@export var ship: Ship
## The ship coming alive (#249). If it starts here, there's no opening.
@export var awakening: ShipAwakening
## The ship finding you (#231). If it starts here, there's no opening.
@export var ship_finds_you: ShipFindsYou
## Where they wake, in the ship's space: by their bunk.
@export var wake_spot: Vector3 = Vector3(3.6, 1.05, 13.45)
## The cutscene the game opens with: a file in data/dialogue.
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var cutscene: StringName = &"intro"
## The section of the cutscene to begin at. Set it to a later section's
## name to open the game on that beat while you're tuning it.
@export_custom(PROPERTY_HINT_NONE, "story:section@cutscene")
var start_section: StringName = DialogueTree.START
## Whether to carry on a saved voyage, if there is one.
@export var load_save: bool = true
## How long a saved voyage's title holds before the fade, in seconds.
@export var title_seconds: float = 2.5

## Whether the opening is playing.
var is_playing: bool:
	get:
		return _playing

## Tests can record the destination without changing the test runner's scene.
var changer: Callable = Callable()

var _playing: bool = false

@onready var _fade: ScreenFade = $ScreenFade
## Hears the title choose to carry on. Optional, like the conversation.
@onready var _voyage: VoyageCues = get_node_or_null("VoyageCues") as VoyageCues


func _ready() -> void:
	if skip or player == null or ship == null:
		return
	if awakening != null and awakening.start_here:
		return
	if ship_finds_you != null and ship_finds_you.start_here:
		return
	_playing = true
	# Black from the very first frame, before anything is seen.
	_fade.cover_now()
	_play.call_deferred()


func _play() -> void:
	player.controls_enabled = false
	player.global_position = ship.to_global(wake_spot)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	# Look aft, over your shoulder: your bunk, the stove, the stern windows.
	player.camera_rig.yaw = ship.global_rotation.y + PI
	var spirit: LanternSpirit = player.get_node_or_null("LanternSpirit") as LanternSpirit
	if spirit != null:
		spirit.snap_to_player()
	var saved: Dictionary = SaveGame.read() if load_save else {}
	var has_save: bool = not saved.is_empty()
	var time: TimeOfDay = get_tree().get_first_node_in_group(&"time_of_day") as TimeOfDay
	Game.dialogue.set_fact(SAVED_FACT, func() -> int: return 1 if has_save else 0)
	if _voyage != null:
		_voyage.continued = false
		_voyage.started_again = false
	var played: bool = await _play_cutscene()
	if has_save and played and _voyage != null and _voyage.started_again:
		_playing = false
		player.controls_enabled = false
		Game.dialogue.remove_fact(SAVED_FACT)
		Game.new_game()
		if changer.is_valid():
			changer.call(OpeningFlow.FLOW_SCENE)
		else:
			get_tree().change_scene_to_file.call_deferred(OpeningFlow.FLOW_SCENE)
		return
	# With nothing to play the title with or nothing to hear its choice (a
	# bare test scene), a saved voyage just carries on.
	var chose_to_continue: bool = _voyage == null or _voyage.continued
	var carrying_on: bool = has_save and (chose_to_continue or not played)
	if carrying_on:
		# In the dark, once the title has gone.
		SaveGame.restore(saved, time, spirit, Game.dialogue, Game.pockets)
		Game.set_look(SaveGame.look_of(saved))
		if Game.dialogue.is_set(Bedside.ARRIVED_FLAG):
			await _carry_on_ashore(played)
			return
		await _carry_on(saved, time, played)
	elif not played:
		# Nothing to play it with (a bare test scene): just open your eyes.
		await _fade.fade_in()
	player.controls_enabled = true
	_playing = false
	if carrying_on and spirit != null:
		# A welcome back: see data/dialogue/moments.dlg.
		spirit.remark(&"returned")
	finished.emit()


# Plays the opening cutscene from the section asked for, and waits for it
# to end. Returns whether there was anything to play it with.
func _play_cutscene() -> bool:
	var conversation: Conversation = Conversation.find(self)
	if conversation == null:
		return false
	# Starting part-way in, there's no black to fade in from: just look.
	if start_section != DialogueTree.START:
		_fade.uncover_now()
	if not conversation.play(cutscene, player, start_section):
		return false
	if conversation.is_active():
		await conversation.ended
	return true


# A voyage saved at the island: say where, and go there. The cove opens in
# view, on deck at anchor.
func _carry_on_ashore(after_cutscene: bool) -> void:
	if after_cutscene:
		await get_tree().process_frame
	_fade.cover_now()
	await _fade.show_title("The island")
	await get_tree().create_timer(title_seconds).timeout
	_playing = false
	went_ashore.emit()
	if island_scene != "":
		get_tree().change_scene_to_file.call_deferred(island_scene)


# A saved voyage: say which day it is, then open your eyes.
func _carry_on(saved: Dictionary, time: TimeOfDay, after_cutscene: bool) -> void:
	if after_cutscene:
		# The cutscene left the screen black, and as it ended the fade began
		# to clear it: let that start, then take the screen back.
		await get_tree().process_frame
	_fade.cover_now()
	var morning: bool = time != null and time.is_morning()
	var day: int = saved.get("day", 1)
	await _fade.show_title("Day %d. %s" % [day, "Morning" if morning else "Night"])
	await get_tree().create_timer(title_seconds).timeout
	await _fade.fade_in()
