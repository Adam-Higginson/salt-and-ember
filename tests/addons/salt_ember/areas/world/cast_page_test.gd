extends GameTestSuite
## World's Cast page (#422) against a made-up store of recipes and candidates under user://,
## with the character tool replaced by a stand-in that records what it was asked and answers
## with the status text a test gives it. No art, no Python and no Godot import are needed.

const WORLD: StringName = &"world"

var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView
var _folder: String = ""
var _calls: Array[PackedStringArray] = []
var _waiting: Array[Callable] = []
var _status: Dictionary = {}
var _told: Array[String] = []


func before_test() -> void:
	_folder = "user://test_cast%s_%d" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.areas = _areas()
	_services.cast.recipes_dir = _folder + "/recipes"
	_services.cast.store_dir = _folder + "/store"
	_services.cast.cast_dir = _folder + "/cast"
	_services.cast.runner = _record
	_services.cast.told.connect(func(text: String, _bad: bool) -> void: _told.append(text))
	for who: String in ["ada", "bob"]:
		_write(_folder + "/recipes/%s.json" % who, "{}")
	_calls.clear()
	_waiting.clear()
	_told.clear()


func after_test() -> void:
	_services.shutdown()
	_remove(ProjectSettings.globalize_path(_folder))
	await get_tree().process_frame


func test_with_no_art_it_lists_the_names_and_says_the_art_is_not_here() -> void:
	var page: SeWorldCastPage = await _show_cast()

	assert_array(page.tile_names()).contains_exactly_in_any_order(["ada", "bob"])
	assert_str(page.notice_text()).contains("art not here")
	assert_array(_calls).is_empty()


func test_a_character_with_art_is_asked_about_and_then_shown() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"), _candidate("002", "warn"))

	_answer_status()
	await _settle()

	assert_array(_calls[0]).contains_exactly(["status", "ada"])
	assert_str(page.selected_candidate()).is_equal("002")
	assert_str(page.approve_text()).is_equal("Approve this candidate")
	assert_bool(page.approve_enabled()).is_true()
	assert_str(page.fact_texts()[0]).contains("nothing yet")


func test_approving_asks_the_tool_for_exactly_the_revision_shown() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"), _candidate("002", "ok"))
	_answer_status()
	await _settle()

	page.request_approve()

	assert_bool(page.is_confirming()).is_false()
	assert_array(_calls[1]).contains_exactly(["approve", "ada", "002", "--expect=rev002"])
	assert_str(_services.cast.approving).is_equal("ada")


func test_replacing_asks_first_and_only_a_yes_passes_replace() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok", true), _candidate("002", "ok"))
	_status["approved"] = {"candidate": "001", "approved": "2026-12-01T09:00:00", "revision": "rev001"}
	_answer_status()
	await _settle()
	assert_str(page.approve_text()).is_equal("Replace what the game uses…")

	page.request_approve()
	assert_bool(page.is_confirming()).is_true()
	assert_int(_calls.size()).is_equal(1)
	page.cancel_replace()
	assert_bool(page.is_confirming()).is_false()
	assert_int(_calls.size()).is_equal(1)

	page.request_approve()
	page.confirm_replace()
	assert_array(_calls[1]).contains_exactly(
			["approve", "ada", "002", "--expect=rev002", "--replace"])


func test_the_yes_is_to_what_was_asked_not_to_what_was_clicked_since() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok", true), _candidate("002", "ok"))
	_status["approved"] = {"candidate": "001", "revision": "rev001"}
	_answer_status()
	await _settle()
	page.request_approve()

	page.choose_candidate("001")
	page.confirm_replace()

	assert_array(_calls[1]).contains_exactly(
			["approve", "ada", "002", "--expect=rev002", "--replace"])


func test_a_finished_approval_has_godot_look_for_the_new_files() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"))
	_answer_status()
	await _settle()
	page.request_approve()
	var done: SeJobs.Result = SeJobs.Result.new()
	done.exit_code = 0
	var finish: Callable = _waiting.pop_back()
	finish.call(done)

	assert_int(_editor.rescans).is_equal(1)


func test_choosing_the_character_shown_reads_it_again() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"))
	_answer_status()
	await _settle()

	page.select("ada")

	assert_array(_calls.back()).contains_exactly(["status", "ada"])


