extends RefCounted
## A spread keeps its place when the player adds to it. Each entry has a saved
## first-discovery position and a separate unread flag for its current revision.

const Cleaning = preload("res://scripts/intro/cottage_cleaning.gd")
const Recipes = preload("res://scripts/reading/recipe_notes.gd")
const Shopping = preload("res://scripts/intro/shopping.gd")
## Where the paintings are.
const PAINTINGS: String = "res://assets/journal/"
const ANSWER: StringName = &"home_page_answer"
# The paintings are named here and read when a page wants one: held by the script,
# all of them were read before the loading screen could show (#972).
const SIGNALS: String = "res://assets/journal/an_answer.png"
const FLAG: StringName = &"home_page_flag"
const OUR_FLAG: String = "res://assets/journal/our_flag.png"
const BRIAR: StringName = &"home_page_briar"
const HOUSE: StringName = &"home_page_cleaning"
const PASSAGE: StringName = &"home_page_passage"
const FAMILY: StringName = &"home_page_family"
## The supper on the table. The page with the launchers on has no room left for it (#1029).
const SERVED: StringName = &"home_page_served"
const SONG: StringName = &"home_page_song"
const SAILS: StringName = &"home_page_sails"
const STARBACK: StringName = &"home_page_starback"
const CHAIN: StringName = &"home_page_chain"
const BEES: StringName = &"home_page_bees"
## What you can learn about the bees for yourself.
const BEE_CLUES: Array[StringName] = [
	&"home_hives_asked", &"home_honey_green", &"home_bees_smoke_known", &"home_thyme_found",
]
## Running until there was no breath left (#1182).
const BREATH: StringName = &"home_page_breath"
const OUT_OF_BREATH: String = "res://assets/journal/out_of_breath.png"
## What was under the Great Mooring (#1180).
const GULLET: StringName = &"home_page_gullet"
const SLEEPER: String = "res://assets/journal/he_who_sleeps_beneath.png"
const NIGHT: StringName = &"home_page_night"
const LAMP_LIT: StringName = &"ship_page_lamp"
const UNREAD: Dictionary[StringName, StringName] = {
	NIGHT: &"home_unread_night",
	BREATH: &"home_unread_breath",
	GULLET: &"home_unread_gullet",
	ANSWER: &"home_unread_answer",
	FLAG: &"home_unread_flag",
	BRIAR: &"home_unread_briar",
	PASSAGE: &"home_unread_passage",
	HOUSE: &"home_unread_cleaning",
	FAMILY: &"home_unread_family",
	SERVED: &"home_unread_served",
	SONG: &"home_unread_song",
	SAILS: &"home_unread_sails",
	STARBACK: &"home_unread_starback",
	BEES: &"home_unread_bees",
	LAMP_LIT: &"ship_unread_lamp",
	CHAIN: &"home_unread_chain",
}
## The bucket's box, on the left leaf of the cleaning spread.
const BUCKET_TICK: Vector2 = Vector2(423, 845)
const HOUSEWORK: String = "res://assets/journal/housework.png"
const SUPPER: String = "res://assets/journal/supper.png"
## The same page before you've heard of everything on it (tools/art/supper_pages.py, #1036).
const SUPPER_THYME: String = "res://assets/journal/supper_thyme.png"
const SUPPER_NO_SPICE: String = "res://assets/journal/supper_no_spice.png"
const SUPPER_NO_HERRING: String = "res://assets/journal/supper_no_herring.png"
## The right leaf with what the launchers do drawn in, once Tom's far pot has taught both
## (#1029). The left leaf is still whichever list you've heard so far.
const GREAT_CHAIN: String = "res://assets/journal/great_chain.png"
const SUPPER_POTS: String = "res://assets/journal/supper_pots.png"
const STEW: String = "res://assets/journal/grans_stew.png"
const THREE_BOWLS: String = "res://assets/journal/supper_served.png"
const GRAN_PLEASED: String = "Nell says Gran would have been pleased. She used to stand at Nell's" \
		+ " elbow with a spoon, in case the fish had a minute too long."
