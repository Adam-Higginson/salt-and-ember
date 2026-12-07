@tool
class_name SeWorldCastPage
extends VBoxContainer
## World's fourth page: the cast (#422). Look at the characters, compare a candidate with the
## reference artwork and the approved model, watch them move, write feedback for the character
## artist, and approve. The tool [code]character.py[/code] decides everything about approving
## ([SeCast]); this page shows what it says and keeps three things apart:
## [br]1. approval: your decision on the look (the approved model, with its history);
## [br]2. backing up: the art repository has it, which only Claude does, so it is only shown;
## [br]3. in the game: the one thing that changes the game, which asks you first when it would
## replace a character the game already uses.

const PICTURE_HEIGHT: int = 170
## What each sheet is called here ("Look" is also a page of World).
const SHEET_TITLES: Dictionary[String, String] = {"look": "Likeness"}

var _area: SeWorldPanel
var _cast: SeCast
var _name: String = ""
var _number: String = ""
var _sheet: String = "look"
var _asked: Dictionary[String, bool] = {}
var _listed: String = "-"
var _confirming: bool = false
## What the replace question was asked about: character, candidate and revision.
var _pending: PackedStringArray = PackedStringArray()
var _pictures: Dictionary[String, Texture2D] = {}

var _tiles: HFlowContainer
var _tiles_by_name: Dictionary[String, SePictureTile] = {}
var _notice: SeNotice
var _body: VBoxContainer
var _title: Label
var _facts: Array[SeFact] = []
var _sheet_choice: SeSegments
var _column_pictures: Array[TextureRect] = []
var _column_captions: Array[Label] = []
var _watch: Button
var _watch_one: Button
var _candidates: VBoxContainer
var _candidate_heading: SeSectionHeader
var _candidate_box: VBoxContainer
var _checks_toggle: Button
var _checks: VBoxContainer
var _feedback: TextEdit
var _feedback_for: String = ""
var _save_feedback: Button
var _approve: Button
var _approve_note: Label
var _history_heading: SeSectionHeader
var _history: VBoxContainer
var _dialog: ConfirmationDialog


func _init(area: SeWorldPanel) -> void:
	_area = area
	_cast = area.services.cast
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_tiles = HFlowContainer.new()
	_tiles.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	_tiles.add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	add_child(_tiles)
	_notice = SeNotice.new()
	_notice.visible = false
	add_child(_notice)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	add_child(_body)
	_build_body()
	_dialog = ConfirmationDialog.new()
	_dialog.title = "Replace the approved character?"
	_dialog.ok_button_text = "Replace it in the game"
	_dialog.cancel_button_text = "Not now"
	_dialog.confirmed.connect(_on_replace_confirmed)
	_dialog.canceled.connect(_on_replace_canceled)
	add_child(_dialog)
	_cast.changed.connect(_on_cast_changed)
	_cast.approved.connect(_on_approved)


## The character being looked at, or "".
func selected() -> String:
	return _name


## The candidate chosen, or "".
func selected_candidate() -> String:
	return _number


## Whether the replace question is up.
func is_confirming() -> bool:
	return _confirming


func approve_enabled() -> bool:
	return not _approve.disabled


func approve_text() -> String:
	return _approve.text


func fact_texts() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for fact: SeFact in _facts:
		found.append(fact.text())
	return found


func notice_text() -> String:
	return _notice.se_report()["text"] if _notice.visible else ""


## The approvals listed, newest first.
func history_titles() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for row: Node in _history.get_children():
		found.append((row as SeListRow).title())
	return found


## The character tiles, by name.
func tile_names() -> PackedStringArray:
	return PackedStringArray(_tiles_by_name.keys())


func refresh() -> void:
	var names: PackedStringArray = _cast.names()
	var signature: String = ",".join(names)
	if signature != _listed:
		_listed = signature
		_make_tiles(names)
	if _name.is_empty() and not names.is_empty():
		_select(names[0])
		return
	for each: String in _tiles_by_name:
		_tiles_by_name[each].selected = each == _name
		_tiles_by_name[each].set_picture(_tile_picture(each))
	_show_character()


func select(who: String) -> void:
	_select(who)


