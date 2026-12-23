class_name HomeKeeper
extends Node
## Saves the last evening at home from wherever you stand, and brings you back to
## the same spot: where you stand and look, what you carry, your hearts, and what
## the props remember ([Kept]). [HomeWaters] makes one. [VoyageKeeper] asks it
## whether you may save, and for what to save.

const TWIN: String = "Islanders/Twin"
const NellsSupper = preload("res://scripts/intro/nells_supper.gd")
## The group of whatever can save the place it's in: it has [method why_not],
## [method capture] and [method where].
const GROUP: StringName = &"keeps_place"
## The group of things that stop you saving while their [code]is_busy()[/code]
## says so: a duel, a chase, an open shop.
const BUSY: StringName = &"stops_saving"
const NOT_NOW: String = "You can't save just now."
## The key all this is under in a save.
const HERE: String = "here"
## How far below the kept spot the ground may turn out to be, in metres.
const DROP: float = 1.5
## Physics ticks given to land on the kept spot before anyone sees it.
const SETTLE_TICKS: int = 12

## Emitted when you've come somewhere worth an autosave, or before danger.
signal reached

## The save the next home waters goes back to, or empty for none.
static var returning: Dictionary = {}

var _waters: HomeWaters
var _walk: HomeWalk
var _player: Player3D
var _house: Node3D
# What the save being gone back to says about this place, until you're there.
var _here: Dictionary = {}
var _cover: CanvasLayer


## Puts the story of [member returning] back. Call it before the scene is ready.
static func prepare() -> void:
	Game.set_look(SaveGame.look_of(returning))
	Game.set_hero_name(SaveGame.name_of(returning))
	SaveGame.restore(returning, null, null, Game.dialogue, Game.pockets,
			Game.home_exploration, Game.crafts)


func _ready() -> void:
	add_to_group(GROUP)
	_waters = get_parent() as HomeWaters
	_walk = _waters.walk
	_player = _walk.player
	_house = _waters.get_node_or_null(^"NellsCottage") as Node3D
	Kept.forget(_waters)
	if not returning.is_empty():
		_here = _part(returning, HERE)
		returning = {}
		_bring_back()
	if _house != null:
		_house.visibility_changed.connect(reached.emit)
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func _exit_tree() -> void:
	Kept.forget(_waters)
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)


## What to call the place in a save (see [constant SaveGame.WHERE]).
func where() -> StringName:
	return SaveGame.EVENING


## Why you can't save here now, in words for the player, or "" if you can.
func why_not() -> String:
	return "" if _is_free() else NOT_NOW


## Everything to save, as [method SaveGame.capture] does, with this place's own.
func capture() -> Dictionary:
	var data: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
			Game.home_exploration, Game.crafts, Game.hero_name)
	var indoors: bool = is_indoors()
	var here: Dictionary = {
		"at": _numbers(_player.global_position),
		"facing": _numbers(_player.facing),
		"yaw": _player.camera_rig.yaw,
		"pitch": _player.camera_rig.pitch,
		"indoors": indoors,
		"toolbar": _player.toolbar.to_dict(),
		"hearts": _hearts().halves,
		"props": Kept.capture(_waters),
		"loose": _loose(),
		"company": _company_now(),
	}
	data[HERE] = here
	data["doing"] = _doing()
	return data


# The title of the quest that leads the evening now.
func _doing() -> String:
	var lead: Quest = null
	for quest: Quest in Game.quests.all():
		if Game.quests.is_active(quest.id) and (lead == null or quest.priority > lead.priority):
			lead = quest
	return lead.title if lead != null else ""


## Whether you're in Nell's cottage, which stands high above the island.
func is_indoors() -> bool:
	return is_inside(_house, _player)


## Whether [param who] is in [param house], and it's the place on show.
static func is_inside(house: Node3D, who: Player3D) -> bool:
	return house != null and who != null and house.is_visible_in_tree() \
			and absf(who.global_position.y - house.global_position.y) < 30.0


func _is_free() -> bool:
	var story: DialogueState = Game.dialogue
	# The storm night keeps its own places to go back to.
	if not story.is_set(&"home_first_watch") or story.is_set(&"home_twins_asleep") \
			or story.is_set(&"home_night_rescue"):
		return false
	if not _here.is_empty() or _walk.phase != HomeWalk.Phase.ASHORE or _walk.is_holding() \
			or _walk.is_handing_over() or not _player.controls_enabled:
		return false
	if not _player.is_on_floor() or _player.jumping or _player.is_dodging() \
			or _player.is_stumbling():
		return false
	var talk: Conversation = Conversation.find(self)
	var book: BookView = BookView.find(self)
	if (talk != null and talk.is_active()) or (book != null and book.visible):
		return false
	for node: Node in get_tree().get_nodes_in_group(BUSY):
		if node.call(&"is_busy"):
			return false
	return true


func _on_flag_changed(flag: StringName, value: int) -> void:
	# The wood is where the Stumpback is.
	if value > 0 and flag in [&"home_wood_trip", &"home_wood_entered", &"home_bedtime"]:
		reached.emit()


