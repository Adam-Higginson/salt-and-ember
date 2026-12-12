class_name BreakCues
extends CueHandler
## The chain breaking, on cue (#229). The script of the beat
## (data/dialogue/the_break.dlg) says what happens and when; this hands each
## [code]@break[/code] to the scene's [TheBreak]. None of them waits: pace
## them with [code]@wait[/code].
##
## [code]@break hum_off[/code] stops the chain's hum, all at once.
## [code]@break alarm[/code] rings the bell tower's alarm.
## [code]@break chain_falls 7.0[/code] lets the chain go slack and slide into
## the sea over that many seconds.
## [code]@break twin_runs 9.0[/code] has your twin run to the jetty's end with
## a lamp, over that long.
## [code]@break row 20.0[/code] gives you the oars, and the sea takes the
## steering over that long. Without the seconds, the scene's own setting.
## [code]@break look_back 8.0[/code] swings the camera round to keep home in
## sight, over that long.
## [code]@break fog 12.0[/code] closes the fog, over that long.
## [code]@break end[/code] ends the beat.

## The beat these cues work.
@export var beat: TheBreak


func cues() -> Array[StringName]:
	return [&"break"]


func _perform(_cue: StringName, args: PackedStringArray) -> void:
	if not is_instance_valid(beat):
		warn("@break: this scene has no TheBreak")
		return
	var seconds: float = args[1].to_float() if args.size() > 1 else -1.0
	# Skipped, what would be seen or heard is put straight where it ends up.
	var quick: float = 0.01 if is_skipping() else seconds
	match args[0]:
		"hum_off":
			beat.stop_hum()
		"alarm":
			if not is_skipping():
				beat.ring_alarm()
		"chain_falls":
			beat.drop_chain(quick)
		"twin_runs":
			beat.twin_runs(quick)
		"row":
			beat.give_the_oars(quick)
		"look_back":
			beat.look_back(quick)
		"fog":
			beat.close_fog(quick)
		"end":
			beat.finish()