## Chooses candidate [param number] of the character shown.
func choose_candidate(number: String) -> void:
	if number == _number:
		return
	_save_notes()
	_number = number
	_feedback_for = ""
	_area.mark_stale()


## The button: approves the candidate shown, asking first if it would replace one.
func request_approve() -> void:
	var found: SeCast.Character = _cast.statuses.get(_name)
	var each: SeCast.Candidate = found.candidate(_number) if found != null else null
	if each == null or not each.blocked.is_empty() or each.approved or not _cast.approving.is_empty():
		return
	_save_notes()
	if found.approved.is_empty():
		_start_approval(false)
		return
	_confirming = true
	_pending = PackedStringArray([_name, _number, each.revision])
	_dialog.dialog_text = _replace_question(found, each)
	_dialog.popup_centered(Vector2i(SeStyle.px(460), SeStyle.px(210)))


## The user said yes to replacing.
func confirm_replace() -> void:
	_on_replace_confirmed()


func cancel_replace() -> void:
	_on_replace_canceled()


## The "Watch them move" buttons: the reference, the approved model and this candidate live.
func watch(include_approved: bool) -> void:
	var found: SeCast.Character = _cast.statuses.get(_name)
	if found == null:
		return
	var files: PackedStringArray = PackedStringArray()
	var labels: PackedStringArray = PackedStringArray()
	var chosen: SeCast.Candidate = found.candidate(_number)
	if include_approved and not found.approved.is_empty():
		var cast_path: String = _cast.cast_file(_name)
		if not cast_path.is_empty():
			files.append(cast_path)
			labels.append("Approved (candidate %s)" % found.approved.get("candidate", "?"))
	var parts: String = _cast.candidate_parts(_name, _number)
	# The approved candidate is already on the stage when it is shown beside itself.
	var shown_already: bool = include_approved and chosen != null and chosen.approved
	if not parts.is_empty() and not shown_already:
		files.append(parts)
		labels.append("Candidate %s" % _number)
	if files.is_empty():
		return
	var request: CastRequest = CastRequest.make(files, labels,
			("res://" + found.reference) if not found.reference.is_empty() else "")
	if request.write() != OK:
		_area.services.say("Couldn't leave the rehearsal room a note about whom to show.", true)
		return
	if _area.services.editor.is_playing():
		_area.services.editor.stop_playing()
	_area.services.editor.play_scene(SeCast.ROOM)
	_area.services.say("Opening the rehearsal room. Drag to turn them, scroll to come closer.")


func _select(who: String) -> void:
	# Clicking the one shown reads it again: Claude may have built a new candidate.
	_save_notes()
	_name = who
	_number = ""
	_feedback_for = ""
	_asked[who] = true
	_cast.refresh(who)
	_area.mark_stale()


# ---- building ------------------------------------------------------------------------------
func _make_tiles(names: PackedStringArray) -> void:
	for child: Node in _tiles.get_children():
		_tiles.remove_child(child)
		child.queue_free()
	_tiles_by_name.clear()
	for each: String in names:
		var tile: SePictureTile = SePictureTile.new(each.replace("_", " ").capitalize(),
				_area.services.editor.icon(&"Groups"))
		tile.custom_minimum_size = Vector2(SeStyle.px(92), SeStyle.px(SePictureTile.HEIGHT))
		tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tile.pressed.connect(_select.bind(each))
		_tiles.add_child(tile)
		_tiles_by_name[each] = tile


