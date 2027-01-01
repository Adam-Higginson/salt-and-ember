class_name ReefSchoolPlan
extends Resource
## One shoal of the reef's fish (#1143): what they are, where they live and how they behave.
## [ReefLife] builds a [ReefSchool] from each.

@export var name: String = "Shoal"
@export_file("*.glb") var species: String = "res://assets/placeholder/reef/fish_silver.glb"
@export_range(1, 600) var count: int = 30
## The middle of where they live, in the world.
@export var home: Vector3 = Vector3(0.0, -3.0, -10.0)
## How far the shoal's middle wanders from there, in metres.
@export var roam: float = 4.0
## The lowest and highest they go, in the world. The bed and the surface come first.
@export var band: Vector2 = Vector2(-8.0, -0.3)
## How big the shoal is across when at ease, in metres.
@export var spread: float = 1.5
@export var cruise: float = 0.6
@export var dart: float = 3.6
## 0 starts at anything, 1 hardly cares.
@export_range(0.0, 1.0) var boldness: float = 0.5
@export var seed_value: int = 1
## A loop they travel round, instead of wandering about home.
@export var route: PackedVector3Array = PackedVector3Array()
## Whether they lead a calm follower to [member leads_to].
@export var leads: bool = false
@export var leads_to: Vector3 = Vector3.ZERO
## Round things they keep out of: x, y, z and a radius.
@export var obstacles: Array[Vector4] = []
## Where they tuck in when something big goes by.
@export var shelters: PackedVector3Array = PackedVector3Array()
## A swimmer slower than this is a calm one to them, in metres a second.
@export var calm: float = 2.6
## Whether they go on trusting somebody who has stopped to look at them, keep ahead of a quick
## one, and stay for as long as they have company where they led to.
@export var patient: bool = false
## Whether swimming gently among them makes friends: they come along.
@export var befriends: bool = false
## How big the fish are drawn, against the model.
@export var size: float = 1.0
## Their own light, for the dark.
@export var glow: float = 0.0
## The tail: how far it swings as a part of the length, waves along the body, beats a second
## at rest and more for speed.
@export var wag: float = 0.09
@export var waves: float = 0.8
@export var beat: Vector2 = Vector2(1.2, 2.2)


## Keeps the ones among [param rocks] (middle and radius) the shoal could ever swim near.
func know_rocks(rocks: Array[Vector4]) -> void:
	var goes: PackedVector3Array = route.duplicate()
	goes.append(home)
	if leads:
		goes.append(leads_to)
		for step: int in range(1, 8):
			goes.append(home.lerp(leads_to, step / 8.0))
	obstacles.clear()
	for ball: Vector4 in rocks:
		var middle: Vector3 = Vector3(ball.x, ball.y, ball.z)
		for spot: Vector3 in goes:
			if spot.distance_to(middle) < ball.w + roam + spread + 4.0:
				obstacles.append(ball)
				break
