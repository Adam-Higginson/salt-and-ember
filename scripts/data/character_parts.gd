@tool
class_name CharacterParts
extends Resource
## The pack files one look of the player is built from, all on the same
## Quaternius humanoid skeleton: an outfit, the head off a base character's
## body (the outfits leave the head bare), hair and eyebrows.
##
## The files live in the gitignored assets/third_party/, so these are paths,
## not loaded resources: a fresh clone without them falls back to the greybox.
## [CharacterModel] puts the parts together.
enum ClothingFit { ORIGINAL, APRON, JACKET }

## The outfit: clothes, hands and boots, rigged.
@export_file("*.gltf", "*.glb") var outfit: String = ""
## The base character whose head is used. Only the head and neck are kept.
@export_file("*.gltf", "*.glb") var head_from: String = ""
## The hairstyle, rigged to the head bone.
@export_file("*.gltf", "*.glb") var hair: String = ""
## The eyebrows, rigged to the head bone.
@export_file("*.gltf", "*.glb") var eyebrows: String = ""
## The hair and eyebrows' colour (their texture is grey, for tinting).
@export var hair_colour: Color = Color(0.45, 0.28, 0.16)

@export_group("Whole character")
## A whole rigged character in one file (a Meshy model), used in place of
## the parts above when the file is there (#172). Its clothes are
## [member whole_outfit]; its moves are [member whole_clips].
@export_file("*.glb", "*.gltf") var whole: String = ""
## Soften the shared look-around and keep the resting expression neutral.
@export var quiet_idle: bool = false
## Minimum outward angle in degrees beside the ribs, for wide coats.
@export_range(0.0, 45.0) var sleeve_clearance: float = 0.0
## Room for the arms beside this body, clip by clip, in degrees. The clips are shared by
## people of every width, so a slim walk puts a broad person's hands in their hips.
## X lifts the upper arm out, Y swings a bent forearm outward, Z opens the elbow outward.
## It fades out as the upper arm rises: past about 75 degrees the clip's own pose is kept.
@export var left_arm_room: Dictionary[StringName, Vector3] = {}
@export var right_arm_room: Dictionary[StringName, Vector3] = {}
## Degrees of upper arm clearance, backswing and elbow bend for the idle.
@export var idle_left_arm: Vector3 = Vector3(10, 6, 16)
@export var idle_right_arm: Vector3 = Vector3(10, 6, 16)
## Resting chest turn and side tilt in degrees.
@export var idle_turn: Vector2 = Vector2.ZERO
## Hand resting at the waist. Leave both arms free for work and speech.
@export_enum("Neither", "Left", "Right") var idle_hand_on_hip: int = 0
## Height of a fixed upturned mouth on the original mesh. Zero leaves it alone.
@export var soften_smile_at: float = 0.0
## How far a vowel can open this particular jaw.
@export_range(0.0, 1.0) var speech_opening: float = 0.82
## Whether the mouth takes a different shape for "oh" and "ee" when they talk, and doesn't
## only open and shut. Needs a face with those shapes, looked at and approved: several
## models carry some that nobody has checked.
@export var speaks_in_vowels: bool = false
## Extra forward tilt in degrees to balance this body's neck over the feet.
@export var idle_pitch: float = 0.0
## Correct the imported upper-body bind on these two specific outfits.
@export var clothing_fit: ClothingFit = ClothingFit.ORIGINAL
## Optional relief for a painted face, in Nell's rest coordinates.
@export_file("*.res") var face_relief: String = ""
## Painted faces only. Eye centres in rest mesh millimetres, from left to right
## as seen from the front. Leave the shape zero for rigged eyes.
@export var eye_centres: Vector4
## Half width, half height, outward slope and iris radius (distances in mm).
@export var eye_shape: Vector4
@export var iris_colour: Color = Color.SADDLE_BROWN
## Replace the grin painted into Fern's original skin with her speaking mouth.
@export var fern_mouth: bool = false
## Draw the underside of thin fabric built into the body, such as a hat brim.
@export var two_sided_cloth: bool = false
## Metres to put the head further from the sun when it is drawn into the sun's
## shadows, for a head that speckles itself in a low sun. 0 leaves it where it is.
@export_range(0.0, 0.5, 0.01) var sun_shadow_push: float = 0.0
## Distance in metres from the toe joint to the sole when planted. Leave at zero
## to estimate it from the rest bounds when the footwear has not been measured.
@export_range(0.0, 0.2, 0.001) var sole_depth: float = 0.0
## Scale direct highlights on the whole model without changing shared materials.
@export_range(0.0, 1.0) var surface_gloss: float = 1.0
## Forearm lift in degrees for the seated clips at the supper table (Bench_). The Sitting_ clips
## and the ones ending in _Thigh or _Lap lay their own hands on the thighs.
@export_range(0.0, 20.0) var seated_lift: float = 0.0
## How far apart the ankles are when seated, in metres. The seated clips were made with the
## feet twice as wide as the knees. Zero leaves them as they were made.
@export_range(0.0, 0.4, 0.01) var seated_feet: float = 0.0
## How much further in the left and the right hand's fingers go in every clip not made for this body,
## in degrees at the knuckle: a hand modelled with its fingers bent back is stiff in all of them.
@export var fingers_in: Vector2 = Vector2.ZERO
## The finger shape in data/art/player_layers.tres that closes this body's hand on the knife.
## A shape made on one hand puts another's thumb through its fingers.
@export var knife_hand: StringName = &"knife"
## How far the knife's handle lies from the usual place in the palm, in the hand's own space.
@export var knife_seat: Vector3 = Vector3.ZERO
## The finger shape for the same knife at a chopping board, held as a cook does: slantwise
## across the palm (tools/anim/board_grip.py). Empty keeps the old lighter pinch.
@export var board_hand: StringName = &""
## Where the middle of the handle lies then, in the hand's own space.
@export var board_palm: Vector3 = Vector3.ZERO
## The same for the other hand and the handle of a pan: fingers across its face, thumb behind.
@export var pan_hand: StringName = &"pan"
@export var pan_seat: Vector3 = Vector3.ZERO
## Its own painted style, for a model whose pictures are laid out differently
## from the rest of the cast. Empty means the shared one.
@export var whole_style: CharacterStyle
## What the whole character wears every day.
@export var whole_outfit: CharacterOutfit
## The other outfits it can change into, by name (&"sea": the sea coat and
## sea boots). [member CharacterModel.outfit_name] picks one.
@export var whole_wardrobe: Dictionary[StringName, CharacterOutfit] = {}
## The file each of the game's animations is played from, by the name the
## game asks for ("Idle", "Walk", "Sword_Regular_A"...). The files must be
## animations of this same character, or made for any skeleton and
## retargeted on import to the same humanoid bones as it is (#278; see
## tools/meshy/retarget_import.py). A name that isn't here doesn't play.
@export var whole_clips: Dictionary[StringName, String] = {}
## Which clip in that file, for a file that holds several. Left out, the
## file's first clip, or the clip of the same name if the file has one.
@export var whole_clip_names: Dictionary[StringName, String] = {}
## The clips that are the packs' own animations (the Universal Animation
## Library's, retargeted), so they're played in the same stretches the
## packs' are: a knife cut's slice of a sword animation, a dodge's part of a
## roll. Every other clip of a whole character plays from start to finish.
@export var whole_from_packs: PackedStringArray = []
## How big the whole character is drawn, against its file.
@export var whole_scale: float = 1.0
## How long and thick its arms are, against its file (hands and all), and
## how big its hands are against those arms: a model's arms can come out too
## long and its hands too big.
@export_range(0.5, 1.5) var whole_arm_scale: float = 1.0
@export_range(0.5, 1.5) var whole_hand_scale: float = 1.0
## Where its eyes are, so shut they're drawn closed. None paints over
## whatever is eye-coloured, which only reads as shut on some faces.
@export var whole_closed_eyes: ClosedEyes = null
## Where its hair hangs down over a shoulder (the girl's braid, #278), as a
## box in its model's own space as made (metres, facing +Z): an outfit that
## tucks hair in ([member CharacterOutfit.tucks_hair], the sea coat) hides
## what's in it, or it would poke through the coat as it moves. An empty
## box for none.
@export var whole_loose_hair: AABB = AABB()
## The locks of hair that swing on their own (#710, see [HairRig]): a fringe,
## a side lock, a braid. None leaves the hair moving with the head.
@export var hair_chains: Array[HairChain] = []
## The middle of the ball the swinging hair can't pass into (the skull), in
## the same model coordinates as [member hair_chains].
@export var hair_skull_centre: Vector3 = Vector3.ZERO
## That ball's radius, in metres. Zero for none.
@export_range(0.0, 0.3, 0.001, "suffix:m") var hair_skull_radius: float = 0.0
## What else the swinging parts rest on and can't pass into (#1146): a ball on each bone
## named here (a neck, a shoulder), its middle in the same model coordinates and, last,
## its radius in metres.
@export var hair_rests_on: Dictionary[StringName, Vector4] = {}
## Only for the approved twins. Their rest poses define the hair, cheeks and scarf.
@export var twin_detail: bool = false
## Leave transparent to keep the scarf's original dye.
@export var scarf_dye: Color = Color.TRANSPARENT

## Every file this look needs. It's only built if all of them are there.
func files() -> PackedStringArray:
	var all: PackedStringArray = [outfit, head_from]
	for optional: String in [hair, eyebrows]:
		if not optional.is_empty():
			all.append(optional)
	return all


## Whether this look is a whole character in one file, and the file is there.
func is_whole() -> bool:
	return not whole.is_empty() and ResourceLoader.exists(whole)


## The outfit called [param outfit_name] (from [member whole_wardrobe]), or
## the everyday one ([member whole_outfit]) for any other name.
func outfit_named(outfit_name: StringName) -> CharacterOutfit:
	if whole_wardrobe.has(outfit_name):
		return whole_wardrobe[outfit_name]
	return whole_outfit


## Whether every file this look needs is there.
func is_complete() -> bool:
	if is_whole():
		return true
	for path: String in files():
		if path.is_empty() or not ResourceLoader.exists(path):
			return false
	return true
