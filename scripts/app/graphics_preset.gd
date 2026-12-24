class_name GraphicsPreset
extends RefCounted
## A ready-made set of picture settings (#928): Low, Medium, High or Ultra. One
## press sets every picture row but the frame-rate cap, and nothing else: sound,
## the HUD and fullscreen are never touched.
##
## Which one is in use isn't kept anywhere. It is the one whose settings are all
## in force ([method now]), so changing any row by hand makes it Custom, and a
## player's older saved settings need no converting.

## What the row says when the settings match no preset.
const CUSTOM: String = "Custom"

var name: String = ""
var render_scale: float = 1.0
## By name, as in [GameSettings]' lists.
var shadows: String = ""
var lamp_shadows: bool = true
var stone_shadows: bool = true
var draw_distance: String = ""
var grass: String = ""
var effects: String = ""

static var _all: Array[GraphicsPreset] = []


## Every preset, lightest first. Ultra is the whole picture, as the game was
## made to look.
static func all() -> Array[GraphicsPreset]:
	if _all.is_empty():
		_all = [
			_make("Low", 0.67, "Low", false, false, "Near", "Near", "Reduced"),
			_make("Medium", 1.0, "Medium", true, false, "Medium", "Medium", "Reduced"),
			_make("High", 1.0, "High", true, true, "Far", "Far", "Full"),
			_make("Ultra", 1.5, "High", true, true, "Far", "Far", "Full"),
		]
	return _all


static func named(wanted: String) -> GraphicsPreset:
	for preset: GraphicsPreset in all():
		if preset.name == wanted:
			return preset
	return null


## The preset in use, or null if the settings match none.
static func now() -> GraphicsPreset:
	for preset: GraphicsPreset in all():
		if preset.in_use():
			return preset
	return null


## The preset a new player starts on, from what kind of graphics card draws the
## game: built-in graphics, or none at all, start on the lightest.
static func to_start_on(card: RenderingDevice.DeviceType) -> GraphicsPreset:
	var light: bool = card == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU \
			or card == RenderingDevice.DEVICE_TYPE_CPU
	return named("Low" if light else "High")


## Moves on to the next preset, round to the lightest after the last or from
## Custom, so a step from an unknown place never asks more of the computer.
static func next() -> void:
	var at: int = all().find(now())
	all()[(at + 1) % all().size()].use()


## "Graphics: High", or "Graphics: Custom".
static func text() -> String:
	var preset: GraphicsPreset = now()
	return "Graphics: %s" % (preset.name if preset != null else CUSTOM)


## Puts this preset's settings in force and keeps them.
func use() -> void:
	GameSettings.use_preset(self)


## Whether every setting it covers is as it asks.
func in_use() -> bool:
	return is_equal_approx(GameSettings.render_scale(), render_scale) \
			and GameSettings.SHADOW_LEVELS[GameSettings.shadow_level()] == shadows \
			and GameSettings.lamp_shadows() == lamp_shadows \
			and GameSettings.stone_shadows() == stone_shadows \
			and GameSettings.DRAW_DISTANCES[GameSettings.draw_distance()] == draw_distance \
			and GameSettings.GRASS_REACHES[GameSettings.grass()] == grass \
			and GameSettings.EFFECT_LEVELS[GameSettings.effects()] == effects


static func _make(called: String, scale: float, sun: String, lamps: bool, stones: bool,
		distance: String, meadow: String, extras: String) -> GraphicsPreset:
	var preset: GraphicsPreset = GraphicsPreset.new()
	preset.name = called
	preset.render_scale = scale
	preset.shadows = sun
	preset.lamp_shadows = lamps
	preset.stone_shadows = stones
	preset.draw_distance = distance
	preset.grass = meadow
	preset.effects = extras
	return preset
