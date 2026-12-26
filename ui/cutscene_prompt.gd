class_name CutscenePrompt
extends CanvasLayer
## The words at the bottom of the screen while a cutscene waits for the
## player: "[E] Take his hand", or "Press any button". They come in gently a
## moment after the wait begins, then breathe, so a quiet scene has a beat
## to itself before it asks for anything.
##
## Display only: [WaitCues] says when to show it and what it says.

## How long after the wait begins the words start to appear, in seconds.
@export var delay_seconds: float = 1.2
## How long they take to fade in and out, in seconds.
@export var fade_seconds: float = 0.8
## How dim the words get as they breathe: 1 doesn't dim at all.
@export_range(0.0, 1.0) var breathe_to: float = 0.55
## How far the words move up while [member raised], in the screen's own units.
@export var raise_by: float = 42.0

## Whether the words sit higher than usual, clear of the dialogue box:
## somebody is speaking while the scene waits for the player.
var raised: bool = false:
	set(value):
		if raised == value:
			return
		raised = value
		_place()

## Whether a prompt is up (or on its way up).
var is_prompting: bool:
	get:
		return _prompting
## Whose button names to show: the last device used.
var device: ActionPrompt.Device:
	get:
		return _device

var _prompting: bool = false
# What is up, to be written again if the player changes device while it's showing.
var _words: String = ""
var _names_interact: bool = false
var _asks: StringName = &"interact"
var _tween: Tween = null
var _device: ActionPrompt.Device = ActionPrompt.Device.KEYBOARD_MOUSE

## Where the words usually sit: their top and bottom edges.
var _rest_top: float = 0.0
var _rest_bottom: float = 0.0

@onready var _label: Label = %Words


func _ready() -> void:
	_rest_top = _label.offset_top
	_rest_bottom = _label.offset_bottom
	_label.modulate.a = 0.0
	# It may have been raised before it was in the tree.
	_place()
	hide()


func _input(event: InputEvent) -> void:
	var before: ActionPrompt.Device = _device
	# Only a press says which device is in hand: letting a key go doesn't.
	if (event is InputEventKey or event is InputEventMouseButton) \
			and event.is_pressed() and not event.is_echo():
		_device = ActionPrompt.Device.KEYBOARD_MOUSE
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(
			(event as InputEventJoypadMotion).axis_value) > ActionPrompt.STICK_THRESHOLD):
		_device = ActionPrompt.Device.PAD
	if _device != before and _prompting and _names_interact:
		_label.text = prompt_text(_words, true, _device, _asks)


## Shows [param words] after a moment. With [param names_interact], the
## Interact button's name goes first: "[E] Take his hand". [param asks] is the
## action to name, if it isn't Interact.
func show_prompt(words: String, names_interact: bool = false, asks: StringName = &"interact") -> void:
	_prompting = true
	_words = words
	_names_interact = names_interact
	_asks = asks
	# The HUD has been watching since before this prompt was made.
	var hud: ActionPrompt = get_tree().get_first_node_in_group(&"hud_actions") as ActionPrompt
	if hud != null:
		_device = hud.device
	_label.text = prompt_text(words, names_interact, _device, asks)
	_label.modulate.a = 0.0
	show()
	_tween = _new_tween()
	_tween.tween_interval(delay_seconds)
	_tween.tween_property(_label, "modulate:a", 1.0, fade_seconds)
	_tween.tween_callback(_breathe)


## Shows [param words] after what pushes you forward: "[W] Row to the beacon".
func show_push(words: String) -> void:
	var push: String = "Left Stick" if _device == ActionPrompt.Device.PAD \
			else ActionPrompt.button_name(&"move_up", ActionPrompt.Device.KEYBOARD_MOUSE)
	show_prompt("[%s] %s" % [push, words])


## Fades the words away.
func hide_prompt() -> void:
	if not _prompting:
		return
	_prompting = false
	_tween = _new_tween()
	_tween.tween_property(_label, "modulate:a", 0.0, fade_seconds * 0.5)
	_tween.tween_callback(hide)


## What's written on the screen now, or "" when nothing is.
func shown_text() -> String:
	return _label.text if _prompting else ""


## The words of a prompt: [param words], after the Interact button's name on
## device [param on] if [param names_interact].
static func prompt_text(words: String, names_interact: bool, on: ActionPrompt.Device,
		asks: StringName = &"interact") -> String:
	if not names_interact:
		return words
	return "[%s] %s" % [ActionPrompt.button_name(asks, on), words]


# Puts the words where they belong: higher while raised.
func _place() -> void:
	if not is_node_ready():
		return
	var lift: float = raise_by if raised else 0.0
	_label.offset_top = _rest_top - lift
	_label.offset_bottom = _rest_bottom - lift


# Dims and brightens the words for as long as they're up.
func _breathe() -> void:
	if not _prompting:
		return
	_tween = _new_tween()
	_tween.set_loops()
	_tween.tween_property(_label, "modulate:a", breathe_to, 1.1).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_label, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)


func _new_tween() -> Tween:
	if _tween != null:
		_tween.kill()
	return create_tween()
