class_name ActorCues
extends CueHandler
## Puts people where a cutscene needs them. Placing, hiding and sending home
## happen at once: do them while the camera is looking elsewhere. The crew
## can walk somewhere while you watch ([code]@walk[/code], [code]@send[/code],
## #157), and the lantern can float ([code]@go[/code]).
##
## [codeblock]
## @place heron doorway     stand them on the mark called Doorway
## @face heron player       turn them towards someone, or towards a mark
## @face player door 0.7    the player only: turn over that many seconds
## @hide heron              take them out of the scene
## @show heron              bring them back
## @home heron              send them back to their usual spot
## @go lantern room_middle  the lantern floats over to a mark, and stays
## @walk heron water_butt   they walk there along the walkways; the script
##                          waits until they arrive (and they don't stop
##                          for you on the way: you're held still meanwhile)
## @send heron water_butt   they set off walking there; the script goes on
## @walk heron home         walk back to their usual spot (@send too)
## @lead twin nells_way     they lead you along a route; the script goes on,
##                          and they wait for you whenever you fall behind
## @anim twin Sitting_Idle loop   play an animation by name; never waits
## @mood twin smile 0.5 0.3 the face's mood, how strongly (0 to 1) and over
##                          how many seconds; they go with @anim
## @gaze twin player 0.2    the eyes look at someone, a mark or "ahead"
## @blink twin              a blink
## @anim lantern Give       the lantern has moves of his own: LanternSpirit.MOVES
## [/codeblock]
##
## The face cues (#415) work on whatever face the character has, painted or
## blend-shape ([FacePerformer]); a face that lacks a mood does the nearest
## thing or nothing, and the script goes on. [code]@mood who auto[/code]
## hands the face back to what the character is doing. The player's face
## is handed back when the cutscene ends. They never take a crewmate out of
## their routine, as [code]@anim[/code] does.
##
## [code]@anim who clip[/code] plays the clip once, then they go back to
## idle; [code]hold[/code] after it plays once and freezes on the last frame;
## [code]loop[/code] goes round until the next [code]@anim[/code] (or the
## cutscene's end, for the player). The script carries on at once: pace it
## with [code]@wait[/code]. A clip the model hasn't got (CI has no art) is a
## warning, and the script goes on.
##
## A crewmate or islander named by any cue here is "directed" (see
## [member Crewmate.directed]): their routine waits, and they stay exactly
## where the cutscene left them, in the pose it left them in, after it ends.
## Write nothing to keep it so; [code]@anim twin Sitting_Exit[/code] stands
## them up; [code]@home twin[/code] hands them back to their routine.
##
## Someone is named by their [member Person.id] ([code]heron[/code]),
## [code]player[/code], or [code]lantern[/code] (the lantern spirit: placed on
## a mark he stays there, over following you, until [code]@home lantern[/code]).
## Hiding the player hides only their body, not him. A thing can be moved,
## hidden and shown too: a prop
## is any [Node3D] in the group [constant PROPS], named for the cue
## ([code]ReachingBoathook[/code] answers [code]reaching_boathook[/code]).
## A mark is a [Marker3D] in the group
## [constant GROUP], named for the cue: [code]Doorway[/code] answers
## [code]doorway[/code]. They stand on the mark facing the way its blue
## arrow (its -Z) points.
##
## A route, for [code]@lead[/code], is a [Path3D] in the group
## [constant ROUTES], named for the cue the same way: draw it in the editor
## from where they start to where they're taking you. They stay where it
## ends, facing the way its last stretch points, until a cue sends them on. A lead isn't a walk the
## script is waiting for, so skipping a cutscene doesn't put them at its end:
## you still follow them there.

## The group marks are in.
const GROUP: StringName = &"marks"
## The group routes are in: the ways someone leads you ([code]@lead[/code]).
const ROUTES: StringName = &"routes"
## The word after a route that has them lead you at a run.
const RUN: String = "run"
## The group props are in: things a cutscene can show, hide and place.
const PROPS: StringName = &"props"
## The group this handler is in, for [method settle_poses].
const HANDLERS: StringName = &"actor_cues"
## The name for the player in a script.
const PLAYER: String = "player"
## The name for the lantern spirit in a script.
const LANTERN: String = "lantern"
## The place name for someone's usual spot, in [code]@walk[/code] and
## [code]@send[/code].
const HOME: String = "home"
## How far [code]@watch[/code] turns a head when the script doesn't say: most of
## the way, so a bowed clip is answered without the neck looking locked.
const LOOK_FAR: float = 0.8
## How long a head takes to settle when the script doesn't say. A head that
## reaches its new angle in one frame reads as a machine, so the default is a
## moment rather than nothing.
const LOOK_SETTLE: float = 0.45

