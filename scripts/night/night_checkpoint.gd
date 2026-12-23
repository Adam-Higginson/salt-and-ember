extends RefCounted
## The storm night's checkpoints: kept in the voyage's own [SaveGame], as
## [constant SaveGame.NIGHT], so the newest save is always the furthest on.
const BED: Array[StringName] = [
	&"home_first_watch", &"home_at_nells", &"home_asked", &"home_journal",
	&"home_journal_shared", &"home_island_map", &"home_family_supper",
	&"has_chefs_knife", &"home_supper_served", &"find_hideout_spyglass",
	&"home_wood_trip", &"home_wood_entered", &"home_stumpback_defeated",
	&"home_briar_cleared", &"find_twins_flag", &"home_quay_heard", &"home_bedtime",
	&"quest.home_errand.started"
]
## Set by Continue on the title screen: the next home waters opens on the night.
static var continuing: bool = false
## A beat of the night in Nell's house to start on, set by the moment picker (F3).
## Empty for none. One use: it's cleared as the night opens.
static var trying: StringName = &""
# Whether the night was only jumped into, so it is kept in a copy.
static var _tried: bool = false


## Where the night is kept: in the voyage being played, or, for a night you only
## jumped into, in a copy, so trying a moment never replaces the player's own.
static func file() -> String:
	return VoyageSlots.prefix + "_tried.save" if _tried else SaveGame.path


## Keeps the night on in a copy, until [method stop_trying].
static func keep_a_copy() -> void:
	trying = &""
	_tried = true


## Back to the player's own night, before anything asks whether there is one.
static func stop_trying() -> void:
	_tried = false


static func requested() -> bool:
	return "--light-goes-out" in OS.get_cmdline_user_args() or house_beat() != &"" \
			or resume_requested()


## Where to start the night in Nell's house, for trying it: from the picker, or
## from "-- --whatever-you-hear" (asleep in bed) or "-- --whatever-you-hear cellar"
## (that beat). Empty when nobody asked.
static func house_beat() -> StringName:
	if trying != &"":
		return trying
	var asked: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = asked.find("--whatever-you-hear")
	if at < 0:
		return &""
	if at + 1 < asked.size() and not asked[at + 1].begins_with("--"):
		return StringName(asked[at + 1])
	return &"window"


# Whether this whole run is for trying the night, so nothing in it may reach the
# player's own voyages.
static func _asked_by_the_command_line() -> bool:
	var asked: PackedStringArray = OS.get_cmdline_user_args()
	return "--light-goes-out" in asked or "--whatever-you-hear" in asked \
			or "--resume-night" in asked


static func resume_requested() -> bool:
	return continuing or "--resume-night" in OS.get_cmdline_user_args()


## Whether the voyage was last kept in the storm night.
static func is_latest() -> bool:
	return not read().is_empty()


## The kept night, or an empty dictionary if the voyage wasn't kept in one.
static func read() -> Dictionary:
	var save: Dictionary = SaveGame.read(file())
	var flags: Dictionary = save.get("flags", {})
	if SaveGame.where_of(save) != SaveGame.NIGHT or not flags.get("home_night_rescue", 0):
		return {}
	return save


static func prepare() -> void:
	if resume_requested():
		var save: Dictionary = read()
		if not save.is_empty():
			Game.set_look(SaveGame.look_of(save))
			Game.set_hero_name(SaveGame.name_of(save))
			SaveGame.restore(save, null, null, Game.dialogue, Game.pockets,
					Game.home_exploration, Game.crafts)
			return
	if _asked_by_the_command_line():
		VoyageSlots.use_copies()
	Game.pockets.restore({"wood_unlocked": true})
	Game.quests.quietly(func() -> void:
		for flag: StringName in BED:
			Game.dialogue.set_flag(flag)
	)


## Keeps the voyage here. Not before the lantern wakes: there's nowhere to carry
## on from until then, and it would replace a save that has somewhere.
static func keep() -> void:
	if not Game.dialogue.is_set(&"home_night_rescue"):
		return
	var night: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
			Game.home_exploration, Game.crafts, Game.hero_name)
	if _tried:
		SaveGame.write(night, SaveGame.NIGHT, file())
	else:
		VoyageSlots.keep(VoyageSlots.Kind.AUTO, night, SaveGame.NIGHT)
