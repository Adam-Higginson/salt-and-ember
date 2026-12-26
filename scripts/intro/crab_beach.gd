class_name CrabBeach
extends Node3D
## The west beach (#906): a crab has made its home by Jo's lost crate, and one of the
## packets in it would do for Nell. Creep round the crab, give it something better to
## think about, or hook the packet from the rocks above. Any of them will do.
##
## Nobody can fight it: there's no knife in the house yet. Being caught is a nip. It
## costs a heart, never the last of them, and puts you back at the way in.
##
## The crab is out for the free hour only (see [LentTool]). The spice is Nell's the moment
## you have it, like the herring at the cove, so nothing here needs saving but the flag.

signal nipped
signal spice_found

const Shopping = preload("res://scripts/intro/shopping.gd")
const SPICE: Item = preload("res://data/items/spice_packet.tres")
## How near the crab you must be to be told how to get round it, in metres.
const HINT_WITHIN: float = 26.0
## Set once the spice has come from here, so people can say something about it.
const FROM_CRAB: StringName = &"home_spice_from_crab"
## Set after the first nip, which is the only one explained.
const NIPPED: StringName = &"home_crab_nipped"
## What a nip costs, in half-hearts.
const NIP: int = 2
## How long you see yourself caught before the screen dips, in seconds.
const CAUGHT_SECONDS: float = 0.45
## How long the hook may take to bring the packet home, in seconds.
const REEL_SECONDS: float = 4.0
## How far round the marker the water is still, and by where it's rough again, in metres.
const SHALLOWS: Vector2 = Vector2(5.5, 10.0)
## Bigger than in your hand, so you can pick it out from the rocks.
const PACKET_SIZE: float = 1.7
## The longest a nip waits for another fade to finish, in seconds.
const FADE_WAIT: float = 2.0

@export var player: Player3D
@export var sneaker: Sneaker
@export var fade: ScreenFade
## The sea, which lies quiet along the sand.
@export var sea: Sea

var _smell: Smell = null
var _putting_back: bool = false
var _taking: bool = false

@onready var crab: HungryCrab = $Crab
@onready var packet: Node3D = $Packet
## Where a nip puts you, facing the way it faces.
@onready var way_in: Marker3D = $WayIn
@onready var _shallows: Marker3D = $Shallows
@onready var _reach: Interactable3D = $Packet/Reach
@onready var _duellist: Duellist = player.get_node(^"Duellist") as Duellist


func _ready() -> void:
	crab.sneaker = sneaker
	var lying: Node3D = ItemModel.build(ItemInstance.new(SPICE))
	lying.scale *= PACKET_SIZE
	packet.add_child(lying)
	if sea != null:
		sea.shelter(_shallows.global_position, SHALLOWS.x, SHALLOWS.y)
	_reach.describe_interact = func(_who: Player3D) -> String:
		return "Take the spice" if packet.visible else ""
	_reach.interacted.connect(func(_who: Player3D) -> void: _take())
	_duellist.hurt.connect(_on_hurt)
	add_to_group(KeyHint.GROUP)
	Game.dialogue.flag_changed.connect(func(_flag: StringName, _value: int) -> void: _follow_story())
	Game.dialogue.restored.connect(_follow_story)
	_follow_story()


func _physics_process(_delta: float) -> void:
	# It never takes the last of you.
	crab.damage = clampi(_duellist.hearts.halves - 1, 0, NIP)
	# You can't dodge while you're reading.
	var talk: Conversation = Conversation.find(self)
	if talk != null and talk.is_active():
		crab.leave_be()


## What [KeyHint] says once you've been told about the crab and are near it.
func hud_hint() -> String:
	if not packet.visible or not is_open(Game.dialogue) \
			or not Game.dialogue.is_set(ClemComesAlong.CRAB) \
			or player.global_position.distance_to(crab.global_position) > HINT_WITHIN:
		return ""
	return "Net it a fish, or hook the spice"


## Whether the crab's out.
static func is_open(state: DialogueState) -> bool:
	return state.is_set(LentTool.FROM) and not state.is_set(LentTool.UNTIL)


func _follow_story() -> void:
	var open: bool = is_open(Game.dialogue)
	if crab.visible != open:
		crab.visible = open
		crab.go_home()
	crab.process_mode = PROCESS_MODE_INHERIT if open else PROCESS_MODE_DISABLED
	if not _taking:
		_set_out(open and not Shopping.has_spice(Game.dialogue))


# The packet smells, so a hook can find it.
func _set_out(out: bool) -> void:
	packet.visible = out
	_reach.enabled = out
	if out and not is_instance_valid(_smell):
		_smell = Smell.on(packet, ItemInstance.new(SPICE))
		_smell.lying = true
		_smell.shows = false
		_smell.taken.connect(_on_hooked)
		crab.ignore(_smell)
	elif not out and is_instance_valid(_smell):
		_smell.remove_from_group(Smell.GROUP)
		_smell.queue_free()
		_smell = null


func _on_hooked() -> void:
	_taking = true
	_set_out(false)
	var waited: float = 0.0
	while waited < REEL_SECONDS and not player.toolbar.has_item(SPICE.id):
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	_take()


func _take() -> void:
	_taking = false
	for index: int in Toolbar.SLOT_COUNT:
		while player.toolbar.get_item(index) != null \
				and player.toolbar.get_item(index).item.id == SPICE.id:
			player.toolbar.take_item(index)
	Game.dialogue.set_flag(FROM_CRAB)
	Game.dialogue.set_flag(Shopping.SPICE)
	spice_found.emit()
	_say(&"spice_found")


func _on_hurt(_halves: int) -> void:
	var fell: bool = _duellist.hurt_direction == Vector3.UP
	if crab.mood == HungryCrab.Mood.FIGHTING and not _putting_back and not fell:
		_put_back()


func _put_back() -> void:
	_putting_back = true
	var controls: int = player.take_controls()
	await get_tree().create_timer(CAUGHT_SECONDS, false).timeout
	# ShoreGuard may be using the same fade, and must be let finish.
	var waited: float = 0.0
	while fade != null and fade.visible and waited < FADE_WAIT:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if fade != null:
		await fade.fade_out(0.3)
	crab.go_home()
	player.global_position = way_in.global_position
	player.reset_motion()
	player.face_towards(way_in.global_position - way_in.global_basis.z)
	player.camera_rig.yaw = way_in.global_rotation.y
	player.reset_physics_interpolation()
	player.give_back_controls(controls)
	if fade != null:
		await fade.fade_in(0.4)
	_putting_back = false
	nipped.emit()
	if not Game.dialogue.is_set(NIPPED) and _say(&"crab_nip"):
		Game.dialogue.set_flag(NIPPED)


# Returns whether there was anybody free to say it.
func _say(section: StringName) -> bool:
	var talk: Conversation = Conversation.find(self)
	if talk == null or talk.is_active():
		return false
	return talk.play(LentTool.SCRIPT, player, section)
