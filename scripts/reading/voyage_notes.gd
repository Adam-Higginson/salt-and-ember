extends RefCounted
## A spread keeps its place when the player adds to it. Each entry has a saved
## first-discovery position and a separate unread flag for its current revision.

const Cleaning = preload("res://scripts/intro/cottage_cleaning.gd")
const BRIAR: StringName = &"home_page_briar"
const HOUSE: StringName = &"home_page_cleaning"
const PASSAGE: StringName = &"home_page_passage"
const FAMILY: StringName = &"home_page_family"
const SONG: StringName = &"home_page_song"
const SAILS: StringName = &"home_page_sails"
const STARBACK: StringName = &"home_page_starback"
const UNREAD: Dictionary[StringName, StringName] = {
	BRIAR: &"home_unread_briar",
	PASSAGE: &"home_unread_passage",
	HOUSE: &"home_unread_cleaning",
	FAMILY: &"home_unread_family",
	SONG: &"home_unread_song",
	SAILS: &"home_unread_sails",
	STARBACK: &"home_unread_starback",
}
const BAG: Texture2D = preload("res://assets/journal/cleaning.png")
const HOUSEWORK: Texture2D = preload("res://assets/journal/housework.png")
const SUPPER: Texture2D = preload("res://assets/journal/supper.png")
const STEW: Texture2D = preload("res://assets/journal/grans_stew.png")
const TUNE: Texture2D = preload("res://assets/journal/grans_song.png")
const MONEY: Texture2D = preload("res://assets/journal/passage.png")
const LOOKOUT: Texture2D = preload("res://assets/journal/lookout.png")
const SUPPER_SAILS: Texture2D = preload("res://assets/journal/supper_sails.png")
const BORROWED: Texture2D = preload("res://assets/journal/borrowed_key.png")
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
		&"home_briar_cleared":
			record(state, BRIAR)
		&"home_journal":
			record(state, PASSAGE)
			if state.is_set(&"has_cleaning_bag"):
				record(state, HOUSE)
			if state.is_set(&"home_grans_song"):
				record(state, SONG)
		&"home_grans_song":
			if state.is_set(&"home_journal"):
				record(state, SONG)
		&"has_cleaning_bag":
			if state.is_set(&"home_journal"):
				record(state, HOUSE)
		&"home_island_map", &"home_clean_reward":
			if state.is_set(HOUSE):
				state.set_flag(UNREAD[HOUSE])
		_ when flag in Cleaning.WINDOWS or flag in Cleaning.FLOORS:
			if state.is_set(HOUSE) and (state.is_set(&"home_island_map") \
					or flag in [&"home_clean_kitchen", &"home_clean_door"]):
				state.set_flag(UNREAD[HOUSE])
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
		if state.is_set(&"has_cleaning_bag"):
			record(state, HOUSE, false)
	if book.is_started(&"home_family"):
		record(state, FAMILY, false)
	if state.is_set(&"home_journal") and state.is_set(&"home_grans_song"):
		record(state, SONG, false)
	if state.is_set(&"home_briar_cleared"):
		record(state, BRIAR, false)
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
			BRIAR:
				_briar(pages)
			HOUSE:
				_house(pages, state)
			PASSAGE:
				_pair(pages, entry, MONEY, "Passage for two",
						"Clem and I are saving for two passages. Nell found our plans.",
						"We earned 15 gold. Nell added another coin for the journey.")
			FAMILY:
				_supper(pages, state, book)
			SONG:
				_pair(pages, entry, TUNE, "Gran's song",
						"Nell followed a little gold light through the fog. The harbour lamp was empty.",
						"A, C, B. Left, up, right. Clem came in on the last note.")
			SAILS:
				var seen: bool = state.is_set(&"find_hideout_spyglass")
				var trip: bool = state.is_set(&"home_wood_trip")
				var quest: Quest = book.find(&"home_wood" if trip else &"home_sail")
				var stage: QuestStage = book.current_stage(quest.id)
				var words: String = stage.journal if stage != null else quest.journal
				var art: Texture2D = RETURNERS if seen else LOOKOUT
				var route: String = "I drew the lights of the three beacons."
				if not seen and state.is_set(&"home_grans_song"):
					art = SUPPER_SAILS
					route = "Clem saw the sails from Nell's window. There's still time to draw them."
				if trip:
					route = "Over the plank bridge and past Tess's beans."
					if state.is_set(&"home_wood_entered"):
						route = "Clem took the path past the little cones towards the shrine."
				_pair(pages, entry, BORROWED if trip else art, quest.title, words, route)
				pages.pages[start].pennant = seen
			STARBACK:
				_pair(pages, entry, WHALE, "The Starback",
						"I thought it was a rock until it took a breath.",
						"Little flecks of gold all along its back.")
	if first_unread >= 0:
		pages.opens_at = first_unread
	elif active >= 0:
		pages.opens_at = active