## The player, for [code]@place player ...[/code] and [code]@face ... player[/code].
@export var player: Player3D

## Walks a cue started that are still under way: each walker, and the mark
## it's walking to. Skipping finishes them at once.
# Who has been posed or moved since the last skip began, not by it.
var _moved_since: Dictionary[StringName, bool] = {}
var _walks: Dictionary[PersonWalker, Node3D] = {}
# The personal space each walker had before a walk the script waits on, to be
# given back when it ends (see [method _ignore_the_player]).
var _spaces: Dictionary[PersonWalker, float] = {}
# Who this cutscene has directed, to be left at ease when it's over.
var _in_hand: Array[Crewmate] = []


func _ready() -> void:
	super()
	add_to_group(HANDLERS)


func cues() -> Array[StringName]:
	return [&"place", &"face", &"hide", &"show", &"home", &"go", &"walk", &"send", &"lead",
			&"anim", &"mood", &"gaze", &"blink", &"watch"]


## Puts everyone still posed by [code]@anim[/code] where their clip would be,
## [param poses] being the seconds since for each (see [FilmTimeline]).
func settle_poses(poses: Dictionary[StringName, float]) -> void:
	for who: StringName in poses:
		# The section landed in has given them something else to do already.
		if _moved_since.has(who):
			continue
		var actor: Node3D = find_actor(String(who))
		if actor != null:
			for model: CharacterModel in _models_of(actor):
				model.settle_direct(poses[who])


## Whoever (or whatever) is called [param who] in a script, or null: the
## player, the crewmate with that [member Person.id], or the prop of that name.
func find_actor(who: String) -> Node3D:
	if who == PLAYER:
		return player if is_instance_valid(player) else null
	if who == LANTERN:
		return player.get_node_or_null("LanternSpirit") as LanternSpirit \
				if is_instance_valid(player) else null
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate != null and crewmate.person != null and String(crewmate.person.id) == who:
			return crewmate
	for node: Node in get_tree().get_nodes_in_group(PROPS):
		if String(node.name).to_snake_case() == who:
			return node as Node3D
	return null


## The mark called [param mark_name], or null.
func find_mark(mark_name: String) -> Marker3D:
	return find_marker(GROUP, mark_name)


## The route called [param route_name] (a [Path3D] in the group
## [constant ROUTES]), or null.
func find_route(route_name: String) -> Path3D:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(ROUTES):
		if node is Path3D and String(node.name).to_snake_case() == route_name:
			return node as Path3D
	return null


## The points along [param route], in the world, from its start to its end.
## Its curves are followed, as the editor draws them.
static func route_points(route: Path3D) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	if route.curve == null:
		return points
	for point: Vector3 in route.curve.tessellate():
		points.append(route.global_transform * point)
	return points


func _perform(cue: StringName, args: PackedStringArray) -> void:
	var actor: Node3D = find_actor(args[0])
	if actor == null:
		warn("nobody and nothing is called '%s' (a crewmate's Person id, 'player', or a "
				% args[0] + "prop in group '%s')" % PROPS)
		return
	if [&"mood", &"gaze", &"blink"].has(cue):
		_face_cue(actor, cue, args)
		return
	# Someone a cue directs keeps their routine waiting; @home hands it back.
	var directed: Crewmate = actor as Crewmate
	if directed != null and cue != &"go":
		var heading_home: bool = (cue == &"walk" or cue == &"send") and args[1] == HOME
		directed.directed = cue != &"home" and not heading_home
		if not _in_hand.has(directed):
			_in_hand.append(directed)
		# Taken in hand mid-walk, they stop where they are (@walk, @send and
		# @home start or end walks of their own).
		if directed.directed and not [&"walk", &"send", &"lead"].has(cue):
			var walker: PersonWalker = directed.get_node_or_null("Walker") as PersonWalker
			if walker != null:
				walker.stop()
	match cue:
		&"watch":
			_watch(actor, args)
		&"place":
			_place(actor, args[1])
		&"face":
			_face(actor, args[1], args[2].to_float() if args.size() > 2 else 0.0)
		&"hide":
			_set_present(actor, false)
		&"show":
			_set_present(actor, true)
		&"home":
			_send_home(actor)
		&"go":
			_go(actor, args[1])
		&"walk", &"send":
			_walk(actor, args[1], cue == &"walk")
		&"lead":
			_lead(actor, args[1], args.size() > 2 and args[2] == RUN)
		&"anim":
			_anim(actor, args[1], args[2] if args.size() > 2 else "")
	if cue in [&"place", &"home", &"go", &"walk", &"send", &"lead", &"anim"]:
		if is_skipping():
			_moved_since.erase(StringName(args[0]))
		else:
			_moved_since[StringName(args[0])] = true


