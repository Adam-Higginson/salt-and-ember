@tool
class_name SeScriptFlows
extends RefCounted
## What each click in the [SeScriptPanel] offers and then does: the names a
## picker lists, from the [SeCatalog], and the [ScriptEdits] step a choice makes.
##
## In a picker's items, an id starting [code]=[/code] is a value to take; one
## starting [code]@[/code] is something to do.

const PAUSES: PackedStringArray = ["0.5", "1.0", "1.5", "2.0", "3.0"]
## How strongly a mood is worn, as the card offers it: the number, then its name.
const MOOD_STRENGTHS: Array[Array] = [["0.3", "Slightly"], ["0.6", "Quite"], ["1", "Fully"]]

var _panel: SeScriptPanel


func _init(panel: SeScriptPanel) -> void:
	_panel = panel


# ---- adding ------------------------------------------------------------------

func add_line() -> void:
	var card: ScriptView.Card = _panel.selected_card()
	_panel.apply(ScriptEdits.add_line(_panel.model(), _panel.section(), card,
			next_speaker(card)), true)


func add_choice() -> void:
	_panel.apply(ScriptEdits.add_choice(_panel.model(), _panel.section(),
			_panel.selected_card()), true)


func add_reply(card_id: int) -> void:
	_panel.apply(ScriptEdits.add_reply(_panel.model(), _panel.section(),
			_panel.card_by_id(card_id)), true)


func add_pause() -> void:
	_add_cue(_card_for_cue(), &"wait", [ScriptEdits.PAUSE_SECONDS])