# Everything goes back before the story looks at it, in the dark.
func _bring_back() -> void:
	_cover = CanvasLayer.new()
	_cover.layer = 60
	add_child(_cover)
	var black: ColorRect = ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(black)
	if _here.get("indoors", false) and _house != null:
		_house.visible = true
	_player.toolbar.restore(_part(_here, "toolbar"))
	_player.give_missing_tools()
	_hearts().restore(str(_here.get("hearts", _hearts().max_halves)).to_int())
	Kept.restore(_waters, _part(_here, "props"))
	var loose: Array = _here["loose"] if _here.get("loose") is Array else []
	for each: Variant in loose:
		if each is Dictionary:
			var lying: Dictionary = each
			var item: ItemInstance = ItemInstance.from_dict(_part(lying, "item"))
			if item != null:
				Pickup3D.spawn(_waters, _vector(lying.get("at")), item)
	_place()
	_walk.before_ashore = _place
	_walk.came_ashore.connect(_arrive, CONNECT_ONE_SHOT)


func _place() -> void:
	_player.global_position = _vector(_here.get("at")) + Vector3.UP * 0.05
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.face_towards(_player.global_position + _vector(_here.get("facing")))
	_player.camera_rig.yaw = str(_here.get("yaw", 0.0)).to_float()
	_player.camera_rig.pitch = str(_here.get("pitch", 0.0)).to_float()


func _arrive() -> void:
	_seat_the_company()
	_player.controls_enabled = false
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	# The island may have changed since: then it's the jetty, where every evening
	# starts.
	if not _player.is_on_floor() or _player.global_position.y < _vector(_here.get("at")).y - DROP:
		if _house != null:
			_house.visible = false
		_here["indoors"] = false
		Island.stand_at(_player, _walk.stand)
	_here = {}
	var talk: Conversation = Conversation.find(self)
	if talk == null or not talk.is_active():
		_player.controls_enabled = true
	var lift: Tween = create_tween()
	lift.tween_interval(0.3)
	lift.tween_property(_cover.get_child(0), ^"modulate:a", 0.0, 0.9)
	lift.tween_callback(_cover.queue_free)


# Where Nell and Clem are.
func _company_now() -> Dictionary:
	var company: Dictionary = {}
	for path: String in _company():
		var person: Crewmate = _company()[path]
		company[path] = {
			"at": _numbers(person.global_position),
			"yaw": person.global_rotation.y,
			"about": person.is_present(),
		}
	return company


func _seat_the_company() -> void:
	var clem: Crewmate = _waters.get_node_or_null(TWIN) as Crewmate
	var step: Node3D = _waters.get_node_or_null(^"NellsStepTwin") as Node3D
	if is_indoors():
		for path: String in _company():
			_seat(path)
		var supper: NellsSupper = _waters.get_node_or_null(^"Islanders/NellsSupper") as NellsSupper
		if supper != null:
			supper.carry_on_inside()
	elif clem != null and step != null and not Game.dialogue.is_set(&"home_at_nells"):
		# Clem ran on ahead of you from the bench, and has got there by now.
		clem.set_present(true)
		clem.global_transform = step.global_transform
		clem.reset_physics_interpolation()
	elif not Game.quests.is_active(&"home_sail"):
		# Helping Nell. From the spyglass on, Lookout has put Clem where they wait.
		_seat(TWIN)


# Puts one of them back where the save says they were.
func _seat(path: String) -> void:
	var spot: Dictionary = _part(_part(_here, "company"), path)
	var person: Crewmate = _company().get(path)
	if spot.is_empty() or person == null:
		return
	var about: bool = spot.get("about", true)
	person.set_present(about)
	person.global_position = _vector(spot.get("at"))
	person.global_rotation.y = str(spot.get("yaw", 0.0)).to_float()
	person.reset_physics_interpolation()


func _company() -> Dictionary[String, Crewmate]:
	var found: Dictionary[String, Crewmate] = {}
	for path: String in ["Islanders/Neighbours/Nell", TWIN]:
		var person: Crewmate = _waters.get_node_or_null(path) as Crewmate
		if person != null:
			found[path] = person
	return found


# Things lying on the ground to pick up.
func _loose() -> Array[Dictionary]:
	var lying: Array[Dictionary] = []
	for node: Node in get_tree().get_nodes_in_group(Pickup3D.GROUP):
		var pickup: Pickup3D = node as Pickup3D
		if pickup != null and pickup.item != null and _waters.is_ancestor_of(pickup):
			lying.append({
				"at": _numbers(pickup.global_position),
				"item": pickup.item.to_dict(),
			})
	return lying


func _hearts() -> Hearts:
	return (_player.get_node(^"Duellist") as Duellist).hearts


static func _part(data: Dictionary, key: String) -> Dictionary:
	return data[key] if data.get(key) is Dictionary else {}


static func _numbers(at: Vector3) -> Array[float]:
	return [at.x, at.y, at.z]


static func _vector(value: Variant) -> Vector3:
	var numbers: Array = value if value is Array else []
	if numbers.size() != 3:
		return Vector3.ZERO
	return Vector3(str(numbers[0]).to_float(), str(numbers[1]).to_float(),
			str(numbers[2]).to_float())