func _build_body() -> void:
	_title = Label.new()
	_title.theme_type_variation = &"SeTitle"
	_body.add_child(_title)
	_body.add_child(SeSectionHeader.new("Where it stands"))
	for index: int in 3:
		var fact: SeFact = SeFact.new()
		_facts.append(fact)
		_body.add_child(fact)
	_body.add_child(SeSectionHeader.new("Compare"))
	_sheet_choice = SeSegments.new()
	for each: String in SeCast.SHEETS:
		var title: String = SHEET_TITLES.get(each, each.capitalize())
		_sheet_choice.add_part(StringName(each), title)
	_sheet_choice.chosen.connect(_on_sheet_chosen)
	_body.add_child(_sheet_choice)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_body.add_child(row)
	# The artwork (tall) on the left; the approved character's sheet over the candidate's.
	_compare_column(row, true)
	var sheets: VBoxContainer = VBoxContainer.new()
	sheets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sheets)
	_compare_column(sheets, false)
	_compare_column(sheets, false)
	var watching: HBoxContainer = HBoxContainer.new()
	_body.add_child(watching)
	_watch = Button.new()
	_watch.text = "Watch them move"
	_watch.tooltip_text = "Open the rehearsal room with the approved model and this candidate " \
			+ "side by side, beside the artwork. Expressions, looking, blinking and the moves."
	_watch.pressed.connect(watch.bind(true))
	watching.add_child(_watch)
	_watch_one = Button.new()
	_watch_one.text = "This candidate alone"
	_watch_one.pressed.connect(watch.bind(false))
	watching.add_child(_watch_one)
	_candidate_heading = SeSectionHeader.new("Candidates")
	_body.add_child(_candidate_heading)
	_candidates = VBoxContainer.new()
	_candidates.add_theme_constant_override(&"separation", SeStyle.px(2))
	_body.add_child(_candidates)
	_candidate_box = VBoxContainer.new()
	_candidate_box.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_body.add_child(_candidate_box)
	_checks_toggle = Button.new()
	_checks_toggle.toggle_mode = true
	_checks_toggle.flat = true
	_checks_toggle.clip_text = true
	_checks_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_checks_toggle.toggled.connect(_on_checks_toggled)
	_candidate_box.add_child(_checks_toggle)
	_checks = VBoxContainer.new()
	_checks.visible = false
	_candidate_box.add_child(_checks)
	var notes: Label = Label.new()
	notes.theme_type_variation = &"SeSmall"
	notes.text = "Notes for the character artist (Claude reads these when it makes the next one):"
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_candidate_box.add_child(notes)
	_feedback = TextEdit.new()
	_feedback.custom_minimum_size.y = SeStyle.px(70)
	_feedback.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_feedback.placeholder_text = "What to change: the eyes, the beard, the hat…"
	_feedback.focus_exited.connect(_save_notes)
	_candidate_box.add_child(_feedback)
	_save_feedback = Button.new()
	_save_feedback.text = "Save notes"
	_save_feedback.pressed.connect(_save_notes.bind(true))
	_candidate_box.add_child(_save_feedback)
	_approve = Button.new()
	_approve.theme_type_variation = &"SeButtonPrimary"
	_approve.clip_text = true
	_approve.pressed.connect(request_approve)
	_candidate_box.add_child(_approve)
	_approve_note = Label.new()
	_approve_note.theme_type_variation = &"SeSmall"
	_approve_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_candidate_box.add_child(_approve_note)
	_history_heading = SeSectionHeader.new("History")
	_body.add_child(_history_heading)
	_history = VBoxContainer.new()
	_history.add_theme_constant_override(&"separation", SeStyle.px(2))
	_body.add_child(_history)


func _compare_column(parent: Container, tall: bool) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if tall else Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	var picture: TextureRect = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(SeStyle.px(130) if tall else SeStyle.px(60),
			SeStyle.px(PICTURE_HEIGHT if tall else PICTURE_HEIGHT * 2 / 3))
	picture.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if tall else Control.SIZE_EXPAND_FILL
	column.add_child(picture)
	var caption: Label = Label.new()
	caption.theme_type_variation = &"SeSmall"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(caption)
	_column_pictures.append(picture)
	_column_captions.append(caption)


# ---- showing -------------------------------------------------------------------------------
func _show_character() -> void:
	var found: SeCast.Character = _cast.statuses.get(_name)
	var problem: String = _cast.problems.get(_name, "")
	_body.visible = found != null and found.art
	_notice.visible = true
	if _name.is_empty():
		_notice.visible = false
		return
	if not _cast.art_here(_name):
		_notice.set_content("%s: art not here. This PC doesn't have the characters' art yet." \
				% _title_of(_name) + " Cloning it is in the art-assets skill (ask Claude).",
				_area.services.editor.icon(&"Info"))
		return
	if not problem.is_empty():
		_notice.set_content(problem, _area.services.editor.icon(&"StatusWarning"))
		return
	if found == null:
		_notice.set_content("Reading %s…" % _title_of(_name), _area.services.editor.icon(&"Info"))
		return
	_notice.visible = false
	_title.text = _title_of(_name)
	if _number.is_empty() or found.candidate(_number) == null:
		_number = _default_candidate(found)
	_show_facts(found)
	_show_compare(found)
	_show_candidates(found)
	_show_candidate(found)
	_show_history(found)


