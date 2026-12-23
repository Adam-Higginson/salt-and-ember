class_name Craft
extends Resource
## One of the player's crafts (#743): Cleaning, Combat or Cooking. Each earns
## XP from its own work and levels up on its own. A level brings an ability,
## never a stronger stat: hearts and outfits are the only stat growth.
##
## XP pays for good work, not for doing it again: every source pays its full
## amount once, then less each time it's repeated ([member repeat_share]),
## and poorer work pays less than the best ([member worst_share]).
##
## The crafts are in [code]data/crafts/[/code]. The numbers are a draft, to
## tune in the Inspector.

## The id the game uses: [code]&"cleaning"[/code] and so on.
@export var id: StringName = &""
## The name the player sees.
@export var display_name: String = ""
## The hand-drawn picture on its card in the pause screen's Crafts page.
@export var icon: Texture2D
## The small picture beside its XP as it rises from the work.
@export var glyph: Texture2D
## The ink of its XP words.
@export var colour: Color = Color(1.0, 0.93, 0.78)
## The total XP that reaches level 2, then level 3 and so on, each more than
## the last. Past the end of the list the craft is at its top level.
@export var thresholds: Array[int] = []
## What each piece of work pays the first time it's done well, by its id.
@export var sources: Dictionary[StringName, int] = {}
## The sources the home island puts in front of you first. Every voyage passes
## Combat's and Cooking's; Cleaning's are a favour you can offer Nell (#862).
## Between them they must reach level 2 even done poorly (a test checks it).
@export var home_path: Array[StringName] = []
## What the poorest work pays, as a share of the best.
@export_range(0.0, 1.0) var worst_share: float = 0.5
## Each repeat of a source pays this share of what it paid the time before.
@export_range(0.0, 1.0) var repeat_share: float = 0.5
## The ability each level brings, from level 2 on. Empty for now: the first
## ability of each craft comes in its own change.
@export var abilities: Array[String] = []


## The level that [param xp] reaches: 1 with none.
func level_for(xp: int) -> int:
	var level: int = 1
	for needed: int in thresholds:
		if xp < needed:
			break
		level += 1
	return level


## The highest level there is.
func top_level() -> int:
	return thresholds.size() + 1


## The total XP that [param level] starts at: 0 for level 1.
func xp_at(level: int) -> int:
	if level <= 1 or thresholds.is_empty():
		return 0
	return thresholds[mini(level, top_level()) - 2]


## What [param source] pays, done [param quality] well (0 the poorest, 1 the
## best), having been paid [param times] times before. 0 for a source the
## craft doesn't know.
func pay(source: StringName, quality: float, times: int) -> int:
	if not sources.has(source):
		return 0
	var share: float = lerpf(worst_share, 1.0, clampf(quality, 0.0, 1.0))
	return roundi(sources[source] * share * pow(repeat_share, maxi(times, 0)))


## The ability [param level] brings, or "" if none is written yet.
func ability_at(level: int) -> String:
	var index: int = level - 2
	return abilities[index] if index >= 0 and index < abilities.size() else ""
