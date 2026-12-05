@tool
class_name SeQuestList
extends VBoxContainer
## The rows of the Quests part: the quests, the chosen one's stages and a way to
## make one. Made by [code]quests_section.gd[/code] the first time they're seen.

var _services: SeServices
var _desk: SeQuestDesk
var _rows: VBoxContainer


func _init(services: SeServices, desk: SeQuestDesk) -> void:
	_services = services
	_desk = desk
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 0)
	add_child(_rows)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	buttons.add_child(SeCommandButton.new(_services.commands, &"quest.new", _services.editor))
	add_child(buttons)


func refresh() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var quests: Array[Quest] = _desk.quests()
	if quests.is_empty():
		_rows.add_child(SeNotice.new("No quests yet.", _services.editor.icon(&"Info")))
	var chosen: Quest = _desk.quest()
	for each: Quest in quests:
		_rows.add_child(_quest_row(each, each == chosen))
		if each == chosen:
			for stage: QuestStage in each.stages:
				if stage != null:
					_rows.add_child(_stage_row(each, stage))


func _quest_row(each: Quest, chosen: bool) -> SeListRow:
	var count: int = each.stages.size()
	var said: String = "%d stage%s" % [count, "" if count == 1 else "s"]
	if _desk.is_unsaved(each.id):
		said = "● %s" % said
	var title: String = each.title if not each.title.is_empty() \
			else WorkspaceNames.words(String(each.id))
	var row: SeListRow = SeListRow.new(title, said, _services.editor.icon(&"CheckBox"))
	row.selected = chosen
	var id: StringName = each.id
	row.chosen.connect(func() -> void: _desk.choose(id))
	row.activated.connect(func() -> void: _desk.open(id))
	row.add_action(_services.editor.icon(&"Edit"), "Open", func() -> void: _desk.open(id))
	return row


func _stage_row(of_quest: Quest, stage: QuestStage) -> SeListRow:
	var title: String = stage.title if not stage.title.is_empty() \
			else WorkspaceNames.words(String(stage.id))
	var row: SeListRow = SeListRow.new("    %s" % title, "")
	row.tooltip_text = title
	var quest_id: StringName = of_quest.id
	var stage_id: StringName = stage.id
	row.chosen.connect(func() -> void: _desk.choose(quest_id, stage_id))
	row.activated.connect(func() -> void: _desk.open(quest_id, stage_id))
	row.add_action(_services.editor.icon(&"Play"), "Play this stage",
			func() -> void: _desk.play_stage(quest_id, stage_id))
	row.add_action(_services.editor.icon(&"Edit"), "Open",
			func() -> void: _desk.open(quest_id, stage_id))
	return row
