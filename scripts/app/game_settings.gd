class_name GameSettings
extends RefCounted
## Sound and screen settings, in one place so the title screen and the pause
## screen can't disagree. They last for one run of the game: nothing is saved.

## The bus every sound ends up on.
const MASTER_BUS: int = 0


## How loud the game is, from 0 to 1. 0 while it's muted.
static func volume() -> float:
	if AudioServer.is_bus_mute(MASTER_BUS):
		return 0.0
	return AudioServer.get_bus_volume_linear(MASTER_BUS)


## Sets how loud the game is, from 0 to 1. 0 mutes it; anything else unmutes.
static func set_volume(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(MASTER_BUS, is_zero_approx(clamped))
	# The level is kept under a mute, so unmuting comes back to it.
	if not is_zero_approx(clamped):
		AudioServer.set_bus_volume_linear(MASTER_BUS, clamped)


## Mutes the game, or brings it back.
static func toggle_sound() -> void:
	AudioServer.set_bus_mute(MASTER_BUS, not AudioServer.is_bus_mute(MASTER_BUS))


static func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return WindowToggle.next_mode(mode) == DisplayServer.WINDOW_MODE_WINDOWED


static func toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(WindowToggle.next_mode(DisplayServer.window_get_mode()))
