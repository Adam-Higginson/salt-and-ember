@tool
class_name SeNewMomentForm
extends PanelContainer
## "New moment" at the top of Story: five things to pick, each from a
## [SePicker], what the moment will be called, and the buttons given to it.

const LOCATION: StringName = &"location"
const SPAWN: StringName = &"spawn"
const RUN: StringName = &"run"
const STAGE: StringName = &"stage"
const STORY: StringName = &"story"

## The fields, in the order shown, and their headings.
const HEADINGS: Dictionary[StringName, String] = {
	LOCATION: "Location",
	SPAWN: "Start at",
	RUN: "Runs",
	STAGE: "Quest stage",
	STORY: "Story so far",
}

## What has been picked so far.
var draft: SeMomentMaker.Draft = SeMomentMaker.Draft.new()

var _maker: SeMomentMaker
var _picker: SePicker
var _picking: StringName
var _buttons: Dictionary[StringName, Button] = {}
var _summary: Label


func _init(maker: SeMomentMaker, actions: Array[Button]) -> void:
	_maker = maker
	theme_type_variation = &"SeCard"
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(lines)
	var kicker: Label = Label.new()
	kicker.theme_type_variation = &"SeKicker"
	kicker.uppercase = true
	kicker.text = "New moment"
	lines.add_child(kicker)
	for field: StringName in HEADINGS:
		var heading: Label = Label.new()
		heading.theme_type_variation = &"SeSmall"
		heading.text = HEADINGS[field]
		lines.add_child(heading)
		var button: Button = Button.new()
		button.theme_type_variation = &"SeButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.icon = maker.catalog.editor.icon(&"GuiOptionArrow")
		button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.pressed.connect(open.bind(field))
		_buttons[field] = button
		lines.add_child(button)
	_summary = Label.new()
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_summary)
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	lines.add_child(row)
	for action: Button in actions:
		row.add_child(action)
	_picker = SePicker.new()
	_picker.picked.connect(_on_picked)
	add_child(_picker)


## Fills in [param from] what is known already.
func start(from: SeMomentMaker.Draft) -> void:
	draft = from
	refresh()


## Says again what is picked: the files may have changed.
func refresh() -> void:
	for field: StringName in HEADINGS:
		var value: String = value_of(field)
		_buttons[field].text = value
		_buttons[field].tooltip_text = "%s: %s" % [HEADINGS[field], value]
	_summary.text = "Pick a location to play it in." if draft.location.is_empty() \
			else "Will be called “%s”, under %s." % [_maker.title_for(draft), _heading()]


## Opens the chooser for [param field].
func open(field: StringName) -> void:
	_picking = field
	_picker.set_items(items_for(field))
	if is_inside_tree():
		_picker.open_under(_buttons[field])


## What [param field] is set to, in words.
func value_of(field: StringName) -> String:
	var story: SeCatalogStory = SeCatalogStory.of(_maker.catalog)
	match field:
		LOCATION:
			return SeCatalogPlaces.of(_maker.catalog).name_of(draft.location) \
					if not draft.location.is_empty() else "Choose a location…"
		SPAWN:
			return _maker.mark_title(draft.location, draft.spawn) if draft.spawn != &"" \
					else "The usual spot"
		RUN:
			var run: PackedStringArray = draft.run.split(".", false, 1)
			if run.is_empty():
				return "Nothing"
			var part: String = "From the start" if run.size() == 1 or run[1] == "start" \
					else WorkspaceNames.words(run[1])
			return "%s › %s" % [WorkspaceNames.words(run[0]), part]
		STAGE:
			for quest: Quest in SeMomentMaker.quests():
				var stage: QuestStage = quest.stage(draft.stage) if quest.id == draft.quest else null
				if stage != null:
					return "%s › %s" % [quest.title, SeMomentMaker.stage_title(stage)]
			return "No quest"
		STORY:
			var moment: SeCatalogStory.Moment = story.moment(draft.story_from)
			return moment.title if moment != null else "A fresh start"
	return ""


## What can be picked for [param field].
func items_for(field: StringName) -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	match field:
		LOCATION:
			for place: SeCatalogPlaces.Location in SeCatalogPlaces.of(_maker.catalog).locations():
				items.append(SePickerItem.new(place.path, place.title, "",
						place.path.get_file().get_basename()))
		SPAWN:
			items.append(SePickerItem.new("", "The usual spot"))
			if not draft.location.is_empty():
				for mark: WorkspaceThing in SeCatalogDirect.of(_maker.catalog) \
						.marks(draft.location):
					var node_name: String = mark.node_path.get_file()
					if not node_name.is_empty():
						items.append(SePickerItem.new(node_name, mark.title, "Marks", node_name))
		RUN:
			items.append(SePickerItem.new("", "Nothing"))
			for talk: SeCatalogStory.Talk in SeCatalogStory.of(_maker.catalog).conversations():
				# Remarks are said in passing: there is nothing to run.
				if talk.remarks:
					continue
				items.append(SePickerItem.new(String(talk.id), "From the start", talk.title,
						String(talk.id)))
				for section: String in talk.sections:
					if section != "start":
						var id: String = "%s.%s" % [talk.id, section]
						items.append(SePickerItem.new(id, WorkspaceNames.words(section),
								talk.title, id))
		STAGE:
			items.append(SePickerItem.new("", "No quest"))
			for quest: Quest in SeMomentMaker.quests():
				for stage: QuestStage in quest.stages:
					items.append(SePickerItem.new("%s/%s" % [quest.id, stage.id],
							SeMomentMaker.stage_title(stage), quest.title, String(stage.id)))
		STORY:
			items.append(SePickerItem.new("", "A fresh start"))
			var story: SeCatalogStory = SeCatalogStory.of(_maker.catalog)
			for heading: String in story.headings():
				for moment: SeCatalogStory.Moment in story.moments_under(heading):
					items.append(SePickerItem.new(String(moment.id), moment.title, heading,
							String(moment.id)))
	return items


func se_report() -> Dictionary:
	var fields: Dictionary[String, String] = {}
	for field: StringName in HEADINGS:
		fields[HEADINGS[field]] = _buttons[field].text
	var actions: Array[Dictionary] = []
	for node: Node in find_children("*", "Button", true, false):
		var button: SeCommandButton = node as SeCommandButton
		if button != null:
			actions.append({"label": button.text, "enabled": not button.disabled})
	return {"kind": "form", "title": "New moment", "fields": fields,
			"summary": _summary.text, "actions": actions}


func _heading() -> String:
	var chapter: String = _maker.chapter_for(draft)
	return chapter if not chapter.is_empty() else BeatPreset.NO_CHAPTER


func _on_picked(id: String) -> void:
	match _picking:
		LOCATION:
			if id != draft.location:
				# Marks belong to their location.
				draft.spawn = &""
			draft.location = id
		SPAWN:
			draft.spawn = StringName(id)
		RUN:
			draft.run = id
		STAGE:
			draft.quest = StringName(id.get_slice("/", 0)) if not id.is_empty() else &""
			draft.stage = StringName(id.get_slice("/", 1)) if not id.is_empty() else &""
		STORY:
			draft.story_from = StringName(id)
	refresh()
