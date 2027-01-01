class_name PictureDetail
extends RefCounted
## How much of the world is drawn, from the player's [GameSettings] (#714):
## the suns' shadows, the paths' small stones' shadows and how far away small
## pieces of the island are still drawn; and since #928 the lamps' shadows, how
## far the grass grows and how finely the effects are worked out. Each part of the world asks here as
## it is made, and [method apply] tells whatever is already made when a
## setting changes, so the change shows at once.

## The group of what is drawn by its size and distance (an [IslandPiece]):
## [method apply] calls its [code]apply_draw_distance()[/code].
const DISTANT_GROUP: StringName = &"drawn_by_distance"
## The group of the paths' pebbles and stepping stones ([PathStones]).
const SMALL_STONES_GROUP: StringName = &"small_stones"
## The group of the batches of stones drawn out to a distance by their size
## ([method draw_stones]).
const STONES_GROUP: StringName = &"stones_by_distance"
## How far each of [constant GameSettings.SHADOW_LEVELS] reaches, as a share
## of the distance its scene set.
const SHADOW_REACH: PackedFloat32Array = [1.0, 0.6, 0.4, 0.0]
## The sharpest shadow map below High, in pixels a side.
const LOWER_SHADOW_MAP: int = 4096
## For each of [constant GameSettings.DRAW_DISTANCES]: how far away a piece is
## still drawn, in metres for each metre of its size. So the smallest go
## first, and a cliff is drawn as far as the eye can see.
const DRAW_REACH: PackedFloat32Array = [400.0, 200.0, 110.0]
## A piece fades out over this share of its draw distance, rather than popping.
const FADE: float = 0.13
## The group of lamps (or whole [Lantern]s) that keep their shadow whatever the
## setting ([method shade_lamp]): it is part of the story, or without it they
## would shine through a floor into a room that has to be dark.
const KEEPS_SHADOW_GROUP: StringName = &"keeps_shadow"
## The group of lamps that sit where another shadowed lamp already does: their shadow
## is drawn only with Shadows on High, as each costs the whole room again (#1060).
const SECOND_SHADOW_GROUP: StringName = &"second_shadow"
## A room whose lamps draw their shadows the cheaper way (two views round, not six)
## below Shadows: High (#1060).
const CHEAP_SHADOW_ROOM_GROUP: StringName = &"cheap_shadow_room"
## A lamp in such a room that keeps all six: the cheaper way stripes a wall it lights.
const CUBE_SHADOW_GROUP: StringName = &"cube_shadow"
## Where such a lamp keeps the way its scene made it draw its shadow.
const _LAMP_WAY: StringName = &"lamp_shadow_way_as_made"
## The group of things told, by [code]shut_out_lamps()[/code], when lamps have
## taken up or lost their shadows: a room under others, which a lamp with no
## shadow would shine into through the floor.
const MINDS_LAMPS_GROUP: StringName = &"minds_lamps"
## How far off grass grows for each of [constant GameSettings.GRASS_REACHES], as
## a share of what each [IslandGrass] was made with.
const GRASS_SHARE: PackedFloat32Array = [1.0, 0.7, 0.45]
## With reduced effects: the size of the grid the air's fog is worked out on
## (64 in full), and how many pixels a model may stray before a simpler
## version of it is drawn (1 in full).
const REDUCED_FOG: Vector2i = Vector2i(40, 40)
const REDUCED_MODEL_PIXELS: float = 2.0
## Where a lamp keeps whether its scene made it with a shadow.
const _LAMP_MADE: StringName = &"lamp_shadow_as_made"
## Where a sun keeps its shadow as its scene made it: whether it casts one,
## how far, and its bands (as a [Vector3]).
const _MADE: StringName = &"shadow_as_made"
## Where a batch of stones keeps how big its stones are, in metres.
const _STONE_SIZE: StringName = &"stone_size"

## The effects level last given to the renderer, which starts in full.
static var _effects_given: int = 0


