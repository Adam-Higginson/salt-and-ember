# The stylised look: how to tune it

The game uses a warm, painted, anime-styled look with low golden light through windows, glowing lanterns, warm shadows, and characters with soft cel shading, a rim of light and a thin dark outline. This page says where each part of that look lives and which number to turn for each effect. It started with the look-dev cabin (#168).

## Where to try it

Open `scenes/tools/look_dev_cabin.tscn` and press **F6** (run this scene). The buttons at the top left switch, while it runs:

- **Stylised characters**: the heron and the boy drawn with the stylised shader, or as made.
- **Outlines**: the dark outline on or off.
- **Golden cabin light**: the golden-hour cabin, or plain grey studio light that shows the models as they come.

The buttons change a copy of the style, so they never change the saved files. To tune for real, edit the files below in the Inspector: the cabin shows the changes in the editor viewport straight away, without running.

To photograph every shot in every treatment (for comparing before and after):

```bash
C:/Godot/godot_console.exe --path . --resolution 1600x900 res://scenes/tools/look_dev_cabin.tscn -- --capture=C:/somewhere/captures
```

## What lives where

| Part | File | What it is |
|---|---|---|
| Character shading and outline | `data/art/styles/character.tres` (a `CharacterStyle`) | One shared look for every stylised character. |
| The shader behind it | `shaders/stylised_character.gdshader`, `shaders/outline.gdshader` | Set from the style; you don't edit these to tune. |
| Which characters use it | the `style` slot on each `ThirdPartyModel` | Empty draws the model as made. |
| The cabin's light, fog and post-processing | `data/art/environments/golden_cabin.tres` (an `Environment`) | Ambient light, tone mapping, SSAO, glow, volumetric fog. |
| The sun | the `Sun` node in the cabin | Its colour, energy and shadow. |
| The lanterns | `Lanterns/*/Lamp` (light) and `Lanterns/*/Glow` (`PaintedGlow`) | The light they cast, and how their painted glass glows. |

## Turning the dials

### Shadow bands and thresholds

In `character.tres`, group **Shading**:

- **Shadow Threshold** (-1 to 1, default 0.05): where light turns to shadow. 0 puts the edge exactly side-on to the light; raise it to push more of the body into shadow (moodier, stronger shapes), lower it for more light.
- **Bands** (1 to 4, default 1): 1 is two-tone, soft anime. 3 or 4 gives stepped Wind Waker-style shading.
- **Lit Falloff** (0 to 1, default 0.35): how much the lit side still dims as it turns away from the light. 0 is flat cel colour; higher keeps some roundness inside the light.

### Shadow softness

- **Shadow Softness** (in **Shading**, 0 to 0.5, default 0.04): how soft the light/shadow edge is on the character. 0 is a hard cut; about 0.1 is a soft painted edge. It also softens cast shadows falling on characters.
- **Faces take no brush strokes and have their own softer edge** (`face_softness` in the shader, 0.32; #999). The strokes push the edge of the light about, and across a cheek the light grazes they broke into dark blotches that hid the face. It goes by the skin's head and neck bones (`ThirdPartyModel.face_bones`), and reaches every character with a head: on a body following eight bones a point (the Fisherman, Ash, Orrin), where Godot hands a shader the wrong bone numbers, it reads a picture of each vertex's share instead (`ThirdPartyModel.face_shares`, #1033). Faces are also lit from 2 cm out from the skin (`face_shadow_lift`): without that the sun left a fine checker on foreheads and cheeks on Low shadows. It moves a lamp's direction and distance, and so the highlight and rim, as well as the shadow lookup. A head that still speckles itself in a low sun can cast its sun shadow from further off the sun (`sun_shadow_push` in its cast file, in metres; only the Gardener, 0.3, under the hat brim; #1038): the shadow lands where it did, but no longer on anything that close behind the head. Lamps are left alone. And a wet face's highlight is a soft glow (`face_shine_focus`, 12; higher is smaller), not the hard spot the rest of the body has: the hard spot drew a pale upright panel with ruled edges down the forehead, lit by a lamp after rain (#1031). Dry faces keep the spot, which barely shows on them. Wet hair on the head glows softly the same way, as the hard spot lay on it in flat ruled patches. Its glow is narrow (`hair_shine_focus`, 32; higher is narrower), takes mostly the hair's own colour (`hair_shine_tint`, 0.8; a white one read as frost on red hair) and is weaker than the hard spot was (`hair_lock_shine`, 0.65 of `wet_hair_shine`). On the twins, whose hair and scarf are one body mesh, that is the hair on the head, including what hangs on the spring chains: their binds run past the 64 the face mask holds, so on a twin's body the shader counts every bind from 64 up as head. The scarf is left out. Hair that is a mesh or material of its own (named as hair, like Nell's and Jo's) and the twins' hair keep the strokes, as do clothes. Most islanders are one mesh with hair, beard and hat painted in, and those are softened along with the face: telling them apart by colour takes the cheeks, nose and eyes out too.
- For shadows in the room, select the `Sun` and change **Shadow > Blur** (default 0.6): higher is softer. Its **Angular Distance** gives physically soft shadows that grow softer with distance, but costs more.

### Shadow colour

- **Shadow Color** (in **Colour**): what colour the shadow side is lit with, as a share of the light. Warm and a little purple keeps shadows rich; grey gives the flat "just darker" look we're avoiding.

### Base colours

- **Base Tint** (in **Colour**): multiplies every stylised character's own colours. Use it to warm or cool the whole cast together.
- **Ambient Strength** (in **Colour**, 0 to 1): how much of the room's ambient light reaches the characters. Lower leans on the sun and lamps for stronger shapes.
- A single character's colours come from its own texture; to shift one character, use the `tint` on its `ThirdPartyModel`.

### Outline thickness

In `character.tres`, group **Outline**:

- **Outline** (on/off).
- **Outline Thickness** (pixels at 1080p, default 1.6): the line stays this wide on screen near and far.
- **Outline Max Width** (metres, default 0.008): the widest it can be however close the camera, so small details (fingers, beak, buttons) don't get heavy lines in close-ups.
- **Outline Color**: dark brown by default, not black, so it reads as a painted line.

### Rim lighting

In `character.tres`, group **Rim**:

- **Rim Strength** (0 turns it off; default 0.3).
- **Rim Width** (0 to 1): how far in from the silhouette it reaches.
- **Rim Color**: warm cream by default. It only appears where the surface itself faces the light.

The rim brightens the character's own colour; it doesn't lay cream over it. Laid on top, it showed as a pale band down dark clothes wherever a broad panel turned side-on (#682). The thin bright line along the very edge of a character is a different thing: the painted filter's **Character Rim**, on `PaintedLook`.

The small hard highlight (group **Highlight**) is faded on characters shaded as a smooth column (the whole-body Meshy characters). On a column it ran the whole height of the body as a light streak.

### Light intensity

- **The sun:** select `Sun`, then **Light > Energy** (golden default 3.0) and **Color**. While the scene runs, the cabin sets these from its own **Golden Sun Energy / Color** (on the `LookDevCabin` root, group **Sun**), so change those too.
- **The light shafts:** the sun's **Volumetric Fog > Energy** (default 10) makes the beams brighter; the fog itself is in `golden_cabin.tres` under **Volumetric Fog** (Density 0.006: more makes the room hazier, less leaves only the beams).
- **The lanterns:** each `Lamp`'s **Energy** (1.4 to 1.6) and **Range**; the glass's glow is the `Glow` node's **Energy** and **Threshold**.
- **Overall brightness:** `golden_cabin.tres` → **Tonemap > Exposure** (1.25), and **Ambient Light > Energy** (0.7).

### Lights indoors cost their shadows

A light with **Shadow** on redraws its shadow every frame while anything moves within its **Range** (the player breathing, the lantern spirit, a swinging lantern or net, a candle flame), so a room full of shadowed lights is slow even when the lights are cheap. In a two-storey house, a `StoreyLights` node (`scripts/props/storey_lights.gd`) puts out the lamps shut away on the floor the camera isn't on. Nell's cottage has one (`NellsCottage/StoreyLights`).
- **Players can turn lamp shadows off** (#928), and the Low preset does. An omni or spot light in a scene then casts none. If a light's shadow tells the story (somebody's shape at a window), or it would shine through a floor or wall without it (the lantern over Nell's supper table, into the bedroom above), add the light, or the whole lantern, to the group **`keeps_shadow`** in the Node dock and it always casts it. Look at the Low preset to check. A light made by a script keeps its shadow already.
- **Shadows below High are cheaper in Nell's** (#1060). A room in the group **`cheap_shadow_room`** draws each omni lamp's shadow in two views instead of six, and a lamp in **`second_shadow`** (it sits where another shadowed lamp does) casts none. If the cheaper way stripes a wall, add the lamp or its lantern to **`cube_shadow`**. Compare pictures at Medium and High.
- **Adding a light upstairs** (or downstairs) that can't be seen from anywhere on the other floor: add it to the node's **Never Seen From Downstairs** (or **Upstairs**) list in the Inspector. Leave off anything whose glow shows up or down the stairwell, because putting it out is a cut, not a fade. Nell's landing lantern was once switched by whether the stairwell was in view, and the wall it lights beside the kitchen stairs flashed as you turned.
- It leaves everything lit on the stairs, outside the house, and for half a second after the house appears (so its reflection probes see it lit). **Stairwell**, **Floor Height** and **House Bounds** are its other settings; it does nothing in the editor.
- **Anything that moves and casts a shadow keeps every lamp in reach redrawing, for as long as you're in the house.** One gently rocking mug upstairs once kept four lamps busy. Turn **Cast Shadow** off on small moving things; a mug or jar made for the ship also needs **Tip Degrees** and **Slide Metres** at 0 ashore; and tick **Still Light** on a lantern that hangs indoors, so its body swings but its light doesn't. Nets, lantern bodies, steam and sparkles in Nell's are seen to for you.
- **The lamps' shadows share one picture**, cut into places. While the house is shown, `StoreyLights` cuts it into 64 places of one size, enough for every lamp. With Godot's usual mix of large and small places the lamps took them from each other as the camera turned, and shadows all over the room shifted. Below the High shadow setting each place is 512 pixels a side, half as sharp as at High.
- **`IndoorRest`** (in `home_waters.tscn`) stops the islanders' bodies, gulls, leaves and moths animating while you're in Nell's, unless a window shows them. Routines and sounds go on. To rest more scenery, add it to **Outdoors**.
- To check a light belongs on a list, compare pictures from the other floor, up or down the stairwell too, with the light hidden and shown: if nothing changes beyond the usual flicker, it can go on.

### Bloom intensity

In `golden_cabin.tres`, group **Glow**:

- **Intensity** (default 0.3): how strong the bloom is.
- **HDR Threshold** (default 1.6): how bright something must be before it blooms. Raise it so only lanterns and the window glow; lower it and sunlit coats start to glow too.
- **Bloom** (default 0.02): a haze over everything; keep it near 0 for a crisp picture.

## The painted dusk (home waters, the opening)

Home waters has its own sky, grade and sea; the rest of the game is untouched. Try it with F6 on `scenes/prototype/intro/home_waters.tscn`.

| Part | File | Dials |
|---|---|---|
| The sky: gradient, sun, 3D painted clouds | `shaders/painted_sky.gdshader`, set in `data/art/skies/home_dusk_sky.tres` | Groups in the Inspector: *Sun* (disc, warm glow), *Sky Colors* (orange horizon on the sun's side, rose away), *Cumulus* (heights, cover, patchiness, density, size, wind), *Cumulus Light* (steps, Beer's law absorption, powder, silver lining, ambient, light gain), *Cloud Paint* (band count and softness, the four light colours, edge crispness), *Streaks* (high stratus), *Painted Finish* (ragged edges, canvas weave). |
| The grade, fog, glow | `data/art/environments/home_dusk.tres` | Ambient (a cool blue-violet; the warm light comes only from the `Sun`), Tonemap (AgX), Adjustments (saturation 1.2, contrast 1.12 and the colour ramp), Fog (thin indigo, density 0.0012, so the buoy stays readable, warmed towards the sun by `fog_sun_scatter` 0.12: see *Haze and far islands* below), Glow (threshold 1.8). |
| The sea | `assets/placeholder/materials/water_dusk.tres` (shader `shaders/water_clear.gdshader`; the body shared with the night sea is `shaders/water.gdshaderinc`) | `deep_color` (navy), `paint_waves` (+ length, speed: short peaked wave strokes), `reflection_bands` and `reflection_floor` (painted steps on the wave faces, and how much sky near faces still catch), `glitter` and `sun_path` (+ width, colour: the orange column of sun), `sky_clouds` (stand-in clouds in the reflection), `sky_specular` (Godot's own reflection, 0 here: the shader paints it), `far_blend`, `foam_crisp`, and the sky colours/sun direction it mirrors. |
| Painted picture | the `PaintedLook` node, `keep_scene_grade` on | `haze_color` (dusky violet), `haze_strength` (0.1: more washed the picture out), the near haze; the long-range one is in *The sea meets the sky* below. With `keep_scene_grade` it leaves tone mapping, saturation and glow to the Environment, so the scene is graded once. |
| Lamp halos | `Halo` on the hanging lantern in `scenes/props/home/lamp_post.tscn` (it swings with it), material `assets/placeholder/materials/lamp_halo.tres` | The material's colour alpha (strength) and the quad's size. |

The sun's direction is read from the `Sun` node by the sky, but the water can't read it: if you turn the `Sun`, change *Sky Sun Direction* in `water_dusk.tres` (and *Sun Direction* on the spray's dab, piece, mist and drop materials in `sea_spray.tscn`, and on the wake's material in `boat_wake.tscn`) to match. The night materials (`water.tres`) leave every dusk dial at 0, so the Grave and the ship's sea look as before.

The look (#247, third pass) is matched to a repaint of our own frame: a cool, dark world with warm focal points. Deep navy and indigo sea with violet-lit wave strokes; a vivid orange-gold sun path straight down the water; a purple sky with big soft cumulus, coral and orange on the sun side and violet underneath; a glowing orange horizon band; lanterns that really glow. Warm colour is saved for the sun, its path, the horizon, sunlit clouds and lamps.

The clouds are raymarched (see *Raymarching* and *Beer's law* in `docs/godot-notes.md`), then painted: the light is cut into four soft bands and the outline is cut sharp and roughened with brush noise. If they look too busy, lower *Cloud Cover* or raise *Band Softness*; for fatter lit sides, raise *Light Gain* or lower *Light Absorption*.

Cost (measured with the viewport's GPU timer on an RTX 4090 at 1920x1080, `march_steps` 18, `light_steps` 3): about 1.70 ms a frame with the cumulus, 1.65 ms without, so about 0.06 ms for the clouds. A mid-range card is perhaps eight times slower, about 0.5 ms. They are drawn at half resolution, rays below the horizon or past `cloud_far` stop at once, a ray stops once the cloud is solid, and the ambient cube map (Incremental, 128 px) uses half the steps and one sun step. Lower `march_steps` first if a machine struggles.

### Waves, spray, see-through water and fish

The dusk sea has peaked waves with painted foam caps, foam hugging everything that stands in it, shaped splashes off the crests and round the jetty piles, a wake behind the rowboat, water you can see a little way into, and a few shoals of fish under the boat. The night seas (the Grave, the ship's sea) are untouched: their swell has no peaks, and they keep the opaque water shader.

| Part | File | Dials |
|---|---|---|
| The waves | `data/sea/dusk_swell.tres` (four `WaveLayer`s) | Each layer's **Peak** (0 to 1; 0 is the old gentle shape): how pointed its crests are. Ours: the 60 m swell 0.12, the 16 m waves you see 0.4, a 10.5 m cross sea 0.22, a 6 m chop 0.1. Keep the peaks added up under 1, or crests fold where they meet. The rowboat rides these same numbers. |
| Foam caps | `water_dusk.tres` | `crest_paint` (0.8; 0 is off), `crest_foam_from` (0.55: how pointed a crest must be; lower foams more), `crest_softness` (0.12: the cap's edge), `crest_sun` (0.6: how much the caps catch the sun's colour). |
| Wave backs | `water_dusk.tres` | `self_shade` (0.85): a steep wave's back mirrors the dark sea in front of it rather than the bright sky. `fresnel_power` is 5.5 here, so the near water stays navy. |
| See-through | `water_dusk.tres`, shader `shaders/water_clear.gdshader` | `clarity` (0.85: how see-through looking down; 0 is opaque-looking), `clear_depth` (1.6 m) and `clear_tint`: after that many metres of water, light is tinted by that colour (Beer-Lambert), so things fade to navy with depth. `refraction` (0.02) bends them with the waves. |
| Contact foam (#259) | `water_dusk.tres` (only in `water_clear.gdshader`) | `edge_foam` (1; 0 is off), `edge_foam_width` (0.6 m: how far from a pile, the hull, a rock or the shore the band reaches), `edge_foam_swell` (0.6: how much wider it grows as a wave lifts the water), `edge_foam_sun` (0.8: how much of the sun's colour it catches on the sunny side). |
| Splashes (#259) | `Splashes` under `SeaSpray` in `scenes/prototype/weather/sea_spray.tscn` (`SeaSplashes`, shapes `scripts/sea/splash_meshes.gd`, shaders `splash_piece.gdshader` and `splash_sprite.gdshader`) | On the node: `crest_from` (0.5: how sharp a crest must be to throw a sheet; `lip_above` more and it's a curling lip), `post_from` (0.12 m: how high the water must climb a pile to throw a crown), `try_seconds`, `crest_tries`, `post_tries`, `post_rest`, `piece_sizes`, `drops_per_splash` (5), `mist_sizes`, `gravity`. On the piece material: `lit_color`, `shade_color`, `warm_color`, `rim` (the bright eaten edge), `erode_scale` and `top_first` (how it wears away). On the mist and drop materials: `strength`, `softness`, `stretch`, `glint`. |
| Fine spray | `scenes/prototype/weather/sea_spray.tscn` (`SeaSpray`, shader `shaders/sea_spray.gdshader`, dabs `shaders/spray_drop.gdshader`) | Now only a light dusting (96 dabs, smaller). On the process material: `crest_from` (0.42), `bursts`, `lift`, `blow`, `sizes`, `post_from`. On the node: `radius` round the boat, `posts` (the jetty piles, world x and z, set in `home_waters.tscn` and handed on to `Splashes`) and `wind`. On the dab material: `cool_color`, `warm_color` and `strength`. |
| Wake and bow wave (#259) | `BoatWake` under `Rowboat` in `home_waters.tscn` (`scenes/prototype/weather/boat_wake.tscn`, shader `shaders/wake_foam.gdshader`) | On the node: `seconds` (3.5: how long foam lasts, so how long the trail is at a given speed), `spacing`, `half_width` (at the stern), `spread` (0.33: how fast it opens into a V, metres of half-width per metre behind) and `age_spread`, `still_speed` and `full_speed` (how fast before there's any wake, and when it's at full strength), `bow_from` (when the bow wave starts). On the material: `foam_color`, `opacity`. |
| Fish | `scenes/prototype/weather/sea_shoal.tscn` (`SeaShoal`, shader `shaders/fish.gdshader`) | `shoals` (3) of `fish_per_shoal` (8), `anchors` (the rowboat twice and the jetty, in `home_waters.tscn`), `roam`, `speed`, `depth` (1 m), `fish_length`, `scatter_within` (how close the oars must dip to send them darting). The material's `glow` (0.35) keeps them readable through the dark water. |

The see-through water reads the screen, so Godot draws it after everything solid. Two consequences: PaintedLook's brush filter (drawn first of the see-through things) no longer paints the water, which is painted by its own shader; and things under the water are the solid picture dimmed and tinted, so the water writes its own depth for the spray and halos to sort against it. The sea plane in home waters is finer than elsewhere (a 1.2 m grid, 400 by 400) so the shorter waves keep their peaks.

Cost (GPU timer, RTX 4090, 1920x1080, the camera behind the boat): about 1.44 to 1.54 ms a frame with all of it, 1.46 ms with the old opaque sea, coarse grid and no spray or fish, so the difference is within the timer's noise, under about 0.1 ms.

### Contact foam, splashes and the wake (#259)

The splashes are drawn as shapes, not flecks. Three things do it:

- **Contact foam.** Wherever the water meets something solid, a painted band of foam hugs it. The water already reads the depth picture to see through itself; it also asks how far away the solid thing behind it is, at its own pixel and at six round it (about half a band's width away), and takes the nearest. Near that gap the water foams: the band widens as a crest lifts the water up the pile, its edge is broken by a slow noise, a thin second line pulses out from it, and the side facing the sun catches the sun's colour. It works for anything drawn solid: the piles, the boat's hull, the rocks and the island's shore, even the splash pieces' feet. A spot that sees something nearer the camera than the water (the boat's side in front of it) is skipped, so there's no halo behind things. It's only in the clear water; the night sea has none.
- **Splashes.** A few times a second `SeaSplashes` tries a couple of spots round the boat and a pile: a crest sharp enough throws up a sheet (or, sharper still, a curling lip), and water climbing a pile throws up a crown round it. Each is one shaped mesh that shoots up, rides the water it came from, and wears away by alpha erosion (see `docs/godot-notes.md`), with a soft puff of mist at its foot and five big drops. Roughly one crest splash and one pile crown a second near the jetty.
- **The wake.** A ribbon of foam along the path the stern has just taken that opens into a V behind the stern, like a boat's real wake but painted: two soft, noise-broken arms in the foam caps' warm off-white and a faint churned line down the middle. It dims and fades over 3.5 seconds, so the far end melts into the water, and it's longer the faster you row. Two little curls either side of the stem grow with speed (the bow wave). The shader puts every vertex on the waves, so the foam rides the swell.

**Wind.** `SeaSpray.wind` (a gentle breeze, 0.7 m/s along +X and 0.3 along -Z, until the shared wind of #257 drives it) is handed to the dabs and to `Splashes` every frame: mist drifts with it fully, drops and pieces a little. To hook up the shared wind, set `SeaSpray.wind` from it every frame; nothing else needs changing.

Cost (GPU timer, RTX 4090, 1920x1080, the start of home waters by the jetty, averaged over 600 frames, four runs each): about 1.53 to 1.56 ms a frame with contact foam, splashes and wake, 1.49 to 1.56 ms with them off and the old 320 dabs, so about 0.04 ms, inside the timer's noise. The contact foam is seven extra depth reads per water pixel; the splashes are five small MultiMesh draws placed by the CPU (a handful of wave sums a frame); the wake is one ribbon of a few dozen quads.

### Warm light on the water (#274)

Every lit lamp and window lays a long, wobbly streak of golden light on the dusk sea, broken into dabs by the waves, as in the painting. Nothing is placed on the water: the sea's own shader draws them.

| Part | File | Dials |
|---|---|---|
| Which lights | `LampReflections` (`scenes/prototype/weather/lamp_reflections.tscn`, script `scripts/sea/lamp_reflections.gd`), instanced once in `home_waters.tscn` | It finds, under its parent, every `Lantern`'s light, every `BuoyLamp`'s and every OmniLight3D called `WindowLight`, and hands the water each lit one's position, brightness (its `light_energy`, so the flicker shows) and colour every frame. `tint` (1, 0.8, 0.5) warms each light's own colour for its streak, so the lamps read warmer than the sun. `fade_from` and `fade_to` (6 to 11 m): lights higher than this above the water lose their streak (a window up the hill is mostly hidden from the water by the land). Up to 16 lights. The lantern spirit's glow on the bow pole isn't one of them. |
| How they look | `water_dusk.tres` (only in `water_clear.gdshader`; `lamp_light()` in `water.gdshaderinc`) | `lamp_streaks` (1.4; 0 is off), `lamp_streak_width` (0.06: thinner or wider), `lamp_streak_length` (0.3: how far along the water the streak runs), `lamp_reach` (26 m: how far from its lamp a streak is still half as bright), `lamp_break` (0.85: 0 a smooth column, 1 only broken dabs). |

How it works: every wave face is a little mirror. For each lamp, the shader works out the slope a face at this spot would need to bounce the lamp's light into your eye (the "half-way" direction between the way to the lamp and the way to the eye) and compares it with the slope the water really has there. Seen low across the water, faces nearer and further along the line to the lamp need only a little more tilt, but a step sideways needs a lot, so each reflection draws out into a long thin column towards you, which is how real lamps look on a sea at night. Two matches are mixed: against the big waves alone, a soft short glow; against every ripple, with a tight tolerance along the streak and a loose one across, the dabs: bands of lit faces with dark water between, each dab wider than the glow and tipping from side to side as the ripples pass, so the streak wobbles. The result is cut into three painted steps of brightness, capped short of white so it stays golden, and laid on like paint (it covers some of the violet sky the water mirrored there, instead of adding to it and turning pink). Foam isn't a mirror, so contact foam and wake foam don't carry it.

A lamp put out (`Lantern.lit = false`, which hides its light) loses its streak at once; the buoy's lamp gains one when it's lit. A lantern swinging in the wind moves its streak. The night seas have none of this: the code is inside `CLEAR_WATER`, and a test checks the night water's shader and material have no trace of it.

Cost (GPU timer, RTX 4090, 1920x1080, averaged over 600 to 1200 frames, the streaks switched on and off in turn): about 0.01 to 0.03 ms a frame where streaks show (from the sea, the jetty and the start). Looking away from the lamps it's within the timer's noise there (a toggle that changes nothing moved those cheap 1 ms frames by up to 0.1 ms). Most water is far from most lamps, or has the lamp on the camera's side, and leaves the loop on the first test.

### The sea meets the sky (#542)

These make the horizon soft, and make far things recede and read as painted. The first two take the sky's own horizon colours, so if you change the sky's horizon, change the water with it (a test checks).

| Part | File | Dials |
|---|---|---|
| The far water | `water_dusk.tres` and the four looks in `data/art/evening/` | `horizon_haze_color` and `horizon_haze_color_away` are the sky's `horizon_color` and `horizon_away_color` (a look's `water:` keys beside its `sky:` keys). Between `horizon_haze_start` (250 m) and `horizon_haze_end` (800 m) the water melts into the colour over the horizon that way. `horizon_haze_tint` (1.1, 1, 0.98) is a little warmth to make up for the fog, which cools the far water. Last, between `horizon_fade_start` (350 m) and `horizon_fade_end` (1100 m) the see-through water fades out so the sky itself shows at the edge: fog cools the water but not the sky behind it, so haze alone leaves a line. The `sky_*` colours the water mirrors are its own, a deeper navy than the sky, so the near sea stays deep. |
| Ships and balloons, haze | the `PaintedLook` node, group *Picture* | `haze_far_start` (120 m), `haze_far_end` (900 m) and `haze_far_strength` (0.3; 0 is off) melt far things into the sky behind them: the horizon colour low down, the mid colour higher up. `haze_sky_sun` (the `SkySun` node) keeps the colours following the evening. |
| Ships and balloons, paint | the same node | Small far things need bolder painting than the brush gives. From `paint_far_start` (250 m) to `paint_far_end` (420 m): `paint_far_strokes` (5 px; breaks outlines into strokes), `paint_far_brush` (2.2 times wider dabs) and `paint_far_tone` (0.1; lighter and darker strokes). Off in every other scene. |
| Out of the fog | `through_fog` on each ship in `FarWorld/Ships`; the balloons' shader always | The scene's fog took half their colour at 600 m, so they ignore it and leave the receding to the haze above. |
| Mail balloons | `FarWorld/Marigold` and `Post`, shader `shaders/mail_balloon.gdshader` | Weathered ochre, cream and burgundy; `ochre_led` swaps which leads. A faint lift of their own colour, and the burner's flicker. |

The far island silhouettes are see-through at their edges, so `PaintedLook` never sees them: the scene's fog hazes them, as below.

### Haze and far islands (#275)

| Part | File | Dials |
|---|---|---|
| The haze | `data/art/environments/home_dusk.tres` (the same fog as #247, extended) | `fog_density` 0.0012 (was 0.001): about 9% at the island from 80 m out, 17% at the buoy from the jetty, 55 to 65% at the far islands. `fog_sun_scatter` 0.12 (was 0): the fog takes on the sun's colour looking towards it, so far water and far things warm towards the sun; the near sea barely changes. Unchanged: the indigo `fog_light_color`, `fog_aerial_perspective` 0.5 (the fog takes half its colour from the sky behind), `fog_sky_affect` 0.15, and the height fog. |
| Far islands | `FarIslands` (`scenes/prototype/weather/far_islands.tscn`, script `scripts/sea/far_islands.gd`), instanced once in `home_waters.tscn` | `bearings` (compass degrees, one island each: 300, 18, 74, 212), `distance` (640 to 900 m), `width_range`, `height_range` (22 to 52 m tall), `land_color` (the land before the haze) and `foot_color` (paler, mist on the water), `mist_depth` (3 m: how far under the waterline the mist fades out), `soft_edge` (4 m: the soft fringe over the skyline), `soft_ends` (0.08: how much of each end fades out), `seed_value`. |

The haze is the dusk's own fog, not a new effect: it was thin indigo; now it is a touch thicker, so near, middle and far separate (the island crisp, the buoy and chain a little softer, the far islands half gone), and it warms towards the sun. Volumetric fog wasn't used: it costs more and only reaches so far. PaintedLook's own `haze_strength` is untouched.

Each far island is one upright strip with a painted skyline (a rounded peak to one side and a lower ridge or two running off the other way), built in code from the seed: a few hundred triangles each, unshaded, coloured darker up the hill and paler at the waterline. None of its edges is a line: its vertex colours' alpha fades it out over a soft fringe above the skyline, at both ends, and a few metres under the waterline into the far sea (from high up, as in the hero view, the sea plane ends short of the horizon, and the old opaque sunk foot showed past it as a pale box; a test checks every outer edge is see-through). The scene's fog does the rest: at their distance it covers about half of each in the haze's colour, violet away from the sun and warm towards it. They follow the camera across the water (not up and down), the way the sky does, so however far you row they stay out on the horizon and can't be reached; row out past home waters and the closing fog swallows them, which is the story's islands drifting in the fog. Nothing on them collides.

Cost: within the timer's noise (four meshes of a few hundred triangles; the sun scatter is a few sums per pixel in the fog Godot already draws).

Check it: run `home_waters.tscn`; from the boat at the jetty and rowing out, look back at the island for the streaks under the jetty lamps and the jetty cottage's window. Look out towards the sun for the far island left of it, and behind for the others. Put a lamp out in the Remote tree (`Island/Lamps/Lamp1/LanternHook/Lantern`, untick `lit`) and its streak goes.

### Sea stacks (#275)

Three rocks stand in the sea off the island's south-west shore, like the stacks at the island's foot in the painting: they give the sea scale, frame the hero view on the right, and give the contact foam and the splashes something to hit.

| Part | File | Dials |
|---|---|---|
| The stacks | `SeaStacks` in `home_waters.tscn` (script `scripts/terrain/sea_stacks.gd`), one `SeaStack` child each (`scripts/terrain/sea_stack.gd`) | On each stack: its position, `width` (at the waterline), `height` (above the sea), `seed_value` (a differently broken rock) and `radius` (the wall the boat can't cross; a test checks it clears the rock by `BOAT_ROOM`, 2.5 m). Ours: 9 by 14 m, 6 by 8 m, 4.5 by 5 m. On `SeaStacks`: `splashes` (the `SeaSplashes` it tells where they are). |
| Splashes on them | `SeaSplashes` (under `SeaSpray`) | `rock_tries` (1 a try), `rock_rest` (1.4 s between splashes on one rock), `rock_size` (2.2: how much bigger than a crest's sheet). |

Each stack is a few of the island's own Meshy cliff pieces, drawn in the island's rock shader (`IslandPlants`, so the same warm grey, damp rock at the waterline and grass on the tops): a tall corner piece for its core, two or three shorter faces round it that overlap it, each facing out and all dipping the same way as the island's rock beds, and a boulder or two at the waterline. Everything reaches 5 m under the sea, so the see-through water has faded it to navy before its foot would show. Each `SeaStack` is also a `KeepClear` wall in `HomeWaters.walls`, so the boat stops against it as it does against the island. The splashes pick a spot on a stack's waterline on the side the waves come from, and when the water there is high and climbing (the same rule as a jetty pile) throw up a big sheet off its face. A test keeps every stack (and its wall) at least 10 m clear of the straight row from the jetty to the buoy.

Cost: within the timer's noise (three MultiMesh draws and their shadows; see *The hero view* below).

### The hero view (#276)

`HeroView` (a `Camera3D` in `home_waters.tscn`, not the game's camera) is the frame the island is composed for, like the painting, and the reference for future island passes: from out at sea south-east of the jetty, 25 m up (a little higher than the boat's view, so the green terrace tops show over the rock), looking north-west with a long lens (36 degrees), so the island fills most of the frame without bending. The jetty and the streaks of its lamps lead the eye in from the lower left, the stair path climbs to the summit and the chain, the landmark tree stands on the skyline at the left, and the chain sweeps off to the right over the sea stacks. `tests/scripts/intro/hero_view_test.gd` keeps all of those in the frame (the landmark tree against the sky). To look through it, select it and tick *Preview* in the 3D view.

The sun isn't in the frame: it sets over the buoy, on the jetty's side of the island, so you row out into the sunset; seen from the jetty's side the island is lit warm from behind your right shoulder (the key light, about 40 degrees off the view since #281). The painting has the sun behind the island; that would turn the sunset away from the row to the buoy, so we kept it. The hero view reads as rowing home.

Cost of the whole island pass (#270, against `main`; GPU timer, RTX 4090, 1440x810, 600 frames a view, two runs each, within 0.04 ms of each other): the hero view 1.10 ms (main 0.88), from the sea 1.14 (0.89), the jetty 1.30 (0.85), mid-slope 1.00 (0.68), the jetty cottage's door 1.28 (0.86), a cliff close-up 1.06 (0.83). So about 0.2 to 0.45 ms more a frame, most where the most terrain and plants are close; on a mid-range card perhaps eight times that. The sea stacks are within the timer's noise (0.00 to 0.03 ms, shown and hidden).

### The evening steps down (#298)

The last evening at home starts at a golden sunset on the jetty and steps down to the dusk above, one step per errand done, never on a clock. `EveningLight` (`scripts/intro/evening_light.gd`, scene `scenes/prototype/intro/evening_light.tscn`, instanced once in `home_waters.tscn`) drives it from one number, `evening`: 0 is sunset and 4 is dusk.

| Step | Name | When | The look |
|---|---|---|---|
| 0 | `SUNSET` | the start on the jetty | the sky's sun about 14 degrees up and the key light about 29; gold light on the island, a clear blue-violet sky top and a blue sea catching gold, lamps out |
| 1 | `LOW_SUN` | the first of fish, herbs and chain | a third of the way to dusk |
| 2 | `SINKING` | the second | two-thirds; a few windows glow |
| 3 | `LAST_LIGHT` | the third | nearly dusk; more windows |
| 4 | `DUSK` | the sundown bells | the lamps light one after another from the jetty up the path, and it is the dusk above exactly |

- **Dusk isn't a file.** `EveningLight` reads the scene's own dusk when it starts (the `Sun`, `Fill` and `SkySun` lights, `home_dusk.tres`, the sky's and the sea's materials) and puts it back value for value at step 4. Retune the dusk as before, and the evening follows.
- **The earlier steps** are `EveningLook` resources in `data/art/evening/` (`0_sunset.tres` to `3_last_light.tres`). Each holds only what it changes, keyed `part:property`: `sun`, `fill` and `sky_sun` (the lights), `env` (the Environment), `sky` and `water` (shader parameters), and `grade:colors` (the colour ramp). It also says how lit the lamps and windows are (0 to 1). Edit them in the Inspector. Steps 1 to 3 were made as 35, 65 and 88 percent of the way from the sunset look to dusk, so to retune the whole progression, change `0_sunset.tres` and blend the others again.
- **The sun's direction.** The sea, the spray and the wake paint the sun where the sky does. As `SkySun` sinks, `EveningLight` turns their sun directions by the same amount, so nothing needs matching by hand during the evening. (At dusk the rule in *The painted dusk* still holds.)
- **Easing.** `step_seconds` (6) per step, sine in and out. `lamp_spread` (0.3) is how much of the last step each lamp takes to fade up: lower lights them more one at a time.
- **Trying it.** In a debug build, `]` eases to the next step and `[` jumps back one. For sheets: `tools/capture` with `--vary EveningLight:evening=0,1,2,3,4` shoots every view at each step.
- **The lamps** are every `Lantern` under `Island/Lamps` (`lamps_root`), lit lowest first, so lamps added or moved are picked up by themselves.
- **The windows** are each cottage's glow, three kinds: greybox `Window*` panes with an emissive `StandardMaterial3D` (each cottage gets its own copy, fading towards `unlit_pane`); any shader material in the cottage with a `window_glow` uniform (the Meshy glass, `meshy_prop.gdshader`, as surface overrides) or a `glow` uniform (a pane, `window_pane.gdshader`, #306), scaled in place and put back at dusk; and its `WindowLight`, dimmed with them. The buoy's lamp is never touched: the lantern lights it (#228).

Cost (GPU timer, RTX 4090, 1920x1080, 600 frames each, two runs, the hero view and the jetty): 1.8 to 2.6 ms at sunset, at dusk and while easing between them, all within the timer's noise (the same state measured 0.5 ms apart between runs). At rest it does nothing a frame; while easing it sets about forty material and light values a frame. Sunset is if anything a little cheaper, with the lamps out.

## The voyage print (#1115)
The picture shown at startup, on the loading screens and at Game Over, the logo and the game's icon are all one woodcut, in the inks of the opening legend: navy, cream, amber and purple, flat, with cut edges and a paper grain.

It's joined at 4K from pieces painted one at a time, in `tools/art/voyage_print/pieces/`. To change it, move a piece in `places.json` or paint it again under the same name, then run `py tools/art/voyage_print/print.py` and import. Everything in `assets/voyage/`, and `icon.png`, comes from that: don't edit those by hand.

Game Over and going back to a save show it by night. `shaders/voyage_cover.gdshader` does that from the same picture, and knows where his glass and eyes are, so measure them again if he moves.

## What's not stylised

Only characters get the cel shader and outline. Rooms and props keep their own materials (and so their texture detail), and are drawn into the same palette by the light: the warm sun, the ambient colour, and the tone mapping.

**Our own modelled props are painted too** (Adam, 22 December 2026: nothing of ours should look cleaner than the models we bought). Use a painted model we already have before making one. What we do make comes from `tools/props/`: `kit.py` keeps each part's colour, rubbed edges and dark corners in its vertex colours, and `scripts/art/painted_prop.gd` lays painted brush strokes over them (`shaders/painted_prop.gdshader`, pictures in `assets/placeholder/night/paint/`). Something seen close, like a mug or a tin, gets a painted picture of its own wrapped round it. To change a picture, change its original in `tools/props/originals/` and run `tools/props/paints.py`. To put one in a scene, add a `PaintedModel` node (`scripts/props/painted_model.gd`) and choose its **Model**: it shows in the editor too. The nets, rope, crab pots, hearth, chimney hood, keepsakes, cards, bread table, fish trays, ferns and other small things about the island and Nell's house are built this way by `tools/props/home_props.py` into `assets/placeholder/home_props/`. Nets and cloth blow in the island's shared wind, and so get worse with the storm: set **Wind** on the `PaintedModel` (0 indoors, 1 outside). The model says which parts are loose (`hanging()` in `home_props.py`), and the wind group in `shaders/painted_prop.gdshader` says how far they lean and ripple. Things that hang on a hook use `Swinging` with **Wind Exposed** on. The hydrangeas sway by `shaders/potted_blooms.gdshader`.

## The home island's land (Terrain3D)

The island is a `Terrain3D` node (`scenes/props/home/home_island.tscn`), seen only from the water, so it is built to read from a rowboat. The target is the painting in the island notes: a gently terraced, lived-in coastal hillside on a rocky base, grass dominant and rock as an accent, in warm olive and ochre.

- **The shape** was made from formulas (`HomeIslandShape`, gone since #330; the terrain files are the island now): a steep rocky core (a cone from the summit) with broad, irregular grassy *shoulders* laid over it (`SHOULDERS`: domed, tilted ovals whose edges fall away as a bank or a short cliff; the highest surface wins, so they overlap instead of making rings). A coastal cap brings the land down to the sea in a 4 to 7.5 m cliff with a grassy apron above it, so it stays inside the island's wall. Then shingle coves and the jetty's beach, flat shelves for each cottage (blended over several metres), the path's cut, and last the footings of the pieces that never move: the summit plateau under the mooring's stone ring, a flat pad under each lamp, and the sea floor raised to meet the jetty's piles. Only broad, slow noise bends the outlines and swells the grass; rough ridged detail goes on the cliffs alone. Every building, the jetty, the mooring and the chain keep their positions; the lamps stand at the paths' bends (two moved and two added when the summit flank was re-routed, #306). Change a number, then run `godot_console.exe --headless --path . --script tools/terrain/build_home_island.gd` (add `-- --preview=some.png` for a top-down picture) to sculpt it again. The island is hand-edited in the editor now (#317), so that tool is locked: it refuses to run without `-- --overwrite-hand-edits`, which would wipe the sculpting, painting and the placed trees, rocks, cliffs, props and buildings.
- **The textures** are in `assets/placeholder/textures/terrain/`, in the terrain's order: 0 grass, 1 grey-violet rock, 2 wet rock, 3 shingle, 4 flagstones, 5 worn earth (the paths, since #306). The first four are painted by `tools/terrain/paint_terrain_textures.gd` from seamless noise (run it, then import). The grass is olive, painted as broad soft patches with no fine streaks and a gentle normal map, so it reads as soft tone from the sea, not noise. The rock is a few big, irregular slabs of flat tone with soft strata and faint seams, little fine grain and a half-strength normal map (and `normal` 0.4, a 12 m repeat in the build tool), so it reads as painted planes, not a scan. The flagstones and the drystone wall are painted pictures made for the island (originals in `tools/terrain/originals/`, shrunk to 512; their bumps are read from their own brightness so they line up with the stones). To change one texture's look, edit its colours in the painter; to change how big its repeats are, change `tile` in `build_home_island.gd` (metres per repeat).
- **Which texture goes where** is painted in the terrain files (since #330 there is no paint formula). Slot 5 is worn earth (the paths), 6 the stream bed and 7 the meadow, which looks like grass but is where plants scatter (`IslandMeadow`). Paths, walls and the stream are curves you drag (`Lines` in `home_island.tscn`), each with a Fit ground button that carves and paints the ground to match.
- **Dressing** is the `Lines` curves (`IslandPath`, `IslandWall`, `IslandStream`) and the `Meadow` (`IslandMeadow`); the hydrangea pots at the doors are ordinary nodes under `Objects/Props`. Each prop is dropped onto the ground with `GroundSnap` (below).
- **The waterfalls** are made by the stream: each drop over 0.65 m along `Lines/Stream` hangs a `Waterfall` (`scripts/terrain/waterfall.gd`), so moving the stream moves them. Change how they look with the dials at the top of each shader:

  | What | Shader | Dials |
  |---|---|---|
  | The water in the air: three curtains, sliding by falling time, so it speeds up and tears as it drops | `shaders/waterfall.gdshader` | `fall_rate`, `break_at` (how soon it turns white), `tearing`, `through_light` (sun through it), the three colours |
  | Boiling water and mist at the foot, blown by the wind, with a faint rainbow when the sun is behind you | `shaders/waterfall_mist.gdshader` | `boil`, `mist`, `bow` (0 for no rainbow) |
  | Thrown drops | `shaders/waterfall_drops.gdshader` | `strength` |
  | Foam in the pools, and where the stream spills into the sea | `shaders/stream_water.gdshader` | `foam_colour`, `flow_speed` |
  | Foam on the sea off the last fall (`StreamMouth`) | `shaders/stream_mouth.gdshader` | `opacity`, `spread_speed`; its size is `MOUTH_FOAM` in `stream_water.gd` |

  Where a slab stands in a fall's way (`SpillwayRocks.in_the_way`), `Waterfall.break_on` finds where the water meets it, throws spray there and runs a sheet of water down over the rock into the pool. It needs the real art: without it there is no slab to break on.

  The wet rock beside a fall is a `Decal`; `WET_PAST` in `waterfall.gd` is how far it reaches. All of it is lit by the scene's own sun, so it follows the evening. The strands, foam and wet pictures are ours, made by `tools/textures/make_falling_water.py`: change the recipe, not the pictures. Headless Godot doesn't compile shaders, so look at a change in a window. Cost (RTX 4090, 1600x900, falls switched on and off in turn): roughly 0.5 to 1.1 ms from the mill path, 1.3 to 2.4 ms with the tall fall filling the picture, 0.2 ms or less from out at sea (a busy machine, so take these as ranges). Building the stream takes about 0.3 s longer than it did when the island loads.

  **Their sound** (`scripts/terrain/water_sound.gd`) comes from where the water is: each `Waterfall` has one at its foot, louder, deeper and heard from further the taller it is, and one goes along the rest of the stream beside you, a trickle over the beach. On `Lines/Stream`, `Falls Db` and `Running Db` turn them up and down. The recordings are in the private art, so a checkout without it is silent.
- **The stream's pools** keep themselves tidy. No near grass grows where the water lies (`GrassClearing`s the stream makes from its own shore). Where the ground falls away beside a pool, the water stops there and boulders are piled up to hold it in, as at the mill pond, leaving the mill's race clear (`DAM_BELOW` and the other `DAM_` dials in `stream_water.gd`).
- **Grounding props** (`scripts/terrain/ground_snap.gd`): a `GroundSnap` node, added as a child of any prop, drops its parent onto the terrain (the node in the `ground` group) when the scene starts: its lowest point goes just under the lowest ground under its footprint (`sink`, 0.1 m by default), so no edge hovers on a slope, and `tilt` leans it to the slope (rocks and bushes yes, posts and walls no). Code that places things calls `GroundSnap.drop()` itself. Everything dropped joins the `grounded` group, and `tests/scripts/terrain/home_island_test.gd` checks every member meets the ground, so new props are covered automatically. The fixed pieces (cottages, lamps, jetty, mooring, chain) never move: the terrain is shaped to meet them instead, and a test checks no edge of them hangs over the ground.

## The shared wind (#257)

One wind (`scripts/wind/wind_model.gd`, ticked by the `Wind` autoload) leans everything the same way: a direction that veers slowly (about 0.45 rad from +x towards +z, plus or minus 0.3), a strength (1 is the breeze the scenes were tuned at, 3 a gale) and slow shared gusts (waves of 41 s and 17 s).

- **Who reads it.** Clouds (`painted_sky`, via `wind_travel`, 9.5 m/s at strength 1), palms and grass (`plant_sway`, `grass_blade`), cottage chimney smoke (`WindSmoke`), the lamp-post lanterns (`Swinging.wind_exposed`), rain (`RainEffect.follow_wind`) and the wind streaks. Not the ship galley smoke (it leans from the ship sailing) nor lanterns aboard.
- **Globals.** `wind_direction` (vec2), `wind_strength`, `wind_gust` (0 to 1) and `wind_travel` (vec2, strength-seconds). A shader declares `global uniform ...;`. In script use `WindModel.shared` (`direction()`, `push()`, `gust()`, `velocity()`).
- **Setting it.** `WindModel.shared.set_target(strength, ease_seconds)` eases there: this is how weather (#229, #239) drives it.
- **Wind streaks** (`WindStreaks`, a node in the scene): thin warm-white ribbons round the camera, a few at a time, sometimes with one curl. Tune `density`, `length`, `curl_chance`, `curl_size`, `opacity` and `tint`. They stop in a calm and thin out under a roof.
- **Check it.** Play home waters, set `WindModel.shared.set_target(3.0, 0.0)` and see the smoke, clouds, lanterns, grass and streaks all lean harder the same way.

## Small life on the home island (#258)

One scene, `scenes/prototype/intro/small_life.tscn` (`SmallLife`), instanced once in `home_waters.tscn`, gives the island sparse moving life. It is told the boat, jetty, buoy, cottages and lamps by node path and finds its own spots on them. Everything is greybox, built in code, seeded (`seed_value`, default 258) and uses natural colours only (no purple).

- **Gulls** (`HomeGulls`, `Gull`, `GullPerch` in `scripts/life/`): about nine. Three circle the island on slow loops (radius 24 to 34 m, at least 26 m up and 9 m above the highest ground under the loop, drifting a little downwind, never past 52 m of the island's middle). Six sit on fixed points: two jetty posts, the buoy's rail, two cottage ridges and one lamp post, facing into the wind. When the boat comes within about 5 to 6.5 m a perched gull flies off, circles for 25 to 45 s on a loop 10 m away from the boat and 13 to 17 m above its perch (at least 9 m above the ground under it), so it never sweeps past the camera, and lands again once the boat is more than twice that range away; now and then one hops off by itself. A gull already in range at the start begins in the air. Tune `circlers`, `on_jetty`, `on_buoy`, `on_roofs`, `on_lamps`.
- **Moths** (`Moths`): three per lit lamp, one `MultiMesh`, each wandering round the flame on a sum of sines. A lantern put out (`Lantern.lit = false`) loses them.
- **Dusk motes** (`DuskMotes`): four drifts of three warm glows 0.5 to 1.7 m above gentle grass (picked from `HomeIslandShape`, away from the cottages), blinking slowly. `dusk` (0 to 1) fades them; at 0 they are hidden.
- **Washing** (`WashingLine`): two poles dropped with `GroundSnap` on the jetty cottage's flat shelf on its sea side (seen from the jetty, at least 2.5 m from the path and 4 m from the door), a sagging line and five cloth pieces 0.5 to 0.9 m wide (off-white, faded blue, ochre) that lean downwind (`lean_vector`), more as the shared wind strengthens, with a gust flutter. The spot is `washing_feet` on `SmallLife`, in the jetty cottage's own space; a test keeps it clear of the path and door.
- **Cloud shadows** (`CloudShadows`): three big `Decal`s (60 to 95 m wide, irregular noise-shaped blotches) that slide along `WindModel.shared` at 1.6 m/s per strength unit, riding `wind.travel` so gusts never make them jump, wrapping along the wind and fading at both ends. `darkness` (0.3) is how dark they get. They project through 110 m so they cover sea, land and boat.

Check it: run `home_waters.tscn`, row away from the jetty and watch the gulls settle on the posts; row back and they fly off; look at the lamps for moths; set `WindModel.shared.set_target(3.0, 0.0)` and see the washing and shadows go faster and further the same way as the smoke and grass.

## The home island up close, and green from the sea (#281)

The intro starts on the island at walking height, so it has to hold up from a metre and a half away, and from the sea it has to read as green and wooded like the painting, not as grey rock.

- **Grass you walk through.** Two copies of `IslandGrass` in `home_island.tscn`. `Grass` is the near carpet: a 12-blade tuft every 0.2 m (25 a square metre), full out to 16 m and gone by 38 m. `FarGrass` takes over from 26 to 36 m and reaches 75 m: bigger, sparser tufts (8 blades, 0.55 m tall, one every 0.6 m). Both read the baked grass map (drawn blade by blade since #319, below), so they keep off the paths, the rock, the shingle, the doors, the lamps and the washing line. They grow on any painted grass up to about 40 degrees, thinning to none by 56, so grassy banks aren't bare. To change the density, change `spacing` and `tuft_blades`; to change the reach, change `fade_full`, `fade_gone` and `fade_in`.
- **Clutter where you walk** (`IslandPlanner._place_clutter`): pebbles and tufts along the paths, pebbles at the cliffs' feet and in the coves, driftwood and rope in the coves, and crates, barrels, rope and an oil can by the doors and the jetty. The jetty cottage has a grass garden with a flagstone path to its door.
- **Cliff faces and ledges (#498)** use the home terrain material’s shader override in `shaders/home_terrain.gdshader`. Steep dry slopes show two upright projections of rock, with olive moss on the shoulders. The path, grass and meadow paint still shows through on gentler ground. The stream bed, paving, sand, shingle and wet rock keep their own materials. To change the look of one bank, paint it on the Terrain node. To change the island-wide slope treatment, see the end of `fragment()`. When upgrading Terrain3D or changing its shader features, regenerate the override and carry over `stone_uv` and the final dry slope block.
- **Rock up close** (`island_rock.gdshader`) gives the separate cliff pieces the same warm and cool variation. Grass hangs over the tops and moss follows the ledges. Fine grain and cracks fade out by 10 m.
- **Green bands from the sea.** `HomeIslandPaint.ledge_at` lays a band of grass every 6.5 m of height across the faces up to about 69 degrees, so the terraces read as green bands over rock. They stay at least 4 to 9 m from the paths and the cottages, where you'd see them close and they would look like carpet up a wall.
- **Canopies.** There are seven landmark wind-bent trees instead of four. The first, on the upper-left ridge, is 9.4 m tall and spread 1.4 times wider than the model, about 19 m across. Big trees grow in groves of three to five along the terraces' lips, mostly where they show from the sea, with saplings round their edges, so they read as masses in a thumbnail.
- **The light.** The sun (`Sun` in `home_waters.tscn`) now comes from about 40 degrees off HeroView's line, from its right, 15 degrees up and a little brighter, so it rakes across the sea-facing slopes and they go warm gold. The fill is a little stronger and the ambient light is 0.85. The chain no longer casts a shadow: with the sun behind the camera it laid a dark stripe up the middle of the island.
- **Relief.** Terrain3D tessellation (`tessellation_level` 1 on the `Terrain` node; level 2 cost up to about 1.3 ms at the jetty on a 4090) pushes the ground near the camera up and down by each texture's own height map, 8 cm top to bottom on grass, 25 on rock, 20 on wet rock and 12 on shingle and the path's stones (`relief` in the build tool). It's visual only: the collision and `GroundSnap` still use the plain heightmap.
- **Contact shadow and grime.** SSAO is on in `home_dusk.tres` and barely touches the sunlit faces (`ssao_light_affect` 0.1). `IslandGrime` lays decals: dirt at each cottage's wall foot, worn earth along the paths' edges and moss round the rocks' feet, with pictures painted in code.

Cost: see the PR for #281 (GPU timer, against `main`).

## The home island at walking height (#306)

A second close-up pass, from a ChatGPT art-direction critique of shots taken 1.6 m up and a painted reference of the path (both in the session notes, `island-detail/`). The aim: the climb from the jetty to the cottages reads as a path across a hillside, not a staircase excavated through it.

- **The paths' line** (`PathLine`, `scripts/terrain/path_line.gd`). `HomeIslandShape.paths` are still control points (doors, junctions, bends), but the path you walk is worked out from them: each turn rounded into a level landing (`TURN_RADIUS` 1.8 m, less on short legs, and less again where a steep leg needs its length), long stretches swinging up to `SWING` 0.75 m to each side and back, and each stretch's climb laid out as one earth ramp (up to 12 degrees) or as flights of about `FLIGHT` 4 steps (0.15 m rise on 0.40 m treads, 0.17 on 0.34 where it's steeper, `TALLEST_RISE` 0.21 at worst on the back path) with earthen landings between them that climb at 10 degrees. `HomeIslandShape.lines()` and `walked()` hand the line to everything else (planner, grime, walls, stones).
- **The summit flank re-routed.** Above the fifth cottage the path used to climb straight up a 9 m rock band. It now crosses the terrace south of the bell tower's spot (#301), turns north at a lamp to the foot of the band, turns again and climbs west along a ledge cut into the band, then crosses the summit's grassy cap. Two lamps moved to the new bends and two were added (Lamp14 to Lamp16). The back path from the fourth cottage to the sixth still climbs its band in steep flights: a gentle line there would need a spur of land sculpting first.
- **The cut** (`HomeIslandShape._lay_path`). The walkway is level for `PATH_HALF_WIDTH` 0.85 m either side of the line. Beyond it the ground may rise no steeper than `PATH_BANK` (29 to 36 degrees, with noise) on grass, or the hillside's own slope where that is steeper (rock faces stay rock), and below the path its shoulder rounds over at about 23 degrees. Each stretch of path has its say through its nearest point only (`PATH_STRETCH`); where a zig-zag's stretches pass close, the ground between holds the higher one up. The pieces are sorted into `PATH_CELL` cells so the build stays quick.
- **Paint near the paths** (`HomeIslandPaint`). The path is worn earth (texture 5, `#AB7759` on screen), worn round the mooring's plinth too. Within `NEAR_PATH` 4 to 8 m of a path, rock starts at about 31 degrees and soil shows in pockets from about 24, so there is no grass up a steep bank; further off, the green bands for the sea view are unchanged. A test samples the banks beside the main path for steep grass.
- **Stones** (`PathStones`, `StoneMesh`, `shaders/path_stone.gdshader`). Each step is one to three irregular flat stones with chipped rims, a few sunk at one end, on the line's steps; flat stepping stones half-sunk in the landings; pebbles and grit along the edges and over the track. Real geometry, so they cast shadows and catch the low sun. The stones use the rock texture projected from three sides, worn lighter on top and darker into the ground; their shaded sides are lifted so a flight in shadow still reads.
- **Rock in the banks** (`IslandPlanner._place_bank_rocks`). Where a path cuts a bank that rises more than 1.1 m within a couple of metres and steeper than 34 degrees, a Meshy cliff piece stands in it with its face to the path (`Spot.bank`), so the path runs between real rock rather than smooth painted slopes. They never reach a walkway, a door or a lamp.
- **Walls with a reason** (`IslandDressing._walls_along_paths`). A downhill wall only where the ground falls away more than 0.9 m past the shoulder, and an uphill one (0.5 to 0.75 m) where a bank still rises steeply beside the walkway; none stands on any walkway (`_blocks_a_path`).
- **Meshy buildings and props up close** (`shaders/meshy_prop.gdshader`, `ThirdPartyModel.surface`). Meshy gives one 2048-pixel colour texture per model, so a cottage wall gets about a centimetre a pixel. The shader reads a height from the texture's brightness and uses it for steep parallax (`depth_scale` 0.003, 12 steps, only within `detail_near` 3 to 9 m) and a bump, and adds a fine grain in world space up close. On the cottages (`meshy_building.tres`) it also finds the glass in the texture (dark, bluer than red) and makes it glow warm and uneven (`window_glow`, 1.1). On the jetty, lamp posts and mooring, `meshy_prop.tres` (no glow). The jetty cottage's front window had holes in its glass, so it has a lit pane inside its frame (`BigWindow`, `shaders/window_pane.gdshader`: four by three panes, bars, a curtain, a room warmer low down). The old cream glow quads only show with the greybox now.
- **The landmark trees' crowns** (`TreeCrowns`, `shaders/leaf_card.gdshader`). The Meshy wind-bent tree's painted canopy is cut away (`drop_leaves` in `island_leaf.gdshader`, keeping only its bark) and replaced by cards of painted leaves (a picture drawn in code, cut out by alpha scissor) in 16 clumps found in the canopy by k-means. Each card is lit from its clump's middle outward, so the clump shades as one mass: `under_color` beneath, `body_color` through it, `tip_color` on the lit top, with light through the leaves from behind. The cards sway and flutter in the shared wind.
- **Smaller things.** The wall dirt is earth-coloured and fainter (it read as soot); path wear sits at the new edge; flowers are knee-high (0.35 to 0.7 m, were up to 1.5); the grass texture lost the fine stipple its normal map drew; the rock texture's joints are soft and its planes broader, its bedding running one way; the dusk motes are soft glows, not squares (their picture fades to black, which an added picture adds nothing of).

Cost (the viewport's GPU timer, RTX 4090, 1440x810, the nine walking views; other sessions had the GPU at about 75% while measuring, so these swing by up to 1.5 ms between runs): the jetty landing about 1.4 ms (was 1.0), the hillside views about 2.3 to 3.5 ms (were 1.6 to 2.2). So roughly 0.4 to 1.5 ms more a frame up close, most of it the leaf cards' overdraw and the parallax search; from the hero view the difference is within the noise. If a machine struggles: `depth_steps` on the Meshy materials, `CARDS_PER_POINT` in `TreeCrowns`, and `PEBBLES_PER_METRE` in `PathStones`.

Check it: run `home_waters.tscn` from the title and walk from the jetty up to the summit. The views in the PR's sheets are a views file for `tools/capture/` (the session notes have `walk_views2.json`).


## Things to find and buy (#840)

The blackberry bush, the punnet, the lantern coins, the loaf and the spice packet are our own models, built by `tools/props/forage_props.py` in Blender into `assets/placeholder/households/` (the command is at the top of the script). They are painted in vertex colours: a material named `-vcol` is what makes Godot use them.

- **The bush's leaves** are cards cut from one painted sheet (`bramble_leaves.png`), drawn by `shaders/bramble_leaf.gdshader`. Their normals point out of the bush, so it shades as one soft mass. They cast no shadow, because leaves shading each other came out speckled: an unseen ball (`Shade`) casts it instead.
- **The berries are uneven on purpose:** lopsided, with mixed sizes and ripeness, in ragged clusters half lost in the leaves. A first version with matching berries looked like beads.
- **The root goes deep** so `GroundSnap` measures the ground under it alone, and the bush doesn't sink on a slope by its widest leaf.

## Grass blade by blade (#319)

The home island's grass (`Grass` and `FarGrass`, both `IslandGrass`) is drawn by `shaders/meadow_grass.gdshader`, a shader any island can use with its own colours. It follows the Ghost of Tsushima grass talk and its open versions (GodotGrass, Unity-Grass): research notes are in the session notes (`grass-319/research.md`).

- **What the CPU does** is unchanged from #281: it places one instance every `spacing` metres where the grass map allows, with the ground's tint, how green it is there, and (new) the ground's slope. Each instance is now a patch of `tuft_blades` blades (30 near, 8 far) with roots scattered over a square 2.2 times `spacing` wide, so patches overlap and nothing fans out from a point. Each blade has `blade_segments` pieces (4).
- **Where the time goes.** Working out a square takes about 40 ms, so as you walk it is done on a background thread, one square at a time for each layer. That thread must never ask a node or the terrain anything: `GrassPlot` copies the square's heights, paint, paths, clearings and tree shade first, on the main thread. Something new that changes the grass has to be copied there too. Only squares that would show as bare ground straight away (after a cut) are still grown on the spot.
- **What the GPU does** for each blade, from its own random numbers and where it stands:
  - **Clumps** about `clump_size` (0.7 m) across: blades in one lean the same way, are nearly the same height (`clump_height`) and shade, and are pulled a little towards its middle (`clump_pull`).
  - **Shape:** it tapers and curves over by `blade_bend`, and is widened when seen edge-on (`edge_thicken`).
  - **Wind:** a noise of gusts `gust_size` metres across rides the shared wind (`wind_travel`), so you can watch gusts cross the meadow. Under one, the blades bow further (`gust_lean`) and their tips lighten towards `sheen_color`.
  - **Walking through:** blades within `push_radius` (0.8 m) of the player lean away (`IslandGrass` sets `push_at` from the `player` group each frame).
- **Light:** each blade's normal is turned outward across its width (`roundness`), then blended towards straight up, mostly near the root (`ground_light_root`, `ground_light_tip`), so clumps shade like soft mounds and melt into the ground. Between `soften_from` and `soften_to` metres the grass softens into masses: its light becomes the ground's and its root-to-tip contrast fades, as a painter would paint a far meadow. `light()` wraps the light round (`light_wrap`) and adds a warm glow through the tips when you look towards the sun (`glow`, `glow_tightness`, `glow_color`).
- **Colour:** `root_color` (dark among the roots, times `root_shade`), `body_color`, and tips between `tip_lush` and `tip_dry` by the island's greenness and broad patches (`patch_size`, `patch_amount`), all times the ground's tint. Tune the colours on the `Grass` node (its Look group); the rest are shader defaults.
- **Flowers** are the same shader with `flower_heads` on: thin stems with a round bloom of ten petal points, a warm eye (`eye_color`), and a little light of their own (`bloom_glow`) so the violet dusk doesn't wash them out.
- **The cove** (`GrassPatch`) still uses `grass_blade.gdshader`, unchanged.

Cost: see the PR for #319 (GPU timer, against `main`).
