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
## The way down from the shrine, once something is knocking at Nell's: a moment to try that
## isn't in the house.
const DOOR: StringName = &"door"
const TO_THE_DOOR: Array[StringName] = [&"home_fish", &"home_herbs",
	&"home_chain", &"home_bells", &"home_stew", &"home_twins_asleep", &"home_night_path",
	&"home_night_song", &"home_lantern_awake", &"home_night_rescue", &"home_night_beacon"]
## What has happened by the foot of the climb, for trying [constant CLIMB] or
## [constant STONE] on their own.
const TO_THE_CLIMB: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain",
	&"home_bells", &"home_stew", &"home_twins_asleep", &"home_night_path"]
## Where in the night a save was made, under [constant HomeKeeper.HERE]. Its
## "stage" is one of the places below, or [constant OPEN] out of doors.
const NIGHT_MARK: String = "night"
## In Nell's house, at the start of one of its beats.
const HOUSE: StringName = &"house"
## At the foot of the climb, as the fog closes in.
const CLIMB: StringName = &"climb"
## At the stone, before the song.
const STONE: StringName = &"stone"
## The briars beaten, before the Driftseed is found.
const WITNESS: StringName = &"witness"
const OPEN: StringName = &"open"
## Set by Continue on the title screen: the next home waters opens on the night.
static var continuing: bool = false
## What the save being gone back to says of the spot, for the night to use as it
## opens. Empty for a save from before spots were kept.
static var going_back: Dictionary = {}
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
	if SaveGame.where_of(save) != SaveGame.NIGHT:
		return {}
	return save if flags.get("home_night_rescue", 0) or not mark_of(save).is_empty() else {}


## Whether this night is only being tried, and keeps a copy instead of a voyage.
static func is_a_copy() -> bool:
	return _tried


## Where in the night [param save] was made, or empty if it doesn't say.
static func mark_of(save: Dictionary) -> Dictionary:
	return HomeKeeper.part_of(HomeKeeper.part_of(save, HomeKeeper.HERE), NIGHT_MARK)


static func prepare() -> void:
	# Left over if the last night was quit before it had come ashore.
	going_back = {}
	if resume_requested():
		var save: Dictionary = read()
		if not save.is_empty():
			Game.set_look(SaveGame.look_of(save))
			Game.set_hero_name(SaveGame.name_of(save))
			var mark: Dictionary = mark_of(save)
			if not mark.is_empty():
				going_back = HomeKeeper.part_of(save, HomeKeeper.HERE)
				HomeKeeper.returning = save
			if StringName(str(mark.get("stage", ""))) == HOUSE:
				# The night in the house begins by falling asleep again.
				HomeKeeper.part_of(save, "flags").erase("home_twins_asleep")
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


## Keeps the voyage in the night, as [param data] or, if there's none, as the
## story stands. Without a spot to go back to, not before the lantern wakes:
## it would replace a save that has somewhere to carry on from.
static func keep(data: Dictionary = {}) -> bool:
	if mark_of(data).is_empty() and not Game.dialogue.is_set(&"home_night_rescue"):
		return false
	var night: Dictionary = data
	if night.is_empty():
		night = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
				Game.home_exploration, Game.crafts, Game.hero_name)
	if _tried:
		return SaveGame.write(night, SaveGame.NIGHT, file())
	return VoyageSlots.keep(VoyageSlots.Kind.AUTO, night, SaveGame.NIGHT)
