@tool
class_name SeLazyArea
extends SeArea
## An area whose own script only registers its commands. Its controls, and the
## work behind them, are a second [SeArea] in a script of its own, made the
## first time it is wanted: when the area is shown, or a command needs it.
## Compiling those scripts takes tenths of a second, which editor start-up
## shouldn't pay. So a subclass must not name that script's class, or anything
## only it uses: Godot would compile them with the area.
##
## A command's [code]when[/code] must work before the panel is made, from keys
## and from other areas: ask the services, not the panel.

## The panel doing the work, or null until it is wanted.
var panel: SeArea = null


func setup(shared: SeServices) -> void:
	super(shared)
	# So a panel that wants the whole height can take it.
	size_flags_vertical = Control.SIZE_EXPAND_FILL


## The path of the panel's script.
func panel_path() -> String:
	return ""


func open() -> void:
	loaded().open()


func is_built() -> bool:
	return panel != null and panel.is_built()


## The panel, made now if this is the first time it's wanted.
func loaded() -> SeArea:
	if panel == null:
		var started: int = SePerf.start()
		var script: GDScript = load(panel_path()) as GDScript
		panel = script.new()
		panel.name = "Panel"
		panel.setup(services)
		add_child(panel)
		SePerf.report("%s panel load" % String(name).to_lower(), started)
	return panel


## Calls [param method] of the panel, made now if need be.
func ask(method: StringName) -> void:
	loaded().call(method)


## A command's condition that only the panel knows: false while it isn't made.
func panel_says(method: StringName) -> bool:
	if panel == null:
		return false
	var yes: bool = panel.call(method)
	return yes
