class_name Islander
extends Node
## An islander's day (#295): somebody who lives on an island and has a place.
## Add it as a child of a [Crewmate] (the person you talk to) beside a
## [GroundWalker] and a [CrewAnimator].
##
## The routine is one short round: they stay at [member home] doing
## [member home_animation] for a while, stroll to the [member errand] spot and
## do [member errand_animation] there for a while, then stroll back. With no
## errand they simply stay put. A conversation with the player freezes the
## round until it's over, and a person who can't be reached (the walk was
## stopped) tries again after a pause.
##
## Who they are is data (their [Person], their dialogue, their model): nothing
## here belongs to any one islander, so later islands reuse it.

## Where they are, as it changes.
enum Place {
	## At [member home].
	HOME,
	## On the way to the errand.
	TO_ERRAND,
	## At the errand.
	ERRAND,
	## On the way home.
	TO_HOME,
}

## Emitted when they've set off, arrived or settled somewhere new.
signal place_changed(place: Place)

## The person this is the routine of: the parent, found if unset.
@export var crewmate: Crewmate
## Their walker.
@export var walker: GroundWalker
## Their animator, if their model has animations to play.
@export var animator: CrewAnimator
## Where they belong, a mark facing the way they stand. Unset means where
## they were put in the scene, facing as they were.
@export var home: Node3D
## The one other place they go, a mark. Unset means they stay home.
@export var errand: Node3D
## The animation at home, and at the errand (names in the model's file).
@export var home_animation: StringName = &""
@export var errand_animation: StringName = &""
## How long, in seconds, they stay at home between walks: somewhere between.
@export var home_seconds: Vector2 = Vector2(25.0, 45.0)
## How long they stay at the errand.
@export var errand_seconds: Vector2 = Vector2(12.0, 25.0)
## The colour of the greybox's coat and hat, so each stand-in reads as
## somebody. (A real model brings its own.)
@export var coat_colour: Color = Color(0.42, 0.48, 0.55)
## The greybox meshes dyed [member coat_colour].
@export var coat_meshes: Array[MeshInstance3D] = []
## How long to wait before trying again after a walk was stopped, in seconds.
@export var retry_seconds: float = 3.0
## Shuffles the waits. Made when they're ready, unless a test has given one.
var rng: RandomNumberGenerator = null

## Where they are now.
var place: Place = Place.HOME:
	get:
		return _place
## Seconds until they next set off, when they're staying somewhere.
var wait_left: float:
	get:
		return _wait

var _place: Place = Place.HOME
var _wait: float = 0.0
var _arrived: bool = false
var _home_spot: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	if crewmate == null:
		crewmate = get_parent() as Crewmate
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	_dye_coat()
	_home_spot = crewmate.global_transform if home == null else home.global_transform
	if walker != null:
		walker.arrived.connect(func() -> void: _arrived = true)
		walker.walk_ended.connect(_on_walk_ended)
	_settle(Place.HOME)


func _physics_process(delta: float) -> void:
	if _place == Place.TO_ERRAND or _place == Place.TO_HOME:
		return
	# A cutscene is directing them: the round waits (#328).
	if crewmate.directed:
		return
	if errand == null or walker == null or _is_talking():
		return
	_wait -= delta
	if _wait <= 0.0:
		set_off()


## Sets off for wherever they aren't (the errand from home, home from the
## errand), straight away rather than when their wait is over. Returns
## whether they set off.
func set_off() -> bool:
	if walker == null or errand == null or _place == Place.TO_ERRAND \
			or _place == Place.TO_HOME:
		return false
	_arrived = false
	if _place == Place.HOME:
		_set_place(Place.TO_ERRAND)
		return walker.walk_to(errand)
	_set_place(Place.TO_HOME)
	return walker.walk_to_point(_home_spot.origin, -_home_spot.basis.z)


## Sends them home, wherever they are, now.
func send_home() -> void:
	if walker == null:
		return
	if _place == Place.TO_ERRAND:
		walker.stop()
	elif _place == Place.TO_HOME:
		return
	_arrived = false
	_set_place(Place.TO_HOME)
	if not walker.walk_to_point(_home_spot.origin, -_home_spot.basis.z):
		_settle(Place.HOME)


## Where the errand is, in the world, or their home if they've none.
func errand_point() -> Vector3:
	return _home_spot.origin if errand == null else errand.global_position


# Dyes the greybox's coat.
func _dye_coat() -> void:
	if coat_meshes.is_empty():
		return
	var cloth: StandardMaterial3D = StandardMaterial3D.new()
	cloth.albedo_color = coat_colour
	cloth.roughness = 1.0
	for mesh: MeshInstance3D in coat_meshes:
		mesh.material_override = cloth


# They stay at [param where] for a while: the animation for it, and a wait.
func _settle(where: Place) -> void:
	_set_place(where)
	var staying: Vector2 = home_seconds if where == Place.HOME else errand_seconds
	_wait = rng.randf_range(staying.x, maxf(staying.x, staying.y))
	var clip: StringName = home_animation if where == Place.HOME else errand_animation
	if animator != null and clip != &"":
		animator.set_idle(clip)


func _on_walk_ended() -> void:
	if _arrived:
		_settle(Place.ERRAND if _place == Place.TO_ERRAND else Place.HOME)
		return
	# Stopped on the way (a cutscene, or the walk was cancelled): back to
	# where they set off from, to try again in a moment.
	_set_place(Place.ERRAND if _place == Place.TO_HOME else Place.HOME)
	_wait = retry_seconds


func _set_place(where: Place) -> void:
	if where == _place:
		return
	_place = where
	place_changed.emit(where)


func _is_talking() -> bool:
	var conversation: Conversation = Conversation.find(self)
	return conversation != null and conversation.is_active() \
			and conversation.partner == crewmate