func add_camera(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask(_shot_items(), func(value: String) -> void:
			_add_cue(card, &"shot", [value] if value == "free" else [value, "cut"]), anchor)


func add_move(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask(_move_items(), func(value: String) -> void:
			_add_cue(card, &"play", [value]), anchor)


func add_sound(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask(_sound_items(), func(value: String) -> void:
			_add_cue(card, &"sound", [value]), anchor, _hear_sound)


func add_music(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	var items: Array[SePickerItem] = _music_items()
	items.append(SePickerItem.new("=stop", "Stop the music", "Music"))
	_ask(items, func(value: String) -> void:
			_add_cue(card, &"music", [value]), anchor, _hear_music)


func add_fade(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask(_fade_items(), func(value: String) -> void:
			_add_cue(card, &"fade", [value]), anchor)


func add_wait_for() -> void:
	_add_cue(_card_for_cue(), &"wait_for", ["interact"])


func add_flag(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	var items: Array[SePickerItem] = []
	for flag: SeCatalogScript.Option in _script_catalog().flags():
		items.append(SePickerItem.new("=%s" % flag.id, flag.title, flag.group, flag.detail))
	_ask(items, func(value: String) -> void:
			_panel.apply(ScriptEdits.add_flag(_panel.model(), _panel.section(), card,
					StringName(value))), anchor)


## What someone does as the card [param card_id] comes up (0 for the one in hand).
## Its speaker is meant unless [param who] says otherwise.
func add_performance(card_id: int, anchor: Control, who: StringName = &"") -> void:
	var card: ScriptView.Card = _panel.card_by_id(card_id) if card_id != 0 \
			else _card_for_cue()
	var person: StringName = who
	if person == &"" and card != null and card.kind == ScriptView.Kind.LINE:
		var line: DlgLine = _panel.model().line_by_id(card.id)
		if line.speaker != &"" and line.speaker != &"narrator":
			person = line.speaker
	if person == &"":
		_ask_who("Who does something?", anchor, func(picked: StringName) -> void:
				add_performance.call_deferred(card.id if card != null else 0, anchor, picked))
		return
	var items: Array[SePickerItem] = _performance_items(person)
	items.append(SePickerItem.new("@who", "Someone else…", _person(person)))
	_ask(items, func(value: String) -> void:
			_add_cue(card, &"anim", [String(person), value]), anchor, Callable(),
			func(_action: String) -> void:
				_ask_who.call_deferred("Who does something?", anchor,
						func(picked: StringName) -> void:
							add_performance.call_deferred(card.id if card != null else 0,
									anchor, picked)))


## A mood for someone's face: who first, then which.
func add_mood(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask_who("Whose face?", anchor, func(who: StringName) -> void:
			_ask.call_deferred(_mood_items(), func(value: String) -> void:
					_add_cue(card, &"mood", [String(who), value]), anchor))


## Where someone's eyes look: who first, then at what.
func add_gaze(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask_who("Who looks?", anchor, func(who: StringName) -> void:
			_ask.call_deferred(_gaze_items(who), func(value: String) -> void:
					_add_cue(card, &"gaze", [String(who), value]), anchor))


## A blink for someone.
func add_blink(anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask_who("Who blinks?", anchor, func(who: StringName) -> void:
			_add_cue(card, &"blink", [String(who)]))


## Walks, puts or turns someone: who first, then where.
func add_staging(verb: StringName, anchor: Control) -> void:
	var card: ScriptView.Card = _card_for_cue()
	_ask_who("Who?", anchor, func(who: StringName) -> void:
			var items: Array[SePickerItem] = _face_items(who) if verb == &"face" \
					else _mark_items(verb != &"place")
			_ask.call_deferred(items, func(value: String) -> void:
					_add_cue(card, verb, [String(who), value]), anchor))


func add_jump(anchor: Control) -> void:
	var card: ScriptView.Card = _panel.selected_card()
	_ask_target(anchor, func(target: StringName) -> void:
			_panel.apply(ScriptEdits.add_jump(_panel.model(), _panel.section(), card, target)),
			Callable())


func new_section(at: Vector2) -> void:
	_panel.popups.ask_name("What's the new section for? (such as “You ring”)", "Add section",
			at, func(title: String) -> void:
				var step: ScriptStep = ScriptEdits.new_section(_panel.model(), title,
						next_speaker(_panel.selected_card()))
				if _panel.apply(step):
					_panel.show_line(step.focus_id, true))


func rename_section(section: StringName, at: Vector2) -> void:
	_panel.popups.ask_name("Rename this section. Everything that goes to it follows.",
			"Rename", at, func(title: String) -> void:
				var name: StringName = ScriptEdits.section_name(_panel.model(), title, section)
				if _panel.apply(ScriptEdits.rename_section(_panel.model(), section, title)):
					_panel.show_section(name),
			WorkspaceNames.words(String(section)))


# ---- changing what's there ---------------------------------------------------

func change_speaker(card_id: int, anchor: Control) -> void:
	var line: DlgLine = _panel.model().line_by_id(card_id)
	if line == null:
		return
	var items: Array[SePickerItem] = _people_items("=")
	# No line is ever yours: you're offered for walking and looking only.
	for index: int in range(items.size() - 1, -1, -1):
		if items[index].id == "=player":
			items.remove_at(index)
	_ask(items, func(value: String) -> void:
			_panel.apply(ScriptEdits.speaker(_panel.model(), card_id, StringName(value))),
			anchor)


func change_target(line_id: int, anchor: Control) -> void:
	_ask_target(anchor, func(target: StringName) -> void:
			_panel.apply(ScriptEdits.target(_panel.model(), line_id, target)),
			func(title: String) -> void:
				_panel.apply(ScriptEdits.branch_to_new_section(_panel.model(), line_id, title,
						next_speaker(_panel.selected_card()))))


## The picker for a chip: other things it could be, then what can be done with it.
func change_cue(card_id: int, line_id: int, anchor: Control) -> void:
	var line: DlgLine = _panel.model().line_by_id(line_id)
	var card: ScriptView.Card = _panel.card_by_id(card_id)
	if line == null or card == null:
		return
	var items: Array[SePickerItem] = []
	var actions: Dictionary[String, Callable] = {}
	var preview: Callable = Callable()
	var take: Callable = Callable()
	var args: PackedStringArray = line.args
	var first: String = args[0] if not args.is_empty() else ""
	var second: String = args[1] if args.size() > 1 else ""
	var verb: StringName = line.verb if line.kind == DlgLine.Kind.CUE else &""
	match verb:
		&"shot":
			var cut: bool = second == "cut"
			items = _shot_items()
			take = func(value: String) -> void:
					_set_args(line_id, [value, "cut"] if cut and value != "free" else [value])
			if first != "free":
				_action(items, actions, "@cut", "Glide there" if cut else "Cut straight there",
						func() -> void: _set_args(line_id, [first] if cut else [first, "cut"]))
		&"anim":
			var how: String = args[2] if args.size() > 2 else ""
			items = _performance_items(StringName(first))
			take = func(value: String) -> void:
					_set_args(line_id, [first, value, how] if not how.is_empty()
							else [first, value])
			for each: Array in [["loop", "Round and round"], ["hold", "Hold the last pose"],
					["", "Once through"]]:
				var mode: String = each[0]
				var said: String = each[1]
				if mode != how:
					_action(items, actions, "@how_" + mode, said, func() -> void:
							_set_args(line_id, [first, second, mode] if not mode.is_empty()
									else [first, second]))
			_action(items, actions, "@who", "Someone else…", func() -> void:
					_ask_who.call_deferred("Who does it?", anchor, func(who: StringName) -> void:
							var changed: PackedStringArray = args.duplicate()
							changed[0] = String(who)
							_set_args(line_id, changed)))
		&"play", &"start", &"queue":
			items = _move_items()
			take = func(value: String) -> void: _set_args(line_id, [value])
			for each: Array in [[&"play", "The script waits for it"],
					[&"start", "Plays under what follows"],
					[&"queue", "Follows what's playing"]]:
				var other: StringName = each[0]
				var said: String = each[1]
				if other != verb:
					_action(items, actions, "@" + String(other), said, func() -> void:
							_panel.apply(ScriptEdits.cue_verb(_panel.model(), line_id, other,
									args)))
		&"walk", &"send", &"go", &"place":
			items = _mark_items(verb != &"place")
			take = func(value: String) -> void: _set_args(line_id, [first, value])
			_action(items, actions, "@who", "Someone else…", func() -> void:
					_ask_who.call_deferred("Who?", anchor, func(who: StringName) -> void:
							_set_args(line_id, [String(who), second])))
			if verb == &"walk" or verb == &"send":
				var other: StringName = &"send" if verb == &"walk" else &"walk"
				_action(items, actions, "@verb", "Don't wait for them" if verb == &"walk"
						else "Wait until they arrive", func() -> void:
							_panel.apply(ScriptEdits.cue_verb(_panel.model(), line_id, other,
									args)))
		&"face":
			items = _face_items(StringName(first))
			take = func(value: String) -> void: _set_args(line_id, [first, value])
		&"mood":
			items = _mood_items()
			take = func(value: String) -> void:
					var changed: PackedStringArray = args.duplicate()
					changed[1] = value
					_set_args(line_id, changed)
			for each: Array in MOOD_STRENGTHS:
				var strength: String = each[0]
				var said: String = each[1]
				_action(items, actions, "@how_" + strength, said, func() -> void:
						var changed: PackedStringArray = args.duplicate()
						if changed.size() < 3:
							changed.resize(3)
						changed[2] = strength
						_set_args(line_id, changed))
		&"gaze":
			items = _gaze_items(StringName(first))
			take = func(value: String) -> void:
					var changed: PackedStringArray = args.duplicate()
					changed[1] = value
					_set_args(line_id, changed)
		&"hide", &"show", &"home":
			items = _people_items("=")
			take = func(value: String) -> void: _set_args(line_id, [value])
		&"wait":
			for seconds: String in PAUSES:
				items.append(SePickerItem.new("=" + seconds, "%s seconds" % seconds, "Pause"))
			take = func(value: String) -> void: _set_args(line_id, [value])
			_action(items, actions, "@seconds", "Another length…", func() -> void:
					_panel.popups.ask_name.call_deferred("How many seconds?", "Set",
							anchor.get_screen_position(), func(typed: String) -> void:
								if typed.is_valid_float() and typed.to_float() > 0.0:
									_set_args(line_id, [typed])
								else:
									_panel.services.say("A pause is a number of seconds.", true),
							first))
		&"wait_for":
			items = [SePickerItem.new("=interact", "Wait for Interact", "Wait"),
					SePickerItem.new("=any", "Wait for any button", "Wait")]
			take = func(value: String) -> void:
					var changed: PackedStringArray = args.duplicate()
					changed[0] = value
					_set_args(line_id, changed)
		&"sound":
			items = _sound_items()
			preview = _hear_sound
			take = func(value: String) -> void: _set_args(line_id, [value])
		&"music":
			items = _music_items()
			items.append(SePickerItem.new("=stop", "Stop the music", "Music"))
			preview = _hear_music
			take = func(value: String) -> void:
					_set_args(line_id, ScriptEdits.music_args(args, value))
		&"fade":
			items = _fade_items()
			take = func(value: String) -> void:
					var changed: PackedStringArray = args.duplicate()
					changed[0] = value
					_set_args(line_id, changed)
	var at: int = card.cue_ids.find(line_id)
	if at > 0:
		_action(items, actions, "@earlier", "Happen earlier", func() -> void:
				_move_cue(card_id, line_id, -1))
	if at >= 0 and at < card.cue_ids.size() - 1:
		_action(items, actions, "@later", "Happen later", func() -> void:
				_move_cue(card_id, line_id, 1))
	_action(items, actions, "@remove", "Remove", func() -> void:
			_panel.apply(ScriptEdits.remove_statement(_panel.model(), line_id)))
	_ask(items, take, anchor, preview, func(action: String) -> void:
			if actions.has(action):
				actions[action].call())


# ---- menus -------------------------------------------------------------------

func card_menu(card_id: int, at: Vector2) -> void:
	var found: Array[ScriptView.Card] = _panel.cards_now()
	var index: int = ScriptView.index_of(found, card_id)
	if index < 0:
		return
	var card: ScriptView.Card = found[index]
	var entries: Array = [
		["Move up", _move_card.bind(card_id, -1) if index > 0 else Callable()],
		["Move down", _move_card.bind(card_id, 1) if index < found.size() - 1 else Callable()],
		[],
		["Add a line after", add_line],
	]
	if card.kind == ScriptView.Kind.CHOICE:
		entries.append(["Add a reply", add_reply.bind(card_id)])
	entries.append([])
	var what: String = "Remove choice" if card.kind == ScriptView.Kind.CHOICE else "Remove"
	entries.append([what, func() -> void:
			_panel.apply(ScriptEdits.remove_card(_panel.model(),
					_panel.card_by_id(card_id)))])
	_panel.popups.show_menu(entries, at)


func reply_menu(card_id: int, line_id: int, at: Vector2) -> void:
	_panel.popups.show_menu([
		["Add a reply", add_reply.bind(card_id)],
		["Remove this reply", func() -> void:
				_panel.apply(ScriptEdits.remove_statement(_panel.model(), line_id))],
	], at)


func section_menu(section: StringName, at: Vector2) -> void:
	_panel.popups.show_menu([
		["Rename…", rename_section.bind(section, at)],
		["Remove section", func() -> void:
				_panel.apply(ScriptEdits.remove_section(_panel.model(), section))],
	], at)


## "More…": everything the add row has no button for.
func more_menu(anchor: Control) -> void:
	var at: Vector2 = anchor.get_screen_position() + Vector2(0, anchor.size.y)
	_panel.popups.show_menu([
		["Performance…", add_performance.bind(0, anchor)],
		["Walk someone…", add_staging.bind(&"walk", anchor)],
		["Put someone at…", add_staging.bind(&"place", anchor)],
		["Turn someone to…", add_staging.bind(&"face", anchor)],
		["Mood…", add_mood.bind(anchor)],
		["Look at…", add_gaze.bind(anchor)],
		["Blink", add_blink.bind(anchor)],
		[],
		["Music…", add_music.bind(anchor)],
		["Fade…", add_fade.bind(anchor)],
		["Wait for a button", add_wait_for],
		["Set a story flag…", add_flag.bind(anchor)],
		[],
		["Jump…", add_jump.bind(anchor)],
		["New section…", new_section.bind(at)],
	], at)


# ---- helpers -----------------------------------------------------------------

## Who a new line is probably by: the other side of the exchange, if there is one.
func next_speaker(card: ScriptView.Card) -> StringName:
	var spoken: Array[StringName] = []
	var found: Array[ScriptView.Card] = _panel.cards_now()
	var upto: int = ScriptView.index_of(found, card.id) if card != null else found.size() - 1
	for index: int in range(upto, -1, -1):
		var line: DlgLine = _panel.model().line_by_id(found[index].id)
		if found[index].kind == ScriptView.Kind.LINE and not spoken.has(line.speaker):
			spoken.append(line.speaker)
		if spoken.size() == 2:
			return spoken[1]
	if not spoken.is_empty():
		return spoken[0]
	var anyone: Array[StringName] = _panel.model().speakers()
	return anyone[0] if not anyone.is_empty() else &"narrator"


# The card a new cue happens at: the one in hand, else the section's last.
func _card_for_cue() -> ScriptView.Card:
	var card: ScriptView.Card = _panel.selected_card()
	if card != null:
		return card
	var found: Array[ScriptView.Card] = _panel.cards_now()
	return found[-1] if not found.is_empty() else null


func _add_cue(card: ScriptView.Card, verb: StringName, args: PackedStringArray) -> void:
	_panel.apply(ScriptEdits.add_cue(_panel.model(), _panel.section(), card, verb, args))


func _set_args(line_id: int, args: PackedStringArray) -> void:
	_panel.apply(ScriptEdits.cue_args(_panel.model(), line_id, args))


func _move_cue(card_id: int, line_id: int, delta: int) -> void:
	var card: ScriptView.Card = _panel.card_by_id(card_id)
	if card != null:
		_panel.apply(ScriptEdits.move_cue(_panel.model(), _panel.section(), card, line_id,
				delta))


func _move_card(card_id: int, delta: int) -> void:
	var at: int = ScriptView.index_of(_panel.cards_now(), card_id)
	_panel.apply(ScriptEdits.move_card(_panel.model(), _panel.section(), at, delta))


# Opens the picker. A "=value" choice goes to [param take]; an "@action" one to
# [param act].
func _ask(items: Array[SePickerItem], take: Callable, anchor: Control,
		preview: Callable = Callable(), act: Callable = Callable()) -> void:
	var icon: Texture2D = _panel.services.editor.icon(&"Play") if preview.is_valid() else null
	_panel.popups.ask(items, func(id: String) -> void:
			if id == "@home":
				_panel.services.show_area(&"home")
			elif id.begins_with("=") and take.is_valid():
				take.call(id.substr(1))
			elif id.begins_with("@") and act.is_valid():
				act.call(id),
			anchor, preview, icon)


func _action(items: Array[SePickerItem], actions: Dictionary[String, Callable], id: String,
		label: String, action: Callable) -> void:
	items.append(SePickerItem.new(id, label, "This one"))
	actions[id] = action


func _ask_who(_question: String, anchor: Control, then: Callable) -> void:
	_ask(_people_items("="), func(value: String) -> void: then.call(StringName(value)), anchor)


func _ask_target(anchor: Control, then: Callable, to_new: Callable) -> void:
	var items: Array[SePickerItem] = []
	for section: DlgSection in _panel.model().sections():
		items.append(SePickerItem.new("=%s" % section.name,
				WorkspaceNames.words(String(section.name)), "Sections", String(section.name)))
	items.append(SePickerItem.new("=END", "The end", "Or"))
	if to_new.is_valid():
		items.append(SePickerItem.new("@new", "A new section…", "Or"))
	_ask(items, func(value: String) -> void: then.call(StringName(value)), anchor, Callable(),
			func(_new: String) -> void:
				_panel.popups.ask_name.call_deferred("What's the new section for?",
						"Add section", anchor.get_screen_position(), to_new))


# Those speaking in this conversation, then who else is where it plays, then
# everyone.
func _people_items(prefix: String) -> Array[SePickerItem]:
	var speaking: Array[StringName] = _panel.model().speakers()
	var titles: Dictionary[StringName, String] = {}
	for person: SeCatalogScript.Option in _script_catalog().speakers():
		titles[person.id] = person.title
	# You never speak a line, but you walk, look and sit.
	if not titles.has(&"player"):
		titles[&"player"] = "You"
	var there: Dictionary[StringName, bool] = {}
	var at: String = _panel.location()
	if not at.is_empty():
		for thing: WorkspaceThing in SeCatalogDirect.of(_panel.services.catalog).people(at):
			there[StringName(thing.id)] = true
			if not titles.has(StringName(thing.id)):
				titles[StringName(thing.id)] = thing.title
	var items: Array[SePickerItem] = []
	var around: Array[SePickerItem] = []
	var rest: Array[SePickerItem] = []
	var around_title: String = "In %s" % _where()
	for id: StringName in titles:
		if speaking.has(id):
			items.append(SePickerItem.new(prefix + String(id), titles[id], "Has lines",
					String(id)))
		elif there.has(id):
			around.append(SePickerItem.new(prefix + String(id), titles[id], around_title,
					String(id)))
		else:
			rest.append(SePickerItem.new(prefix + String(id), titles[id], "Everyone", String(id)))
	items.append_array(around)
	items.append_array(rest)
	return items


func _shot_items() -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	var at: String = _panel.location()
	var where: String = _where()
	if not at.is_empty():
		for shot: WorkspaceThing in SeCatalogDirect.of(_panel.services.catalog).shots(at):
			items.append(SePickerItem.new("=" + shot.id, shot.title, where, shot.id))
	if items.is_empty():
		items.append(_nowhere("shots"))
	items.append(SePickerItem.new("=free", "Your own camera", "Or", "free"))
	return items


func _mark_items(or_home: bool) -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	var at: String = _panel.location()
	var where: String = _where()
	if not at.is_empty():
		for mark: WorkspaceThing in SeCatalogDirect.of(_panel.services.catalog).marks(at):
			items.append(SePickerItem.new("=" + mark.id, mark.title, where, mark.id))
	if items.is_empty():
		items.append(_nowhere("marks"))
	if or_home:
		items.append(SePickerItem.new("=home", "Home (where they started)", "Or", "home"))
	return items


func _face_items(who: StringName) -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	for item: SePickerItem in _people_items("="):
		if item.id != "=%s" % who:
			items.append(item)
	var at: String = _panel.location()
	if not at.is_empty():
		for mark: WorkspaceThing in SeCatalogDirect.of(_panel.services.catalog).marks(at):
			items.append(SePickerItem.new("=" + mark.id, mark.title, _where(), mark.id))
	return items


# The moods a face can wear, then going back to what the character is doing.
func _mood_items() -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	for mood: String in FaceMoods.NAMES:
		items.append(SePickerItem.new("=" + mood, mood.capitalize(), "Moods"))
	items.append(SePickerItem.new("=" + FaceMoods.AUTO, "Back to what they're doing", "Moods"))
	return items


# Where the eyes can look: straight ahead, a person or a mark.
func _gaze_items(who: StringName) -> Array[SePickerItem]:
	var items: Array[SePickerItem] = [
			SePickerItem.new("=" + FaceMoods.AHEAD, "Straight ahead", "Look")]
	items.append_array(_face_items(who))
	return items


func _move_items() -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	var at: String = _panel.location()
	if not at.is_empty():
		for move: SeCatalogDirect.Move in SeCatalogDirect.of(_panel.services.catalog).moves(at):
			items.append(SePickerItem.new("=%s" % move.id, move.title, _where(), String(move.id)))
	if items.is_empty():
		items.append(_nowhere("moves"))
	return items


func _performance_items(who: StringName) -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	var script: SeCatalogScript = _script_catalog()
	for option: SeCatalogScript.Option in script.performances(_panel.location(), who):
		items.append(SePickerItem.new("=%s" % option.id,
				ScriptCue.plain_name(ScriptCue.MOTION, String(option.id)),
				option.group, String(option.id)))
	if items.is_empty():
		items.append(SePickerItem.new("@home", "No performances found for them here",
				"Nothing to pick"))
	return items


func _sound_items() -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	for sound: SeCatalogScript.Option in _script_catalog().sounds(_panel.location()):
		items.append(SePickerItem.new("=%s" % sound.id, sound.title, sound.group,
				String(sound.id)))
	return items


func _music_items() -> Array[SePickerItem]:
	var items: Array[SePickerItem] = []
	for track: SeCatalogScript.Option in _script_catalog().music():
		items.append(SePickerItem.new("=%s" % track.id, track.title, track.group,
				String(track.id)))
	return items


func _fade_items() -> Array[SePickerItem]:
	return [SePickerItem.new("=out", "Fade out", "Fade"),
			SePickerItem.new("=in", "Fade in", "Fade"),
			SePickerItem.new("=white", "Fade to white", "Fade")]


# The item that says there's nothing to pick, and goes to where that's fixed.
func _nowhere(what: String) -> SePickerItem:
	var where: String = _where()
	var said: String = "%s has no %s yet" % [where, what] if not where.is_empty() \
			else "Open a location to pick %s" % what
	return SePickerItem.new("@home", said, "Nothing to pick")


func _where() -> String:
	return SeCatalogPlaces.of(_panel.services.catalog).name_of(_panel.location())


func _person(who: StringName) -> String:
	return SeCatalogStory.of(_panel.services.catalog).person_name(who)


func _script_catalog() -> SeCatalogScript:
	return SeCatalogScript.of(_panel.services.catalog)


func _hear_sound(id: String) -> void:
	var clip: SoundClip = AudioLibrary.sound(StringName(id.substr(1)))
	_hear(clip.recording if clip != null else "", id)


func _hear_music(id: String) -> void:
	var track: MusicTrack = AudioLibrary.music(StringName(id.substr(1)))
	_hear(track.recording if track != null else "", id)


# Reads the recording's path as data: the sound's script is only a placeholder
# in the editor if it isn't a tool.
func _hear(recording: String, id: String) -> void:
	if recording.is_empty() or not ResourceLoader.exists(recording):
		_panel.services.say("There's no recording to hear for %s." % id.substr(1), true)
		return
	_panel.popups.play_preview(load(recording) as AudioStream)
