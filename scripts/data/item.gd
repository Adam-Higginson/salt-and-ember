@tool
class_name Item
extends Resource
## Anything physical in the world: an ingredient, prepared food, a dish or a
## utensil. One .tres file per item under res://data/items/.
##
## Every state food can be in is its own item (tomato, sliced tomato, diced
## tomato), so only designed states exist. [Reaction]s turn items into others.

## Where food is kept. NONE for things that can't be stored: utensils, plates
## and liquids. PANTRY is only a container's kind, never an item's: a pantry
## takes any food that can be stored. New kinds go at the end, because the
## .tres files save them as numbers.
enum StorageKind { NONE, FRIDGE, CUPBOARD, PANTRY }
## How a vessel is drawn: flat (a board or plate), a bowl, a pan with a long
## handle, a deep pot, or a flask or jar you eat from yourself (see [Eater]).
## New shapes go at the end (saved as numbers).
enum VesselShape { FLAT, BOWL, PAN, POT, FLASK, JAR }
## What sort of food it is, to a creature that might be tempted by it. New kinds
## go at the end (saved as numbers).
enum FoodKind { NONE, FISH, SHELLFISH, MEAT, GREENS, DAIRY, BREAD, SWEET, SPICY }
## How heavy it is in the hand, for throwing (saved as numbers: new ones go at the end).
enum ThrowWeight { UNSET, LIGHT, MEDIUM, HEAVY }
## How it behaves where it comes down (saved as numbers: new ones go at the end).
enum Landing { UNSET, LIMP, ROUND, SOFT, LEAFY, HARD }

## Stable internal name (e.g. &"sliced_tomato"). Saves will refer to this, so don't change it.
@export var id: StringName = &""
@export var display_name: String = ""
## A line or two for the inventory screen's card.
@export_multiline var lore: String = ""
## Placeholder colour until there's real art, and the greybox's colour
## while the real model isn't there.
@export var color: Color = Color.WHITE
## The item's model (#152): a file under res://assets/third_party/, fitted
## into [member model_size] (sitting on its base, centred). Without one, or
## on a fresh clone, it's drawn as a greybox in [member color].
@export_file("*.gltf", "*.glb", "*.tscn") var model_path: String = ""
## How it lies on a board and goes to the pot, if not as [member model_path]: a
## fillet with its flesh up.
@export_file("*.glb") var laid_out_path: String = ""
## What it looks like after each cut at the board, before the last: the first after
## one cut, and so on.
@export_file("*.glb") var cut_stages: Array[String] = []
@export var model_size: Vector3 = Vector3(0.2, 0.2, 0.2)
## What you hold up when you find it, if the model is too small or dull a
## thing to show off (a sprig of thyme): it lies along X and is stood on end.
## Empty holds up the model itself.
@export_file("*.gltf", "*.glb", "*.tscn") var hold_up_path: String = ""
@export var hold_up_size: Vector3 = Vector3(0.4, 0.3, 0.3)
## How far it is turned to stand on end when held up, in degrees. 0 for a
## thing that already stands upright, like a lamp.
@export var hold_up_turn_degrees: float = 90.0
## Turns it about the upright for the close-up, so a flat thing shows its face.
@export var hold_up_yaw_degrees: float = 0.0
## Multiplies the model's colours: a fillet's model browned for the fried
## dish, the herring's made greener for a mackerel.
@export var model_tint: Color = Color.WHITE
## Moves the fitted model, in metres: a pot or pan's model is centred with its
## handle, so it's slid along to put the bowl in the middle, where food goes.
@export var model_offset: Vector3 = Vector3.ZERO
## Turns the fitted model about the up axis, in degrees.
@export var model_yaw_degrees: float = 0.0
## Rolls the fitted model about its forward axis, in degrees: a chilli made
## standing on its tip is laid down flat (#214).
@export var model_roll_degrees: float = 0.0
## How many small copies of the model make it up, scattered and turned: a
## chopped chilli is three bits of the chilli's model (#214). 1 is the whole.
@export_range(1, 6) var model_pieces: int = 1
## Whether it's carried in front in both hands at its real size, held by the
## sides [member model_size] wide (a basket), and not in the palm of one.
@export var both_hands: bool = false
## Whether it's held up in front in one hand, like a torch (smoking heather).
@export var held_aloft: bool = false
## Whether several can share a toolbar slot. Off for a thing a scene follows one
## of (the lit heather), which would otherwise go missing under another.
@export var stacks: bool = true
## Whether it's a liquid (water, soup): in a pot or bowl it's drawn as a
## surface filling it, not as a piece of food sitting in it (#207).
@export var liquid: bool = false
## At a fire, solids can go on the board and seasonings can go onto other food.
@export var choppable: bool = false
@export var seasoning: bool = false
## How many food items fit in it, for vessels (a chopping board, a plate).
## 0 for everything else, including food.
@export var capacity: int = 0
## Whether pick up takes it whole with its food (a plate or bowl). Otherwise
## pick up takes its top food item, and the vessel itself only once it's empty
## (a chopping board or pan).
@export var carried_whole: bool = false
## What sorts of food it is: honey cake is both bread and sweet. Empty for
## things nothing would eat.
@export var food_kinds: Array[FoodKind] = []
## Whether it fills every heart, however well it was made. Otherwise the stars
## of what you cooked decide (see [method Eater.halves_from]).
@export var heals_fully: bool = false
## Whether it can be thrown. Not for anything a job needs and can't be had twice: the
## sea doesn't give things back.
@export var throwable: bool = true
## Its weight and how it lands (#1142): every throwable item has both. What they do is
## in [code]data/throwing.tres[/code] (see [ThrowFeel]).
@export var throw_weight: ThrowWeight = ThrowWeight.UNSET
@export var landing: Landing = Landing.UNSET
## What's thrown from it, a bit at a time: a pinch of the bait in the tin. Empty throws the
## thing itself.
@export var helping: Item = null
## How many helpings are in it, before the tin's empty and gone.
@export_range(0, 20) var helpings: int = 0
## Which container it can be put away in. See Storage in docs/gdd/crew-cooking-storage.md.
@export var storage: StorageKind = StorageKind.NONE
## For vessels, how it's drawn (see [ItemModel]).
@export var vessel_shape: VesselShape = VesselShape.FLAT
## For cookware: how long food's golden moment lasts in it, in seconds
## (see [GoldenMoment]). A better pan gives you longer to catch it.
@export var golden_window: float = 1.5
## For a pan you can parry with: how long it stays up after a press (the
## parry window), and how soon after it goes up a blow must land to be
## parried perfectly, in seconds. A better pan has longer ones (#152).
@export var parry_seconds: float = 0.3
@export var perfect_parry_seconds: float = 0.12


## Whether food can go in it. Vessels never go inside other vessels.
func is_vessel() -> bool:
	return capacity > 0