const TUNE: String = "res://assets/journal/grans_song.png"
const MONEY: String = "res://assets/journal/passage.png"
const LOOKOUT: String = "res://assets/journal/lookout.png"
const SUPPER_SAILS: String = "res://assets/journal/supper_sails.png"
const BORROWED: String = "res://assets/journal/borrowed_key.png"
const LAMP: String = "res://assets/journal/lamp_for_the_wood.png"
const RETURNERS: String = "res://assets/journal/returners.png"
const STUMP: String = "res://assets/journal/walking_stump.png"
const WHALE: String = "res://assets/journal/starback.png"
const STORM_PATH: String = "res://assets/journal/storm_path.png"
const STORM_RESCUE: String = "res://assets/journal/storm_rescue.png"
const STORM_BEACON: String = "res://assets/journal/storm_beacon.png"
const STORM_PROMISE: String = "res://assets/journal/storm_promise.png"
const WRONG_FLAME: String = "res://assets/journal/wrong_flame.png"
const HIVES: String = "res://assets/journal/ask_the_bees.png"
const PATCH: String = "res://assets/journal/bees_answered.png"
## The same two spreads with what smoke does written in (#996).
const HIVES_SMOKE: String = "res://assets/journal/ask_the_bees_smoke.png"
const PATCH_SMOKE: String = "res://assets/journal/bees_answered_smoke.png"


## Every painting in the journal, to be read behind the title.
static func pictures() -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in ResourceLoader.list_directory(PAINTINGS):
		if file.get_extension() == "png":
			found.append(PAINTINGS + file)
	return found


## The painting at [param path], or none for an empty one.
static func picture(path: String) -> Texture2D:
	return null if path.is_empty() else load(path) as Texture2D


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
	Recipes.changed(state, flag)
	match flag:
		&"home_chain_felt":
			# Unread only with the journal in hand: a first walk has none yet, and the
			# book must still open at Clem's list when you get it.
			record(state, CHAIN, state.is_set(&"home_journal"))
		&"home_winded":
			record(state, BREATH, state.is_set(&"home_journal"))
		&"home_gullet_gone":
			record(state, GULLET, state.is_set(&"home_journal"))
		&"home_night_path":
			record(state, NIGHT, state.is_set(&"home_journal"))
		&"home_night_song":
			record(state, NIGHT, false)
		&"home_night_rescue", &"home_night_beacon", &"home_promise":
			record(state, NIGHT, false)
			state.set_flag(UNREAD[NIGHT])
		&"ship_great_lantern_lit":
			record(state, LAMP_LIT, state.is_set(&"home_journal"))
		&"home_quay_heard":
			record(state, ANSWER, state.is_set(&"home_journal"))
		&"find_twins_flag":
			record(state, FLAG, state.is_set(&"home_journal"))
		&"home_briar_cleared":
			record(state, BRIAR)
		&"home_journal":
			# Their own old page, there before the book was in your hands (#862). Not
			# news, so the book opens at Clem's list.
			record(state, PASSAGE, false)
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
		&"home_clean_praised", &"home_clean_reward", Cleaning.BUCKET:
			if state.is_set(HOUSE):
				state.set_flag(UNREAD[HOUSE])
		_ when flag in Cleaning.WINDOWS or flag in Cleaning.FLOORS:
			if state.is_set(HOUSE):
				state.set_flag(UNREAD[HOUSE])
		&"quest.home_family.started":
			record(state, FAMILY)
			# Tasted before Nell asked: behind Clem's list, and not news.
			if BEE_CLUES.any(state.is_set):
				record(state, BEES, false)
		# The first thing you learn about the bees for yourself. Until then all
		# there is to know is on the map and Clem's list.
		_ when flag in BEE_CLUES:
			if state.is_set(&"home_journal"):
				record(state, BEES, false)
				state.set_flag(UNREAD[BEES])
		&"home_supper_thyme", &"home_supper_herring", &"home_supper_spice", &"home_pot_far":
			if state.is_set(FAMILY):
				state.set_flag(UNREAD[FAMILY])
		&"home_supper_split", &"home_crab_shown", &"home_tom_told", &"home_jo_told":
			if state.is_set(FAMILY) and _adds_to_supper(state, flag):
				state.set_flag(UNREAD[FAMILY])
		&"home_supper_served":
			if state.is_set(FAMILY) and state.is_set(&"home_pot_far"):
				record(state, SERVED)
			elif state.is_set(FAMILY):
				state.set_flag(UNREAD[FAMILY])
		&"quest.home_sail.started":
			record(state, SAILS, state.is_set(&"home_journal"))
		&"find_hideout_spyglass":
			if state.is_set(SAILS):
				state.set_flag(UNREAD[SAILS])


