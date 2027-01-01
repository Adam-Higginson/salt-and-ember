class_name DoorwayView
extends Node3D
## Turns the view square to a doorway as the player goes up to it, so the camera comes through
## behind them and isn't caught on the wall beside it. It lies across this node's X, and is gone
## through along its Z. Once each time they set off through it, and never if they're turning the view themselves.

## They're only going through it if they're moving, and mostly this way.
const MOVING: float = 0.6
const ALONG: float = 0.6
const TALL: float = 1.8
## Long enough to have stopped, and not only caught a shoulder on the post.
const STOPPED: float = 0.35

## How far to either side of its middle, and how far before and beyond, they're coming to it.
@export var aside: float = 0.8
@export var near: float = 1.6
## Turns it however they step in, not only for somebody going along it: for a passage, which has no
## room for a camera looking across.
@export var however: bool = false

var _has_seen: bool = false
var _still_for: float = 0.0


func _process(delta: float) -> void:
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if player == null or not player.controls_enabled:
		return
	var here: Vector3 = to_local(player.global_position)
	if absf(here.x) > aside or absf(here.z) > near or absf(here.y) > TALL:
		_has_seen = false
		return
	var way: Vector3 = global_basis.z.slide(Vector3.UP).normalized()
	var going: Vector3 = player.travel.slide(Vector3.UP)
	# Somebody who has stopped may be about to go back.
	_still_for = _still_for + delta if going.length() < MOVING else 0.0
	if _still_for > STOPPED:
		_has_seen = false
	if _has_seen or going.length() < MOVING or (not however
			and absf(going.normalized().dot(way)) < ALONG):
		return
	_has_seen = true
	player.camera_rig.look_through(way)
