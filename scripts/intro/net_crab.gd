extends Node3D
## Kit can free the crab at any point, even after the player has taken a turn.

const Creature: GDScript = preload("res://scripts/intro/net_crab_creature.gd")
const CREATURE: PackedScene = preload("res://scenes/prototype/intro/net_crab_creature.tscn")

var dialogue: DialogueState
var player: Player3D

var _crab: Creature


func _ready() -> void:
	if dialogue == null:
		dialogue = Game.dialogue
	if player == null:
		player = get_node_or_null(^"../../Player") as Player3D
	dialogue.flag_changed.connect(_on_flag_changed)
	dialogue.restored.connect(_restore)
	_refresh.call_deferred()


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag in [&"home_first_watch", &"home_watch_agreed", &"home_net_started",
			&"home_net_clear", &"home_net_help"]:
		_refresh()


func _restore() -> void:
	_remove_crab()
	_refresh.call_deferred()


func _refresh() -> void:
	if not dialogue.is_set(&"home_first_watch") or not dialogue.is_set(&"home_watch_agreed") \
			or not dialogue.is_set(&"home_net_started") or dialogue.is_set(&"home_net_clear") \
			or dialogue.is_set(&"home_net_help"):
		_remove_crab()
	elif _crab == null and player != null:
		_crab = CREATURE.instantiate() as Creature
		_crab.player = player
		_crab.released.connect(_on_released)
		add_child(_crab)


func _remove_crab() -> void:
	if _crab != null:
		_crab.dismiss()
		_crab = null


func _on_released() -> void:
	dialogue.set_flag(&"home_net_clear")
	_report.call_deferred()


func _report() -> void:
	var conversation: Conversation = Conversation.find(self)
	if dialogue.is_set(&"home_net_clear") and conversation != null and not conversation.is_active():
		conversation.play(&"kit", player)
