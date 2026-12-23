class_name ThrownFood
extends Node3D
## Food in the air (#873). It comes down on the sand, where it lies and smells,
## or on a fire, where it cooks.

const GRAVITY: float = 14.0
const MASK: int = 1 | IslandPiece.SOLID_LAYER

var item: ItemInstance = null
var velocity: Vector3 = Vector3.ZERO

var _age: float = 0.0


static func throw(parent: Node, from: Vector3, at_speed: Vector3, what: ItemInstance) -> ThrownFood:
	var food: ThrownFood = ThrownFood.new()
	food.item = what
	food.velocity = at_speed
	food.add_child(Smell.show_food(what))
	parent.add_child(food)
	food.global_position = from
	return food


## How long it's in the air between them.
static func seconds_to(from: Vector3, to: Vector3) -> float:
	return 0.45 + (to - from).slide(Vector3.UP).length() * 0.045


## The speed that carries something from [param from] to [param to].
static func speed_to(from: Vector3, to: Vector3) -> Vector3:
	var flat: Vector3 = (to - from).slide(Vector3.UP)
	var seconds: float = seconds_to(from, to)
	return flat / seconds + Vector3.UP * ((to.y - from.y) / seconds + GRAVITY * seconds * 0.5)


func _physics_process(delta: float) -> void:
	_age += delta
	velocity.y -= GRAVITY * delta
	var next: Vector3 = global_position + velocity * delta
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position, next, MASK)
	var player: CollisionObject3D = get_tree().get_first_node_in_group(Player3D.GROUP) \
			as CollisionObject3D
	if player != null:
		query.exclude = [player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	rotate_object_local(Vector3.RIGHT, 7.0 * delta)
	if hit.is_empty():
		global_position = next
		if global_position.y < -5.0 or _age > 8.0:
			_land(Vector3(global_position.x, 0.0, global_position.z))
		return
	var normal: Vector3 = hit["normal"]
	var at: Vector3 = hit["position"]
	if normal.y < 0.5 or hit["collider"] is CharacterBody3D:
		# Off a rock or a shell, and down beside it.
		var away: Vector3 = normal.slide(Vector3.UP).normalized()
		global_position = at + normal * 0.05
		velocity = away * 1.5 + Vector3.DOWN
		return
	_land(at)


func _land(at: Vector3) -> void:
	var fire: CookFire = CookFire.near(get_tree(), at)
	if fire == null or not fire.lay(item):
		Smell.lay(get_parent(), at, item)
	set_physics_process(false)
	queue_free()
