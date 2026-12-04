@tool
class_name SeChoice
extends OptionButton
## One of a few things, chosen in plain words ("Fade in over 2 s").


func _init() -> void:
	theme_type_variation = &"SeButton"
	fit_to_longest_item = false
	clip_text = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Replaces what can be chosen, keeping the choice if the same words are still
## there, else choosing [param otherwise].
func set_choices(words: PackedStringArray, otherwise: int = 0) -> void:
	var before: String = chosen_words()
	clear()
	for each: String in words:
		add_item(each)
	var at: int = words.find(before)
	if item_count > 0:
		select(at if at >= 0 else clampi(otherwise, 0, item_count - 1))


## The position of what's chosen, or -1.
func chosen() -> int:
	return selected


func chosen_words() -> String:
	return get_item_text(selected) if selected >= 0 and selected < item_count else ""


func se_report() -> Dictionary:
	var words: PackedStringArray = PackedStringArray()
	for index: int in item_count:
		words.append(get_item_text(index))
	return {"kind": "choice", "chosen": chosen_words(), "options": words}
