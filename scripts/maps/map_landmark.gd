class_name MapLandmark
extends Marker3D
## Add under a building or entrance. The marker is the point to discover,
## so it can sit at the front door instead of the centre of a large model.

enum Picture { COTTAGE, JETTY, CHAIN, SHOP, MILL, BRIDGE, GARDEN, ENTRANCE }
enum Discovery { REGION, APPROACH, HIDDEN }

const GROUP: StringName = &"map_landmarks"

## Empty uses the building's name, split into words.
@export var display_name: String = ""
## Optional captions for named instances of the same scene, such as
## households. Display Name always wins, including on a duplicate.
@export var instance_captions: Dictionary[String, String] = {}
@export var picture: Picture = Picture.COTTAGE
@export var illustration: Texture2D
@export_range(8, 64, 1) var size_on_page: float = 29.0
@export var follow_rotation: bool = true
## Region reveals ordinary buildings on entry. Approach needs a close,
## unobstructed visit to this marker, even after the clouds have lifted.
@export var discovery: Discovery = Discovery.REGION
## Set to a story flag for a place somebody marks on your map: it's there from
## the moment the flag is set, before you've been, and never without it.
@export_custom(PROPERTY_HINT_NONE, "story:flag")
var marked_when: StringName = &""
## The footpaths to follow there, in order, by the names they have under the
## island's Paths. They're pencilled on the map until you've been: whoever
## marked it drew you the way.
@export var way_there: Array[StringName] = []
@export_range(0.5, 20.0, 0.5) var discovery_radius: float = 3.0
@export_range(0.0, 10.0, 0.1) var sight_height: float = 1.6


func _enter_tree() -> void:
	add_to_group(GROUP)


func available() -> bool:
	return discovery != Discovery.HIDDEN and is_visible_in_tree() \
			and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion()


func caption() -> String:
	if not display_name.is_empty():
		return display_name
	var building: String = String(get_parent().name)
	return instance_captions.get(building, building.capitalize())


## Changing a location must not reveal a previously unknown site. Keep
## names out of this key so a rename doesn't wipe the visit.
func key() -> String:
	var cell: Vector3i = Vector3i(global_position.round())
	return "%d:%d:%d:%d" % [picture, cell.x, cell.y, cell.z]


func visible_from(player: Player3D) -> bool:
	var eye: Vector3 = player.global_position + Vector3.UP * 1.5
	var target: Vector3 = global_position + Vector3.UP * sight_height
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, target)
	ray.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return true
	# A ray to the middle of the house can hit its own front wall.
	var body: Object = hit.get("collider")
	return body is Node and (body == get_parent() or get_parent().is_ancestor_of(body as Node))
