@tool
class_name WorkspaceNames
extends RefCounted
## Turns ids, file names and node names into plain words, for the editor
## workspace.

## The people the player knows by something other than their name.
const KNOWN_AS: Dictionary[StringName, String] = {
	&"twin": "Your twin",
	&"lantern": "The lantern",
	&"player": "You",
}


## [code]home_waters[/code] and [code]OverYourShoulder[/code] as plain words:
## "Home waters", "Over your shoulder".
static func words(id: String) -> String:
	var spaced: String = id.to_snake_case().replace("_", " ").strip_edges()
	if spaced.is_empty():
		return ""
	return spaced[0].to_upper() + spaced.substr(1)


## What to call the speaker [param id] as the player knows them.
## [param display_name] is their name from data/people, if there is one.
static func person(id: StringName, display_name: String = "") -> String:
	if KNOWN_AS.has(id):
		return KNOWN_AS[id]
	return display_name if not display_name.is_empty() else words(String(id))
