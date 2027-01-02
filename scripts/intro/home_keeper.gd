class_name HomeKeeper
extends Node
## Saves the last evening at home from wherever you stand, and brings you back to
## the same spot: where you stand and look, what you carry, your hearts, and what
## the props remember ([Kept]). [HomeWaters] makes one. [VoyageKeeper] asks it
## whether you may save, and for what to save. In the storm night it asks the
## night, which has its own way back.

const TWIN: String = "Islanders/Twin"
const NightCheckpoint = preload("res://scripts/night/night_checkpoint.gd")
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
## Whether to come back to it with full hearts. One use.
static var rested: bool = false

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
		_here = part_of(returning, HERE)
		returning = {}
		if _here.has(NightCheckpoint.NIGHT_MARK):
			_give_back()
			_here = {}
		else:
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
	return SaveGame.NIGHT if _night() != null else SaveGame.EVENING


## Why you can't save here now, in words for the player, or "" if you can.
func why_not() -> String:
	return "" if _is_free() else NOT_NOW


## What to tell the player about a save made here, besides that it's made: "" when
## it comes back to this very spot.
func saving_note() -> String:
	const Night = preload("res://scripts/night/night.gd")
	var night: Night = _night() as Night
	return "You'll carry on from the start of this part of the night." \
			if night != null and not night.house_save.is_empty() else ""


## Everything to save, as [method SaveGame.capture] does, with this place's own.
func capture() -> Dictionary:
	const Night = preload("res://scripts/night/night.gd")
	var night: Night = _night() as Night
	if night == null:
		return capture_spot()
	return night.capture(self)


## The story, and all there is to say of where you stand.
func capture_spot() -> Dictionary:
	var data: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
			Game.home_exploration, Game.crafts, Game.hero_name)
	var indoors: bool = is_indoors()
	var here: Dictionary = spot_of(_player)
	here.merge({
		"indoors": indoors,
		"props": Kept.capture(_waters),
		"loose": loose_in(_waters),
		"company": _company_now(),
	})
	data[HERE] = here
	data["doing"] = _doing()
	return data


## Where [param player] stands and looks, what they carry, and their hearts.
static func spot_of(player: Player3D) -> Dictionary:
	return {
		"at": _numbers(player.global_position),
		"facing": _numbers(player.facing),
		"yaw": player.camera_rig.yaw,
		"pitch": player.camera_rig.pitch,
		"toolbar": player.toolbar.to_dict(),
		"hearts": _hearts_of(player).halves,
	}


## Gives [param player] back what [param here] says they carried, and their hearts:
## all of them if [member rested].
static func give_back_to(player: Player3D, here: Dictionary) -> void:
	player.toolbar.restore(part_of(here, "toolbar"))
	player.give_missing_tools()
	var hearts: Hearts = _hearts_of(player)
	hearts.restore(hearts.max_halves if rested
			else str(here.get("hearts", hearts.max_halves)).to_int())
	rested = false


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
	const Night = preload("res://scripts/night/night.gd")
	var story: DialogueState = Game.dialogue
	var night: Night = _night() as Night
	if night != null:
		if not night.is_calm():
			return false
	elif not story.is_set(&"home_first_watch") or story.is_set(&"home_twins_asleep") \
			or story.is_set(&"home_night_rescue"):
		return false
	if not _here.is_empty() or _walk.phase != HomeWalk.Phase.ASHORE or _walk.is_holding() \
			or _walk.is_handing_over():
		return false
	return is_settled(_player)


## Whether [param player] stands free: not in the air, talking, reading or in a fight.
static func is_settled(player: Player3D) -> bool:
	if not player.controls_enabled or not player.is_on_floor() or player.jumping \
			or player.is_dodging() or player.is_stumbling():
		return false
	var talk: Conversation = Conversation.find(player)
	var book: BookView = BookView.find(player)
	if (talk != null and talk.is_active()) or (book != null and book.visible):
		return false
	for node: Node in player.get_tree().get_nodes_in_group(BUSY):
		if node.call(&"is_busy"):
			return false
	return true


# The storm night, once it has begun.
func _night() -> Node:
	const Night = preload("res://scripts/night/night.gd")
	var night: Night = _waters.get_node_or_null(^"Night") as Night
	return night if night != null and night.part != Night.Part.DAY else null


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
	_give_back()
	_place()
	_walk.before_ashore = _place
	_walk.came_ashore.connect(_arrive, CONNECT_ONE_SHOT)


