extends Node3D
## The two actors share one 28-second Blender timeline. The cuts at 4 and
## 22 seconds change their footing between the fixed pier and the rocking boat.
const Work := preload("res://scripts/first_voyage/pier_work.gd")
const RETURN_MARK := Vector3(-68.13, 1.3, 69.85)
const BOY := preload("res://data/characters/cast/twin_boy.tres")
const GIRL := preload("res://data/characters/cast/twin_girl.tres")
var hero: CharacterModel
var twin: CharacterModel
var boat: Node3D
var _springs: Array[HairSprings] = []


func setup(girl: bool) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hero = _actor(GIRL if girl else BOY, "res://assets/placeholder/anims/inspection/hero_girl.glb"
			if girl else "res://assets/placeholder/anims/inspection/hero_boy.glb")
	twin = _actor(BOY if girl else GIRL, "res://assets/placeholder/anims/inspection/clem_boy.glb"
			if girl else "res://assets/placeholder/anims/inspection/clem_girl.glb")
	for actor: CharacterModel in [hero, twin]:
		if actor.skeleton:
			var hair := actor.skeleton.get_node_or_null(^"HairSprings") as HairSprings
			if hair:
				_springs.append(hair)
	frame(0.0)
	twin.watch = hero
	hero.watch = twin
	twin.turn_head(1.0)
	hero.turn_head(1.0, .55)


func _actor(parts: CharacterParts, path: String) -> CharacterModel:
	var actor := CharacterModel.new()
	actor.parts_override = parts
	add_child(actor)
	if ResourceLoader.exists(path):
		actor.learn(&"Inspection", path)
	return actor


func frame(t: float) -> void:
	if t < 4.0:
		# The springs need a few frames in their new reference frame on the
		# pier. Simulate immediately, but blend in only the settled movement.
		for hair: HairSprings in _springs:
			hair.influence = smoothstep(.33, .75, t)
		# Use the gameplay stride and its normal blend to idle. Brake over the
		# last step, then turn towards Clem in the gap between the piles.
		var brake := clampf(t - 1.6, 0.0, .4)
		var distance := 1.25 * (minf(t, 1.6) + brake - 1.25 * brake * brake)
		hero.walking_speed = 1.25 * (1.0 - brake / .4)
		hero.walks = hero.walking_speed > .2
		var facing := Vector3.LEFT.rotated(Vector3.UP, .62 * smoothstep(1.56, 2.27, t))
		hero.global_transform = Transform3D(Basis.looking_at(facing), Vector3(-65.6 - distance, 1.3, 69.68))
		# Clem just led the way here. Keep the normal idle through the first line.
		twin.global_transform = Transform3D(Basis.looking_at(Vector3(1, 0, -.52)), Vector3(-68.6, 1.3, 70.29))
		return
	if twin.watch != null:
		for actor: CharacterModel in [hero, twin]:
			actor.watch = null
			actor.turn_head(0.0)
	if t < 22.0:
		hero.global_transform = boat.global_transform * Transform3D(
				Basis.looking_at(Vector3.RIGHT), Vector3(-0.06, -0.19, 0.18))
		twin.global_transform = boat.global_transform * Transform3D(
				Basis.IDENTITY, Vector3(0.03, -0.19, 1.02))
	else:
		hero.global_transform = Transform3D(Basis.looking_at(Work.FEET - RETURN_MARK), RETURN_MARK)
		twin.global_transform = Transform3D(Basis.looking_at(Vector3.LEFT), Work.FEET)
	var at := t + (1.0 if t < 22.0 else 2.0)
	hero.hold(&"Inspection", at)
	twin.hold(&"Inspection", at)
	# Held clips suspend normal tracking. Follow Clem down to the rope
	# after sampling both poses, including while the last line stays up.
	if t >= 22.0 and hero.skeleton and twin.skeleton:
		var target := hero.skeleton.to_local(FacePerformer.look_point(twin))
		HeadLook.look(hero.skeleton, &"Head", target, .94, Vector3.BACK, 1.2, true)
