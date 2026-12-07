@tool
class_name SeWorldArea
extends SeLazyArea
## World: build up a location. Open one, add characters, props and assets to
## it, see it in other light and weather, and get to the ground's tools. This
## registers the commands; the pages and the work behind them are
## [code]SeWorldPanel[/code]'s, loaded the first time they're wanted (see
## [SeLazyArea]).

const ORDER: int = 50
const TITLE: String = "World"
const ICON: String = "Environment"
const ENTRIES: Array = [
	{"label": "Add characters and props", "icon": "Add"},
	{"label": "Change the light and weather", "icon": "DirectionalLight3D"},
]

const PLACES: StringName = &"places"
const ADD: StringName = &"add"
const LOOK: StringName = &"look"
const CAST: StringName = &"cast"

const PLACE_CENTRE: StringName = &"world.place_centre"
const PLACE_MARK: StringName = &"world.place_mark"
const SHOW_FILE: StringName = &"world.show_file"
const PAINTED_VIEW: StringName = &"world.painted_view"
const PAINTED_HERE: StringName = &"world.painted_here"
const APPLY_LOOK: StringName = &"world.apply_look"
const STOP_PREVIEW: StringName = &"world.stop_preview"
const TERRAIN: StringName = &"world.terrain"
const OPEN_SEA: StringName = &"world.open_sea"
const PREVIEW_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_L
const PANEL: String = "res://addons/salt_ember/areas/world/world_panel.gd"
## Where the sea is: the location with a time of day and weather.
const SEA: String = "res://scenes/prototype/sea.tscn"


func panel_path() -> String:
	return PANEL


func register_commands(commands: SeCommands) -> void:
	commands.add(SeCommand.new(PLACE_CENTRE, "Place at view centre", ask.bind(&"place_centre"))
			.with_icon(&"CenterView").with_tooltip("put it where you're looking")
			.when(panel_says.bind(&"can_place")))
	commands.add(SeCommand.new(PLACE_MARK, "Place at a mark…", ask.bind(&"choose_mark"))
			.with_icon(&"Marker3D").with_tooltip("put it on a named spot")
			.when(panel_says.bind(&"can_place_at_mark")))
	commands.add(SeCommand.new(SHOW_FILE, "Show in FileSystem", ask.bind(&"show_file"))
			.with_icon(&"Filesystem").when(panel_says.bind(&"can_show_file")))
	commands.add(SeCommand.new(PAINTED_VIEW, "Painted look in the 3D view",
			ask.bind(&"toggle_painted_view")).with_icon(&"Environment").with_keys(PREVIEW_KEY)
			.with_tooltip("see the painted look while you build; nothing is saved")
			.when(has_location))
	commands.add(SeCommand.new(PAINTED_HERE, "Painted look in this location",
			ask.bind(&"toggle_painted_here")).with_icon(&"Save").when(has_location))
	commands.add(SeCommand.new(APPLY_LOOK, "Apply to this location", ask.bind(&"apply_look"))
			.with_icon(&"ImportCheck").with_tooltip("make the game use it")
			.when(panel_says.bind(&"can_apply_look")))
	commands.add(SeCommand.new(STOP_PREVIEW, "Stop previewing", ask.bind(&"stop_preview"))
			.with_icon(&"Stop").with_tooltip("show the scene as it is")
			.when(panel_says.bind(&"is_previewing")))
	commands.add(SeCommand.new(TERRAIN, "Terrain tools", ask.bind(&"open_terrain"))
			.with_icon(&"HeightMapShape3D").with_tooltip("sculpt and paint the ground")
			.when(has_location))
	commands.add(SeCommand.new(OPEN_SEA, "Open the sea", _open_sea)
			.with_icon(&"PackedScene").with_tooltip("the location with weather and a time of day"))


## Whether there is an open location to work on.
func has_location() -> bool:
	return services.editor.edited_root() != null \
			and not services.editor.edited_scene_path().is_empty()


func _open_sea() -> void:
	services.open_location(SEA)
