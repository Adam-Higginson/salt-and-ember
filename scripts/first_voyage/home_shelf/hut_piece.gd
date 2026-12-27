class_name HutPiece
extends Resource
## Something that can change the twins' hut: a find, or something bought from Jo. One file each
## in [code]data/first_voyage/hut/[/code].
##
## It's an ordinary item until it's put somewhere, so a find and a purchase go up the same way,
## and a bigger upgrade is another file here with its own [member effect].

const FOLDER: String = "res://data/first_voyage/hut"

@export var id: StringName = &""
## The item it is while it's carried (a file in data/items). Empty for a keepsake.
@export var item: StringName = &""
## The keepsake it is, if it can never be sold or lost.
@export var keepsake: StringName = &""
## Where it can go: names of [HutPoints] markers.
@export var places: Array[StringName] = []
## What has to be in the hut before this can be: other pieces, for an upgrade.
@export var needs: Array[StringName] = []
@export var put_prompt: String = ""
## Empty for something that stays once it's there.
@export var take_prompt: String = ""
## What it does to the place. A Node3D script with setup(hut).
@export var effect: GDScript
## What Clem says on first seeing it, a bubble at a time. A place in [member said_at] has its own.
@export var clem_says: PackedStringArray = PackedStringArray()
@export var said_at: Dictionary[StringName, PackedStringArray] = {}
## What Clem says another day, about what they did because of it.
@export var clem_later: String = ""
## What Clem draws of it and pins up, by the next morning: bee or fish. Empty for nothing.
@export var drawing: String = ""


static func load_all() -> Array[HutPiece]:
	var found: Array[HutPiece] = []
	for file: String in ResourceLoader.list_directory(FOLDER):
		var piece: HutPiece = load(FOLDER.path_join(file)) as HutPiece
		if piece != null:
			found.append(piece)
	return found
