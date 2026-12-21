extends RefCounted
## A spread keeps its place when the player adds to it. Each entry has a saved
## first-discovery position and a separate unread flag for its current revision.

const PASSAGE: StringName = &"home_page_passage"
const FAMILY: StringName = &"home_page_family"
const SAILS: StringName = &"home_page_sails"
const STARBACK: StringName = &"home_page_starback"
const UNREAD: Dictionary[StringName, StringName] = {
	PASSAGE: &"home_unread_passage",
	FAMILY: &"home_unread_family",
	SAILS: &"home_unread_sails",
	STARBACK: &"home_unread_starback",
}
const SUPPER: Texture2D = preload("res://assets/journal/supper.png")
const STEW: Texture2D = preload("res://assets/journal/grans_stew.png")
const MONEY: Texture2D = preload("res://assets/journal/passage.png")
const LOOKOUT: Texture2D = preload("res://assets/journal/lookout.png")
const RETURNERS: Texture2D = preload("res://assets/journal/returners.png")
const WHALE: Texture2D = preload("res://assets/journal/starback.png")


static func record(state: DialogueState, entry: StringName, notify: bool = true) -> void:
	if state.is_set(entry):
		return
	var last: int = 0
	for key: StringName in UNREAD:
		last = maxi(last, state.value(key))
	state.set_flag(entry, last + 1)
	if notify:
		state.set_flag(UNREAD[entry])


static func changed(state: DialogueState, flag: StringName) -> void:
	match flag:
		&"home_journal":
			record(state, PASSAGE)
		&"quest.home_family.started":
			record(state, FAMILY)
		&"home_supper_served":
			if state.is_set(FAMILY):
				state.set_flag(UNREAD[FAMILY])
		&"quest.home_sail.started":
			record(state, SAILS)
		&"find_hideout_spyglass":
			if state.is_set(SAILS):
				state.set_flag(UNREAD[SAILS])


static func has_unread(state: DialogueState) -> bool:
	for flag: StringName in UNREAD.values():
		if state.is_set(flag):
			return true
	return false


## Older voyages have story progress but no page positions.
static func restore(state: DialogueState, book: QuestBook) -> void:
	if state.is_set(&"home_journal"):
		record(state, PASSAGE, false)
	if book.is_started(&"home_family"):
		record(state, FAMILY, false)
	if book.is_started(&"home_sail"):
		record(state, SAILS, false)


static func append_to(pages: Book, state: DialogueState, book: QuestBook) -> void:
	var entries: Array[StringName] = []
	for key: StringName in UNREAD:
		if state.is_set(key):
			entries.append(key)
	entries.sort_custom(func(a: StringName, b: StringName) -> bool:
		return state.value(a) < state.value(b))
	var first_unread: int = -1
	var active: int = -1
	for entry: StringName in entries:
		if pages.pages.size() % 2 != 0:
			var blank: BookPage = BookPage.new()
			blank.handwritten = true
			pages.pages.append(blank)
		var start: int = pages.pages.size()
		if state.is_set(UNREAD[entry]) and first_unread < 0:
			first_unread = start
		if (entry == FAMILY and book.is_active(&"home_family")) \
				or (entry == SAILS and book.is_active(&"home_sail")) \
				or (entry == PASSAGE and book.is_active(&"home_voyage")):
			active = start
		match entry:
			PASSAGE:
				_pair(pages, entry, MONEY, "Passage for two",
						"Clem and I are saving for two passages. Nell found our plans.",
						"We earned 15 gold. Nell added another coin for the journey.")
			FAMILY:
				_supper(pages, state, book)
			SAILS:
				var seen: bool = state.is_set(&"find_hideout_spyglass")
				var quest: Quest = book.find(&"home_sail")
				var stage: QuestStage = book.current_stage(quest.id)
				var words: String = stage.journal if stage != null else quest.journal
				_pair(pages, entry, RETURNERS if seen else LOOKOUT, quest.title,
						words, "I drew the lights of the three beacons.")
				pages.pages[start].pennant = seen
			STARBACK:
				_pair(pages, entry, WHALE, "The Starback",
						"I thought it was a rock until it took a breath.",
						"Little flecks of gold all along its back.")
	if first_unread >= 0:
		pages.opens_at = first_unread
	elif active >= 0:
		pages.opens_at = active


static func _pair(pages: Book, entry: StringName, art: Texture2D, heading: String,
		left: String, right: String) -> void:
	var half: float = art.get_width() * 0.5
	for side: int in 2:
		var page: BookPage = BookPage.make(heading if side == 0 else "",
				PackedStringArray([left if side == 0 else right]))
		page.handwritten = true
		page.illustration = AtlasTexture.new()
		page.illustration.atlas = art
		page.illustration.region = Rect2(side * half, 0, half, art.get_height())
		page.unread_flag = UNREAD[entry]
		pages.pages.append(page)


static func _supper(pages: Book, state: DialogueState, book: QuestBook) -> void:
	var quest: Quest = book.find(&"home_family")
	var stage: QuestStage = book.current_stage(quest.id)
	var words: String = quest.journal if stage == null else stage.journal
	if stage != null and stage.id == &"gather":
		if state.is_set(&"home_supper_thyme"):
			words = "I've picked the thyme. Tom has a herring for us on the promenade."
		elif state.is_set(&"shop.fishmonger.herring"):
			words = "I've got the herring. I still need a sprig of thyme from Bea's garden."
	var cooked: bool = state.is_set(&"home_supper_served")
	_pair(pages, FAMILY, STEW if cooked else SUPPER, quest.title, words,
			"Three cuts to fillet the fish. Add it to the stock with thyme and serve on gold."
			if cooked else "Clem used to stand on a stool to stir the pot.")