func test_a_yes_with_no_question_asked_does_nothing() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok", true), _candidate("002", "ok"))
	_status["approved"] = {"candidate": "001", "revision": "rev001"}
	_answer_status()
	await _settle()

	page.confirm_replace()

	assert_int(_calls.size()).is_equal(1)


func test_a_candidate_the_tool_blocks_cannot_be_approved() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	var failed: Dictionary = _candidate("001", "fail")
	failed["blocked"] = "candidate 001 failed its checks and cannot be approved"
	_status = _ada(failed)
	_answer_status()
	await _settle()

	assert_bool(page.approve_enabled()).is_false()
	page.request_approve()

	assert_int(_calls.size()).is_equal(1)


func test_the_approved_candidate_has_nothing_to_approve() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok", true))
	_status["approved"] = {"candidate": "001", "revision": "rev001"}
	_answer_status()
	await _settle()

	assert_bool(page.approve_enabled()).is_false()


func test_the_tools_refusal_is_told_in_its_own_words_and_the_status_is_read_again() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"))
	_answer_status()
	await _settle()
	page.request_approve()
	var refused: SeJobs.Result = SeJobs.Result.new()
	refused.exit_code = 1
	refused.output = "STOPPED: candidate 001 is not the revision that was reviewed\n"

	var finish: Callable = _waiting.pop_back()
	finish.call(refused)

	assert_array(_told).contains_exactly(["candidate 001 is not the revision that was reviewed"])
	assert_str(_services.cast.approving).is_empty()
	assert_array(_calls.back()).contains_exactly(["status", "ada"])


func test_a_success_is_told_and_the_status_is_read_again() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"))
	_answer_status()
	await _settle()
	page.request_approve()
	var done: SeJobs.Result = SeJobs.Result.new()
	done.exit_code = 0

	var finish: Callable = _waiting.pop_back()
	finish.call(done)

	assert_str(_told[0]).contains("Candidate 001 is now the approved")
	assert_array(_calls.back()).contains_exactly(["status", "ada"])


func test_a_second_approval_does_not_start_while_one_runs() -> void:
	assert_bool(_services.cast.approve("ada", "001", "r", false)).is_true()
	assert_bool(_services.cast.approve("bob", "001", "r", false)).is_false()
	assert_int(_calls.size()).is_equal(1)


func test_history_lists_every_approval_and_a_kept_one_can_be_looked_at() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"), _candidate("002", "ok", true))
	_status["approved"] = {"candidate": "002", "approved": "2026-12-05T09:00:00", "revision": "rev002"}
	_status["history"] = [
		{"candidate": "001", "approved": "2026-12-01T09:00:00", "replaced": null},
		{"candidate": "002", "approved": "2026-12-05T09:00:00", "replaced": "001"}]
	_answer_status()
	await _settle()

	page.choose_candidate("001")

	assert_str(page.selected_candidate()).is_equal("001")
	assert_array(page.history_titles()).contains_exactly(["Candidate 002", "Candidate 001"])


func test_feedback_is_a_plain_file_beside_the_candidate() -> void:
	_make_art("ada")
	var cast: SeCast = _services.cast

	assert_bool(cast.save_feedback("ada", "001", "  The eyes are too wide.  ")).is_true()

	var path: String = _folder + "/store/ada/candidates/001/feedback.md"
	assert_str(FileAccess.get_file_as_string(path)).is_equal("The eyes are too wide.\n")
	assert_str(cast.feedback("ada", "001")).contains("too wide")
	assert_bool(cast.save_feedback("ada", "001", "   ")).is_true()
	assert_bool(FileAccess.file_exists(path)).is_false()


func test_the_notes_on_the_page_are_saved_when_another_candidate_is_chosen() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok"), _candidate("002", "ok"))
	_answer_status()
	await _settle()
	var edit: TextEdit = null
	for node: Node in page.find_children("*", "TextEdit", true, false):
		edit = node as TextEdit
	edit.text = "More grey in the beard."

	page.choose_candidate("001")

	assert_str(_services.cast.feedback("ada", "002")).contains("More grey")