static func has_unread(state: DialogueState) -> bool:
	return has_unread_story(state) or Recipes.has_unread(state)


static func has_unread_story(state: DialogueState) -> bool:
	for flag: StringName in UNREAD.values():
		if state.is_set(flag):
			return true
	return false


## Older voyages have story progress but no page positions.
static func restore(state: DialogueState, book: QuestBook) -> void:
	Recipes.restore(state)
	if state.is_set(&"home_journal"):
		record(state, PASSAGE, false)
		if state.is_set(&"has_cleaning_bag"):
			record(state, HOUSE, false)
	if book.is_started(&"home_family"):
		record(state, FAMILY, false)
		if state.is_set(&"home_supper_served") and state.is_set(&"home_pot_far"):
			record(state, SERVED, false)
	if BEE_CLUES.any(state.is_set):
		record(state, BEES, false)
	if state.is_set(&"home_journal") and state.is_set(&"home_grans_song"):
		record(state, SONG, false)
	if book.is_started(&"home_sail"):
		record(state, SAILS, false)
	if state.is_set(&"home_briar_cleared"):
		record(state, BRIAR, false)
	if state.is_set(&"find_twins_flag"):
		record(state, FLAG, false)
	if state.is_set(&"home_chain_felt"):
		record(state, CHAIN, false)
	if state.is_set(&"home_winded"):
		record(state, BREATH, false)
	if state.is_set(&"home_gullet_gone"):
		record(state, GULLET, false)
	if state.is_set(&"home_quay_heard"):
		record(state, ANSWER, false)
	if state.is_set(&"home_night_song") or state.is_set(&"home_night_path"):
		record(state, NIGHT, false)
	if state.is_set(&"ship_great_lantern_lit"):
		record(state, LAMP_LIT, false)


