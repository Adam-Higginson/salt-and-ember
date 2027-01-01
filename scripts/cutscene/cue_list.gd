@tool
class_name CueList
extends RefCounted
## Every cue a script can give the scene (the lines that start with @), and
## how each is written. [DialogueScript] checks a script's cues against this
## as it reads, so a mistyped one is reported with its line number instead of
## quietly doing nothing.
##
## Each cue is acted on by a [CueHandler] in the scene, except
## [code]@music[/code] and [code]@sound[/code], which the [AudioService]
## autoload hears wherever you are. To add a new cue, write its handler and
## add a line here.
##
## The convention for directing a scene (#328): the [code].dlg[/code] is the
## spine, with the lines, [code]@anim[/code], [code]@place[/code] and
## [code]@shot[/code] cuts in it. Timeline clips ([code]@play[/code] and
## [code]@start[/code] on an AnimationPlayer in the group [code]clips[/code])
## are only for the camera moves and motion between lines. Lines never live
## on a timeline: method tracks don't fire while scrubbing, so the editor
## preview would differ from what plays.

## What each word of [code]@break[/code] is, and whether it takes seconds
## (#229, see [BreakCues]).
const BREAK_WORDS: Dictionary[String, bool] = {
	"hum_off": false,
	"alarm": false,
	"chain_falls": true,
	"twin_runs": true,
	"row": true,
	"look_back": true,
	"fog": true,
	"end": false,
}