func test_the_status_text_is_read_and_junk_is_not() -> void:
	var read: SeCast.Character = SeCast.parse(JSON.stringify(_ada(_candidate("001", "warn"))))

	assert_str(read.name).is_equal("ada")
	assert_str(read.candidate("001").revision).is_equal("rev001")
	assert_str(read.candidate("001").worst).is_equal("warn")
	assert_object(SeCast.parse("not json")).is_null()
	assert_object(SeCast.parse("[1, 2]")).is_null()


func test_what_studio_says_about_the_backup() -> void:
	var status: StudioStatus = StudioStatus.new()
	status.valid = true
	assert_int(SeWorldCastPage.backup_of(false, status)).is_equal(SeWorldCastPage.Backup.UNKNOWN)
	assert_int(SeWorldCastPage.backup_of(true, null)).is_equal(SeWorldCastPage.Backup.UNKNOWN)
	assert_int(SeWorldCastPage.backup_of(true, status)).is_equal(SeWorldCastPage.Backup.DONE)
	status.art_changes = 3
	assert_int(SeWorldCastPage.backup_of(true, status)).is_equal(SeWorldCastPage.Backup.MISSING)
	status.art_changes = 0
	status.art_unpushed = true
	assert_int(SeWorldCastPage.backup_of(true, status)).is_equal(SeWorldCastPage.Backup.MISSING)


func test_the_three_things_are_told_apart() -> void:
	_make_art("ada")
	var page: SeWorldCastPage = await _show_cast()
	_status = _ada(_candidate("001", "ok", true))
	_status["approved"] = {"candidate": "001", "approved": "2026-12-01T09:00:00", "revision": "rev001"}
	_answer_status()
	await _settle()

	var facts: PackedStringArray = page.fact_texts()

	assert_str(facts[0]).starts_with("1  Approved")
	assert_str(facts[1]).starts_with("2  Backed up")
	assert_str(facts[2]).starts_with("3  In the game")


# ---- helpers ----------------------------------------------------------------------------
func _record(kind: StringName, _path: String, arguments: PackedStringArray, _first: bool,
		done: Callable) -> void:
	# The first word after the script's path is the tool's command.
	_calls.append(arguments.slice(1))
	_waiting.append(done)
	if kind == SeCast.STATUS_KIND:
		pass


func _answer_status() -> void:
	var result: SeJobs.Result = SeJobs.Result.new()
	result.exit_code = 0
	result.output = JSON.stringify(_status)
	var finish: Callable = _waiting.pop_front()
	finish.call(result)


func _ada(first: Dictionary, second: Dictionary = {}) -> Dictionary:
	var found: Array = [first]
	if not second.is_empty():
		found.append(second)
	return {"name": "ada", "art": true, "reference": "", "approved": null, "history": [],
			"candidates": found}


func _candidate(number: String, worst: String, approved: bool = false) -> Dictionary:
	return {"number": number, "revision": "rev" + number, "worst": worst, "blocked": "",
			"built": "2026-12-0%sT10:00:00" % number.right(1), "feedback": "", "approved": approved,
			"checks": [{"level": worst, "what": "a check", "fix": ""}]}


func _make_art(who: String) -> void:
	for number: String in ["001", "002"]:
		var folder: String = _folder + "/store/%s/candidates/%s" % [who, number]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder + "/evidence"))
		var image: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		image.save_png(ProjectSettings.globalize_path(folder + "/evidence/look.png"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder + "/store/" + who))


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _remove(global: String) -> void:
	for file: String in DirAccess.get_files_at(global):
		DirAccess.remove_absolute(global.path_join(file))
	for folder: String in DirAccess.get_directories_at(global):
		_remove(global.path_join(folder))
	DirAccess.remove_absolute(global)


func _show_cast() -> SeWorldCastPage:
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(420, 900)
	add_child(_view)
	_services.show_area(WORLD)
	await _settle()
	var panel: SeWorldPanel = (_view.area(WORLD) as SeWorldArea).loaded() as SeWorldPanel
	panel.show_page(SeWorldArea.CAST)
	await _settle()
	return panel.cast_page()


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _areas() -> Array[SeAreaRegistry.Info]:
	var found: Array[SeAreaRegistry.Info] = []
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME or info.id == WORLD:
			found.append(info)
	return found
