class_name StartAtBeat
extends Node
## Put one in a scene, pick a [BeatPreset] in the Inspector, and the scene
## starts at that story moment whenever it runs (F6 included) in a debug
## build: the preset's flags are set, the player stands at its spawn and its
## cutscene plays. It does nothing in a released game, and nothing when
## [member preset] is empty, so it's safe to leave in the scene.
##
## A beat picked with F3 or the console wins over this one: this node stands
## aside for a scene the hub has just started a beat on.
##
## Make it the scene root's first child, so it gets to work before the
## others are ready.

## The moment to start at. Empty does nothing.
@export var preset: BeatPreset = null


func _enter_tree() -> void:
	if not OS.is_debug_build() or preset == null or Engine.is_editor_hint():
		return
	var root: Node = owner if owner != null else get_parent()
	var hub: DebugHub = get_tree().root.get_node_or_null("DebugTools") as DebugHub
	if hub != null and hub.chosen_root_id == root.get_instance_id():
		return
	if hub != null:
		hub.keep_real_save()
	BeatStarter.prepare(preset, root, Game.dialogue, Game.quests)
	root.ready.connect(_settle, CONNECT_ONE_SHOT)


func _settle() -> void:
	var hub: DebugHub = get_tree().root.get_node_or_null("DebugTools") as DebugHub
	if hub == null:
		return
	# A frame later, so every node's own start-up has finished.
	await get_tree().process_frame
	hub.settle(preset)
