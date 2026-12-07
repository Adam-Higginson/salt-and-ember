extends Node
## Measures one body clip on a character, for `tools/character/clip.py` (#426). Runs
## headless, after the clip's file is imported:
## [br][code]godot_console.exe --headless --path . res://scenes/tools/clip_measure.tscn
## -- res://path/parts.tres ClipName out.json [--travels][/code]
## Writes the [method ClipCheck.measure] numbers, the [method ClipCheck.judge] checks
## ([code]checks[/code]), whether the game loops a clip of that name ([code]loops[/code]) and
## [code]animations[/code] (the clip names in the clip's file) to the JSON file, then quits.


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("clip_measure: needs PARTS CLIP OUT")
		get_tree().quit(2)
		return
	var parts: CharacterParts = load(args[0]) as CharacterParts
	var clip: StringName = StringName(args[1])
	var report: Dictionary = {"found": false, "animations": []}
	var loops: bool = not CharacterModel.plays_once(clip)
	if parts != null and parts.is_whole() and parts.whole_clips.has(clip):
		report["animations"] = ClipCheck.file_animations(parts.whole_clips[clip])
		var person: CharacterModel = CharacterModel.new()
		person.parts_override = parts
		add_child(person)
		for frame: int in 3:
			await get_tree().process_frame
		person.set_process(false)
		person.set_physics_process(false)
		for found: Node in person.find_children("*", "AnimationPlayer", true, false):
			var player: AnimationPlayer = found as AnimationPlayer
			var full: StringName = StringName("%s/%s" % [CharacterModel.LIBRARY, clip])
			if player.has_animation(full):
				var measured: Dictionary = ClipCheck.measure(person.skeleton, player, full)
				measured["animations"] = report["animations"]
				report = measured
				break
	report["loops"] = loops
	report["checks"] = ClipCheck.judge(report, loops, args.has("--travels"))
	var file: FileAccess = FileAccess.open(args[2], FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	get_tree().quit()