func _place(actor: Node3D, mark_name: String) -> void:
	var mark: Marker3D = find_mark(mark_name)
	if mark == null:
		warn("no mark called '%s' (a Marker3D in group '%s')" % [mark_name, GROUP])
		return
	var ahead: Vector3 = mark.global_position - mark.global_basis.z
	if actor is LanternSpirit:
		(actor as LanternSpirit).hold_at(mark, true)
	elif actor is Player3D:
		var body: Player3D = actor as Player3D
		body.global_position = mark.global_position
		body.velocity = Vector3.ZERO
		body.face_towards(ahead)
	else:
		# Put somewhere, they stop wherever they were walking to.
		var walker: PersonWalker = actor.get_node_or_null("Walker") as PersonWalker
		if walker != null:
			walker.stop()
		actor.global_transform = mark.global_transform
		if actor is Crewmate:
			(actor as Crewmate).rest()
	# A jump, not a move: draw them there at once rather than gliding over.
	actor.reset_physics_interpolation()


func _face(actor: Node3D, target: String, seconds: float) -> void:
	var point: Vector3
	var mark: Marker3D = find_mark(target)
	var other: Node3D = find_actor(target)
	if mark != null:
		point = mark.global_position
	elif other != null:
		point = other.global_position
	else:
		warn("nothing to face called '%s' (a mark, a crewmate or 'player')" % target)
		return
	if actor is Player3D and seconds > 0.0:
		(actor as Player3D).turn_towards(point, seconds)
	elif actor is Player3D:
		(actor as Player3D).face_towards(point)
	elif actor is Crewmate:
		(actor as Crewmate).face_towards(point)
	elif actor is LanternSpirit:
		(actor as LanternSpirit).face_actor(mark if mark != null else other)


# Whatever a cutscene did to the player and the lantern doesn't outlast it:
# your body shows, and he goes back to his usual place.
# Everyone else stays where it left them, but it has finished with them.
func _on_ended(_tree_id: StringName) -> void:
	for person: Crewmate in _in_hand:
		if is_instance_valid(person) and person.directed:
			person.at_ease = true
	_in_hand.clear()
	if not is_instance_valid(player):
		return
	_set_present(player, true)
	var face: FacePerformer = FacePerformer.of(player)
	if face != null:
		face.release()
	# You always stand again, whatever pose a cutscene gave you.
	_release_pose(player)
	var spirit: LanternSpirit = find_actor(LANTERN) as LanternSpirit
	if spirit != null:
		spirit.face_actor(null)
		if spirit.held != null:
			spirit.let_go()


# Skipping: whoever is still walking somewhere is there at once.
func _on_skip_started() -> void:
	_moved_since.clear()
	for walker: PersonWalker in _walks.keys():
		var mark: Node3D = _walks[walker]
		var actor: Node3D = walker.get_parent() as Node3D
		walker.stop()
		if is_instance_valid(mark) and actor != null:
			actor.global_transform = mark.global_transform
			actor.reset_physics_interpolation()
	_walks.clear()


# Floats the lantern over to the mark called [param mark_name], to stay.
func _go(actor: Node3D, mark_name: String) -> void:
	var spirit: LanternSpirit = actor as LanternSpirit
	if spirit == null:
		warn("only the lantern can float somewhere ('@go lantern <mark>'); "
				+ "'@place' moves anyone else at once")
		return
	var mark: Marker3D = find_mark(mark_name)
	if mark == null:
		warn("no mark called '%s' (a Marker3D in group '%s')" % [mark_name, GROUP])
		return
	spirit.hold_at(mark)


