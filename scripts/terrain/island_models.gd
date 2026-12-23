@tool
class_name IslandModels
extends RefCounted
## The Quaternius Stylized Nature MegaKit (CC0) pieces the home island is
## dressed with, by what they are. Every path is written out in full so the
## build's file list ([ExportList]) finds each model. [member FOLDER] is the
## kit's folder in the art repo; when it's missing (CI has no art) the island
## draws plain stand-ins instead.

## A file that is in the kit if the art is.
const PROBE: String = "res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common.gltf"

## The Meshy island kit's cliff pieces (a face and a corner), laid over the
## steep ground. Paths written in full for [ExportList].
const CLIFFS: PackedStringArray = [
	"res://assets/third_party/meshy/cliff_a/model/model.glb",
	"res://assets/third_party/meshy/cliff_corner/model/model.glb",
]
## The Meshy boulders (a pair), at the cliffs' feet.
const BOULDER_MODEL: String = "res://assets/third_party/meshy/boulders/model/model.glb"
## The size each of those is fitted to, in metres (width, height, depth); a
## piece's face looks along +Z.
const FIT: Dictionary[String, Vector3] = {
	"res://assets/third_party/meshy/cliff_a/model/model.glb": Vector3(8.0, 6.0, 4.0),
	"res://assets/third_party/meshy/cliff_corner/model/model.glb": Vector3(6.0, 9.0, 6.0),
	"res://assets/third_party/meshy/boulders/model/model.glb": Vector3(4.5, 2.25, 5.0),
}

## The Meshy wind-bent tree (8.8 m across, 6 m tall, 6.3 m deep, its crown
## leaning towards -X, on its own grass mound): the island's landmark trees.
const LANDMARK: String = "res://assets/third_party/meshy/tree_windbent/model/model.glb"
const LANDMARK_FIT: Vector3 = Vector3(8.84, 6.0, 6.3)

## The windswept trees, for the ridges.
const TWISTED: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_2.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_3.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_4.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_5.gltf",
]

## Mature trees, and (smaller) saplings.
const TREES: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_2.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_3.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_4.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_5.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_2.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_3.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_4.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_5.gltf",
]

## Small trees: the same kit's trees, grown less.
const SAPLINGS: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_3.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/CommonTree_5.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/TwistedTree_3.gltf",
]

## Large shrubs (the common bush comes up twice: it is the commonest).
const SHRUBS: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common_Flowers.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common_Flowers.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common.gltf",
]

## Small shrubs and ferns. The fern is our own (tools/props/home_props.py).
const SCRUB: PackedStringArray = [
	"res://assets/placeholder/home_props/broad_fern.glb",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Plant_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Plant_7.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common.gltf",
	"res://assets/placeholder/home_props/broad_fern.glb",
]

## Flower clusters.
const FLOWERS: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/Flower_3_Group.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Flower_4_Group.gltf",
]

## Long-grass patches.
const GRASS: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Common_Short.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Common_Tall.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Wispy_Short.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Wispy_Tall.gltf",
]

## Loose rocks.
const ROCKS: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/Rock_Medium_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Rock_Medium_2.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Rock_Medium_3.gltf",
]

## Pebble clusters (a handful of stones each).
const PEBBLES: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_2.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_3.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_4.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_5.gltf",
]

## The clutter where you'd walk (#281). Pebble clusters for the paths' edges,
## the cliffs' feet and the coves.
const PATH_PEBBLES: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_2.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_3.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_4.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Round_5.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Square_1.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Square_3.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Pebble_Square_5.gltf",
]
## Tufts of grass and clover along the paths' edges.
const TUFTS: PackedStringArray = [
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Wispy_Short.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Wispy_Tall.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Common_Short.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Wispy_Short.gltf",
	"res://assets/third_party/quaternius_stylized_nature/glTF/Clover_1.gltf",
]
## Props: scenes of our own (each with its Meshy model and a greybox stand-in),
## stood on the ground by the island with [GroundSnap].
const CRATE: String = "res://scenes/prototype/props/crate.tscn"
const BARREL: String = "res://scenes/prototype/props/barrel.tscn"
const ROPE_COIL: String = "res://scenes/props/home/rope_coil.tscn"
const OIL_CAN: String = "res://scenes/props/home/oil_can.tscn"
const DRIFTWOOD: String = "res://scenes/prototype/islands/props/driftwood.tscn"
## Against the cottages' front walls (barrels come up twice: the commonest).
const DOOR_PROPS: PackedStringArray = [BARREL, CRATE, BARREL, ROPE_COIL]
## By the jetty.
const JETTY_PROPS: PackedStringArray = [CRATE, ROPE_COIL, BARREL, OIL_CAN, CRATE]
## The props that stand upright on a slope (the rest lie along it).
const UPRIGHT_PROPS: PackedStringArray = [CRATE, BARREL]
## Every prop scene the plan can ask for.
const PROP_SCENES: PackedStringArray = [CRATE, BARREL, ROPE_COIL, OIL_CAN, DRIFTWOOD]
