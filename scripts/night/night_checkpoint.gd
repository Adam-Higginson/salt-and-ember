extends RefCounted
## The storm has its own shore checkpoint. Never redirect the ship's SaveGame.path.
const FILE: String = "user://light_goes_out_v1.json"
const BED: Array[StringName] = [
	&"home_first_watch", &"home_at_nells", &"home_asked", &"home_journal",
	&"home_journal_shared", &"home_island_map", &"home_family_supper",
	&"has_chefs_knife", &"home_supper_served", &"find_hideout_spyglass",
	&"home_wood_trip", &"home_wood_entered", &"home_stumpback_defeated",
	&"home_briar_cleared", &"find_twins_flag", &"home_quay_heard", &"home_bedtime",
	&"quest.home_errand.started"
]


static func requested() -> bool:
	return "--light-goes-out" in OS.get_cmdline_user_args() or resume_requested()


static func resume_requested() -> bool:
	return "--resume-night" in OS.get_cmdline_user_args()


static func prepare() -> void:
	if resume_requested() and FileAccess.file_exists(FILE):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			var save: Dictionary = parsed
			var flags: Dictionary = save.get("flags", {})
			if flags.get("home_night_rescue", 0) and save.get("version") == SaveGame.VERSION:
				Game.set_look(SaveGame.look_of(save))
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
			Game.pockets, Game.home_exploration, Game.crafts)
	var file: FileAccess = FileAccess.open(FILE + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Cannot write the night checkpoint.")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	var folder: DirAccess = DirAccess.open("user://")
	if folder.rename(FILE + ".tmp", FILE) != OK:
		push_warning("Cannot replace the night checkpoint.")