# Walks [param actor] to the mark called [param place_name] (or home), the
# script waiting until they're there if [param wait]. Skipping, they're simply
# put there.
func _walk(actor: Node3D, place_name: String, wait: bool) -> void:
	var walker: PersonWalker = actor.get_node_or_null("Walker") as PersonWalker
	if walker == null:
		warn("'%s' can't walk (only people with a walker called Walker can)" % actor.name)
		return
	var mark: Node3D = null
	if place_name == HOME:
		for child: Node in actor.get_children():
			if child is CrewStation:
				mark = (child as CrewStation).post()
	else:
		mark = find_mark(place_name)
	if mark == null:
		warn("nowhere called '%s' to walk to (a Marker3D in group '%s', or 'home')"
				% [place_name, GROUP])
		return
	# Walking, they're out of any pose a cutscene gave them.
	_release_pose(actor)
	if is_skipping():
		walker.stop()
		actor.global_transform = mark.global_transform
		actor.reset_physics_interpolation()
		return
	if not walker.walk_to(mark):
		warn("no way for '%s' to '%s' along the walkways" % [actor.name, place_name])
		return
	_walks[walker] = mark
	walker.walk_ended.connect(func() -> void: _walks.erase(walker), CONNECT_ONE_SHOT)
	if wait:
		# Their space comes back before the script goes on, because releasing
		# runs the next cue at once: a second @walk would otherwise be given it
		# back halfway and stop short of you for good.
		_ignore_the_player(walker)
		var held: int = hold()
		walker.walk_ended.connect(func() -> void: release(held), CONNECT_ONE_SHOT)


# [param actor] sets off along the route called [param route_name], leading
# the player: they wait whenever you fall behind. Unlike a walk, skipping
# doesn't put them at the end, because the lead goes on after the cutscene
# and you still have to follow.
func _lead(actor: Node3D, route_name: String, running: bool) -> void:
	var walker: GroundWalker = actor.get_node_or_null("Walker") as GroundWalker
	if walker == null:
		warn("'%s' can't lead anyone (only people who walk the ground, with a GroundWalker "
				% actor.name + "called Walker, can)")
		return
	var route: Path3D = find_route(route_name)
	if route == null:
		warn("no route called '%s' to lead along (a Path3D in group '%s')"
				% [route_name, ROUTES])
		return
	if not is_instance_valid(player):
		warn("there's no player for '%s' to lead" % actor.name)
		return
	var turned: bool = _models_of(actor).any(
			func(model: CharacterModel) -> bool: return model.is_carried())
	_release_pose(actor)
	# A walk this replaces never ends, so a skip would still put them at its
	# mark.
	_walks.erase(walker)
	if not walker.walk_via(route_points(route)):
		warn("the route '%s' has no points to lead along" % route_name)
		return
	if turned:
		_face_along(actor, walker.remaining())
	walker.lead(player, running)


# Turns [param actor] the way [param points] set off, at once: for a clip that has
# already turned their body that way, whose pose is carried over the change.
func _face_along(actor: Node3D, points: PackedVector3Array) -> void:
	for point: Vector3 in points:
		var ahead: Vector3 = point - actor.global_position
		ahead.y = 0.0
		if ahead.length() > 0.2:
			actor.global_rotation.y = atan2(-ahead.x, -ahead.z)
			actor.reset_physics_interpolation()
			return


# While the script waits on a walk, the player is held where the script put
# them, so their personal space would only stop the walker for ever: a twin
# walking to sit close beside you on a bench never got there. It is given back
# when the walk ends. An @send walk keeps it, because it outlasts the script
# and you may be walking about by then.
func _ignore_the_player(walker: PersonWalker) -> void:
	if not _spaces.has(walker):
		_spaces[walker] = walker.personal_space
		walker.walk_ended.connect(_give_space_back.bind(walker), CONNECT_ONE_SHOT)
	walker.personal_space = 0.0


func _give_space_back(walker: PersonWalker) -> void:
	if is_instance_valid(walker) and _spaces.has(walker):
		walker.personal_space = _spaces[walker]
	_spaces.erase(walker)


func _set_present(actor: Node3D, present: bool) -> void:
	if actor is Player3D:
		# Just their body: the lantern is the player's too, and stays.
		var body: Node3D = actor.get_node_or_null("Model") as Node3D
		if body != null:
			body.visible = present
		return
	if actor is Crewmate:
		(actor as Crewmate).set_present(present)
	else:
		actor.visible = present


func _send_home(actor: Node3D) -> void:
	if actor is LanternSpirit:
		(actor as LanternSpirit).let_go()
		return
	_set_present(actor, true)
	_release_pose(actor)
	if actor is Crewmate:
		(actor as Crewmate).rest()
		# An islander's round takes them home from wherever they are.
		var islander: Islander = actor.get_node_or_null("Routine") as Islander
		if islander != null:
			islander.send_home()
			return
	for child: Node in actor.get_children():
		if child is CrewStation:
			(child as CrewStation).return_to_post()
			return
	warn("'%s' has no usual spot to go home to (a CrewStation)" % actor.name)


