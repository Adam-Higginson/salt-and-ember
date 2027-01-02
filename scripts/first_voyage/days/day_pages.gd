class_name DayPages
extends RefCounted
## The voyage journal's pages, in the order things happened, in the player's own words. Each goes in
## once it has been done or seen. The boat's own spread can't be turned to before the boat has been
## looked into.

const ARCH := &"ribbon_arch"
const MORNING := &"boat_tomorrow"
const FINDS := &"bay_finds"
const SUPPER: StringName = &"supper"
const TESS: StringName = &"tess_garden"
const THYME: StringName = &"supper_thyme"
const HOMEWARD: StringName = &"homeward"
const KNIFE: StringName = &"grandads_knife"
const GRAN: StringName = &"grans_lantern"
const SONG: StringName = &"grans_song"
const OUTING: StringName = &"outing"
const HIDEOUT: StringName = &"hideout"
const BOAT: StringName = &"boat"
const AFLOAT: StringName = &"afloat"
const SHOAL: StringName = &"shoal"
const LENS: StringName = &"lens"
const SPYGLASS: StringName = &"spyglass"
const RESTED: StringName = &"rested"
const FISH: StringName = &"fish"
const FOLLOWED: StringName = &"followed"
const WREN: StringName = &"echo_wren"
const CAT: StringName = &"harbour_cat"
const FLOWERS := &"bay_flowers"
const INN_MILK: StringName = &"honeyed_milk"
const INN_EGGS: StringName = &"ember_eggs"
const SMOKE := &"bay_smoke"
const NET := &"bay_net"
const STICK := &"bay_stick"
const LUNCH := &"bay_lunch"
const BAIT := &"bay_bait"
const CHART := &"our_chart"
const TIDEGLASS := &"green_tideglass"
const ROCKS := &"white_rocks"
const BRASS := &"brass_lantern"
const ROPE: StringName = &"oak_rope"
const REPAIRS := &"three_repairs"
const LEADS: Array[StringName] = [&"salvage", &"comb", &"fork"]
const WORDS: Dictionary[StringName, String] = {
	ROPE: "The oak rope\n\nOver the brook with dry\nfeet! Take a run at it, or\npush as it swings. Jump\noff on the way up. Hold\nsteady and I can turn.",
	BRASS: "The brass lantern\n\nClem and I saw right\nthrough it. Empty.\nSo why did it feel\nso heavy when the last\nof the water ran out?",
	TIDEGLASS: "Tideglass\n\nGreen as a bottle, with\na wave round its middle.\nI walked right into one!\nJo takes it as money.",
	CHART: "Just us two\n\nClem saved a corner of\nthe chart for my gulls.\nDown the oak stairs,\ninside our den.",
	ROCKS: "Gull’s Rest\n\nThe waves left a brass\nlantern on the rocks.\nJust right for our hook!\nFollow the stream to\nour red boat.",
	REPAIRS: "Our red boat\n\nReplace the split plank.\nSeal the leaking seam.\nReplace the rowlock.\n\nWood by the wreck.\nMind the crab!",
	&"salvage": "A split plank\n\nGood wood at the wreck.\nThe crab likes fish.\nOur net’s by the shrine.",
	&"comb": "A leaking seam\n\nBeeswax will seal it.\nLook in the meadow\nbehind the crabs.",
	&"fork": "The broken rowlock\n\nSpare in the sunken chest.\nFollow the striped fish.\nGran’s stock gives us\nlonger underwater.",
	ARCH: "The hollow rock\n\nThe striped fish slipped\ndown the tunnel. I found\na moon shell in a chest\nby the drop. It’ll light\nour den at night.",
	MORNING: "My half leaks\n\nClem’s going down to our\nbeach. Through the wood gate,\npast the den and down the\nsteps beside the falls.\nWe’ve got all day.",
	FINDS: "Our den\n\nFit our finds at the den.\nThe shells sing or glow.\nThe glass goes in the\nwindow. Keep Tideglass\nfor Jo’s tomorrow.",
	SUPPER: "Our window\n\nClem found green glass\nwhere the falls meet\nthe sand. Let’s finish\nour window. Ask Clem\nwhen it’s time for home.",
	FLOWERS: "By the rail\n\nWe’ve got wildflowers\nat the den now. I hope\nthe butterflies find us.",
	SMOKE: "Quiet bees\n\nGreen heather smokes\nover the fire. Hold it\nby the hive and wait\nfor the bees to settle.",
	NET: "In the shallows\n\nWade up to a shoal and\nsweep the net. Silver\nflashes in the shallows\nbeside the jetty.",
	BAIT: "A hungry crab\n\nWhile it eats a fish\nwe can slip past it to\nthe wreck. A stick won’t\nscratch that shell.",
	STICK: "One good swing\n\nDodge when its eyes flash.\nSwing while its fist is stuck.\nIf it charges, dodge with\na stump behind you.",
	LUNCH: "Gran’s Broth\n\nWhole for stock,\nchunks for soup,\nfillets for stew.\nPack a flask and drink\nbefore diving. 50% more\nair for 5 minutes.",
	TESS: "The wood gate\n\nNell needs thyme for the\nstew. Past the den, through\nthe wood gate. Ask Tess\nby the beans.",
	THYME: "Tess’s garden\n\nPurple flowers beside the\nwatering can. Tess says to\ntake one sprig for Nell\nand leave the roots in.",
	HOMEWARD: "Something familiar\n\nThe thyme smells like Gran’s\nkitchen. Over the bridge,\ndown the lane. Nell’s door\nis just past the waterwheel.",
	KNIFE: "Grandad’s knife\n\nMy thumb fits the hollow\nin the handle. Nell’s got\nthe stock on. Cut the fish\non gold, then the thyme\ngoes in the pot.",
	GRAN: "Gran’s lantern\n\nNell followed a little gold\nlight through the fog.\nWhen they got home, the\nharbour lamp was empty.",
	SONG: "Gran’s song\n\nNell hummed it first.\nClem joined in on the\nlast note. Then we heard\na bell out on the water.",
	OUTING: "Out past the rocks\n\nDoes our little boat still\nfloat? Clem left the bailer\nat the hideout. From the\nmill it’s uphill, away from\nthe sea. Our two lanterns\npast the garden gate mark\nthe path into the woods.",
	HIDEOUT: "Our hideout\n\nFrom our deck I can hear\nthe falls. The steps across\nthe little bridge wind down\nto our red boat. I wonder\nif I can beat the water\nto the beach.",
	BOAT: "",
	AFLOAT: "We’re afloat!\n\nI pull to go ahead, back water\nto stop, and ease off on one side\nto turn. With the oars still,\nwe glide a little way.",
	SHOAL: "We found the golden shoal!\n\nThey dance in our wake when\nwe turn. There’s a high rock\nbeyond them. Gull’s Rest!",
	LENS: "Gull’s Rest\n\nA lens under the sail!\nOur spyglass is up in\nthe woods, on the deck\nof the hut.",
	SPYGLASS: "Our old spyglass\n\nWith the lens in place\nwe can see beyond\nGull’s Rest. I wonder\nwho’s out there.",
	RESTED: "Good places to sit\n\nThe fire at the cove. The\nend of the jetty. My bed\nup at the hut, for a whole\nnight. I like it when the\nlamps come on.",
	FISH: "Lantern fish!\n\nThey come up by the jetty\nonce the lamps are lit. They\ndon’t mind me if I swim\ngently. I think they want\nto show me something.",
	FOLLOWED: "Where they went\n\nI swam after the lantern\nfish, right out and down,\nto stone lanterns on the\nsea bed. Who would light\na lantern down there?",
	WREN: "It’s doing the bell!\n\nThe little rust-red bird\nby the tower listens to\nevery peal. Now it’s got\nall the notes. It sings\nbest if I stand still.",
	CAT: "The harbour cat\n\nThree fish on three days!\nI think it’s ours now, or\nwe’re its. If I were a cat\nI’d wait on Nell’s step\nwhen the lamps come on.\nWe should go and look.",
}
## Drawn recipes, words and all (#1239). They go at the back, after everything that happened.
const RECIPES: Dictionary[StringName, Recipe] = {
	INN_MILK: preload("res://data/recipes/honeyed_milk.tres"),
	INN_EGGS: preload("res://data/recipes/ember_eggs.tres"),
}
const BOAT_SPREAD: String = "res://assets/first_voyage/boat.png"
const PLAIN_SPREAD: String = "res://assets/first_voyage/plain.png"
## Spreads with a drawing of their own.
const SPREADS: Dictionary[StringName, String] = {
	RESTED: "res://assets/first_voyage/rested.png",
	ROPE: "res://assets/first_voyage/oak_rope.png",
	FISH: "res://assets/first_voyage/lantern_fish.png",
	FOLLOWED: "res://assets/first_voyage/drowned_lanterns.png",
	WREN: "res://assets/first_voyage/echo_wren.png",
	CAT: "res://assets/first_voyage/harbour_cat.png",
}
## Pages about the boat's voyage, written on the leaf beside her.
const BY_THE_BOAT: Array[StringName] = [AFLOAT, SHOAL, LENS, SPYGLASS]

