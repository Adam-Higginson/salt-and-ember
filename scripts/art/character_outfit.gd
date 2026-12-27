@tool
class_name CharacterOutfit
extends Resource
## What a character wears, slot by slot (#168): the start of the outfit and
## armour system. Each slot holds one piece, a model bound to the character's
## own armature (made by tools/meshy/fit_layer.py), and can be changed on its
## own. An empty slot wears nothing there.
##
## Put one in a [member ThirdPartyModel.outfit]: the pieces are put on the
## character's skeleton when its model loads, so they follow every animation.
##
## Or an outfit can be a whole model of its own: the character made already
## wearing it ([member model], #278). [CharacterModel] then draws that model
## instead of the body, with no pieces on it.

## The arm bones a long sleeve covers, by a Meshy rig's names and by the
## humanoid's (a rig retargeted on import, #278).
const SLEEVED_BONES: PackedStringArray = ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm",
		"LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm"]
## The upper arms, which a sleeve to the elbow covers, by both rigs' names.
const UPPER_ARM_BONES: PackedStringArray = ["LeftArm", "RightArm", "LeftUpperArm",
		"RightUpperArm"]
## The body from the belt to the neck, shoulders included, by both rigs'
## names (a Meshy rig's spine runs Spine02, Spine01, Spine from the hips up;
## the humanoid's Spine, Chest, UpperChest).
const TRUNK_BONES: PackedStringArray = ["Spine02", "Spine01", "Spine", "Chest", "UpperChest",
		"LeftShoulder", "RightShoulder"]
## The shins, half under the trousers and half in the boots.
const SHIN_BONES: PackedStringArray = ["LeftLeg", "RightLeg", "LeftLowerLeg", "RightLowerLeg"]

## What the inventory screen calls the clothes and the boots, and says of them.
@export var title: String = ""
@export_multiline var lore: String = ""
@export var boots_title: String = ""
@export_multiline var boots_lore: String = ""
## The character already wearing this outfit, as one whole rigged model on
## the same skeleton as its body (named the same, and retargeted on import
## the same way, so its moves play on it): worn, it's drawn instead of the
## body and the pieces below are left off. Empty, or its file not there (a
## fresh clone), wears the pieces on the body.
@export_file("*.glb", "*.gltf") var model: String = "":
	set(value):
		model = value
		emit_changed()
## The shirt, tunic or chest armour.
@export_file("*.glb", "*.gltf") var top: String = "":
	set(value):
		top = value
		emit_changed()
## Whether the top has long sleeves (a coat): the arms under them aren't
## drawn then, so an elbow can't poke through the cloth. The hands stay.
@export var long_sleeves: bool = false:
	set(value):
		long_sleeves = value
		emit_changed()
## Whether the top's sleeves reach past the elbow (a shirt's, rolled up): the
## upper arms under them aren't drawn. The forearms stay.
@export var elbow_sleeves: bool = false:
	set(value):
		elbow_sleeves = value
		emit_changed()
## How far along the arm the sleeves end, in metres from the middle of a body standing
## with its arms out. Fur lies flat and shaded inside them (see fur_coat.gdshaderinc). 0
## for nobody furred.
@export var sleeve_end: float = 0.0:
	set(value):
		sleeve_end = value
		emit_changed()
## Whether the top is closed up to the neck (a buttoned shirt, a coat): the
## body under it isn't drawn, so nothing pokes through as it moves. Off for
## an open collar that shows the chest.
@export var closed_top: bool = false:
	set(value):
		closed_top = value
		emit_changed()
## What a character's swinging hair or scarf rests on while this is worn (a raincoat's
## hood), besides their own [member CharacterParts.hair_rests_on], and said the same way.
@export var hair_rests_on: Dictionary[StringName, Vector4] = {}
## The part of the body the top covers whatever bones it hangs off, as a box
## round the body standing in its T-pose, in the model's own metres. For a
## sculpted body whose clothes hang off the wrong bones (Nell's cardigan is
## half on her thighs). No size: nothing.
@export var covered_box: AABB = AABB():
	set(value):
		covered_box = value
		emit_changed()
## Whether hair hanging down over the shoulders goes inside it (a coat with a
## high collar): the character's loose hair ([member
## CharacterParts.whole_loose_hair]) isn't drawn, as if tucked in.
@export var tucks_hair: bool = false:
	set(value):
		tucks_hair = value
		emit_changed()
## Trousers (and the belt).
@export_file("*.glb", "*.gltf") var legs: String = "":
	set(value):
		legs = value
		emit_changed()
## Boots or shoes.
@export_file("*.glb", "*.gltf") var feet: String = "":
	set(value):
		feet = value
		emit_changed()


## The names of the body bones under clothing, by what's worn, so the body
## there isn't drawn and can't poke through.
func hidden_bones() -> PackedStringArray:
	var hidden: PackedStringArray = []
	var worn: Dictionary[StringName, String] = pieces()
	for slot: StringName in worn:
		hidden.append_array(covers(slot))
	if worn.has(&"top"):
		if long_sleeves:
			hidden.append_array(SLEEVED_BONES)
		elif elbow_sleeves:
			hidden.append_array(UPPER_ARM_BONES)
		if closed_top:
			hidden.append_array(TRUNK_BONES)
	if worn.has(&"legs") and worn.has(&"feet"):
		hidden.append_array(SHIN_BONES)
	return hidden


## The body bones a slot's piece covers whatever its shape, by a Meshy rig's
## names and by the humanoid's. A top alone covers none: an open collar
## shows the chest ([member closed_top] covers it).
static func covers(slot: StringName) -> PackedStringArray:
	match slot:
		&"top":
			return PackedStringArray()
		&"legs":
			return PackedStringArray(["Hips", "LeftUpLeg", "RightUpLeg", "LeftUpperLeg",
					"RightUpperLeg"])
		&"feet":
			return PackedStringArray(["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase",
					"LeftToes", "RightToes"])
	return PackedStringArray()


## Whether this outfit is a whole model of its own ([member model]) and its
## file is there.
func is_model() -> bool:
	return not model.is_empty() and ResourceLoader.exists(model)


## Every slot with a piece in it, slot name to file, in the order they go on.
func pieces() -> Dictionary[StringName, String]:
	var worn: Dictionary[StringName, String] = {}
	for slot: StringName in [&"legs", &"feet", &"top"]:
		var path: String = get(slot)
		if not path.is_empty():
			worn[slot] = path
	return worn
