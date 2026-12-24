class_name ShotCues
extends CueHandler
## Camera work for conversations and cutscenes that ask for it. A script
## line [code]@shot stove_nook[/code] glides the camera to the shot of that
## name (from another shot it cuts, as a film would);
## [code]@shot stove_nook cut[/code] always cuts straight to it;
## [code]@shot free[/code], or the conversation ending, gives the camera
## back with a glide, and [code]@shot free cut[/code] with a cut.
## [code]@shot behind[/code] cuts back too, and puts the camera at the player's
## back, looking where they look: after a [code]@place[/code], or it would
## still face the way it did in the last room. A
## conversation with no [code]@shot[/code] never moves the camera.
##
## A shot is a [Marker3D] or a [Camera3D] placed where the camera should be,
## in the group [constant GROUP], named for the cue: the node
## [code]StoveNook[/code] answers [code]@shot stove_nook[/code]. A Camera3D
## also brings its field of view, and can be framed with the editor's Preview.

## The cue this listens for.
const CUE: StringName = &"shot"
## The word that gives the camera back.
const FREE: String = "free"
## The word that gives it back from behind the player.
const BEHIND: String = "behind"
## The word after a shot's name that cuts to it instead of gliding.
const CUT: String = "cut"
## The group shots are in.
const GROUP: StringName = &"shots"

## The player whose camera it moves.
@export var player: Player3D


func cues() -> Array[StringName]:
	return [CUE]


## The shot called [param shot_name] in [param tree], a [Marker3D] or a
## [Camera3D], or null.
static func shot_in(tree: SceneTree, shot_name: String) -> Node3D:
	for node: Node in tree.get_nodes_in_group(GROUP):
		if (node is Marker3D or node is Camera3D) \
				and String(node.name).to_snake_case() == shot_name:
			return node as Node3D
	return null


## The shot called [param shot_name] that [code]@shot[/code] would hold.
func find_shot(shot_name: String) -> Node3D:
	return shot_in(get_tree(), shot_name) if is_inside_tree() else null


func _perform(_cue: StringName, args: PackedStringArray) -> void:
	if not is_instance_valid(player):
		return
	var cut: bool = args.size() > 1 and args[1] == CUT
	if args.is_empty() or args[0] == FREE:
		player.camera_rig.release_shot(cut)
		return
	if args[0] == BEHIND:
		player.camera_rig.release_shot(true)
		player.camera_rig.look_along(player.facing)
		return
	var shot: Node3D = find_shot(args[0])
	if shot == null:
		warn("no shot called '%s' (a Marker3D or Camera3D in group '%s')" % [args[0], GROUP])
		return
	player.camera_rig.hold_shot(shot, cut)


func _on_ended(_tree_id: StringName) -> void:
	if is_instance_valid(player):
		player.camera_rig.release_shot()
