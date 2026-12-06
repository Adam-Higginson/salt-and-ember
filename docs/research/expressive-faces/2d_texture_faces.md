# Non-mesh (2D texture / flipbook / decal / shader) facial animation for stylised 3D characters

Research depth note: about 17 tool calls (web searches plus a few page fetches). Several key pages (Medium "Link's Expressions", godotshaders.com) returned 403/456 to fetch, so those claims rest on search-result summaries and are flagged. Search results are US-only and thin on 2025-26 indie devlogs. No GDC talk was found that describes Nintendo's face technique directly.

## 1. Which shipped games use texture-swap / flipbook / hybrid faces, and how

### Takeaway
Texture-swapped eyes and mouths are a long-standing, well-attested technique (Wind Waker, Mega Man Legends, Gravity Rush, Animal Crossing-style rigs, Y2K as a counter-example). Primary-source detail on how specific Nintendo titles do it is mostly missing. What exists is community analysis, so treat the implementation details as secondary evidence.

### Cited Findings
- Wind Waker design intent (primary): Iwata says the larger eyes were meant to allow richer expression by increasing the number of eye and mouth patterns. Eye-beam ideas were dropped in favour of Link's big eyes gazing at points of interest, first used in Wind Waker and reused in Ocarina of Time 3D. — [Iwata Asks, Wind Waker HD](https://nintendo.com/en-gb/Iwata-Asks/Iwata-Asks-The-Legend-of-Zelda-The-Wind-Waker-HD/The-Legend-of-Zelda-The-Wind-Waker-HD/3-The-First-Part-Is-Perfect-But-/3-The-First-Part-Is-Perfect-But--807230.html); summarised via [Siliconera](https://www.siliconera.com/link-nearly-had-eye-beams-in-the-legend-of-zelda-the-wind-waker/)
- Wind Waker rendering (secondary, community analysis): a Medium graphics analysis says the eye texture is used as a mask in the shader so the pupil shows only inside the white of the eye, and the pupil texture can therefore be scaled. I could not fetch the page (403), so this is from a search summary. — [Link's Expressions (Medium)](https://medium.com/@gordonnl/eb7beae2c62c)
- Wind Waker draw order (speculation): a Polycount commenter who flags he is speculating says Link is drawn first, then face and hair, then the eyes with backface culling but no depth test (so eyes draw over hair), then the rest of the scene. Another commenter says the eyes are a texture sheet. — [Polycount thread](https://polycount.com/discussion/comment/1655607). No primary confirmation found.
- A fan write-up says Link's eyes, eyebrows and mouth are separate, swappable assets giving hundreds of combinations; one analysis notes citizens' eyes and eyebrows always render over hair but the mouth does not. — [Ponderworthy blog](https://ponderworthy.com/the-wind-waker-link-faces-why-this-20-year-old-expression-engine-is-still-unbeatable-sv5) (low-quality blog; contains claims beyond Iwata Asks, so treat as unverified)
- Zelda 64 / Ship of Harkinian modding guides describe character animations calling sets of flipbook textures for eyes and mouth; a Link set was described as 7 eye shapes, 6 eyebrows, 9 mouths and 1 pupil (the source did not clearly state which game). — [Ship of Harkinian flipbook tutorial](https://the-harbour-ashen.vercel.app/docs/ship-of-harkinian/mod-tutorials/flipbooks/); [Link's Expressions](https://medium.com/@gordonnl/eb7beae2c62c)
- OoT-style eyes recreated as a CC0 animated decal atlas, 32x32 px tiles, rows for pain, shock and blink; the author says the low resolution is a deliberate style choice. This is a modern recreation, not original data. — [OpenGameArt n64 eyes](https://opengameart.org/content/n64-eyes-2png)
- Mega Man Legends and Gravity Rush are named as great examples of the "texture change" technique by the Y2K developer; he notes its drawback is that it doesn't allow silhouette changes the way blend shapes do. — [Game Developer: How facial expressions were made in Y2K](https://gamedeveloper.com/design/how-facial-expressions-were-made-in-y2k)
- Y2K counter-example: eyes are modelled (deep socket, flipped-normal lens geometry) rather than textured. The author compares textured eyes (cheapest, oldest, vanish from the side on a flat face), bent face geometry (low cost, fixes side view, less volume), modelled eyes (volume, script-driven gaze), and refraction shaders (realistic but costly). Rule quoted: "If you can, cheat." — [Game Developer: The science of eyeballs in Y2K](https://gamedeveloper.com/design/the-science-of-eyeballs-in-y2k)
- Animal Crossing-style villager rig (fan Blender rig, not Nintendo's pipeline): head split into back (with ears), eyes and mouth parts; the rig selects the texture per part via drivers and uses normal maps for 3D appearance; the creator says it made the project "2x as complicated". — [80.lv custom Animal Crossing villager rig](https://80.lv/articles/custom-animal-crossing-villager-3d-rig-built-in-blender)
- Guilty Gear Xrd (hybrid, but shading rather than face textures): the team stores data in vertex normals, vertex colours and UVs rather than textures because of close-ups, uses a vertex-colour channel to offset the shadow threshold, and notes small normal noise causes big blotches in cel shading. This is about 3D shading of face shadows, not 2D face features. — [Motomura GDC 2015 slides (PDF)](https://www.ggxrd.com/Motomura_Junya_GuiltyGearXrd.pdf); [GDC Vault](https://gdcvault.com/play/1022031/GuiltyGearXrd-s-Art-Style-The). Hand-tweaked face normals are asserted by Polycount commenters only ([thread](https://polycount.com/discussion/comment/2187337/)).
- Mentioned in a Godot forum thread as texture-swap-heavy games: "Sushi Ben" (named by a forum responder). — [Godot forum, Oct 2025](https://forum.godotengine.org/t/exporting-from-blender-with-uv-animations-for-face-expressions/125618)

### Inferences
- The reliable pattern is: flat-ish face, eyes/brows/mouth as separate texture layers, selected by frame index, with the eyes drawn over hair via draw order or stencil, and a mask-based pupil for gaze (Wind Waker). That matches the "eyes as UV layers inside an eye-shaped mask" idea.
- A Ghibli-like look (small dot or simple-shape eyes, minimal mouths) is the easy case for this technique. Big anime eyes with highlights demand more layers.

### Gaps
- No primary source (GDC, interview) found describing Wind Waker, OoT/MM, BotW/TotK, Link's Awakening remake, Animal Crossing, Pokémon, Kirby, Persona, Hi-Fi Rush, A Short Hike, Sable, Lil Gator Game or Tunic face implementations. Searches for Pokémon, Kirby, BotW/TotK, Short Hike, Sable, Lil Gator Game and Tunic returned nothing relevant on faces. (Tunic's characters are largely faceless; I did not verify.) I could not read The Cutting Room Floor pages in this session.
- Majora's Mask and Mega Man Legends implementation specifics: none beyond the Y2K blurb.

## 2. Technique detail (UV-offset sprite sheets, quads, decals, layered shaders, SDF, parallax, hybrids)

### Takeaway
Techniques form a ladder: UV-offset sprite sheet on face material, then separate eye/mouth meshes or quads with their own materials, then a layered eye shader (iris UV offset inside an eye mask, eyelid mask), then bent-geometry or modelled eyes for side views. Source evidence for specifics is mostly forum posts and shader listings, not studio postmortems.

### Cited Findings
- UV-offset face states in Godot: a forum responder suggests changing the material's `uv1_offset` to switch sprite-sheet face states, and says texture swapping needs no special setup and supports unlimited expressions. Blender shader-node-driven UV animation does not survive glTF export. glTF extra UV sets show up as custom attributes in Godot, which could theoretically support about 10 blendable UV sets (responder's claim, untested). — [Godot forum, Oct 2025, Godot 4.5](https://forum.godotengine.org/t/exporting-from-blender-with-uv-animations-for-face-expressions/125618)
- Layered 2D eye in a 3D shader: separate pupil, eye (white), outline and eyelid layers; frame chosen via `uv1_scale` of (0.25, 1, 1) on a strip; pupil moved by offsetting its UVs; custom pivot scaling for squash; layers combined by multiplying texture samples and `mix()` with the outline's alpha. The thread did not discuss parallax or hair overdraw. — [Godot forum, Oct-Nov 2025, Godot 4.4](https://forum.godotengine.org/t/how-do-i-recreate-this-2d-eye-shader-in-godot-3d/126144)
- Drawing brows/eyes over hair in Unity needs a stencil approach (a renderer feature where eyebrows write a stencil value and hair is excluded where it was written). Unity's HDRP Toon Shader has no stencil support. — [Unity discussions](https://discussions.unity.com/t/how-can-i-draw-eyebrows-in-front-of-hair/766688); [Unity Toon Shader manual](https://docs.unity3d.com/Packages/com.unity.toonshader@0.13/manual/GettingStarted.html)
- Parallax eye shaders exist for anime eyes (parallax interior mapping on a separate eye mesh; a free Booth Unity shader with limbal ring and two parallax textures, stencil settings). — [80.lv parallax eyes](https://80.lv/articles/3d-artist-showed-custom-made-parallax-shader-for-creating-eyes); [80.lv parallax interior anime eyes](https://80.lv/articles/artist-shows-parallax-interior-map-setup-with-anime-eyes/); [Booth parallax eye shader](https://booth.pm/en/items/3212336)
- Hybrid: layered mesh approach, where separate mesh layers each hold a mouth or eye texture, shown/hidden with blend-shape animation (forum suggestion). — [Unity forum](https://forum.unity.com/threads/face-texture-animation.1347710/)
- Live2D-style: Live2D separates an image into parts and animates each. An 80.lv piece covers a 3D body with a Live2D head in Unity (Live2D Euclid, discontinued 2018). Reallusion has an open feature request for mapping 2D facial organs onto 3D heads. — [Live2D (Wikipedia)](https://wikipedia.com/wiki/Live2D); [80.lv](https://80.lv/articles/this-unusual-combination-of-3d-and-live2d-was-ahead-of-its-time); [Reallusion request](https://www.reallusion.com/FeedBackTracker/Issue/Feature-Request-Hybrid-Character-Workflow-Mapping-2D-Facial-Organs-onto-3D-Heads)
- Roblox uses layered texture decals on the head for face/makeup (eyes, lips as layers). — [Roblox docs](https://create.roblox.com/docs/avatar/makeup)

### Inferences
- Side angles: flat face plates fail at profile (Y2K source). Mitigations: curve the face geometry so features stay visible, or fade the face layer out and rely on silhouette. Cosy third-person adventure cameras seldom see profiles close up, so this is lower risk than for a close-up dialogue camera.
- Eyes-over-hair in Godot would need either `render_priority` plus depth-test-disabled material on a separate eye mesh, or a stencil. Godot 4's stencil support for materials arrived in later 4.5+ versions as I recall; I did not verify it (see Section 3).

### Gaps
- No source found for SDF-based faces in games (the technique is known from anime toon shaders; I found nothing citable here). No source on "combining a 2D mouth with a simple jaw bone" in a shipped game.

## 3. Godot 4 specifics

### Takeaway
Godot 4 can do this today with a face material whose frame is an instance or material uniform driven from AnimationPlayer. Decals work for face features only in Forward+/Mobile and have limits; separate quad/mesh layers with their own shader are the more controllable route.

### Cited Findings
- Godot Shaders "Face Swap Shader": grid atlas of faces on a 3D model, columns/rows uniforms, frame selected by instance uniform (settable from code or an AnimationPlayer property track); the code suggests separate meshes for eyes and mouth. The author writes as a designer, and the shader was written with AI help, so verify the code. I could not fetch the page directly (HTTP 456); this is from a search summary. — [godotshaders: Face Swap](https://godotshaders.com/shader/face-swap-shader/)
- "Cartoon Animated Eyes" shader with blinking and basic poses (not fetched; summary only). — [godotshaders: Cartoon Animated Eyes](https://godotshaders.com/shader/cartoon-animated-eyes/)
- Godot Decal docs: decals work in Forward+ and Mobile, not Compatibility (use Sprite3D for flat surfaces there); Mobile renderer allows only 8 decals per mesh resource; Forward+ counts decals toward a default 512 clustered elements per camera view (raise in Project Settings > Rendering > Limits > Cluster Builder); Cull Mask controls which layers a decal projects onto; Normal Fade fades on angled surfaces. — [Godot docs: Using Decals](https://docs.godotengine.org/en/stable/tutorials/3d/using_decals.html)
- Forum: a Godot 4 character with a painted face plus animated eye/mouth textures moved by UVs; replies note face/eyes can live in the same material. — [Godot forum: Cartoon character eye animation](https://forum.godotengine.org/t/cartoon-character-eye-animation/101347)
- A Skillshare class "Animating Textures on 3D Game Characters in Godot" covers an expression atlas mapped by UV; paid, content unverified. — [Skillshare](https://www.skillshare.com/en/classes/animating-textures-on-3d-game-characters-in-godot/245044216)
- Godot forum on managing 3D facial expressions from Blender (suggests shape keys for mouth and pre-baked transition frames). — [Godot forum](https://forum.godotengine.org/t/managing-3d-characters-facial-expressions-from-blender-to-godot/130242)
- GitHub project "digital_human" appeared in results (not examined). — [RoboPoets/digital_human](https://github.com/RoboPoets/digital_human)

### Inferences
- Decals projected from a Decal node onto a head are awkward for a face that moves (the node must follow the head bone, and a decal projects through the whole volume, so the back of the head may be hit; Cull Mask or a thin box mitigates). A shader layer on a slightly offset face-plate mesh, parented to the head bone, avoids the projection issues. This is my reasoning, not a sourced claim.
- Frame driving: expose `frame` as an instance uniform (per-character without material duplication) and key it in AnimationPlayer; blink via a timer that overrides the eye frame briefly.

### Gaps
- Could not verify whether Godot 4.5-4.7 added stencil support to StandardMaterial3D/ShaderMaterial for the eyes-over-hair trick. Check the current docs (the project is on 4.7).
- No Godot add-on dedicated to 2D face animation on 3D characters was found.
- No shipped Godot game documented with this technique was found.

## 4. AI image models for expression sheets / eye and mouth sprite sheets

### Takeaway
Reported workflows exist for character and expression sheets, but evidence on frame-to-frame consistency for eye/mouth atlases is thin and mostly informal or promotional. Expect to curate and clean up by hand.

### Cited Findings
- OpenAI community thread: asking gpt-image for a full sprite sheet in one prompt often yields incomplete grids with repeated poses; a later post says GPT Image 2.5 can produce a coordinated sheet from one reference and a structured prompt; a commenter suggests a dummy base model with a separate "skin" pass. — [OpenAI forum](https://community.openai.com/t/developing-sprite-sheets-with-gpt-image-2/1379831); [IndieHackers post](https://www.indiehackers.com/post/gpt-image-2-5-a-full-sprite-sheet-from-one-reference-110562d19f)
- Nano Banana Pro guidance: keep frames to one continuous motion, check a rough animation first, keep an editable master with cell size, frame order and playback speed. — [Geek Vibes Nation](https://geekvibesnation.com/nano-banana-pro-sprite-sheets-make-the-walk-cycle-work/)
- A tutorial describes prompting Nano Banana Pro with a character reference to make an expression sheet and reuse it. Vendor docs list GPT Image 2 as the default for the most consistent multi-view results, with Nano Banana Pro higher resolution (vendor claim). — [Typefully tutorial](https://typefully.com/nimentrix/character-expression-sheet-tutorial-td82bxW); [3D AI Studio docs](https://docs.3daistudio.com/image-studio/character-sheet)

### Inferences
- Eyes and mouths are small, flat and simple, so a single AI-generated reference with a consistent style, then per-feature edits ("same eyes, closed", "same mouth, saying O"), is likelier to work than whole-sheet generation. Unverified by sources.
- Hand clean-up (alignment to a fixed grid, cutting to transparent background, matching line weight) is likely needed.

### Gaps
- No head-to-head comparison of eye/mouth consistency across models; no source on Midjourney, Flux or ControlNet/IP-Adapter for this purpose; no source with measured failure rates.

## 5. Preparing an AI-generated head for a 2D face

### Takeaway
I found no documented, end-to-end case of someone painting out a baked face on a Meshy/Tripo head and fitting a 2D face plate. Related practices (separating eyes, lighting removal, texture editing) exist.

### Cited Findings
- Tripo help: baked-in shadows come from the input image lighting; fixes are "Remove Lighting", the Magic brush, and export to Blender/Substance for manual correction. It suggests giving eyes their own glossy material and painting or replacing that texture separately. — [Tripo: fix AI character face textures](https://www.tripo3d.ai/help/features/how-to-fix-ai-character-face-textures-with-tripo-ai)
- A tutorial transcript describes removing generated eyes and inserting spheres textured separately. — [SozAI transcript](https://sozai.app/transcript/ai-texturing-pro-3d-workflow/)
- Meshy docs: "Remove Lighting" with Meshy 6; texture edit lets you mask a region and prompt a change; you can upload your own model (up to 100 MB) and texture it. — [Meshy texture edit](https://docs.meshy.ai/th/webapp/guides/texture-edit); [Meshy AI texturing](https://docs.meshy.ai/en/webapp/guides/3d-model/ai-texturing)
- Meshy rigging covers humanoid body presets; I found no mention of facial blendshapes. — [Meshy 3D character generator](https://www.meshy.ai/3d-tools/3d-character-generator)

### Inferences
- The practical route: in Blender, separate the face region (or add a slightly offset face-plate mesh over it), flatten/paint a plain skin colour (sampled from the head) into the baked face area, and put features on the plate with a UV set of its own. Match skin colour by sampling the head albedo in the shader so the plate blends. Not evidenced by sources.
- Fused topology means no usable eyelid/mouth loops; this is the very reason the 2D route suits AI heads.

### Gaps
- No Reddit/Polycount/devlog evidence found of anyone doing this. Reddit and itch.io were not reachable via this search tool.

## 6. Audience and developer reception, costs, failure modes

### Takeaway
Developers describe texture swapping as cheap and sufficient; weaknesses are side views, silhouette changes and style mismatch. I found no audience-reception data comparing to blend shapes.

### Cited Findings
- Cost: textured eyes are cheapest but blinking/gaze needs texture swaps or UV work; modelled eyes add volume. — [Y2K eyes](https://gamedeveloper.com/design/the-science-of-eyeballs-in-y2k)
- Limit: texture change cannot alter silhouette (nose, cheeks, jaw). — [Y2K expressions](https://gamedeveloper.com/design/how-facial-expressions-were-made-in-y2k)
- Faces vanish from the side on flat meshes; bent geometry is the cheap fix. — [Y2K eyes](https://gamedeveloper.com/design/the-science-of-eyeballs-in-y2k)
- Roblox and Animal Crossing-type rigs show it scales to many characters as data (atlases per character). — [Roblox docs](https://create.roblox.com/docs/avatar/makeup); [80.lv villager rig](https://80.lv/articles/custom-animal-crossing-villager-3d-rig-built-in-blender)
- Blender-to-Godot pipeline friction: shader-driven face rigs don't export through glTF. — [Godot forum](https://forum.godotengine.org/t/exporting-from-blender-with-uv-animations-for-face-expressions/125618)

### Inferences
- Likely failure modes for this project: lighting mismatch (face plate unlit versus lit painterly head; fix by sampling the same lighting or using a shared toon ramp), texture swimming if UV is not locked to the head bone, and style mismatch if AI feature art is more detailed than the painted head.
- Art cost per character is small (one eye strip, one mouth strip, one brow set) compared to sculpting blend shapes; no sourced hour counts exist.

### Gaps
- No audience polls or reviews comparing the charm of 2D versus blend-shape faces; no cost-per-character figures; no documented cases of texture swimming or uncanny angles beyond the side-view issue.

## 7. Hybrid options

### Takeaway
Hybrids are described mostly as ideas and feature requests rather than shipped, documented pipelines.

### Cited Findings
- Layered mesh pieces switched with blend shapes — [Unity forum](https://forum.unity.com/threads/face-texture-animation.1347710/)
- Modelled eyes driven by a script for gaze plus texture elsewhere (Y2K) — [Y2K eyes](https://gamedeveloper.com/design/the-science-of-eyeballs-in-y2k)
- Live2D-style per-part layers on a 3D head: Live2D head on 3D body in Unity (discontinued product) and a Reallusion request for 2D facial organs on 3D heads — [80.lv](https://80.lv/articles/this-unusual-combination-of-3d-and-live2d-was-ahead-of-its-time); [Reallusion](https://www.reallusion.com/FeedBackTracker/Issue/Feature-Request-Hybrid-Character-Workflow-Mapping-2D-Facial-Organs-onto-3D-Heads)
- A February 2026 arXiv paper notes that making 2D characters look 3D is labour-intensive because creators must manually separate the character into layers. — [arXiv 2602.03749](https://arxiv.org/pdf/2602.03749) (only the search summary was read)

### Inferences
- For Godot: eye layer as shader quad (gaze, blink mask), mouth as atlas frames chosen by viseme, optional head bone for a nod or jaw tilt. Everything is driven by one `frame`/`gaze`/`blink` set of parameters, which keeps it AnimationPlayer-friendly.

### Gaps
- No documented shipped game combining a 2D mouth with a bone jaw was found.