## Puts the settings into everything made so far: the shadow map, every sun and
## lamp, the grass, the effects, the small stones and the pieces drawn by distance.
static func apply() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var depth_16: bool = ProjectSettings.get_setting(
			"rendering/lights_and_shadows/directional_shadow/16_bits", true)
	RenderingServer.directional_shadow_atlas_set_size(shadow_map(), depth_16)
	for node: Node in tree.root.find_children("*", "DirectionalLight3D", true, false):
		shade_sun(node as DirectionalLight3D)
	for kind: String in ["OmniLight3D", "SpotLight3D"]:
		for node: Node in tree.root.find_children("*", kind, true, false):
			shade_lamp(node as Light3D)
	tree.call_group(MINDS_LAMPS_GROUP, &"shut_out_lamps")
	tree.call_group(IslandGrass.GROUP, &"apply_reach")
	_give_effects(tree.root)
	tree.set_group(SMALL_STONES_GROUP, &"cast_shadow", stone_casting())
	tree.call_group(DISTANT_GROUP, &"apply_draw_distance")
	for node: Node in tree.get_nodes_in_group(STONES_GROUP):
		_draw_batch(node as GeometryInstance3D)


## For a node coming into the game ([WindowToggle] hears of every one): a sun
## or a lamp takes the shadow setting as it arrives.
static func meet(node: Node) -> void:
	var light: Light3D = node as Light3D
	if light == null:
		return
	if light is DirectionalLight3D:
		shade_sun(light as DirectionalLight3D)
	else:
		shade_lamp(light)


## Gives [param lamp] the shadow the setting asks for, or its own back. Only a
## lamp that is part of a scene is touched: one made by a script stages a moment
## (somebody's shape against a storm window) and keeps its shadow, and so does
## one in [constant KEEPS_SHADOW_GROUP].
static func shade_lamp(lamp: Light3D) -> void:
	if lamp.owner == null:
		return
	# How it draws a shadow is another matter from whether it keeps one.
	_pick_shadow_way(lamp as OmniLight3D)
	if lamp.is_in_group(KEEPS_SHADOW_GROUP):
		return
	if not lamp.has_meta(_LAMP_MADE):
		lamp.set_meta(_LAMP_MADE, lamp.shadow_enabled)
	if made_with_shadow(lamp):
		lamp.shadow_enabled = GameSettings.lamp_shadows() and (GameSettings.shadow_level() == 0 \
				or not lamp.is_in_group(SECOND_SHADOW_GROUP))


static func _pick_shadow_way(lamp: OmniLight3D) -> void:
	if lamp == null or lamp.is_in_group(CUBE_SHADOW_GROUP):
		return
	var above: Node = lamp.get_parent()
	while above != null and not above.is_in_group(CHEAP_SHADOW_ROOM_GROUP):
		if above.is_in_group(CUBE_SHADOW_GROUP):
			return
		above = above.get_parent()
	if above == null:
		return
	if not lamp.has_meta(_LAMP_WAY):
		lamp.set_meta(_LAMP_WAY, lamp.omni_shadow_mode)
	var made: OmniLight3D.ShadowMode = lamp.get_meta(_LAMP_WAY)
	lamp.omni_shadow_mode = made if GameSettings.shadow_level() == 0 \
			else OmniLight3D.SHADOW_DUAL_PARABOLOID


## Makes [param lamp] one that casts a shadow or not, for a script that decides
## it after the lamp has arrived. The setting still has the last word.
static func make_lamp(lamp: Light3D, casts: bool) -> void:
	lamp.shadow_enabled = casts
	if lamp.has_meta(_LAMP_MADE):
		lamp.set_meta(_LAMP_MADE, casts)
	shade_lamp(lamp)


## Whether [param lamp] was made to cast a shadow, whatever the setting has done
## to it since.
static func made_with_shadow(lamp: Light3D) -> bool:
	return lamp.get_meta(_LAMP_MADE, lamp.shadow_enabled)


## How far off the grass grows, as a share of what it was made with.
static func grass_share() -> float:
	return GRASS_SHARE[GameSettings.grass()]


## Gives [param sun] the shadow the setting asks for. The first time it is
## seen it keeps how its scene made it: High reaches as far as that, and the
## lower levels scale down from it. Its shadow is never drawn in more than two
## bands from near to far: four drew much of the island over again for edges
## hardly any crisper (#1215). A sun made without a shadow is left alone.
static func shade_sun(sun: DirectionalLight3D) -> void:
	if not sun.has_meta(_MADE):
		sun.set_meta(_MADE, Vector3(1.0 if sun.shadow_enabled else 0.0,
				sun.directional_shadow_max_distance, sun.directional_shadow_mode))
	var made: Vector3 = sun.get_meta(_MADE)
	if made.x == 0.0:
		return
	var level: int = GameSettings.shadow_level()
	var reach: float = SHADOW_REACH[level]
	sun.shadow_enabled = reach > 0.0
	sun.directional_shadow_max_distance = made.y * maxf(reach, 0.01)
	var bands: DirectionalLight3D.ShadowMode = int(made.z) as DirectionalLight3D.ShadowMode
	if bands == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS:
		bands = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_mode = bands


