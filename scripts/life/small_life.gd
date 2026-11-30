class_name SmallLife
extends Node3D
## The small, sparse life on the home island (#258), as one scene
## (scenes/prototype/intro/small_life.tscn) that [code]home_waters.tscn[/code]
## instances once: gulls ([HomeGulls]), moths round the lit lamps ([Moths]),
## warm motes in the grass at dusk ([DuskMotes]), washing on a line by a
## cottage ([WashingLine]) and cloud shadows ([CloudShadows]).
##
## It owns nothing of the island: it's given the fixed things to sit on and
## circle (the jetty, the buoy, the cottages, the lamps) and the boat to keep
## away from, finds its own spots on them, and hands each part what it needs.
## It stands at the world's origin whatever it's parented to.

## The rowboat: gulls fly off when it comes close.
@export var boat: Node3D = null
@export var jetty: Node3D = null
@export var buoy: Node3D = null
@export var cottages: Array[Node3D] = []
@export var lamps: Array[Node3D] = []
## The cottage whose side the washing line goes up beside, and where, in that
## cottage's own space: the line's two feet. On the jetty cottage's flat shelf,
## on the sea side, seen from the jetty, clear of the path and the door.
@export var washing_cottage: Node3D = null
@export var washing_feet: Array[Vector3] = [Vector3(-5.6, 0.0, 2.2), Vector3(-5.6, 0.0, -2.8)]
## The same seed gives the same life everywhere.
@export var seed_value: int = 258

@onready var _gulls: HomeGulls = $Gulls
@onready var _moths: Moths = $Moths
@onready var _motes: DuskMotes = $Motes
@onready var _washing: WashingLine = $Washing
@onready var _clouds: CloudShadows = $CloudShadows


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_wire_gulls()
	_wire_moths()
	_wire_motes()
	_wire_washing()
	_clouds.seed_value = seed_value
	_clouds.build()


func _wire_gulls() -> void:
	_gulls.seed_value = seed_value
	_gulls.boat = boat
	var perches: Array[GullPerch] = []
	if jetty != null:
		perches.append_array(HomeGulls.jetty_perches(jetty))
	if buoy != null:
		perches.append_array(HomeGulls.buoy_perches(buoy))
	for cottage: Node3D in cottages:
		perches.append_array(HomeGulls.roof_perches(cottage))
	for lamp: Node3D in lamps:
		perches.append_array(HomeGulls.lamp_perches(lamp))
	_gulls.candidates = perches
	_gulls.populate(boat.global_position if boat != null else Vector3(1.0e6, 0.0, 1.0e6))


func _wire_moths() -> void:
	_moths.seed_value = seed_value
	var lanterns: Array[Node3D] = []
	for lamp: Node3D in lamps:
		var lantern: Node3D = lamp.find_child("Lantern", true, false) as Node3D
		if lantern != null:
			lanterns.append(lantern)
	_moths.set_lanterns(lanterns)


func _wire_motes() -> void:
	_motes.seed_value = seed_value
	var buildings: PackedVector2Array = PackedVector2Array()
	for cottage: Node3D in cottages:
		buildings.append(Vector2(cottage.global_position.x, cottage.global_position.z))
	_motes.avoid = buildings
	_motes.scatter(HomeIslandShape.shared())


func _wire_washing() -> void:
	_washing.seed_value = seed_value
	if washing_cottage != null and washing_feet.size() >= 2:
		_washing.foot_a = washing_cottage.global_transform * washing_feet[0]
		_washing.foot_b = washing_cottage.global_transform * washing_feet[1]
	_washing.build()