# Plays [param clip] on [param actor] in [param mode] ("", "hold" or "loop"):
# on a kid's CharacterModel, or on a crewmate's CrewAnimator.
func _anim(actor: Node3D, clip: String, mode: String) -> void:
	if actor is LanternSpirit:
		if not is_skipping() and not (actor as LanternSpirit).act(StringName(clip)):
			warn("the lantern can't do '%s' (%s)" % [clip, ", ".join(LanternSpirit.MOVES)])
		return
	var played: bool = false
	var animator: CrewAnimator = actor.get_node_or_null("Animator") as CrewAnimator
	for model: CharacterModel in _models_of(actor):
		if animator == null or animator.character != model:
			played = model.direct(StringName(clip), StringName(mode)) or played
	if animator != null:
		played = animator.direct(StringName(clip), StringName(mode)) or played
	if not played:
		warn("'%s' has no animation '%s' to play (or no model showing)" % [actor.name, clip])


# @mood, @gaze and @blink: on [param actor]'s face, if it has one.
func _face_cue(actor: Node3D, cue: StringName, args: PackedStringArray) -> void:
	var face: FacePerformer = FacePerformer.of(actor)
	if face == null:
		warn("'%s' has no face to move (%s)" % [actor.name,
				"the lantern's eyes are @look" if actor is LanternSpirit
				else "its model has no ShapeFace or FaceRig"])
		return
	match cue:
		&"blink":
			face.blink()
		&"mood":
			_mood(actor, face, args)
		&"gaze":
			_gaze(face, args)


func _mood(actor: Node3D, face: FacePerformer, args: PackedStringArray) -> void:
	var called: StringName = StringName(args[1])
	var intensity: float = args[2].to_float() if args.size() > 2 else 1.0
	var seconds: float = -1.0
	if args.size() > 3:
		seconds = args[3].to_float()
	if is_skipping():
		seconds = 0.0
	var how: FaceMoods.Support = face.set_mood(called, intensity, seconds)
	if how == FaceMoods.Support.NONE:
		warn("'%s' can't look %s: its face has no expression like it" % [actor.name, called])


func _gaze(face: FacePerformer, args: PackedStringArray) -> void:
	var seconds: float = -1.0
	if args.size() > 2:
		seconds = args[2].to_float()
	if is_skipping():
		seconds = 0.0
	if args[1] == FaceMoods.AHEAD:
		face.gaze_ahead(seconds)
		return
	var target: Node3D = find_mark(args[1])
	if target == null:
		target = find_actor(args[1])
	if target == null:
		warn("nothing to look at called '%s' (a mark, a crewmate, 'player' or '%s')"
				% [args[1], FaceMoods.AHEAD])
		return
	face.gaze_at(target, seconds)


# Turns [param actor]'s whole head towards a mark or another actor, over and
# above whatever their clip has it doing. [code]@gaze[/code] moves the eyes in
# the face and nothing else, so it can't answer a clip that bows the head: the
# sitting clip drops it about forty degrees, and only this lifts it. The last
# last-but-one argument runs from the clip's own head (0) to looking straight at the
# target (1); the neck still stops where [member HeadLook.most] says.
func _watch(actor: Node3D, args: PackedStringArray) -> void:
	var how_far: float = LOOK_FAR
	if args.size() > 2:
		how_far = clampf(args[2].to_float(), 0.0, 1.0)
	var settle: float = LOOK_SETTLE
	if args.size() > 3:
		settle = maxf(args[3].to_float(), 0.0)
	if is_skipping():
		settle = 0.0
	var target: Node3D = find_mark(args[1])
	if target == null:
		target = find_actor(args[1])
	if target == null:
		warn("nothing to look at called '%s' (a mark, a crewmate or 'player')" % args[1])
		return
	var turned: bool = false
	for model: CharacterModel in _models_of(actor):
		model.watch = target
		model.turn_head(how_far, settle)
		turned = true
	if not turned:
		warn("'%s' has no model with a head to turn" % actor.name)


# Lets the movers take back anyone a cutscene posed. A head a cue turned is
# handed back too, or it would stay craned at a mark through the game.
func _release_pose(actor: Node3D) -> void:
	for model: CharacterModel in _models_of(actor):
		model.watch = null
		model.turn_head(0.0)
		model.release_pose()
	var animator: CrewAnimator = actor.get_node_or_null("Animator") as CrewAnimator
	if animator != null:
		animator.release_pose()


# The kid models under [param actor] (the player's, the twin's).
func _models_of(actor: Node3D) -> Array[CharacterModel]:
	var found: Array[CharacterModel] = []
	for node: Node in actor.find_children("*", "Node3D", true, false):
		var model: CharacterModel = node as CharacterModel
		if model != null:
			found.append(model)
	return found
