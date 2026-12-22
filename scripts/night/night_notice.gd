extends CanvasLayer
## What a button does while a shot has the player's own HUD out of the way: the
## same small corner prompt as everywhere else. Where to go and what to do next
## is never written on the screen: somebody says it. Also the end card.

var _prompt: ActionPrompt
var _words: Label = Label.new()


func _ready() -> void:
	layer = 7
	_prompt = ActionPrompt.make()
	add_child(_prompt)
	# The purse makes room for the HUD's prompt, not for this one.
	_prompt.remove_from_group(&"hud_actions")
	add_child(_words)
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.anchor_top = 0.72
	_words.anchor_bottom = 0.92
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.theme_type_variation = &"HudLabel"


## Says that Interact does [param words], until [method clear].
func ask(words: String) -> void:
	_prompt.says = words


## The last words of a prototype, for [param seconds].
func end_card(line: String, seconds: float) -> void:
	_words.text = line
	await get_tree().create_timer(seconds, false).timeout
	_words.text = ""


func clear() -> void:
	if _prompt != null:
		_prompt.says = ""
