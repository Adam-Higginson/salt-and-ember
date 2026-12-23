class_name AskTheBees
extends Node3D
## Finding Gran's wild thyme (#792): two hives on the ridge, each with its own
## line of bees, and the patch the green hive's bees fly to, over the brow where
## it looks as if there's only a drop. Nell sends you ("ask the bees",
## nells_journal.dlg), the honey on her shelf says which hive, and the bees show
## the way. Nothing here points at the patch for you.
##
## The bees that show the way never hurt. The ones on the patch do (#907): see
## [BeeSwarm]. Pull some heather by the path, light it at the lamp by the hives, and the
## smoke settles them. Something sweet draws them off, or a hook can fetch a sprig from the
## brow. Stung to your last half-heart, you wake on that path with all you carried. Once
## you have the thyme they never mind you again.
##
## The words are in look.dlg. This hands each [Beehive] its [BeeLine], lets you
## pick the thyme, and sends the bees home at bedtime.

const THYME: Item = preload("res://data/items/thyme.tres")
const HEATHER: Item = preload("res://data/items/heather.tres")
const WORDS: StringName = &"look"
## Set the first time each of these happens, which is when it's explained.
const PULLED: StringName = &"home_heather_pulled"
const LIT: StringName = &"home_heather_lit"
const STUNG: StringName = &"home_bees_stung"
## Set by the very first sting, which is enough for Nell to notice your hands.
const FIRST_STING: StringName = &"home_bees_first_sting"
## How long the hook may take to bring a sprig home, in seconds.
const REEL_SECONDS: float = 4.0
## The longest waking up waits for somebody else's fade to finish, in seconds.
const FADE_WAIT: float = 2.0

## Each hive's line: its [member BeeLine.hive] says whose.
@export var lines: Array[BeeLine] = []
## Where you pick the thyme.
@export var thyme: Interactable3D
## What hums: at the hives and over the patch.
@export var hums: Array[AudioStreamPlayer3D] = []
@export_group("The swarm on the patch")
@export var player: Player3D
@export var fade: ScreenFade
@export var swarm: BeeSwarm
@export var smoke: HeatherSmoke
## Where you pull heather, and the lamp you light it at.
@export var heather: Inspectable
@export var lamp: Interactable3D
## Where you wake if they get the better of you, facing the way it faces.
@export var wake_spot: Marker3D
@export var sting_sound: AudioStreamPlayer
@export var light_sound: AudioStreamPlayer

var _sprig: Smell = null
var _hooking: bool = false
var _fainting: bool = false


func _ready() -> void:
	thyme.interacted.connect(pick)
	thyme.describe_interact = func(_player: Player3D) -> String: return prompt()
	swarm.player = player
	smoke.player = player
	swarm.stung.connect(_on_stung)
	var heather_reach: Interactable3D = heather.get_node(^"Reach") as Interactable3D
	heather_reach.describe_interact = func(who: Player3D) -> String:
		return "Pull some heather" if _can_pull(who) else heather.prompt()
	heather.instead = pull_heather
	lamp.describe_interact = func(_who: Player3D) -> String: return ""
	lamp.describe_use = func(who: Player3D) -> String:
		return "Light the heather" if smoke.can_light(who.toolbar.top()) else ""
	lamp.used.connect(light_heather)
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_refresh)
	_introduce.call_deferred()
	_refresh()


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)
		Game.dialogue.restored.disconnect(_refresh)


## What Interact says at the patch.
func prompt() -> String:
	return "Pick wild thyme" if is_wanted() and swarm.lets_you_pick() else "Look at the thyme"


## Whether Nell is waiting for some.
func is_wanted() -> bool:
	return Game.dialogue.is_set(&"home_bees_told") \
			and not Game.dialogue.is_set(&"home_supper_thyme")


## Picks a sprig for [param player], if it's wanted. With your hands full it's
## still picked: Nell's range hands you the sprig when the stew wants it.
## Returns whether you got one. With the bees thick on it you only look, and looking is safe:
## they mind you only while you can move.
func pick(player: Player3D) -> bool:
	var talk: Conversation = Conversation.find(self)
	if talk == null or talk.is_active():
		return false
	if not is_wanted():
		talk.play(WORDS, player, &"thyme_patch")
		return false
	if not swarm.lets_you_pick():
		talk.play(WORDS, player, &"thyme_guarded")
		return false
	return _get_sprig(player, talk)