static func append_to(pages: Book, state: DialogueState, book: QuestBook) -> void:
	var entries: Array[StringName] = []
	for key: StringName in UNREAD:
		if state.is_set(key):
			entries.append(key)
	entries.sort_custom(func(a: StringName, b: StringName) -> bool:
		return state.value(a) < state.value(b))
	var first_unread: int = -1
	var active: int = -1
	var night: int = -1
	for entry: StringName in entries:
		if pages.pages.size() % 2 != 0:
			var blank: BookPage = BookPage.new()
			blank.handwritten = true
			pages.pages.append(blank)
		var start: int = pages.pages.size()
		if state.is_set(UNREAD[entry]) and first_unread < 0:
			first_unread = start
		if (entry == ANSWER and book.is_active(&"home_bedtime")) \
				or (entry == FAMILY and book.is_active(&"home_family")) \
				or (entry == SAILS and book.is_active(&"home_sail")) \
				or (entry == PASSAGE and book.is_active(&"home_voyage")):
			active = start
		match entry:
			NIGHT:
				night = start
				_night(pages, state)
			ANSWER:
				_pair(pages, entry, SIGNALS, "The Returners",
						"Vale says they light the lamps every year.",
						"The old lighthouse flashed all night.\nNames, until Vale ran out of paper."
						+ "\nVale says the beacons are getting dimmer."
						+ "\nThey need a cook, a pilot and six hands.")
			FLAG:
				_pair(pages, entry, OUR_FLAG, "Our hideout",
						"Two mugs. Two blankets. One button in the tin.",
						"We started at opposite ends. You can see where we met in the middle."
						+ "\nDot and Otis came running. The Returners are here!")
			BRIAR:
				_pair(pages, entry, STUMP, "The walking stump",
						"Its bark turned the knife. I stepped aside and waited for its fist to stick."
						+ "\nHow am I going to explain that nick to Nell?",
						"Something fog-touched, here on our island. With the beacon still burning."
						+ "\nGran said someone was sleeping in there. Clem knocked. Still asleep.")
			HOUSE:
				_house(pages, state)
			PASSAGE:
				_pair(pages, entry, MONEY, "Passage for two",
						"Clem and I are saving for two passages. Nell found our plans.",
						"We earned 15 gold. Nell added another coin for the journey.")
			FAMILY:
				_supper(pages, state, book)
			SERVED:
				_pair(pages, entry, THREE_BOWLS, "Supper on the table", GRAN_PLEASED,
						"Three bowls, still steaming.")
			BEES:
				_bees(pages, state)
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
				var art: String = RETURNERS if seen else LOOKOUT
				var route: String = "I drew the lights of the three beacons."
				if not seen and state.is_set(&"home_grans_song"):
					art = SUPPER_SAILS
					route = "Clem saw the sails from Nell's window. There's still time to draw them."
				# An older voyage was lent the key, and drew that instead (#849).
				var lamp: bool = state.is_set(&"home_lamp_errand")
				if trip:
					route = "Over the plank bridge and past Tess's beans."
					if state.is_set(&"find_twins_flag"):
						route = "The Returners are here. Time to go home to bed."
					elif state.is_set(&"home_briar_cleared"):
						route = "Back to the fork. The side path leads to our flag at the hideout."
					elif state.is_set(&"home_wood_entered"):
						route = "Clem took the path past the little cones towards the shrine."
				if trip:
					art = LAMP if lamp else BORROWED
				_pair(pages, entry, art,
						"The borrowed key" if trip and not lamp else quest.title, words, route)
				pages.pages[start].pennant = seen
			LAMP_LIT:
				_pair(pages, entry, WRONG_FLAME, "The wrong flame",
						"We lit the stove first. The fog didn't move at all."
						+ "\nThe captain meant the big one, out at the front of the ship.",
						"His light holds the fog off. A stove doesn't."
						+ "\nHe had nothing left after that. Then he had soup.")
			CHAIN:
				_chain(pages)
			BREATH:
				_pair(pages, entry, OUT_OF_BREATH, "Out of breath",
						"I can run flat out for about a count of four. Then my legs stop listening."
						+ "\nIt's the same if I swing about and hit nothing.",
						"If I ease off in time, I can run again when I like."
						+ "\nIf I run it right out, it's a jog till it's all back."
						+ "\nNever run out in the water, Nell says. If I do: up, quick, and float."
						+ "\nI sounded like Nell's kettle.")
			GULLET:
				_pair(pages, entry, SLEEPER, "Under the teeth",
						"There was a well behind the teeth. I stood on the stone in the middle and"
						+ " something drank the water out from under me. I went down with it."
						+ "\nAt the bottom there was an arch with a ring on each side, like a gate."
						+ " I thought it was a gate.",
						"It opens wide to get its breath. That's when the stone on its face comes"
						+ " loose, but only if I'm hanging from something."
						+ "\nJump the long arm. Cut it when it's stuck."
						+ "\nI don't know where it went. The water came back up, slowly, and brought"
						+ " me with it."
						+ "\nI'll tell Clem about the eyes when we're home.")
			STARBACK:
				_pair(pages, entry, WHALE, "The Starback",
						"I thought it was a rock until it took a breath.",
						"Little flecks of gold all along its back.")
	# Always at the back, however much of the voyage is still to be written.
	var new_recipe: int = Recipes.append_to(pages, state)
	if night >= 0 and not state.is_set(&"ship_lost_aboard"):
		# Once the storm starts, this is where the directions are. It's the last
		# thing written on the island, so older unread pages wait their turn.
		# Aboard the ship that night is over, and the news is what's new.
		pages.opens_at = night
	elif first_unread >= 0:
		pages.opens_at = first_unread
	elif new_recipe >= 0:
		pages.opens_at = new_recipe
	elif active >= 0:
		pages.opens_at = active


