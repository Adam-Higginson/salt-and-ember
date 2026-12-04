@tool
class_name SeCard
extends PanelContainer
## The selection card at the top of an area: what this is, where it's used, and
## what you can do with it (one primary button, at most three others).

const MAX_OTHERS: int = 3

var _kicker: Label
var _title: Label
var _meta: RichTextLabel
var _actions: HFlowContainer


func _init() -> void:
	theme_type_variation = &"SeCard"
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(lines)
	_kicker = Label.new()
	_kicker.theme_type_variation = &"SeKicker"
	_kicker.uppercase = true
	_kicker.clip_text = true
	lines.add_child(_kicker)
	_title = Label.new()
	_title.theme_type_variation = &"SeTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_title)
	_meta = RichTextLabel.new()
	_meta.theme_type_variation = &"SeMeta"
	_meta.bbcode_enabled = true
	_meta.fit_content = true
	_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta.scroll_active = false
	lines.add_child(_meta)
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = SeStyle.px(SeStyle.SPACE_XS)
	lines.add_child(gap)
	_actions = HFlowContainer.new()
	_actions.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	_actions.add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	lines.add_child(_actions)


## [param meta] may use [code][b][/code] to pick out names.
func set_content(kicker: String, title: String, meta: String = "") -> void:
	_kicker.text = kicker
	_title.text = title
	_meta.text = meta
	_meta.visible = not meta.is_empty()


## Replaces the card's buttons: [param primary] first (may be null), then up to
## [constant MAX_OTHERS] others. The card owns them all: any beyond that are
## thrown away.
func set_actions(primary: Button, others: Array[Button] = []) -> void:
	for child: Node in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	if primary != null:
		_actions.add_child(primary)
	for index: int in others.size():
		if index < MAX_OTHERS:
			_actions.add_child(others[index])
		else:
			push_warning("Salt & Ember: a card takes %d other actions." % MAX_OTHERS)
			others[index].queue_free()
	_actions.visible = _actions.get_child_count() > 0


func se_report() -> Dictionary:
	var actions: Array[Dictionary] = []
	for button: Button in _actions.get_children():
		actions.append({"label": button.text, "enabled": not button.disabled})
	return {
		"kind": "card", "kicker": _kicker.text, "title": _title.text,
		"meta": _meta.get_parsed_text(), "actions": actions,
	}