## The pages written so far, oldest first.
var written: Array[StringName] = []


## Whether it is new.
func write(page: StringName) -> bool:
	if written.has(page) or not (WORDS.has(page) or RECIPES.has(page)):
		return false
	written.append(page)
	return true


## What there is to turn through, oldest first. Once there's something written beside the boat,
## her empty page isn't a page of its own.
func to_read() -> Array[StringName]:
	var found: Array[StringName] = []
	var recipes: Array[StringName] = []
	for page: StringName in written:
		if RECIPES.has(page):
			recipes.append(page)
		elif page != BOAT or not _is_begun():
			found.append(page)
	found.append_array(recipes)
	return found


## Whether a recipe at the back hasn't been looked at.
static func has_new_recipe() -> bool:
	for page: StringName in RECIPES:
		if Game.dialogue.is_set(RECIPES[page].unread_flag):
			return true
	return false


func spread(page: StringName) -> String:
	if RECIPES.has(page):
		return RECIPES[page].spread.resource_path
	if page in LEADS or page in [CHART, ROCKS, BRASS, REPAIRS, TIDEGLASS]:
		return PLAIN_SPREAD
	if page in [FLOWERS, SMOKE, NET, BAIT, STICK, LUNCH, ARCH, MORNING, FINDS, SUPPER, TESS, THYME, HOMEWARD, KNIFE, GRAN, SONG, OUTING, HIDEOUT]:
		return PLAIN_SPREAD
	if SPREADS.has(page):
		return SPREADS[page]
	return BOAT_SPREAD if written.has(BOAT) else PLAIN_SPREAD


func to_array() -> Array[String]:
	var kept: Array[String] = []
	for page: StringName in written:
		kept.append(String(page))
	return kept


func restore(kept: Variant) -> void:
	written.clear()
	if kept is Array:
		for page: Variant in kept:
			write(StringName(str(page)))


func _is_begun() -> bool:
	for page: StringName in BY_THE_BOAT:
		if written.has(page):
			return true
	return false
