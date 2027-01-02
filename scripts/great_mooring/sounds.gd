extends RefCounted
## What the dungeon sounds like: each recording, and a bundled one to use in its
## place where the private art isn't there. Keep paths literal for ExportList.

const SETS: Dictionary[StringName, Array] = {
	&"deep_tone": ["res://assets/third_party/elevenlabs/mooring/deep_tone.ogg",
			"res://assets/audio/grave/deep_water.ogg"],
	&"hall_tone": ["res://assets/third_party/elevenlabs/mooring/hall_tone.ogg",
			"res://assets/audio/grave/deep_water.ogg"],
	&"dread": ["res://assets/audio/grave/deep_dread.ogg", ""],
	&"lapping": ["res://assets/audio/reef/lapping.ogg", ""],
	&"drips": ["res://assets/third_party/elevenlabs/mooring/drips.ogg", ""],
	&"fall": ["res://assets/third_party/elevenlabs/home_stream/waterfall.ogg",
			"res://assets/audio/reef/falls_below.ogg"],
	&"wheel_turns": ["res://assets/third_party/elevenlabs/mooring/wheel_turns.ogg",
			"res://assets/audio/reef/falls_below.ogg"],
	&"channel": ["res://assets/third_party/elevenlabs/mooring/channel.ogg",
			"res://assets/audio/reef/falls_below.ogg"],
	&"hoist_runs": ["res://assets/third_party/elevenlabs/mooring/hoist_runs.ogg",
			"res://assets/audio/ship/hull_creak_3.ogg"],
	&"gate_rises": ["res://assets/third_party/elevenlabs/mooring/gate_rises.ogg",
			"res://assets/audio/ship/lantern_drop.ogg"],
	&"stone_plate": ["res://assets/third_party/elevenlabs/mooring/stone_plate.ogg",
			"res://assets/audio/ship/door_knock_2.ogg"],
	&"valve": ["res://assets/third_party/elevenlabs/mooring/valve.ogg",
			"res://assets/audio/combat/impactTin_medium_000.ogg"],
	&"beam_cracks": ["res://assets/third_party/elevenlabs/mooring/beam_cracks.ogg",
			"res://assets/audio/combat/impactWood_light_002.ogg"],
	&"bridge_falls": ["res://assets/third_party/elevenlabs/mooring/bridge_falls.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"maw_fills": ["res://assets/third_party/elevenlabs/mooring/maw_fills.ogg",
			"res://assets/audio/ship/hull_creak_3.ogg"],
	&"maw_bursts": ["res://assets/third_party/elevenlabs/mooring/maw_bursts.ogg",
			"res://assets/audio/water/pot_dip.wav"],
	&"teeth_rise": ["res://assets/third_party/elevenlabs/mooring/teeth_rise.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"jaws_slam": ["res://assets/third_party/elevenlabs/mooring/jaws_slam.ogg",
			"res://assets/audio/combat/impactMetal_heavy_001.ogg"],
	&"chain_wakes": ["res://assets/third_party/elevenlabs/mooring/chain_wakes.ogg",
			"res://assets/audio/ship/hull_creak_3.ogg"],
	&"stone_drags": ["res://assets/third_party/elevenlabs/mooring/stone_drags.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"lever": ["res://assets/third_party/elevenlabs/mooring/lever.ogg",
			"res://assets/audio/combat/impactWood_light_002.ogg"],
	# The Gullet (#1180).
	&"gullet_jet_warn": ["res://assets/third_party/elevenlabs/gullet/jet_warn.ogg",
			"res://assets/audio/ship/hull_creak_3.ogg"],
	&"gullet_slam_warn": ["res://assets/third_party/elevenlabs/gullet/slam_warn.ogg",
			"res://assets/audio/ship/hull_creak_1.ogg"],
	&"gullet_sweep_warn": ["res://assets/third_party/elevenlabs/gullet/sweep_warn.ogg",
			"res://assets/audio/ship/hull_creak_4.ogg"],
	&"gullet_drinks_warn": ["res://assets/third_party/elevenlabs/gullet/drinks_warn.ogg",
			"res://assets/audio/grave/deep_water.ogg"],
	&"gullet_drinks": ["res://assets/third_party/elevenlabs/gullet/drinks.ogg",
			"res://assets/audio/reef/falls_below.ogg"],
	&"gullet_loosens": ["res://assets/third_party/elevenlabs/gullet/loosens.ogg",
			"res://assets/audio/ship/hull_creak_1.ogg"],
	&"gullet_hurt_2": ["res://assets/third_party/elevenlabs/gullet/hurt_2.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"gullet_surface": ["res://assets/third_party/elevenlabs/gullet/surface.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"gullet_slam": ["res://assets/third_party/elevenlabs/gullet/slam.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"gullet_sweep": ["res://assets/third_party/elevenlabs/gullet/sweep.ogg",
			"res://assets/audio/grave/stroke.ogg"],
	&"gullet_cut": ["res://assets/third_party/elevenlabs/gullet/cut.ogg",
			"res://assets/audio/combat/impactPunch_medium_001.ogg"],
	&"gullet_splash": ["res://assets/audio/reef/splash_2.wav"],
	&"gullet_strain": ["res://assets/third_party/elevenlabs/gullet/strain.ogg",
			"res://assets/audio/ship/hull_creak_2.ogg"],
	&"gullet_crack_1": ["res://assets/third_party/elevenlabs/gullet/crack_1.ogg",
			"res://assets/audio/combat/impactWood_light_002.ogg"],
	&"gullet_crack_2": ["res://assets/third_party/elevenlabs/gullet/crack_2.ogg",
			"res://assets/audio/combat/impactWood_light_002.ogg"],
	&"gullet_plate_tears": ["res://assets/third_party/elevenlabs/gullet/plate_tears.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"gullet_roar": ["res://assets/third_party/elevenlabs/gullet/roar.ogg",
			"res://assets/audio/ship/bow_groan.ogg"],
	&"gullet_hurt": ["res://assets/third_party/elevenlabs/gullet/hurt.ogg",
			"res://assets/audio/ship/bow_groan.ogg"],
	&"gullet_gasp": ["res://assets/third_party/elevenlabs/gullet/gasp.ogg",
			"res://assets/audio/ship/hull_creak_4.ogg"],
	&"gullet_heave": ["res://assets/third_party/elevenlabs/gullet/heave.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"gullet_sink": ["res://assets/third_party/elevenlabs/gullet/sink.ogg",
			"res://assets/audio/reef/splash_1.wav"],
	&"gullet_wave": ["res://assets/third_party/elevenlabs/gullet/wave.ogg",
			"res://assets/audio/reef/splash_2.wav"],
	&"gullet_eye": ["res://assets/third_party/elevenlabs/gullet/eye.ogg",
			"res://assets/audio/reef/sand_puff.wav"],
}


static func clip(title: StringName) -> AudioStream:
	for path: String in SETS[title]:
		if not path.is_empty() and ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


## The same, going round for ever.
static func loop(title: StringName) -> AudioStream:
	var take: AudioStream = clip(title)
	if take is AudioStreamOggVorbis:
		take = take.duplicate() as AudioStream
		(take as AudioStreamOggVorbis).loop = true
	return take