# One spread, filled in as the night goes on. The tune and what happened at the
# stone wait until the fog has let go.
static func _night(pages: Book, state: DialogueState) -> void:
	var art: String = STORM_PATH
	var words: String = "The beacon’s out. The fog swallowed the jetty, then the lanes."
	var clue: String = "Keep close to Clem. Up past Tess’s beans, through the wood gate to the shrine."
	if state.is_set(&"home_night_rescue"):
		art = STORM_RESCUE
		words += "\nA, C, B. The fog got hold of Clem. I didn’t let go."
		words += "\nThe little brass lantern woke up, and the fog ran away from him!"
	if state.is_set(&"home_night_beacon"):
		art = STORM_BEACON
		clue += "\nIf he lights the beacon, the fog will have to let go of Nell."
		clue += "\nOver the mill bridge and down to the harbour."
	if state.is_set(&"home_promise"):
		art = STORM_PROMISE
		clue += "\nClem’s staying to find Nell. Straight there and straight back. I promised."
	_pair(pages, NIGHT, art, "The light goes out", words, clue)


# Words only: there is no drawing of this one yet.
static func _chain(pages: Book) -> void:
	_pair(pages, CHAIN, GREAT_CHAIN, "The great chain",
			"On the way up to Nell’s a swell came in, and the chain pulled tight."
			+ "\nI felt it in my feet. Clem says that’s the chain, holding us.",
			"I always thought the island just stayed where it was."
			+ "\nIt stays because something is holding on.")


static func _house(pages: Book, state: DialogueState) -> void:
	# The painted page is a list of jobs. From the night on there are none left to do, so
	# a house never finished gets a few plain words instead. A finished one keeps its
	# ticks (#1021).
	if Cleaning.over(state) and not Cleaning.finished(state):
		for leaf: BookPage in [BookPage.make("Nell's house",
				PackedStringArray([Cleaning.favour(state)])),
				BookPage.make("", PackedStringArray())]:
			leaf.handwritten = true
			leaf.unread_flag = UNREAD[HOUSE]
			pages.pages.append(leaf)
		return
	_pair(pages, HOUSE, HOUSEWORK, "Nell's cleaning bag",
			"Equip the bag. Sponge the glass, brush the boards, rinse and wipe dry. When it's all done, refill the bucket at the river.",
			Cleaning.favour(state))
	var tasks: BookPage = pages.pages.back()
	tasks.heading = "A house that shines"
	# Centres of the boxes on the right leaf.
	if state.is_set(&"home_clean_kitchen"):
		tasks.pencil_ticks.append(Vector2(72, 490))
	if state.is_set(&"home_clean_door"):
		tasks.pencil_ticks.append(Vector2(71, 540))
	if state.is_set(&"home_clean_praised"):
		tasks.pencil_ticks.append(Vector2(71, 592))
	if Cleaning.finished(state):
		pages.pages[-2].pencil_ticks.append(BUCKET_TICK)
	if state.is_set(&"home_clean_reward"):
		tasks.pencil_ticks.append(Vector2(70, 865))


static func _pair(pages: Book, entry: StringName, art: String, heading: String,
		left: String, right: String, right_art: String = "") -> void:
	for page: BookPage in BookPage.spread(picture(art), heading, left.split("\n"),
			right.split("\n"), picture(right_art)):
		page.unread_flag = UNREAD[entry]
		pages.pages.append(page)


## The supper page with only what you've heard the stew wants written on it.
static func supper_page(state: DialogueState) -> String:
	if Shopping.wants_herring(state):
		return SUPPER if Shopping.wants_spice(state) else SUPPER_NO_SPICE
	return SUPPER_NO_HERRING if Shopping.wants_spice(state) else SUPPER_THYME


