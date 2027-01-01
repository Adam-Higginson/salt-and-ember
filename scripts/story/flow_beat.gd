class_name FlowBeat
extends RefCounted
## One beat of the new opening, as the [OpeningFlow] chains them: a scene to
## load, what to do to it before it's in the tree ([member prepare]) and once
## it's on screen ([member start]), and the signal that says it's over
## ([member done_signal]). A beat with no scene hasn't been built yet, and
## the flow skips it.

## What the beat is called.
var id: StringName = &""
## The beat's scene. Null while it's not built.
var scene: PackedScene = null
## Called with the new scene's root before it's added to the tree: for
## settings that change how it opens. Optional.
var prepare: Callable = Callable()
## Called with the root once it's in the tree and the screen is coming up:
## this is what starts the beat. Optional.
var start: Callable = Callable()
## The signal on the root that says the beat is over.
var done_signal: StringName = &""
## Which node of the scene has that signal: its root, unless it says.
var done_on: NodePath = ^"."
## Whether the flow waits for [member done_signal] before the next beat. The
## last beat doesn't: the game carries on in it.
var waits: bool = true
## Whether the screen goes white (not black) as this beat hands over.
var leave_white: bool = false
## Whether the sea and wind are heard through the dark as this beat comes in (see
## [SeaAcross]): for one that opens on the same water the last one left.
var sea_across: bool = false
## Whether the scene builds its place behind a loading screen of its own (#1216). The flow
## then hands over to that at once. Its root has a [code]read_ahead[/code] to keep the art
## the flow has read.
var loads_itself: bool = false


## A beat called [param beat_id] whose scene is at [param path]. An empty or
## missing path is a beat that isn't built yet.
static func make(beat_id: StringName, path: String) -> FlowBeat:
	var beat: FlowBeat = FlowBeat.new()
	beat.id = beat_id
	if path != "" and ResourceLoader.exists(path):
		beat.scene = load(path) as PackedScene
	return beat


## Whether the beat has a scene to play.
func is_built() -> bool:
	return scene != null
