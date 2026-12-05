extends GameTestSuite
## A quest being edited: every change can be undone, unsaved is worked out from
## what it holds, and saving never overwrites a change made outside.

var _editor: SeFakeEditor
var _path: String
var _made: int = 0


func before_test() -> void:
	_editor = SeFakeEditor.new()
	# A file of its own for every test: a path loaded before is cached.
	_made += 1
	_path = "user://quest_%s_%d_%d.tres" \
			% [OS.get_environment("TEST_SHARD"), OS.get_process_id(), _made]
	var quest: Quest = Quest.new()
	quest.id = &"oil"
	quest.title = "Lantern oil"
	ResourceSaver.save(quest, _path)


func after_test() -> void:
	_editor.forget_history()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func _open() -> SeQuestDocument:
	return SeQuestDocument.new(_editor, load(_path) as Quest)


func test_a_change_is_unsaved_until_it_is_undone_or_saved() -> void:
	var document: SeQuestDocument = _open()
	assert_bool(document.is_dirty()).is_false()

	document.set_value("Rename", document.quest, &"title", "Oil")
	assert_bool(document.is_dirty()).is_true()
	assert_str(document.title).is_equal("Oil")
	_editor.history.undo()
	assert_bool(document.is_dirty()).is_false()
	assert_str(document.quest.title).is_equal("Lantern oil")
	_editor.history.redo()
	assert_bool(document.is_dirty()).is_true()
	var written: Array[SeDocument] = []
	document.written.connect(func(saved: SeDocument) -> void: written.append(saved),
			CONNECT_ONE_SHOT)

	assert_int(document.save()).is_equal(OK)
	assert_bool(document.is_dirty()).is_false()
	assert_int(written.size()).is_equal(1)


func test_stages_are_added_with_ids_from_their_titles_and_can_be_undone() -> void:
	var document: SeQuestDocument = _open()
	var first: QuestStage = document.add_stage("Ask your twin")
	var second: QuestStage = document.add_stage("Ask your twin")

	assert_str(String(first.id)).is_equal("ask_your_twin")
	assert_str(String(second.id)).is_equal("ask_your_twin_2")
	document.move_stage(1, -1)
	assert_object(document.quest.stages[0]).is_same(second)
	document.remove_stage(0)
	assert_int(document.quest.stages.size()).is_equal(1)
	_editor.history.undo()
	_editor.history.undo()
	assert_object(document.quest.stages[0]).is_same(first)
	_editor.history.undo()
	_editor.history.undo()
	assert_array(document.quest.stages).is_empty()
	assert_bool(document.is_dirty()).is_false()


func test_checks_and_actions_are_added_removed_and_undone() -> void:
	var document: SeQuestDocument = _open()
	var stage: QuestStage = document.add_stage("Ask")
	var talked: WorkspaceCondition.Part = WorkspaceCondition.part(
			WorkspaceCondition.TALKED, "workshop")
	var holding: WorkspaceCondition.Part = WorkspaceCondition.part(
			WorkspaceCondition.HOLDS, "herbs")

	document.add_check(stage, &"done_when", talked)
	document.add_check(stage, &"done_when", holding)
	assert_str(stage.done_when).is_equal("talked.workshop and holds.herbs")
	document.remove_check(stage, &"done_when", 0)
	assert_str(stage.done_when).is_equal("holds.herbs")
	var give: GiveItemAction = GiveItemAction.new()
	give.item = &"herbs"
	document.add_action(stage, &"on_done", give)
	assert_int(stage.on_done.size()).is_equal(1)
	document.set_value("Two of them", give, &"count", 2)
	_editor.history.undo()
	assert_int(give.count).is_equal(1)
	_editor.history.undo()
	assert_array(stage.on_done).is_empty()
	_editor.history.undo()
	assert_str(stage.done_when).is_equal("talked.workshop and holds.herbs")