## How many pixels a side the suns' shadow map is: the project's at High,
## no more than [constant LOWER_SHADOW_MAP] below it.
static func shadow_map() -> int:
	var made: int = ProjectSettings.get_setting(
			"rendering/lights_and_shadows/directional_shadow/size", 4096)
	return made if GameSettings.shadow_level() == 0 else mini(made, LOWER_SHADOW_MAP)


## Whether the small stones cast shadows, as a [GeometryInstance3D] wants it.
static func stone_casting() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if GameSettings.stone_shadows() \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How far from the camera a piece [param size] metres across (its longest
## side) is still drawn, in metres.
static func reach(size: float) -> float:
	return maxf(size, 0.0) * DRAW_REACH[GameSettings.draw_distance()]


## Draws [param stones], a batch of stones about [param size] metres across,
## as far away as the draw distance draws stones that size, now and whenever
## it changes. In the editor they are drawn at any distance.
static func draw_stones(stones: GeometryInstance3D, size: float) -> void:
	stones.set_meta(_STONE_SIZE, size)
	stones.add_to_group(STONES_GROUP)
	_draw_batch(stones)


## Draws [param drawn] out to [param far] metres from the camera, fading over
## the last of it; zero or less draws it at any distance.
static func draw_out_to(drawn: GeometryInstance3D, far: float) -> void:
	drawn.visibility_range_end = maxf(far, 0.0)
	drawn.visibility_range_end_margin = far * FADE if far > 0.0 else 0.0
	drawn.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF \
			if far > 0.0 else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


# The renderer's own quality settings, for every scene at once. Full is what the
# project asks for, so nothing is touched until the setting has been lowered.
static func _give_effects(root: Window) -> void:
	var level: int = GameSettings.effects()
	if level == _effects_given:
		return
	_effects_given = level
	var full: bool = level == 0
	var fog: Vector2i = Vector2i(_project("environment/volumetric_fog/volume_size", 64),
			_project("environment/volumetric_fog/volume_depth", 64)) if full else REDUCED_FOG
	RenderingServer.environment_set_volumetric_fog_volume_size(fog.x, fog.y)
	var shading: int = _project("environment/ssao/quality", 2) if full \
			else RenderingServer.ENV_SSAO_QUALITY_VERY_LOW
	RenderingServer.environment_set_ssao_quality(
			shading as RenderingServer.EnvironmentSSAOQuality, true, 0.5, 2, 50.0, 300.0)
	var bounce: int = _project("environment/ssil/quality", 2) if full \
			else RenderingServer.ENV_SSIL_QUALITY_VERY_LOW
	RenderingServer.environment_set_ssil_quality(
			bounce as RenderingServer.EnvironmentSSILQuality, true, 0.5, 4, 50.0, 300.0)
	# The shadows' soft edges are left alone: any coarser and they break up into
	# dots, which FSR then sharpens.
	root.mesh_lod_threshold = 1.0 if full else REDUCED_MODEL_PIXELS


static func _project(setting: String, fallback: int) -> int:
	return ProjectSettings.get_setting("rendering/" + setting, fallback)


# Godot measures a draw distance from the middle of the batch's box, so the
# distance from there to its farthest corner (across, along and up) is
# added, and the fade starts only beyond that: stones at your feet never go
# because the batch they are in stretches or climbs away.
static func _draw_batch(stones: GeometryInstance3D) -> void:
	if stones == null or Engine.is_editor_hint():
		return
	var size: float = stones.get_meta(_STONE_SIZE, 0.0)
	var box: AABB = stones.get_aabb()
	var corner: float = (box.size * stones.global_basis.get_scale().abs()).length() * 0.5 \
			if stones.is_inside_tree() else box.size.length() * 0.5
	draw_out_to(stones, (reach(size) + corner) / (1.0 - FADE))
