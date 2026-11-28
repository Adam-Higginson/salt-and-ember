class_name WindSmoke
extends GPUParticles3D
## Smoke that leans the way the wind blows (#257): each frame it pushes the
## puffs along the shared wind ([member WindModel.shared]) on top of the rise
## the smoke already has. The push is sized so the smoke leans, at the usual
## breeze, as the chimney smoke did before there was a shared wind.

## How hard the usual breeze pushes the smoke sideways, in metres per second
## squared.
@export var lean: float = 0.27
## How hard the smoke is carried up (it's warm), in metres per second squared.
@export var rise: float = 0.12


func _process(_delta: float) -> void:
	var material: ParticleProcessMaterial = process_material as ParticleProcessMaterial
	if material != null:
		material.gravity = gravity_for(WindModel.shared)


## The push on the smoke in the wind [param wind]: the rise, and the wind's
## push along the ground.
func gravity_for(wind: WindModel) -> Vector3:
	var along: Vector2 = wind.velocity() * lean
	return Vector3(along.x, rise, along.y)
