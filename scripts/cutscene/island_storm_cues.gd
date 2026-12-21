class_name IslandStormCues
extends CueHandler
## The home island's night and storm, on cue (#747). [code]@night 1 20[/code]
## eases the dark on (0 dusk, 1 full dark) over 20 seconds, and
## [code]@fog 1 30[/code] rolls the fog bank in (0 clear, 1 closed over the
## island), and [code]@rain 0.8 10[/code] brings the rain (0 dry, 1 pouring),
## as it does at sea ([StormCues]). [code]@lightning[/code] strikes now.
## [code]@beacon out[/code] puts the beacon out and
## brings all three on together ([method IslandStorm.beacon_out]); a number
## after it is how many seconds that takes. [code]@beacon lit[/code] lets it
## burn again, as the story has it.
##
## They stay as they are when the cutscene ends: a scene that wants the night
## back to dusk says so.


func cues() -> Array[StringName]:
	return [&"night", &"fog", &"rain", &"beacon", &"lightning"]


func _perform(cue: StringName, args: PackedStringArray) -> void:
	var storm: IslandStorm = _storm()
	if storm == null:
		warn("@%s: this scene has no island storm" % cue)
		return
	if cue == &"lightning":
		storm.strike()
		return
	if cue == &"beacon" and args[0] == "lit":
		storm.beacon_lit()
		return
	if cue == &"beacon":
		var seconds: float = args[1].to_float() if args.size() > 1 else -1.0
		storm.beacon_out(0.0 if is_skipping() else seconds)
		_settle_when_skipping(storm)
		return
	var time: float = args[1].to_float() if args.size() > 1 else 0.0
	storm.ease_dial(cue, args[0].to_float(), 0.0 if is_skipping() else time)
	_settle_when_skipping(storm)


func _on_skip_started() -> void:
	# Whatever was easing in gets there at once, as the skipped scene would end.
	var storm: IslandStorm = _storm()
	if storm != null:
		storm.finish_easing()


# A cue the skip runs through lands at once, and so do the puddles with it.
func _settle_when_skipping(storm: IslandStorm) -> void:
	if is_skipping():
		storm.settle()


func _storm() -> IslandStorm:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(IslandStorm.GROUP) as IslandStorm
