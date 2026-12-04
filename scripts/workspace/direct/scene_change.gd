@tool
class_name SceneChange
extends RefCounted
## One undoable change to the open scene, as a list of things to do and to undo.
## The workspace builds one ([StageEdits]) and the editor performs it through
## its own undo history; a test performs the same one with a plain [UndoRedo].
## Building one changes nothing.


## One step: set a property, call a method, or keep an object alive for as long
## as the history may need it.
class Step extends RefCounted:
	enum Kind { PROPERTY, METHOD, REFERENCE }

	var kind: Kind
	var object: Object
	## The property or method.
	var name: StringName
	## The property's value, or the method's arguments.
	var args: Array = []


## What the undo history calls it, such as "New shot: Low and wide".
var title: String
## The main node the change adds, if it adds one (a new shot or mark).
var added: Node = null
var does: Array[Step] = []
## Performed in this order, as [UndoRedo] does.
var undoes: Array[Step] = []


func _init(history_title: String) -> void:
	title = history_title


func set_property(object: Object, property: StringName, value: Variant,
		old: Variant) -> void:
	does.append(_step(Step.Kind.PROPERTY, object, property, [value]))
	undoes.append(_step(Step.Kind.PROPERTY, object, property, [old]))


## Adds [param node] to [param parent] as part of the scene owned by
## [param owner]; undoing takes it out again, last added first. A node added by
## a change that is later forgotten is freed with it.
func add_node(parent: Node, node: Node, owner: Node) -> void:
	does.append(_step(Step.Kind.METHOD, parent, &"add_child", [node, true]))
	does.append(_step(Step.Kind.METHOD, node, &"set_owner", [owner]))
	does.append(_step(Step.Kind.REFERENCE, node, &"", []))
	undoes.push_front(_step(Step.Kind.METHOD, parent, &"remove_child", [node]))


func do_method(object: Object, method: StringName, args: Array) -> void:
	does.append(_step(Step.Kind.METHOD, object, method, args))


func undo_method(object: Object, method: StringName, args: Array) -> void:
	undoes.append(_step(Step.Kind.METHOD, object, method, args))


## Performs it on a plain history, as one undo step.
func apply_to(history: UndoRedo) -> void:
	history.create_action(title)
	for step: Step in does:
		match step.kind:
			Step.Kind.PROPERTY:
				history.add_do_property(step.object, step.name, step.args[0])
			Step.Kind.METHOD:
				history.add_do_method(Callable(step.object, step.name).bindv(step.args))
			Step.Kind.REFERENCE:
				history.add_do_reference(step.object)
	for step: Step in undoes:
		match step.kind:
			Step.Kind.PROPERTY:
				history.add_undo_property(step.object, step.name, step.args[0])
			Step.Kind.METHOD:
				history.add_undo_method(Callable(step.object, step.name).bindv(step.args))
			Step.Kind.REFERENCE:
				history.add_undo_reference(step.object)
	history.commit_action()


func _step(kind: Step.Kind, object: Object, name: StringName, args: Array) -> Step:
	var step: Step = Step.new()
	step.kind = kind
	step.object = object
	step.name = name
	step.args = args
	return step