func _show_facts(found: SeCast.Character) -> void:
	var editor: SeEditor = _area.services.editor
	if found.approved.is_empty():
		_facts[0].set_content("1  Approved: nothing yet",
				editor.icon(&"Info"), "Approve a candidate you like, below.", SeFact.Tone.NOTICE)
		_facts[2].set_content("3  In the game: no approved model, so the game can't show %s yet"
				% _title_of(_name), editor.icon(&"Info"), "", SeFact.Tone.NOTICE)
	else:
		_facts[0].set_content("1  Approved: candidate %s" % found.approved.get("candidate", "?"),
				editor.icon(&"ImportCheck"), "on %s. Your decision on the look; the history is below."
				% _when(str(found.approved.get("approved", ""))), SeFact.Tone.GOOD)
		_facts[2].set_content("3  In the game: the approved model",
				editor.icon(&"ImportCheck"), "Scenes use data/characters/cast/%s.tres, which always "
				% _name + "loads the approved model. Only replacing it changes the game.",
				SeFact.Tone.GOOD)
	_show_backup(_facts[1])


## What Studio can say about the art's backup: [constant UNKNOWN] away from the user's workspace
## (or before it has looked), [constant MISSING] when art isn't in the art repository yet.
enum Backup { UNKNOWN, MISSING, DONE }


static func backup_of(workspace: bool, status: StudioStatus) -> Backup:
	if not workspace or status == null or not status.valid:
		return Backup.UNKNOWN
	return Backup.MISSING if status.art_changes > 0 or status.art_unpushed else Backup.DONE


func _show_backup(fact: SeFact) -> void:
	var editor: SeEditor = _area.services.editor
	var studio: SeStudio = _area.services.studio
	var status: StudioStatus = studio.status
	var state: Backup = backup_of(studio.is_workspace(), status)
	if state == Backup.UNKNOWN:
		fact.set_content("2  Backed up: this editor can't tell",
				editor.icon(&"Info"), "Art goes to the private art repository from your Studio " \
				+ "workspace, by Claude. This page never pushes.", SeFact.Tone.PLAIN)
	elif state == Backup.MISSING:
		fact.set_content("2  Backed up: not yet",
				editor.icon(&"StatusWarning"), _unbacked_words(status),
				SeFact.Tone.NOTICE)
	else:
		fact.set_content("2  Backed up: the art repository has everything",
				editor.icon(&"ImportCheck"), "as of the last time Studio looked.", SeFact.Tone.GOOD)


static func _unbacked_words(status: StudioStatus) -> String:
	var count: String = ""
	if status.art_changes > 0:
		count = "%d new or changed art file%s aren't in the art repository. " \
				% [status.art_changes, "" if status.art_changes == 1 else "s"]
	if status.art_unpushed:
		count += "The art's latest revision isn't in the art repository yet. "
	return count + "Ask Claude to back them up (nothing on this page does)."


func _show_compare(found: SeCast.Character) -> void:
	_sheet_choice.select(StringName(_sheet))
	var reference: Texture2D = _picture_of(found.reference) if not found.reference.is_empty() \
			else null
	var approved_number: String = str(found.approved.get("candidate", ""))
	_fill(0, reference, "Reference artwork" if reference != null else "No reference artwork")
	var app_texture: Texture2D = _sheet_of("approved") if not found.approved.is_empty() else null
	_fill(1, app_texture, ("Approved (candidate %s)" % approved_number) if app_texture != null \
			else "Nothing approved")
	var each: SeCast.Candidate = found.candidate(_number)
	var cand_texture: Texture2D = _sheet_of(_number) if each != null else null
	_fill(2, cand_texture, ("Candidate %s" % _number) if cand_texture != null else "No pictures")
	var watchable: bool = not _cast.candidate_parts(_name, _number).is_empty()
	_watch.disabled = not watchable or found.approved.is_empty() or _cast.cast_file(_name).is_empty()
	_watch_one.disabled = not watchable