static func _briar(pages: Book) -> void:
	var roots: BookPage = BookPage.make("The walking stump", PackedStringArray([
		"Its bark turned the knife. I had to move aside and wait for its fist to stick.",
		"Nell is going to ask where the nick in her blade came from."]))
	var stone: BookPage = BookPage.make("By the shrine", PackedStringArray([
		"Something fog-touched, here on our island. With the beacon still burning.",
		"Clem knows every inch of that stone. Neither of us remembers those marks."]))
	for page: BookPage in [roots, stone]:
		page.handwritten = true
		page.unread_flag = UNREAD[BRIAR]
		pages.pages.append(page)


static func _house(pages: Book, state: DialogueState) -> void:
	var offered: bool = state.is_set(&"home_island_map")
	var words: String
	if offered:
		words = Cleaning.favour(state)
	elif not state.is_set(&"home_clean_kitchen"):
		words = "I need to wash the salt off the kitchen window."
		if not state.is_set(&"home_clean_door"):
			words += " Our muddy footprints by the front door need scrubbing too."
	elif not state.is_set(&"home_clean_door"):
		words = "I still need to scrub the muddy boards by the front door."
	else:
		words = "I can see the bay through the glass again. I'll tell Nell we're done."
	_pair(pages, HOUSE, HOUSEWORK if offered else BAG, "Nell's cleaning bag",
			"Equip the bag. Sponge the glass, brush the boards, rinse, wipe dry and empty the bucket.", words)
	var tasks: BookPage = pages.pages.back()
	tasks.heading = "A house that shines"
	# Centres on the right leaf. The two rows below the offer are tallies,
	# so any order of washing and scrubbing fills them from the left.
	if state.is_set(&"home_clean_kitchen"):
		tasks.pencil_ticks.append(Vector2(72, 490))
	if state.is_set(&"home_clean_door"):
		tasks.pencil_ticks.append(Vector2(71, 540))
	if not offered:
		return
	tasks.pencil_ticks.append(Vector2(71, 592))
	var glass: int = Cleaning.WINDOWS.size() - 1 - Cleaning.remaining(state, Cleaning.WINDOWS.keys())
	var mud: int = Cleaning.FLOORS.size() - 1 - Cleaning.remaining(state, Cleaning.FLOORS.keys())
	for i: int in glass:
		tasks.pencil_ticks.append(Vector2(411 + 63 * i, 753))
	for i: int in mud:
		tasks.pencil_ticks.append(Vector2(416 + 63 * i, 809))
	if state.is_set(&"home_clean_reward"):
		tasks.pencil_ticks.append(Vector2(70, 865))


static func _pair(pages: Book, entry: StringName, art: Texture2D, heading: String,
		left: String, right: String) -> void:
	var half: float = art.get_width() * 0.5
	for side: int in 2:
		var page: BookPage = BookPage.make(heading if side == 0 else "",
				(left if side == 0 else right).split("\n"))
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