func test_what_is_saved_comes_back() -> void:
	var document: SeQuestDocument = _open()
	var stage: QuestStage = document.add_stage("Ask your twin")
	document.add_check(stage, &"done_when",
			WorkspaceCondition.part(WorkspaceCondition.TALKED, "workshop"))
	assert_int(document.save()).is_equal(OK)

	var again: Quest = ResourceLoader.load(_path, "", ResourceLoader.CACHE_MODE_IGNORE) as Quest
	assert_str(again.stages[0].title).is_equal("Ask your twin")
	assert_str(again.stages[0].done_when).is_equal("talked.workshop")


func test_saving_over_a_change_made_outside_is_refused_until_chosen() -> void:
	var document: SeQuestDocument = _open()
	var kept: Quest = document.quest
	document.set_value("Rename", document.quest, &"title", "Mine")
	var text: String = FileAccess.get_file_as_string(_path)
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(text.replace("Lantern oil", "Theirs"))
	file.close()

	assert_int(document.save()).is_equal(ERR_FILE_ALREADY_IN_USE)
	assert_bool(document.conflicted).is_true()
	assert_int(document.reload()).is_equal(OK)
	# The same resource, so whatever else holds it sees the file's version.
	assert_object(document.quest).is_same(kept)
	assert_str(document.quest.title).is_equal("Theirs")
	assert_bool(document.is_dirty()).is_false()
	document.set_value("Rename", document.quest, &"title", "Mine again")
	assert_int(document.save()).is_equal(OK)


func test_godot_writing_the_quest_itself_counts_as_saving_it() -> void:
	var document: SeQuestDocument = _open()
	document.add_stage("Ask your twin")
	# What Ctrl+S does to a loaded quest, behind the document's back.
	assert_int(ResourceSaver.save(document.quest, _path)).is_equal(OK)

	assert_bool(document.changed_on_disk()).is_false()
	assert_bool(document.is_dirty()).is_false()
	document.add_stage("Look in the crate")
	assert_int(document.save()).is_equal(OK)
	assert_bool(document.conflicted).is_false()


func test_a_stage_in_a_file_of_its_own_is_left_alone() -> void:
	var part_path: String = _path.get_basename() + "_stage.tres"
	var part: QuestStage = QuestStage.new()
	part.title = "Elsewhere"
	part.take_over_path(part_path)
	ResourceSaver.save(part, part_path)
	var document: SeQuestDocument = _open()

	document.set_value("Rename", part, &"title", "Lost on save")

	assert_bool(SeQuestDocument.has_own_file(part)).is_true()
	assert_str(part.title).is_equal("Elsewhere")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(part_path))


func test_undo_after_reading_again_leaves_what_was_read() -> void:
	var document: SeQuestDocument = _open()
	var stage: QuestStage = document.add_stage("Kept")
	assert_int(document.save()).is_equal(OK)
	document.set_value("Rename", stage, &"title", "Renamed")
	document.add_stage("Never saved")
	assert_int(document.reload()).is_equal(OK)

	_editor.history.undo()
	_editor.history.undo()
	_editor.history.undo()

	assert_int(document.quest.stages.size()).is_equal(1)
	assert_str(document.quest.stages[0].title).is_equal("Kept")
	assert_bool(document.is_dirty()).is_false()
	# A change made since is undone as usual.
	document.add_stage("New")
	_editor.history.undo()
	assert_int(document.quest.stages.size()).is_equal(1)


func test_reading_again_drops_unsaved_stages_and_edits() -> void:
	var document: SeQuestDocument = _open()
	var stage: QuestStage = document.add_stage("Kept")
	assert_int(document.save()).is_equal(OK)
	document.set_value("Rename", stage, &"title", "Not kept")
	document.add_stage("Never saved")

	assert_int(document.reload()).is_equal(OK)

	assert_int(document.quest.stages.size()).is_equal(1)
	assert_str(document.quest.stages[0].title).is_equal("Kept")
	assert_bool(document.is_dirty()).is_false()
