extends Node3D
## The two actors share one 28-second Blender timeline. The cuts at 4 and
## 22 seconds change their footing between the fixed pier and the rocking boat.
const BOY := preload("res://data/characters/cast/twin_boy.tres")
const GIRL := preload("res://data/characters/cast/twin_girl.tres")
var hero: CharacterModel
var twin: CharacterModel
var boat: Node3D


func setup(girl: bool) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hero = _actor(GIRL if girl else BOY, "res://assets/placeholder/anims/inspection/hero_girl.glb"
			if girl else "res://assets/placeholder/anims/inspection/hero_boy.glb")
	twin = _actor(BOY if girl else GIRL, "res://assets/placeholder/anims/inspection/clem_boy.glb"
			if girl else "res://assets/placeholder/anims/inspection/clem_girl.glb")
	frame(0.0)


func _actor(parts: CharacterParts, path: String) -> CharacterModel:
	var actor := CharacterModel.new()
	actor.parts_override = parts
	add_child(actor)
	if ResourceLoader.exists(path):
		actor.learn(&"Inspection", path)
	return actor


func frame(t: float) -> void:
	if t < 4.0:
		hero.global_transform = Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(-65.6, 1.3, 70))
		twin.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-68.6, 1.3, 70.68))
	elif t < 22.0:
		hero.global_transform = boat.global_transform * Transform3D(
				Basis.looking_at(Vector3.RIGHT), Vector3(-0.06, -0.19, 0.18))
		twin.global_transform = boat.global_transform * Transform3D(
				Basis.IDENTITY, Vector3(0.03, -0.19, 1.02))
	else:
		hero.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-68.13, 1.3, 69.85))
		twin.global_transform = Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(-67.54, 1.3, 70.49))
	var at := t + (0.0 if t < 4.0 else 1.0 if t < 22.0 else 2.0)
	hero.hold(&"Inspection", at)
	twin.hold(&"Inspection", at)
