class_name ShownWhile
extends Node
## Shows its parent only while a condition holds, and makes it solid only then too: Tom's
## bare fish trays, or the ring he puts up on the jetty (#1029). Nothing to save: it goes by
## the story's flags.

## A flag or fact, or several joined by [code]and[/code].
@export_custom(PROPERTY_HINT_NONE, "story:condition") var condition: String = ""
## Hides it while the condition holds, instead.
@export var hides: bool = false

var _layers: Dictionary[CollisionObject3D, int] = {}


func _ready() -> void:
	Game.dialogue.flag_changed.connect(func(_flag: StringName, _value: int) -> void: refresh())
	Game.dialogue.restored.connect(refresh)
	refresh.call_deferred()


func refresh() -> void:
	var what: Node3D = get_parent() as Node3D
	if what == null:
		return
	what.visible = DialogueCondition.holds(condition, Game.dialogue) != hides
	var bodies: Array[Node] = what.find_children("*", "CollisionObject3D", true, false)
	bodies.append(what)
	for node: Node in bodies:
		var body: CollisionObject3D = node as CollisionObject3D
		if body == null:
			continue
		if not _layers.has(body):
			_layers[body] = body.collision_layer
		body.collision_layer = _layers[body] if what.visible else 0
