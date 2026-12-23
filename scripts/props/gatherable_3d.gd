class_name Gatherable3D
extends Node3D
## Something growing that you pick by hand: a clump of herbs in a bed, a
## bush of berries (#297). Interact says "Pick Thyme" and puts one on your
## toolbar, and the clump is left bare. A clump with [member takes] off is a
## wrong pick: Interact still tries ([signal picked] says so), but nothing
## comes away and the clump stays, so whoever owns it can tease you.
##
## Whether it can be picked at all is [member Interactable3D.enabled] on its
## [code]Interactable[/code] (see [method set_pickable]): the errand turns it
## on once you've been asked for herbs.
##
## Scene: [code]scenes/props/gatherable.tscn[/code] (this, an
## [Interactable3D] with a sphere, and a [GroundSnap] so it sits on the bed
## whatever the terrain does).

## Emitted when you try to pick it: [param taken] says whether anything came
## away (false for a wrong pick, or a full toolbar).
signal picked(item: Item, taken: bool)

const CROPS: Dictionary[StringName, PackedScene] = {
	&"thyme": preload("res://assets/placeholder/crops/thyme.glb"),
	&"parsley": preload("res://assets/placeholder/crops/parsley.glb"),
	&"bean_shoots": preload("res://assets/placeholder/crops/bean_shoots.glb"),
}

## What grows here.
@export var item: Item
## Whether picking it gives you one. Off, it's the wrong thing to pick.
@export var takes: bool = true
## How many leafy blobs the greybox clump has.
@export var blobs: int = 7
## How wide the clump is, in metres.
@export var spread: float = 0.5
## A flag that remembers it's been picked, so it stays bare after a load. Empty
## for a clump whose owner keeps track of it (the errand's herbs).
@export_custom(PROPERTY_HINT_NONE, "story:flag")
var picked_flag: StringName = &""
## What goes when it's picked, if the scene draws it itself (a bush's berries).
## Empty grows a clump of leaves.
@export var fruit: Node3D

## Whether it's been picked bare.
var is_bare: bool:
	get:
		return _bare

var _bare: bool = false
var _leaves: Node3D = null

@onready var _interactable: Interactable3D = $Interactable


func _ready() -> void:
	_interactable.describe_interact = prompt
	_interactable.interacted.connect(pick)
	if fruit != null:
		_leaves = fruit
	else:
		_grow_leaves()
	if picked_flag != &"":
		Game.dialogue.restored.connect(_refresh)
		_refresh()
	else:
		Kept.join(self)


## For a save, when no flag remembers it (see [Kept]).
func to_dict() -> Dictionary:
	return {"bare": true} if _bare else {}


func restore(data: Dictionary) -> void:
	_bare = data.has("bare")
	_leaves.visible = not _bare
	if _bare:
		_interactable.enabled = false


# Whatever the voyage remembers about this one.
func _refresh() -> void:
	_bare = Game.dialogue.is_set(picked_flag)
	_interactable.enabled = not _bare
	_leaves.visible = not _bare


## Puts back what was picked.
func grow_back() -> void:
	Game.dialogue.clear(picked_flag)
	_refresh()


## What Interact would do: "Pick Thyme", or "" once it's bare.
func prompt(_player: Player3D) -> String:
	if item == null or _bare:
		return ""
	return "Pick %s" % item.display_name


## Picks it for [param player]. Returns whether one came away onto their
## toolbar.
func pick(player: Player3D) -> bool:
	if item == null or _bare:
		return false
	var taken: bool = takes and player != null \
			and player.toolbar.add(ItemInstance.new(item, ItemInstance.MIN_QUALITY))
	if taken:
		_bare = true
		_interactable.enabled = false
		if _leaves != null:
			_leaves.visible = false
		if picked_flag != &"":
			Game.dialogue.set_flag(picked_flag)
	picked.emit(item, taken)
	return taken


## Turns picking on or off (it's still there to see either way).
func set_pickable(pickable: bool) -> void:
	if not is_node_ready():
		await ready
	_interactable.enabled = pickable and not _bare


## Whether Interact on it does anything now.
func is_pickable() -> bool:
	return _interactable.enabled


# Both authored crops and the fallback share the same pick and hide behaviour.
func _grow_leaves() -> void:
	if item != null and CROPS.has(item.id):
		_leaves = CROPS[item.id].instantiate() as Node3D
		PaintedCrop.paint(_leaves)
		_leaves.name = "Leaves"
		add_child(_leaves)
		return
	_leaves = Node3D.new()
	_leaves.name = "Leaves"
	add_child(_leaves)
	var leaf: StandardMaterial3D = StandardMaterial3D.new()
	leaf.albedo_color = item.color if item != null else Color(0.4, 0.6, 0.3)
	leaf.roughness = 1.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(name)
	for i: int in blobs:
		var sphere: SphereMesh = SphereMesh.new()
		var size: float = rng.randf_range(0.14, 0.22)
		sphere.radius = size
		sphere.height = size * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		var blob: MeshInstance3D = MeshInstance3D.new()
		blob.mesh = sphere
		blob.material_override = leaf
		var angle: float = TAU * float(i) / float(maxi(blobs, 1)) + rng.randf_range(-0.4, 0.4)
		var out: float = spread * 0.5 * rng.randf_range(0.2, 1.0)
		blob.position = Vector3(cos(angle) * out, size * 0.7, sin(angle) * out)
		_leaves.add_child(blob)
