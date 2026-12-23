extends RefCounted
## The storm has its own shore checkpoint. Never redirect the ship's SaveGame.path.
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
	&"home_chain", &"home_bells", &"home_stew", &"home_twins_asleep", &"home_night_path", &"home_night_song",
	&"home_lantern_awake", &"home_night_rescue", &"home_night_beacon"]
## Where a night you only jumped into is kept, so trying a moment never replaces
## the player's own.
const TRIED: String = "user://light_goes_out_v1.preview.json"

## Where the night is kept. Tests point it somewhere else.
static var path: String = "user://light_goes_out_v1.json"
## Set by Continue on the title screen: the next home waters opens on the night.
static var continuing: bool = false
## A beat of the night in Nell's house to start on, set by the moment picker (F3).
## Empty for none. One use: it's cleared as the night opens.
static var trying: StringName = &""
# The player's own path, while a tried night borrows it. Empty when none does.
static var _own: String = ""


## Keeps the night on in a copy, until [method stop_trying].
static func keep_a_copy() -> void:
	trying = &""
	if _own.is_empty():
		_own = path
		path = TRIED


## Back to the player's own night, before anything asks whether there is one.
static func stop_trying() -> void:
	if not _own.is_empty():
		path = _own
		_own = ""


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


static func resume_requested() -> bool:
	return continuing or "--resume-night" in OS.get_cmdline_user_args()


## Whether the storm night is the last thing the player saved. A voyage slept
## aboard since then is further on, so it wins.
static func is_latest() -> bool:
	if read().is_empty():
		return false
	return not SaveGame.exists() or FileAccess.get_modified_time(path) \
			> FileAccess.get_modified_time(SaveGame.path)


## The kept night, or an empty dictionary if there isn't one that can be used.
static func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {}
	var save: Dictionary = parsed
	var flags: Dictionary = save.get("flags", {})
	if not flags.get("home_night_rescue", 0) or save.get("version") != SaveGame.VERSION:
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
	Game.pockets.restore({"wood_unlocked": true})
	Game.quests.quietly(func() -> void:
		for flag: StringName in BED:
			Game.dialogue.set_flag(flag)
	)


static func keep() -> void:
	var data: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look,
			Game.pockets, Game.home_exploration, Game.crafts, Game.hero_name)
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Cannot write the night checkpoint.")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	var folder: DirAccess = DirAccess.open("user://")
	if folder.rename(path + ".tmp", path) != OK:
		push_warning("Cannot replace the night checkpoint.")
