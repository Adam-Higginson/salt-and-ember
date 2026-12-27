class_name ReefMoves
extends RefCounted
## The twins' swimming (#1143): clips made on each twin's own bones by tools/anim/reef_clips.py,
## taught to whoever is playing when the reef opens. The shared cast files know nothing of them.

const NAMES: Array[StringName] = [
	&"Reef_Tread", &"Reef_Paddle", &"Reef_Crawl", &"Reef_Stroke", &"Reef_Dolphin", &"Reef_Glide",
	&"Reef_Hover", &"Reef_Rise", &"Reef_Sink", &"Reef_Turn_L", &"Reef_Turn_R", &"Reef_Duck",
	&"Reef_Header", &"Reef_Gasp", &"Reef_Tossed", &"Reef_Climb",
]
const BOYS: String = "res://assets/placeholder/anims/reef/boy/"
const GIRLS: String = "res://assets/placeholder/anims/reef/girl/"


## Teaches [param character] every stroke, made for [param who]. Returns how many they know:
## a body without bones of its own (no art here) knows none, and swims with what it has.
static func teach(character: CharacterModel, who: PlayerLook.Body) -> int:
	var folder: String = BOYS if who == PlayerLook.Body.BOY else GIRLS
	var known: int = 0
	for clip: StringName in NAMES:
		var path: String = "%s%s.glb" % [folder, clip]
		if ResourceLoader.exists(path) and character.learn(clip, path):
			known += 1
	return known