func _fill(index: int, texture: Texture2D, caption: String) -> void:
	_column_pictures[index].texture = texture
	_column_captions[index].text = caption


func _show_candidates(found: SeCast.Character) -> void:
	_candidate_heading.visible = not found.candidates.is_empty()
	for child: Node in _candidates.get_children():
		_candidates.remove_child(child)
		child.queue_free()
	for index: int in range(found.candidates.size() - 1, -1, -1):
		var each: SeCast.Candidate = found.candidates[index]
		var words: PackedStringArray = PackedStringArray()
		if each.approved:
			words.append("approved")
		var verdicts: Dictionary[String, String] = {"ok": "checks pass", "warn": "warnings",
				"fail": "FAILED", "none": "no checks"}
		var verdict: String = verdicts.get(each.worst, "")
		words.append(verdict)
		if not each.feedback.is_empty():
			words.append("notes")
		var row: SeListRow = SeListRow.new("Candidate %s" % each.number, ", ".join(words),
				_area.services.editor.icon(&"ImportCheck" if each.approved else &"Object"))
		row.selected = each.number == _number
		row.one_click = true
		row.activated.connect(choose_candidate.bind(each.number))
		_candidates.add_child(row)


func _show_candidate(found: SeCast.Character) -> void:
	var each: SeCast.Candidate = found.candidate(_number)
	_candidate_box.visible = each != null
	if each == null:
		return
	var counts: Dictionary = {"warn": 0, "fail": 0}
	for check: Dictionary in each.checks:
		var level: String = str(check.get("level", ""))
		if counts.has(level):
			counts[level] += 1
	_checks_toggle.text = "Candidate %s: built %s. Checks: %d warning%s, %d failed" % [
			_number, _when(each.built), counts["warn"], "" if counts["warn"] == 1 else "s",
			counts["fail"]]
	_make_checks(each)
	if _feedback_for != _name + "/" + _number:
		_feedback_for = _name + "/" + _number
		_feedback.text = each.feedback.strip_edges()
	_show_approve(found, each)


func _make_checks(each: SeCast.Candidate) -> void:
	for child: Node in _checks.get_children():
		_checks.remove_child(child)
		child.queue_free()
	for check: Dictionary in each.checks:
		var line: Label = Label.new()
		line.theme_type_variation = {"ok": &"SeSmall", "warn": &"SeWarn", "fail": &"SeBad"} \
				.get(str(check.get("level", "")), &"SeSmall")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var fix: String = str(check.get("fix", ""))
		line.text = "%s%s" % [check.get("what", ""), ("  →  " + fix) if not fix.is_empty() else ""]
		_checks.add_child(line)


func _show_approve(found: SeCast.Character, each: SeCast.Candidate) -> void:
	var busy: bool = not _cast.approving.is_empty()
	var replacing: bool = not found.approved.is_empty()
	_approve.text = "Replace what the game uses…" if replacing else "Approve this candidate"
	_approve.disabled = not each.blocked.is_empty() or each.approved or busy
	if busy:
		_approve.text = "Approving… (importing the model takes a minute)"
		_approve_note.text = "Godot stays usable. Don't close it until this finishes."
	elif each.approved:
		_approve_note.text = "This is the approved character."
	elif not each.blocked.is_empty():
		_approve_note.text = each.blocked
	elif replacing:
		_approve_note.text = "The game then uses this one everywhere. You'll be asked first; " \
				+ "the current one stays in History."
	else:
		_approve_note.text = "Approves exactly the model you're looking at (revision %s)." \
				% each.revision


func _show_history(found: SeCast.Character) -> void:
	_history_heading.visible = not found.history.is_empty()
	for child: Node in _history.get_children():
		_history.remove_child(child)
		child.queue_free()
	for index: int in range(found.history.size() - 1, -1, -1):
		var entry: Dictionary = found.history[index]
		var number: String = str(entry.get("candidate", "?"))
		var before: Variant = entry.get("replaced")
		var replaced: String = before if before is String else ""
		var kept: bool = found.candidate(number) != null
		var when: String = _when(str(entry.get("approved", "")))
		var words: String = when
		if not replaced.is_empty():
			words += ", replaced %s" % replaced
		if not kept:
			words += " (files gone)"
		var row: SeListRow = SeListRow.new("Candidate %s" % number, words,
				_area.services.editor.icon(&"History"))
		row.one_click = true
		if kept:
			row.tooltip_text = "Look at this version: its pictures, and watch it move."
			row.activated.connect(choose_candidate.bind(number))
		_history.add_child(row)


