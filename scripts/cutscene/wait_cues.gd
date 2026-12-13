class_name WaitCues
extends CueHandler
## Pauses in a cutscene. [code]@wait 1.5[/code] holds the script for that
## many seconds. [code]@wait_for interact[/code] holds it until the player
## presses Interact, however long that takes: the scene waits for them.
## [code]@sync 34.70 13.45[/code] holds until the music is that far into its
## track, so the next cut lands where it was composed to rather than wherever
## the waits before it have drifted to. The second number is how long to hold
## instead when no music is playing.
## [code]@wait_for any[/code] waits for any key or button at all (a title
## screen). Words after either are shown as a prompt while it waits:
## [code]@wait_for interact Take his hand[/code]. While it waits for any
## button, the [BuildTag] shows which build this is in the corner.
##
## Skipping a cutscene passes straight through all of them.

## Where a wait's prompt is shown. Optional: without one it waits silently.
@export var prompt: CutscenePrompt
## Which build this is, shown in the corner while the script waits for any
## button: on the title. Optional.
@export var build_tag: BuildTag

## What the script is waiting for now: "interact", "any", or "" for nothing.
var _waiting_for: String = ""
## Whether it's been pressed since the script started waiting for it.
var _pressed: bool = false


func cues() -> Array[StringName]:
	return [&"wait", &"sync", &"wait_for"]


func _input(event: InputEvent) -> void:
	# The pause screen's buttons aren't "any button".
	if PauseScreen.claims(self, event):
		return
	if _waiting_for != "any" or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventJoypadButton \
			or event is InputEventMouseButton:
		_pressed = true
		get_viewport().set_input_as_handled()


func _perform(cue: StringName, args: PackedStringArray) -> void:
	var held: int = hold()
	if cue == &"wait":
		await pause(args[0].to_float(), held)
		release(held)
		return
	if cue == &"sync":
		var fallback: float = args[1].to_float() if args.size() > 1 else 0.0
		await _sync_to(args[0].to_float(), fallback, held)
		release(held)
		return
	_pressed = false
	_waiting_for = args[0]
	var words: String = " ".join(args.slice(1))
	if is_instance_valid(prompt) and not words.is_empty() and is_holding(held):
		prompt.show_prompt(words, args[0] == "interact")
	var on_title: bool = args[0] == "any" and is_instance_valid(build_tag) and is_holding(held)
	if on_title:
		build_tag.show_tag()
	while not _pressed and is_holding(held) and is_inside_tree():
		await get_tree().physics_frame
	_waiting_for = ""
	if is_instance_valid(prompt):
		prompt.hide_prompt()
	if on_title and is_instance_valid(build_tag):
		build_tag.hide_tag()
	release(held)


## Holds until the music is [param seconds] into its track.
##
## A cut timed by adding up waits drifts: the engine loses a moment to a hitch
## whenever a shot jumps somewhere new, and the waits that follow know nothing
## about it, so by the end of a long cutscene the picture can be seconds behind
## the music it was cut to. Pinning the start of each shot to the track instead
## means a lost moment costs that one shot and nothing after it.
##
## It returns at once when the music is already past that point, so a shot is
## never held back. With no music playing it holds for [param fallback]
## instead, which is what happens when one section is played on its own.
func _sync_to(seconds: float, fallback: float, held: int) -> void:
	while is_holding(held) and is_inside_tree():
		var at: float = _music_position(seconds)
		if at < 0.0:
			await pause(fallback, held)
			return
		if at >= seconds and not get_tree().paused:
			return
		await get_tree().physics_frame


## How far into its track the music is, or -1 when there is nothing to wait
## for: no music playing, a track whose recording is missing (the music lives
## in the art repository, so a clone without it plays silence), or a track too
## short to ever reach the point asked for. Each of those would otherwise hold
## the cutscene for ever.
func _music_position(seconds: float) -> float:
	var playing: Dictionary = Audio.now_playing()
	if not playing.has("music"):
		return -1.0
	var music: Dictionary = playing["music"]
	return position_in(music, seconds)


## Where [param music], as [method AudioService.now_playing] describes it, has
## reached, or -1 when it will never reach [param seconds]. Taken apart from
## the cue so each of those can be tested without a track playing.
static func position_in(music: Dictionary, seconds: float) -> float:
	if not music.has("position"):
		return -1.0
	var silent: bool = music.get("silent", false)
	if silent:
		return -1.0
	var length: float = music.get("length", 0.0)
	if length > 0.0 and length < seconds:
		return -1.0
	var at: float = music["position"]
	return at


func _on_pressed_while_held() -> void:
	if _waiting_for == "interact":
		_pressed = true