## How each cue is written, by name. Shown when a script gets one wrong.
const USAGE: Dictionary[StringName, String] = {
	&"shot": "@shot stove_nook, @shot free or @shot behind, with 'cut' after to cut instead of glide",
	&"fade": "@fade out, @fade in or @fade white, with seconds after if you like: @fade in 2.0",
	&"title": "@title Somewhere at sea",
	&"wait": "@wait 1.5",
	&"sync": "@sync 34.70 13.45 (holds until the music is that many seconds into "
			+ "its track, so the next cut lands where it was composed to however "
			+ "much time the engine has lost; the second number is how long to "
			+ "hold instead when no music is playing, as when you play one "
			+ "section on its own)",
	&"skip_to": "@skip_to island_wide (from here a skip by the player goes only as far as "
			+ "that section of this script, and the film plays on from there)",
	&"wait_for": "@wait_for interact or @wait_for any, with a prompt after if you like: "
			+ "@wait_for interact Take his hand",
	&"place": "@place heron doorway",
	&"face": "@face heron player, or @face player doorway 0.7 to turn over 0.7 seconds",
	&"hide": "@hide heron",
	&"show": "@show heron",
	&"home": "@home heron",
	&"go": "@go lantern room_middle (the lantern floats to a mark and stays)",
	&"walk": "@walk heron water_butt (they walk to a mark, or 'home'; the script waits)",
	&"send": "@send heron water_butt (they set off for a mark, or 'home'; the script goes on)",
	&"lead": "@lead twin nells_way (they lead you along a route, a Path3D in the group "
			+ "'routes', waiting whenever you fall behind; 'run' after it to go at a run; the script "
			+ "goes on)",
	&"anim": "@anim twin Sitting_Idle loop (who, an animation's name, and 'hold' or 'loop' "
			+ "after if you like; it never waits, pace it with @wait)",
	&"mood": "@mood twin smile 0.5 0.3 (who, a mood: neutral, smile, worried, angry, surprised, "
			+ "sad, or auto for what they're doing; how strongly, 0 to 1; seconds to get there)",
	&"gaze": "@gaze twin player 0.2 (who, then a person, a mark or ahead; seconds to settle)",
	&"watch": "@watch twin player 0.8 0.5 (who, then a person or a mark; how far "
			+ "the head turns; seconds to settle)",
	&"blink": "@blink twin",
	&"stage": "@stage underwater or @stage off, with 'cut' after to cut instead of fade",
	&"play": "@play lantern_descends",
	&"start": "@start drifting",
	&"queue": "@queue offered (to follow the clip that's playing now)",
	&"say": "@say lantern 2.0 Someone in the water! (who, seconds it's up for, the words)",
	&"say_in": "@say_in 3.5 lantern 2.0 Come on. (seconds until, who, seconds it's up for, "
			+ "the words)",
	&"sound": "@sound splash (the scene's own sound, or one in data/audio/sounds)",
	&"music": "@music sunset_sit (a track in data/audio/music, with seconds to come up "
			+ "over if you like), @music crossfade sunset_sit 3.0, or @music stop 2.0",
	&"muffle": "@muffle on or @muffle off",
	&"hush": "@hush on or @hush off",
	&"grave": "@grave on or @grave off (the Grave of the Lanterns' faint lights far below the sea)",
	&"lightning": "@lightning",
	&"title_drop": "@title_drop (the game's title, SALT AND EMBER, in one flash; waits until "
			+ "it fades)",
	&"rain": "@rain 0.25 6.0 (the rain eases to that much, 0 to 1, over so many seconds)",
	&"travel": "@travel cove (once the cutscene ends, the game goes there)",
	&"clear": "@clear 1.0 12.0 (the morning clears into a bright day, 0 to 1, over so many seconds)",
	&"night": "@night 1.0 20.0 (on the home island: past dusk into the dark, 0 dusk to 1 "
			+ "full dark, over so many seconds; it stays after the cutscene)",
	&"fog": "@fog 1.0 30.0 (on the home island: the fog bank rolls in from the sea, 0 clear "
			+ "to 1 closed over the island, over so many seconds; it stays after the cutscene)",
	&"beacon": "@beacon out 20.0 (on the home island: the beacon dies and the night, the rain "
			+ "and the fog come on over so many seconds) or @beacon lit (it burns again)",
	&"leaping_fish": "@leaping_fish on or @leaping_fish off (fish jump from the water alongside the ship)",
	&"look": "@look hook_lantern determined (a look for his eyes: calm, surprised, "
			+ "determined, worried, pleading, effort, tired, asleep, pleased; or for his "
			+ "glass: fogged, clear, streaked, dry, cracked, mended)",
	&"who_are_you": "@who_are_you (asks a boy or a girl, then a name, and waits for the answers)",
	&"hum_together": "@hum_together (at supper, wait for the twins to echo Gran's song)",
	&"leave_table": "@leave_table (wait for Clem to stand and walk to the cottage window)",
	&"continue_voyage": "@continue_voyage (the title chose to carry on the saved voyage)",
	&"open": "@open (the chest being opened swings open, with you stepping up to it)",
	&"hold_up": "@hold_up (you turn round and hold up what was in the chest), or "
			+ "@hold_up frying_pan (hold up that item or tool, no chest needed), @hold_up cleaning_bag close (close-up), @hold_up herring away (facing away from whoever hands it over, for a thing from over a counter), or @hold_up frying_pan uneasy (nobody is glad of it)",
	&"put_away": "@put_away (you lower what you were holding up)",
	&"knife": "@knife offer (Grandad's knife in Nell's hand), @knife pass (into your fist as it closes) or @knife away",
	&"read": "@read recipe_book (opens it, and waits until it's closed)",
	&"give": "@give toy_boat (puts that item in your hands)",
	&"pay": "@pay crabs (pays that side job what it owes you, once)",
	&"earn": "@earn 6 (puts that much Tideglass in your purse)",
	&"quest": "@quest start home_errand (gives you that quest: a file in data/quests)",
	&"break": "@break hum_off, alarm, end, or one of chain_falls, twin_runs, row, "
			+ "look_back, fog with seconds after: @break chain_falls 7.0 (the chain "
			+ "breaking, #229)",
	&"evening": "@evening dusk (the home island's evening light for this cutscene: a look's "
			+ "label in data/art/evening, or 'dusk'; it goes back when the cutscene ends. "
			+ "@evening errand 3.0 hands it back early, easing over those seconds)",
}


## What's wrong with the cue [param cue] followed by the words [param args],
## or "" if it's written properly.
static func error_in(cue: StringName, args: PackedStringArray) -> String:
	if not USAGE.has(cue):
		var names: PackedStringArray = PackedStringArray()
		for known: StringName in USAGE:
			names.append("@%s" % known)
		return "there's no cue called '@%s'. The cues are: %s" % [cue, ", ".join(names)]
	if not _fits(cue, args):
		return "can't read this @%s. It's written like: %s" % [cue, USAGE[cue]]
	return ""