# ---- doing ---------------------------------------------------------------------------------
func _start_approval(replace: bool) -> void:
	var found: SeCast.Character = _cast.statuses.get(_name)
	var each: SeCast.Candidate = found.candidate(_number) if found != null else null
	if each == null:
		return
	_cast.approve(_name, _number, each.revision, replace)
	_area.services.say("Approving candidate %s… the model is imported again, which takes a minute."
			% _number)
	_area.mark_stale()


# The answer is about what was asked: the character, candidate and revision shown when the
# question came up, whatever has been clicked since.
func _on_replace_confirmed() -> void:
	if not _confirming or _pending.size() != 3:
		return
	_confirming = false
	var pending: PackedStringArray = _pending
	_pending = PackedStringArray()
	if _cast.approve(pending[0], pending[1], pending[2], true):
		_area.services.say("Replacing with candidate %s… the model is imported again, which "
				% pending[1] + "takes a minute.")
		_area.mark_stale()


func _on_replace_canceled() -> void:
	_confirming = false
	_pending = PackedStringArray()


func _on_cast_changed() -> void:
	# A status was read again: the pictures may be new.
	_pictures.clear()
	_area.mark_stale()


func _on_approved(_who: String) -> void:
	_area.services.editor.rescan()


func _replace_question(found: SeCast.Character, each: SeCast.Candidate) -> String:
	var who: String = _title_of(_name)
	return ("Replace %s's approved character (candidate %s) with candidate %s?\n\n"
			+ "From now on the game uses candidate %s everywhere %s appears. The cast file and "
			+ "every scene keep working as they are. Candidate %s stays in History, and you can "
			+ "make it the approved one again.\n\nThis doesn't back up the art: that's separate.") \
			% [who, found.approved.get("candidate", "?"), each.number, each.number, who,
			found.approved.get("candidate", "?")]


func _save_notes(say: bool = false) -> void:
	if _feedback_for.is_empty() or _name.is_empty() or not _feedback_for.contains("/"):
		return
	var parts: PackedStringArray = _feedback_for.split("/")
	var written: bool = _cast.save_feedback(parts[0], parts[1], _feedback.text)
	if say:
		_area.services.say("Saved your notes on candidate %s." % parts[1] if written
				else "Couldn't save the notes.", not written)
	var found: SeCast.Character = _cast.statuses.get(parts[0])
	var each: SeCast.Candidate = found.candidate(parts[1]) if found != null else null
	if each != null:
		each.feedback = _feedback.text.strip_edges()


func _on_sheet_chosen(id: StringName) -> void:
	_sheet = String(id)
	_area.mark_stale()


func _on_checks_toggled(open: bool) -> void:
	_checks.visible = open


# ---- small things --------------------------------------------------------------------------
func _default_candidate(found: SeCast.Character) -> String:
	var newest: SeCast.Candidate = found.newest()
	return newest.number if newest != null else ""


func _tile_picture(who: String) -> Texture2D:
	var named: String = _cast.reference_of(who)
	return _picture_of(named) if not named.is_empty() else null


func _picture_of(relative: String) -> Texture2D:
	if not _pictures.has(relative):
		_pictures[relative] = SeCast.load_picture("res://" + relative)
	return _pictures[relative]


func _sheet_of(number: String) -> Texture2D:
	var key: String = "%s/%s/%s" % [_name, number, _sheet]
	if not _pictures.has(key) or _pictures[key] == null:
		_pictures[key] = _cast.sheet(_name, number, _sheet)
	return _pictures[key]


static func _title_of(who: String) -> String:
	return who.replace("_", " ").capitalize()


static func _when(stamp: String) -> String:
	if stamp.is_empty():
		return "at an unknown time"
	return stamp.replace("T", " ").left(16)