# Whether hearing [param flag] wrote something new on the supper page, or you knew already.
static func _adds_to_supper(state: DialogueState, flag: StringName) -> bool:
	var before: DialogueState = DialogueState.new()
	before.restore(state.to_dict())
	before.clear(flag)
	return supper_page(before) != supper_page(state)


static func _supper(pages: Book, state: DialogueState, book: QuestBook) -> void:
	var quest: Quest = book.find(&"home_family")
	var stage: QuestStage = book.current_stage(quest.id)
	var words: String = quest.journal if stage == null else stage.journal
	if stage != null and stage.id == &"gather":
		var missing: PackedStringArray = PackedStringArray()
		if not Shopping.has_herring(state) and Shopping.wants_herring(state):
			var tom: String = "Tom may have a herring."
			if state.value(&"job_crabs") == SideJob.State.DONE:
				tom = "Tom owes us a herring for his crab pots."
			elif state.is_set(&"home_tom_told"):
				tom = "Tom will swap his last herring for his crab pots, off the end of the jetty."
			missing.append(tom)
		if not Shopping.has_spice(state) and Shopping.wants_spice(state):
			missing.append("A crab's on the spice, west beach. It likes fish."
					if state.is_set(&"home_crab_shown") else "Jo has the spice.")
		if not Shopping.has_thyme(state):
			missing.append("The wild thyme we have to find. Ask the bees, Gran said.")
		var started: bool = Shopping.has_thyme(state) or Shopping.has_herring(state) \
				or Shopping.has_spice(state) or missing.size() > 1
		if started and missing.is_empty():
			words = "We found the thyme! Clem knows what else goes in Gran's stew."
		elif started:
			words = "Still to get for Gran's stew. %s" % " ".join(missing)
	var cooked: bool = state.is_set(&"home_supper_served")
	var art: String = SUPPER if cooked else supper_page(state)
	var right_art: String = ""
	var right: String = "Clem used to stand on a stool to stir the pot."
	if state.is_set(&"home_pot_far"):
		right_art = SUPPER_POTS
		right += "\nTom's crabs swim off with his pots. Hook it, lean back, and give a good yank" \
				+ " when it tires.\nA gold ring pulls me across instead."
	elif cooked:
		# A voyage from before the pots were part of supper has room for it here.
		art = STEW
		right = GRAN_PLEASED
	_pair(pages, FAMILY, art, quest.title, words, right, right_art)
	# The boxes on the left leaf, all ticked by hand.
	var list: BookPage = pages.pages[pages.pages.size() - 2]
	if Shopping.has_herring(state) or cooked:
		list.pencil_ticks.append(Vector2(84, 527))
	if state.is_set(&"home_supper_thyme") or cooked:
		list.pencil_ticks.append(Vector2(84, 600))
	if Shopping.has_spice(state) or cooked:
		list.pencil_ticks.append(Vector2(84, 663))


# Each leaf is added to on its own: the honey on the left, the patch on the right.
static func _bees(pages: Book, state: DialogueState) -> void:
	var left: String = "Gran never told anyone where she picked her wild thyme."
	left += "\nThe hives are marked on my map."
	if state.is_set(&"home_honey_green"):
		left += "\nThe green lid tastes like Gran's stew."
	var found: bool = state.is_set(&"home_thyme_found")
	var smoke: bool = state.is_set(&"home_bees_smoke_known")
	var right: String = "Gran's patch. I think this is where she sat." if found else ""
	if smoke:
		right += "\nSmoke makes bees sleepy, and heather smokes when any lamp or fire sets it alight."
	var patch: String = PATCH_SMOKE if smoke else PATCH
	var unfound: String = HIVES_SMOKE if smoke else HIVES
	_pair(pages, BEES, PATCH if state.is_set(&"home_honey_green") else HIVES, "Ask the bees", left,
			right.strip_edges(), patch if found else unfound)
