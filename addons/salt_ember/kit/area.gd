@tool
class_name SeArea
extends VBoxContainer
## What every area is built on. The dock makes one for each folder of
## [code]areas/[/code] and calls [method setup] and [method register_commands]
## when the plugin starts, so its keys work at once. Its controls are built the
## first time it is shown ([method _build]) and filled by [method _refresh],
## which runs only while the area is on screen: a change that happens while it
## is hidden is remembered until it is shown.
##
## A subclass also declares [code]ORDER[/code], [code]TITLE[/code] and
## [code]ICON[/code] constants (see [SeAreaRegistry]).

var services: SeServices

var _built: bool = false
var _stale: bool = true
var _queued: bool = false


func setup(shared: SeServices) -> void:
	services = shared
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	services.workspace.changed.connect(mark_stale)
	services.catalog.cleared.connect(mark_stale)
	services.documents.changed.connect(mark_stale)


## Adds the area's commands. Runs when the plugin starts, before the area is
## built, so a command must not need the area's controls to exist.
func register_commands(_commands: SeCommands) -> void:
	pass


## The dock has put this area on screen.
func open() -> void:
	if not _built:
		_built = true
		_build()
	_refresh_if_stale()


## Something the area shows has changed.
func mark_stale() -> void:
	_stale = true
	if _built and not _queued and is_visible_in_tree():
		# Several signals often arrive together: refresh once for all of them.
		_queued = true
		_refresh_if_stale.call_deferred()


func is_built() -> bool:
	return _built


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _stale and _built and is_visible_in_tree():
		mark_stale()


## Makes the area's controls. Runs once.
func _build() -> void:
	pass


## Fills the controls from [member services].
func _refresh() -> void:
	pass


func _refresh_if_stale() -> void:
	_queued = false
	if not _stale or not _built:
		return
	_stale = false
	var started: int = SePerf.start()
	_refresh()
	SePerf.report("area refresh", started)
