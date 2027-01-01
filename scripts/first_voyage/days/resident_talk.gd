class_name ResidentTalk
extends Node
## A proper conversation with somebody who lives by the clock. First Voyage has none of the campaign's
## talk running, so this wakes the one [Conversation] and gives it a box to speak through. Say who can
## be talked to, and about what, with [method offer].

const BOX: PackedScene = preload("res://ui/dialogue_box.tscn")
## Near enough to talk, in metres.
const REACH: float = 2.4
## How high the camera looks when they talk, in metres above the floor.
const EYES: float = 1.35
## From your eyes to theirs there has to be nothing solid: nobody is talked to through a wall. High
## enough to go over a counter.
const YOUR_EYES: float = 1.2
## Nobody further round than this from the way you face is offered, in degrees: a talk with somebody
## behind you reads as a talk with nobody.
const ROUND: float = 100.0


## One person there is something to say to.
class Offer:
	var who: StringName
	var body: Crewmate
	## Their file in [code]data/dialogue[/code].
	var tree: StringName
	## Returns the section to begin at, if it isn't always the start.
	var section: Callable
	## Returns whether now is a time for it, over and above their being about and near.
	var allowed: Callable


var _talk: Conversation
var _player: Player3D
var _days: VoyageDays
var _offers: Array[Offer] = []


func open(world: ReefWaters, days: VoyageDays) -> void:
	_days = days
	_player = world.walk.player
	_talk = Conversation.find(world)
	_talk.process_mode = Node.PROCESS_MODE_PAUSABLE
	var over: CanvasLayer = CanvasLayer.new()
	over.layer = 80
	add_child(over)
	var words: DialogueBox = BOX.instantiate() as DialogueBox
	over.add_child(words)
	_talk.box = words
	var sounds: DialogueSounds = DialogueSounds.new()
	add_child(sounds)
	sounds.setup(_talk)


## [param body] can be talked to, by the name [param who] has in the timetable.
func offer(who: StringName, body: Crewmate, tree: StringName, allowed: Callable = Callable(),
		section: Callable = Callable()) -> void:
	var one: Offer = Offer.new()
	one.who = who
	one.body = body
	one.tree = tree
	one.allowed = allowed
	one.section = section
	_offers.append(one)


func is_talking() -> bool:
	return _talk.is_active()


func prompt() -> String:
	var one: Offer = _nearest()
	return "" if one == null else "Talk to %s" % one.body.person.display_name


func use() -> void:
	var one: Offer = _nearest()
	if one == null:
		return
	var section: StringName = DialogueTree.START
	if one.section.is_valid():
		section = one.section.call()
	if _talk.begin(one.tree, _player, one.body, section):
		_player.camera_rig.show_point(one.body.global_position + Vector3.UP * EYES)


# Whoever is nearest of those who'd talk now.
func _nearest() -> Offer:
	if is_talking():
		return null
	var best: Offer = null
	var least: float = REACH
	for one: Offer in _offers:
		var gap: float = _player.global_position.distance_to(one.body.global_position)
		if gap < least and _would_talk(one) \
				and _is_before_you(one.body) and _can_see(one.body):
			best = one
			least = gap
	return best


func _is_before_you(body: Crewmate) -> bool:
	var way: Vector3 = (body.global_position - _player.global_position).slide(Vector3.UP)
	return way.is_zero_approx() or _player.facing.angle_to(way) < deg_to_rad(ROUND)


func _can_see(body: Crewmate) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			_player.global_position + Vector3.UP * YOUR_EYES,
			body.global_position + Vector3.UP * EYES)
	var passed: Array[RID] = [_player.get_rid()]
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var somebody: CollisionObject3D = node as CollisionObject3D
		if somebody != null:
			passed.append(somebody.get_rid())
	query.exclude = passed
	return body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _would_talk(one: Offer) -> bool:
	if not _days.village.is_about(one.who) or not one.body.is_present() or one.body.asleep:
		return false
	if not one.allowed.is_valid():
		return true
	var yes: bool = one.allowed.call()
	return yes