# Whether the words after a cue are the ones it takes.
static func _fits(cue: StringName, args: PackedStringArray) -> bool:
	match cue:
		&"shot":
			return args.size() == 1 or (args.size() == 2 and args[1] == "cut")
		&"fade":
			if args.is_empty() or args.size() > 2 or not ["in", "out", "white"].has(args[0]):
				return false
			return args.size() == 1 or _is_seconds(args[1])
		&"title":
			return not args.is_empty()
		&"wait":
			return args.size() == 1 and _is_seconds(args[0])
		&"sync":
			return args.size() in [1, 2] and _is_seconds(args[0]) \
					and (args.size() == 1 or _is_seconds(args[1]))
		&"wait_for":
			return not args.is_empty() and ["interact", "any"].has(args[0])
		&"place", &"go", &"walk", &"send":
			return args.size() == 2
		&"face":
			return args.size() == 2 or (args.size() == 3 and args[0] == "player"
					and args[2].is_valid_float())
		&"lead":
			return args.size() == 2 or (args.size() == 3 and args[2] == "run")
		&"anim":
			return args.size() == 2 or (args.size() == 3 and ["hold", "loop"].has(args[2]))
		&"mood":
			return args.size() >= 2 and args.size() <= 4 and FaceMoods.knows(args[1]) \
					and (args.size() < 3 or _is_unit(args[2])) \
					and (args.size() < 4 or _is_seconds(args[3]))
		&"gaze":
			return args.size() in [2, 3] and (args.size() == 2 or _is_seconds(args[2]))
		&"watch":
			return args.size() in [2, 3, 4] and (args.size() == 2 or _is_unit(args[2])) \
					and (args.size() < 4 or _is_seconds(args[3]))
		&"blink":
			return args.size() == 1
		&"stage":
			return args.size() == 1 or (args.size() == 2 and args[1] == "cut")
		&"hide", &"show", &"home", &"play", &"start", &"queue", &"sound", &"read", \
			&"give", &"pay", &"skip_to":
			return args.size() == 1
		&"earn":
			return args.size() == 1 and args[0].is_valid_int() and args[0].to_int() > 0
		&"evening":
			return args.size() == 1 or (args.size() == 2 and args[0] == "errand" \
					and _is_seconds(args[1]))
		&"say":
			return args.size() >= 3 and _is_seconds(args[1])
		&"say_in":
			return args.size() >= 4 and _is_seconds(args[0]) and _is_seconds(args[2])
		&"rain", &"clear", &"night", &"fog":
			return args.size() in [1, 2] and _is_seconds(args[0]) and args[0].to_float() <= 1.0 \
					and (args.size() == 1 or _is_seconds(args[1]))
		&"travel":
			return args.size() == 1
		&"beacon":
			return (args.size() == 1 and ["out", "lit"].has(args[0])) \
					or (args.size() == 2 and args[0] == "out" and _is_seconds(args[1]))
		&"music":
			return _fits_music(args)
		&"quest":
			return args.size() == 2 and args[0] == "start"
		&"muffle", &"hush", &"grave", &"leaping_fish":
			return args.size() == 1 and ["on", "off"].has(args[0])
		&"hold_up":
			for how: String in args.slice(1):
				if how not in ["close", "away", "uneasy"]:
					return false
			return true
		&"knife":
			return args.size() == 1 and ["offer", "pass", "away"].has(args[0])
		&"hum_together", &"leave_table", &"lightning", &"title_drop", &"who_are_you", &"continue_voyage", &"open", &"put_away":
			return args.is_empty()
		&"look":
			return args.size() == 2 and LanternFace.knows(args[1])
		&"break":
			return _fits_break(args)
	return false


# "<word>", or "<word> <seconds>" for the words that take them. A "row" may
# leave its seconds to the scene.
static func _fits_break(args: PackedStringArray) -> bool:
	if args.is_empty() or not BREAK_WORDS.has(args[0]):
		return false
	if args.size() == 1:
		return not BREAK_WORDS[args[0]] or args[0] == "row"
	return args.size() == 2 and BREAK_WORDS[args[0]] and _is_seconds(args[1])


# "<track> [seconds]", "crossfade <track> [seconds]" or "stop [seconds]".
static func _fits_music(args: PackedStringArray) -> bool:
	var after: int = 1
	if args.is_empty():
		return false
	if args[0] == "crossfade":
		after = 2
		if args.size() < 2 or ["crossfade", "stop"].has(args[1]):
			return false
	return args.size() == after or (args.size() == after + 1 and _is_seconds(args[after]))


static func _is_unit(word: String) -> bool:
	return word.is_valid_float() and word.to_float() >= 0.0 and word.to_float() <= 1.0


static func _is_seconds(word: String) -> bool:
	return word.is_valid_float() and word.to_float() >= 0.0
