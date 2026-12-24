extends CueHandler
## Grandad's knife changing hands (#862). [code]@knife offer[/code] puts it in
## Nell's fingers, held by the blade; [code]@knife pass[/code] moves it to your
## fist the moment yours closes on it; [code]@knife away[/code] puts it away, for
## the hold-up. Their arms are Blender clips (tools/anim/knife_clips.py): this
## only carries the knife.

## Seconds into your take that your fingers have it.
const PASS_AT: float = 0.45

## Who is giving it.
@export var giver: StringName = &"nell"
## Where it sits in her hand. It puts the handle where your fist will close, so it
## doesn't jump as it changes hands: see the note in knife_clips.py.
@export var giver_grip: Transform3D = Transform3D.IDENTITY
## Where it sits in yours as you take it: the handle inside the fingers that
## Knife_Grasp closes (tools/anim/knife_grip.py). Each twin's hand is its own.
@export var taker_grip: Transform3D = Transform3D.IDENTITY
@export var taker_grip_girl: Transform3D = Transform3D.IDENTITY

var _knife: Node3D = null
## Her arms' coat fit, set aside while she hands it over.
var _sleeves: Dictionary[ArmReach, float] = {}


func cues() -> Array[StringName]:
	return [&"knife"]


## The knife while it is out, or null.
func knife() -> Node3D:
	return _knife if is_instance_valid(_knife) else null


func _perform(_cue: StringName, args: PackedStringArray) -> void:
	var what: String = args[0] if not args.is_empty() else ""
	if what == "away" or is_skipping():
		_put_away()
	elif what == "offer":
		_offer()
	elif what == "pass":
		_pass()
	else:
		warn("@knife takes offer, pass or away, not '%s'" % what)


func _on_ended(_tree_id: StringName) -> void:
	_put_away()


func _on_skip_started() -> void:
	_put_away()


func _offer() -> void:
	_put_away()
	var player: Player3D = _player()
	var model: CharacterModel = _giver_model()
	if player == null or model == null or model.right_hand == null:
		return
	# Wherever their knife is carried (it moves into the hand when they have one).
	var duellist: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	var own: Node3D = duellist.knife if duellist != null else null
	if own == null:
		return
	# Holding her sleeves clear of her cardigan swings her whole arm out, a hand's
	# width wide of yours. Reaching forward, they are clear of it anyway.
	for child: Node in model.skeleton.get_children():
		var arm: ArmReach = child as ArmReach
		if arm != null and arm.sleeve_clearance > 0.0:
			_sleeves[arm] = arm.sleeve_clearance
			arm.sleeve_clearance = 0.0
	_knife = own.duplicate() as Node3D
	model.right_hand.add_child(_knife)
	_knife.transform = giver_grip
	_knife.show()


func _pass() -> void:
	if knife() == null:
		return
	await get_tree().create_timer(PASS_AT, false).timeout
	var player: Player3D = _player()
	if knife() == null or player == null:
		return
	var model: CharacterModel = player.get_node_or_null(^"Model/Character") as CharacterModel
	if model == null or model.right_hand == null:
		return
	_knife.reparent(model.right_hand, false)
	_knife.transform = taker_grip_girl if Game.look == PlayerLook.Body.GIRL else taker_grip


func _put_away() -> void:
	if is_instance_valid(_knife):
		_knife.queue_free()
	_knife = null
	for arm: ArmReach in _sleeves:
		if is_instance_valid(arm):
			arm.sleeve_clearance = _sleeves[arm]
	_sleeves.clear()


func _player() -> Player3D:
	return get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D


func _giver_model() -> CharacterModel:
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate != null and crewmate.person != null and crewmate.person.id == giver:
			return crewmate.get_node_or_null(^"Model/Character") as CharacterModel
	return null