# What you carry, your hearts, the props and whatever was lying about.
func _give_back() -> void:
	give_back_to(_player, _here)
	Kept.restore(_waters, part_of(_here, "props"))
	lay_out(_waters, _here)


func _place() -> void:
	stand(_player, _here)


## Puts [param player] on the spot [param here] tells of, looking the same way.
static func stand(player: Player3D, here: Dictionary) -> void:
	player.global_position = WatchHouse.clear_of(player.get_tree(), vector_of(here.get("at"))) \
			+ Vector3.UP * 0.05
	player.reset_motion()
	player.reset_physics_interpolation()
	player.face_towards(player.global_position + vector_of(here.get("facing")))
	player.camera_rig.yaw = str(here.get("yaw", 0.0)).to_float()
	player.camera_rig.pitch = str(here.get("pitch", 0.0)).to_float()


func _arrive() -> void:
	_player.controls_enabled = false
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	# The island may have changed since: then it's the jetty, where every evening
	# starts.
	if not has_landed(_player, _here):
		if _house != null:
			_house.visible = false
		Island.stand_at(_player, _walk.stand)
	_seat_the_company()
	_here = {}
	var talk: Conversation = Conversation.find(self)
	if talk == null or not talk.is_active():
		_player.controls_enabled = true
	var lift: Tween = create_tween()
	lift.tween_interval(0.3)
	lift.tween_property(_cover.get_child(0), ^"modulate:a", 0.0, 0.9)
	lift.tween_callback(_cover.queue_free)


## Whether [param player] has come to rest on the spot [param here] tells of.
static func has_landed(player: Player3D, here: Dictionary) -> bool:
	return player.is_on_floor() and player.global_position.y >= vector_of(here.get("at")).y - DROP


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
		# At bedtime Clem is going up or already up (TwinsBedtime): a spot saved on the
		# stairs would leave them standing there.
		var to_bed: bool = Game.dialogue.is_set(&"home_bedtime") \
				and not Game.dialogue.is_set(&"home_twins_asleep")
		for path: String in _company():
			if not (to_bed and path == TWIN):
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
	var spot: Dictionary = part_of(part_of(_here, "company"), path)
	var person: Crewmate = _company().get(path)
	if spot.is_empty() or person == null:
		return
	var about: bool = spot.get("about", true)
	person.set_present(about)
	person.global_position = vector_of(spot.get("at"))
	person.global_rotation.y = str(spot.get("yaw", 0.0)).to_float()
	person.reset_physics_interpolation()


func _company() -> Dictionary[String, Crewmate]:
	var found: Dictionary[String, Crewmate] = {}
	for path: String in ["Islanders/Neighbours/Nell", TWIN]:
		var person: Crewmate = _waters.get_node_or_null(path) as Crewmate
		if person != null:
			found[path] = person
	return found


## Puts back in [param place] what [param here] says was lying about.
static func lay_out(place: Node3D, here: Dictionary) -> void:
	var loose: Array = here["loose"] if here.get("loose") is Array else []
	for each: Variant in loose:
		if each is Dictionary:
			var lying: Dictionary = each
			var item: ItemInstance = ItemInstance.from_dict(part_of(lying, "item"))
			if item != null:
				Pickup3D.spawn(place, vector_of(lying.get("at")), item)


## Things lying on the ground in [param place] to pick up.
static func loose_in(place: Node) -> Array[Dictionary]:
	var lying: Array[Dictionary] = []
	for node: Node in place.get_tree().get_nodes_in_group(Pickup3D.GROUP):
		var pickup: Pickup3D = node as Pickup3D
		if pickup != null and pickup.item != null and place.is_ancestor_of(pickup):
			lying.append({
				"at": _numbers(pickup.global_position),
				"item": pickup.item.to_dict(),
			})
	return lying


static func _hearts_of(player: Player3D) -> Hearts:
	return (player.get_node(^"Duellist") as Duellist).hearts


## The dictionary under [param key] in [param data], or an empty one.
static func part_of(data: Dictionary, key: String) -> Dictionary:
	return data[key] if data.get(key) is Dictionary else {}


static func _numbers(at: Vector3) -> Array[float]:
	return [at.x, at.y, at.z]


## The place written as three numbers in a save.
static func vector_of(value: Variant) -> Vector3:
	var numbers: Array = value if value is Array else []
	if numbers.size() != 3:
		return Vector3.ZERO
	return Vector3(str(numbers[0]).to_float(), str(numbers[1]).to_float(),
			str(numbers[2]).to_float())
