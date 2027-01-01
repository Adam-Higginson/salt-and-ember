extends Node3D
## Stable names so moving a find never pays twice. No route or repair depends on these.
signal pocketed

const DROP := preload("res://scenes/props/tideglass.tscn")
const Strand = preload("res://scripts/first_voyage/strand.gd")
const Passage = preload("res://scripts/first_voyage/sunken_passage.gd")
var _sound := preload("res://scripts/tideglass/tideglass_sound.gd").new()


func build(hero: Player3D, ground: Terrain3D, nest: Node3D, log_top: Vector3) -> void:
	add_child(_sound)
	_place(hero, &"lookout", nest.to_global(Vector3(1.02, 0, 1.34)))
	_place(hero, &"oak", log_top)
	_place(hero, &"flowers", Vector3(-76, GroundSnap.height_at(ground, -76, 47), 47))
	_place(hero, &"shore", Vector3(-67, GroundSnap.height_at(ground, -67, 67), 67))
	# A detour round the far end of the wreck, away from the plank.
	var cove := BayFrame.point(-4.25, -4.1, 0)
	cove.y = GroundSnap.height_at(ground, cove.x, cove.z)
	_place(hero, &"wreck", cove)
	var tunnel := BayFrame.point(19, Passage.channel(19) + 0.8, 0)
	tunnel.y = GroundSnap.height_at(ground, tunnel.x, tunnel.z) + 0.58
	_place(hero, &"passage", tunnel)
	_place(hero, &"ribs", Strand.WRECK_FIND)
	_place(hero, &"arch", Strand.POOL_FIND)
	_place(hero, &"bluff", Strand.BLUFF_FIND)


func _place(hero: Player3D, key: StringName, foot: Vector3) -> void:
	var drop := DROP.instantiate() as Tideglass
	drop.found_flag = StringName("home_tideglass_" + String(key))
	drop.player = hero
	drop.position = to_local(foot)
	drop.collected.connect(_found)
	add_child(drop)


func _found() -> void:
	_sound.strike()
	pocketed.emit()