## Pulls a bunch of heather for [param who]. Returns whether there was any to be had, or
## you just look at it.
func pull_heather(who: Player3D) -> bool:
	if not _can_pull(who):
		return false
	who.toolbar.add(ItemInstance.new(HEATHER))
	_explain_once(PULLED, &"heather_pulled")
	return true


## Lights what [param who] is holding at the lamp.
func light_heather(who: Player3D) -> void:
	if not smoke.can_light(who.toolbar.top()):
		return
	smoke.light(who.toolbar.top())
	light_sound.play()
	_explain_once(LIT, &"heather_lit")


func _can_pull(who: Player3D) -> bool:
	return is_wanted() and not who.toolbar.has_item(HEATHER.id) and not who.toolbar.is_full()


func _explain_once(flag: StringName, section: StringName) -> void:
	if Game.dialogue.is_set(flag):
		return
	var talk: Conversation = Conversation.find(self)
	if talk != null and not talk.is_active() and talk.play(WORDS, player, section):
		Game.dialogue.set_flag(flag)


func _get_sprig(who: Player3D, talk: Conversation) -> bool:
	who.toolbar.add(ItemInstance.new(THYME, ItemInstance.MIN_QUALITY))
	if talk != null and not talk.is_active():
		talk.play(WORDS, who, &"thyme_picked")
	Game.dialogue.set_flag(&"home_thyme_found")
	Game.dialogue.set_flag(&"home_supper_thyme")
	return true


# A sting takes half a heart. The last half is never theirs to take.
func _on_stung() -> void:
	if _fainting:
		return
	Game.dialogue.set_flag(FIRST_STING)
	sting_sound.pitch_scale = randf_range(0.92, 1.12)
	sting_sound.play()
	var duellist: Duellist = player.get_node(^"Duellist") as Duellist
	if duellist.hearts.halves > 1:
		duellist.sting()
		return
	_faint(duellist)


func _faint(duellist: Duellist) -> void:
	_fainting = true
	var controls: int = player.take_controls()
	# Whoever else is using the same fade must be let finish.
	var waited: float = 0.0
	while fade != null and fade.visible and waited < FADE_WAIT:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if fade != null:
		await fade.fade_out(0.5)
	swarm.settle()
	duellist.hearts.refill()
	player.global_position = wake_spot.global_position
	player.reset_motion()
	player.face_towards(wake_spot.global_position - wake_spot.global_basis.z)
	player.camera_rig.yaw = wake_spot.global_rotation.y
	player.reset_physics_interpolation()
	if fade != null:
		await fade.fade_in(0.8)
	player.give_back_controls(controls)
	_fainting = false
	_explain_once(STUNG, &"bees_stung")


# A sprig a hook can find, while there's thyme to be had.
func _set_out_sprig(out: bool) -> void:
	if out and not is_instance_valid(_sprig):
		_sprig = Smell.on(swarm, ItemInstance.new(THYME))
		_sprig.lying = true
		_sprig.shows = false
		_sprig.taken.connect(_on_hooked)
	elif not out and is_instance_valid(_sprig):
		_sprig.remove_from_group(Smell.GROUP)
		_sprig.queue_free()
		_sprig = null


func _on_hooked() -> void:
	_hooking = true
	_set_out_sprig(false)
	var waited: float = 0.0
	while waited < REEL_SECONDS and not player.toolbar.has_item(THYME.id):
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	_hooking = false
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if held != null and held.item.id == THYME.id:
			player.toolbar.take_item(index)
	_get_sprig(player, Conversation.find(self))


func _introduce() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(Beehive.GROUP):
		var hive: Beehive = node as Beehive
		for line: BeeLine in lines:
			if hive != null and line.hive == hive.hive:
				hive.bees = line
				hive.answered.connect(_on_answered.bind(line))


# One string of bees to follow at a time: the hive you asked last.
func _on_answered(theirs: BeeLine) -> void:
	for line: BeeLine in lines:
		line.bustle = 1.0 if line == theirs else 0.0


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag in [&"home_bedtime", &"home_bees_told", &"home_supper_thyme"]:
		_refresh()


# Bees are in bed before you are.
func _refresh() -> void:
	var about: bool = not Game.dialogue.is_set(&"home_bedtime")
	for line: BeeLine in lines:
		line.visible = about
	swarm.visible = about
	swarm.guards = about and is_wanted()
	if not _hooking:
		_set_out_sprig(swarm.guards)
	for hum: AudioStreamPlayer3D in hums:
		if about and not hum.playing:
			hum.play()
		elif not about:
			hum.stop()
