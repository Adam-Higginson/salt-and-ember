# AI 3D generators: face rigging, blend shapes and facial animation (state as of Dec 2026)

Method note: searches and page fetches in one session. Tripo's own site blocked fetching (HTTP 403), so Tripo facts come from its developer docs and third-party hosts. No Reddit, Discord or YouTube first-hand reports were found by search; practitioner evidence below is thin and mostly vendor blogs. Several sources are search-engine summaries of a page, not full reads; flagged where relevant.

## Does each generator's auto-rig include face bones, jaw, eye bones or blend shapes (ARKit 52)? Any released or announced facial animation feature?

### Takeaway
None of the generators documents a face rig, ARKit 52 output, or facial animation product. All auto-rigs are body-skeleton products. Meshy's marketing page claims "blend shapes for facial animation", but Meshy's own docs and glossary say facial rigging is "Not in Meshy", so treat the marketing claim as unverified. Only research (Meta OmniFaceRig, RigAnyFace) targets automatic FACS blendshape rigs on generated meshes.

### Cited Findings
**Meshy**
- Marketing page claims one-click rigging includes "blend shapes for facial animation" and "Blend shape and morph-target support for expressive facial animation and lip sync"; the page mentions no face, jaw or eye bones. — [Meshy character rigging page](https://www.meshy.ai/use-cases/free-game-assets/character-rigging)
- Meshy's own docs contradict it. FAQ on rigging a model for facial expressions: "Not in Meshy. For a custom skeleton, download the model and rig it by hand in a DCC tool such as Blender or Maya." Facial bones are listed as custom-skeleton manual work. For humanoids Meshy places markers on the chin, the only facial joint it covers. — [Meshy web app rigging guide](https://docs.meshy.ai/webapp/guides/3d-model/rigging)
- Meshy's glossary: "Most auto-riggers focus on the body skeleton and do not produce a full facial rig with blend shapes or expression controls"; some add basic jaw and eye bones, but detailed facial animation needs hand work. — [Meshy glossary: auto rigging](https://www.meshy.ai/3d-glossary/auto-rigging)
- Meshy's animation guide says cinematic animation with facial expressions needs a tool like Maya or Blender (from a search summary, not a full read). — [Meshy animate guide](https://docs.meshy.ai/en/webapp/guides/animate)
- Rigging API: `animation_type` biped or quadruped only; `skeleton_template` options meshyrig (24 bones, default), mixamo, ue5_mannequin, max_biped, unity_humanoid, maya_human_ik, blender_rigify_basic_human, cc5_hd_neutral_base, daz_genesis9; optional `include_fingers`; no face or blendshape parameter; character must face +Z. — [Meshy Rigging API docs](https://docs.meshy.ai/en/api/rigging-and-animation)
- API changelog entries (Oct to Dec 2026): rigged GLB output (Oct 20), skeleton_template and include_fingers (Nov 10), quadruped (Nov 18), Rigging Check task that tests before you rig whether the model can be rigged (Nov 25), pose check during task (Dec 5). No entry mentions blend shapes or facial rigging. — [Meshy API changelog](https://docs.meshy.ai/en/api/changelog)
- Meshy Godot plugin exists for animated models (page found, not read in detail). — [Meshy Godot animated models](https://docs.meshy.ai/uk/webapp/plugins/godot/animated-models)

**Tripo (Tripo3D)**
- Official rig API: `rig_type` biped (default), quadruped, hexapod, octopod, avian, serpentine, aquatic, others; `spec` (biped only) tripo, mixamo, actorcore, unity, unreal, vrm; models v1.0-20240301 (biped only), v2.5-20260210 (non-humanoid), v3.0-20260909 (recommended humanoid). The doc does not mention face, jaw or blendshape. Input GLB/FBX/OBJ/STL up to 150 MB; output glb or fbx; sample response shows credits_consumed 25 (a single example, not a rate). — [Tripo auto rigging docs](https://developers.tripo3d.com/en/docs/animations-rig.md)
- Tripo's marketing says its meshes keep "the edge flow required for an optimal facial rig / blendshapes setup", but the page describes mesh suitability and export, not automatic blendshape generation. Company claim; not independently tested. — [Tripo facial rig page](https://www.tripo3d.ai/game-development/game-development-facial-rig-blendshapes) (via search snippet; direct fetch blocked)
- Tripo's own guides point users to third-party Blender add-ons (ReveRig, Auto-Rig Pro, ShapeKey Assist) for ARKit 52 shape keys, i.e. no native ARKit output. — [Tripo guide, best Blender shape key tools](https://www.tripo3d.ai/content/en/guide/the-best-blender-shape-keys-for-facial-rig-tools) (search summary)
- Tripo's own guide advises manual rigging for complex facial requirements. — [Tripo: fix AI blendshape errors](https://www.tripo3d.ai/media-production/fix-ai-blendshape-errors-animated-short-rigging) (search summary)

**Rodin / Hyper3D (Deemos)**
- Hyper3D Rigging (fal.ai listing): `bone_template` auto, human, quadruped, bird, dragon, kaiju, custom (custom takes up to 256 bones or a text skeleton description); `skinning_method` shell or core; input OBJ/GLB/STL/FBX/USD, must be +Y up, +Z forward; up to 10 stock animations; output rigged GLB/FBX; price $0.2 per request on fal. No face, jaw or blendshape mention. — [fal Hyper3D rigging](https://fal.ai/models/fal-ai/hyper3d/rigging/llms.txt)
- Hyper3D changelog: "Rigging" added Oct 23, 2026; "Rigging, Now Prompt-Editable" Nov 3, 2026 (fingers, custom skeletons, motion presets). Nothing on faces. Only the first page of the changelog was read. — [Hyper3D changelog](https://hyper3d.ai/changelog)
- Hyper3D has a separate tool, ChatAvatar, for realistic faces; its relation to game rigging was not verified, and one Hyper3D use-case page says rigging and animation stay in Blender or Maya (conflicting page dates, unresolved). — [Hyper3D 3D rigging blog](https://hyper3d.ai/blog/3d-rigging); [Hyper3D animation use case](https://hyper3d.ai/use-cases/animation)

**Hunyuan3D (Tencent)**
- Hunyuan 3D Studio (announced Sep 19, 2025, closed test/waitlist per a Japanese outlet) lists auto-rigging and skinning with motion templates for human models. Current availability unverified. No face feature found. — [CGWORLD](https://cgworld.jp/flashnews/01-202509-Hunyuan3D-30.html); [Hunyuan3D Studio paper](https://arxiv.org/html/2509.12815v1)
- Hunyuan3D-Omni (open) accepts skeleton pose as a conditioning input for generation; it is a generation control, not a face rig. — [Hunyuan3D-Omni paper](https://arxiv.org/html/2509.21245v1)
- Tencent Cloud has a rigging and skinning API for characters/animals returning a skeleton; no face mention. — [Tencent Cloud API](https://intl.cloud.tencent.com/document/api/1284/79641) (search summary)

**Others**
- Sloyd: pages describe auto-fit skeleton plus walk/idle animations, but its own FAQ says manual rigging is needed (internal contradiction); no face feature found. — [Sloyd animations](https://sloyd.ai/animations)
- CSM Cube: a 2024 blog post announced animation tools in Cube; no face feature found; current docs not verified. — [CSM blog](https://www.csm.ai/blog/controllable-3d-world-generation-from-any-input)
- Masterpiece X, Kaedim, Luma Genie: no face rigging information found. Luma Genie page reportedly redirects to Luma's main platform (third-party directory only). Not verified. — [AlternativeTo Luma Genie](https://alternativeto.net/software/luma-ai-genie/)
- Research, not a product: Meta OmniFaceRig (arXiv 6 Jun 2026; ACM TOG) takes a static surface-only mesh and produces FACS blendshapes (13/46/155 tiers) plus synthesised teeth, gums, tongue and repacked UVs; works on humans, humanoids, animals; ~20-30 s per asset on an A100; dataset Omni-Bench (1,000+ rigged biped characters, FBX/glTF/USDZ) published; pipeline code release not confirmed on the page; licence not stated. Authors say commercial 3D-generation services "typically lack FACS controls and oral-cavity geometry". Failure cases: beaked birds, insects, seahorse-like snouts. — [OmniFaceRig arXiv](https://arxiv.org/html/2606.08043v1); [project page](https://omnifacerig.github.io/)
- Research: RigAnyFace (NeurIPS 2025) auto-rigs facial meshes without a fixed template and handles disconnected parts such as eyeballs. — [RigAnyFace](https://arxiv.org/html/2511.18601v1)
- UniRig (VAST/Tripo's research arm) predicts skeleton and skinning only; README mentions no blendshapes (skinning code "Coming Soon" at the time of the snippet; successor SkinTokens named). Puppeteer: not verified for faces. — [UniRig README](https://raw.githubusercontent.com/VAST-AI-Research/UniRig/main/README.md)

### Inferences
- The reusable-pipeline implication: body rig from the generator (Meshy), and the face must come from a separate step the developer builds (bones or shape keys or swapped textures), because no generator supplies it.
- Meshy's marketing page versus docs: the docs and glossary are the more reliable pair; the marketing claim should be tested by exporting one rigged GLB and listing `blend_shapes` in Godot before relying on it.

### Gaps
- No verification of whether a Meshy rigged GLB contains any morph targets (no hands-on test or user report found).
- Tripo's full current feature list, Tripo Studio 3.0 rigging details and any facial announcement could not be fetched (403).
- Masterpiece X, Kaedim, Luma Genie, CSM: current rigging/face status not found in authoritative sources.
- OmniFaceRig code and licence availability unclear.

## Does generated head topology allow facial animation, and what do users report?

### Takeaway
Generated heads are usually fused, textured surfaces with no mouth cavity, teeth or separate eyeballs, so conventional blendshape facial animation does not work out of the box. Evidence is mostly vendor blogs and research papers; independent forum or Reddit reports were not found.

### Cited Findings
- Meta's authors say generated assets lack oral-cavity geometry and FACS controls, so OmniFaceRig must synthesise the mouth interior (picks human/canine/monster/flat archetype and warps a teeth template in). — [OmniFaceRig arXiv](https://arxiv.org/html/2606.08043v1)
- Tripo's guides say a face is a set of parts (eyes, teeth, tongue, inner mouth) needing independent motion, and that concentric edge loops around eyes and mouth are mandatory; common workaround is retopology plus hand-made basic phoneme/emotion shapes (mouth open, smile, frown, brow raise); 40-60 core shapes suggested. — [Tripo blendshapes guide](https://www.tripo3d.ai/blog/explore/blendshapes-facial-animation-for-ai-generated-heads) (search summary, vendor source)
- Make magazine tester: a Rodin photo-to-model came out with "four teeth and a smooth mouth"; Meshy bust "hits that uncanny valley feeling" (2025). — [Make: Generating 3D model figures with AI](https://makezine.com/article/technology/artificial-intelligence/generating-3d-model-figures-with-ai)
- Godot forum thread on facial expressions: one reply suggests eyes/mouths as separate pieces on bones or shape keys for the mouth; another warns shape keys "are limiting and would have to be coded for use in godot" and favours bones. — [Godot forum](https://forum.godotengine.org/t/managing-3d-characters-facial-expressions-from-blender-to-godot/130242)
- Mixamo users likewise report no facial rigging (different product, comparison only). — [Adobe community](https://community.adobe.com/questions-696/mixamo-doesn-t-provide-facial-rigging-589664)

### Inferences
- For a stylised, painterly face, a texture/decal or separate-eye-mesh approach (the "stickers on a face" idea from the Godot thread) avoids topology problems that generated heads have.

### Gaps
- No first-hand Reddit, Discord or YouTube accounts of rigging a Meshy/Tripo face were found; search tool returned none.

## Do any generators produce separate parts (head, hair, eyes, clothes)?

### Takeaway
Yes for part splitting generally, but none is face-specific. Meshy has Auto Split and "natively separated parts" Smart Topology; Tripo has Segmentation v2; Rodin has BANG parts; Hunyuan has open P3-SAM/X-Part. Nothing guarantees a separate eyeball or head.

### Cited Findings
- Meshy API: Smart Topology Image to 3D "natively separated parts" (Jul 13); Auto Split with `keep_texture` (Oct 30; Sep 9 for untextured Meshy 6/7 printable parts, region splitting by colour). — [Meshy API changelog](https://docs.meshy.ai/en/api/changelog)
- Tripo Segmentation v2 (preview): Simple/Balanced/Detailed granularity, split by connectivity, optional reference image, GLB/OBJ/FBX up to 150 MB; v1 stops working Dec 1, 2026. Tripo's blog says the Detailed level is aimed at rigging pipelines (summary of the Russian-language blog page). — [Scenario help: Tripo Segmentation](https://help.scenario.com/articles/9861107995-tripo-segmentation-the-essentials); [Tripo blog](https://www.tripo3d.ai/ru/blog/tripo-segmentation-v2)
- Rodin: Gen-2 introduced BANG part decomposition; Gen-2.5 (May 24, 2026) added Manual BANG to Parts and Part Refine; Aug 29, 2026 AI segmentation for manual BANG. 80.lv cites separate armour, clothing, weapons, accessories, hair as the use case. — [Hyper3D changelog](https://hyper3d.ai/changelog); [80.lv interview, 3 Jun 2026](https://80.lv/articles/how-hyper3d-rodin-gen-2-5-is-bringing-production-level-control-to-ai-3d-generation)
- Hunyuan3D-Part: P3-SAM (native 3D part segmentation) and X-Part (part generation); public X-Part is a "light version", full version in Hunyuan3D Studio; recommended input is AI-generated meshes from Hunyuan3D 2.5/3.0. — [Hugging Face Hunyuan3D-Part](https://huggingface.co/tencent/Hunyuan3D-Part); [P3-SAM paper](https://arxiv.org/html/2509.06784v3); [X-Part paper](https://arxiv.org/pdf/2509.08643)

### Inferences
- Segmentation could isolate hair or clothes from a head, but a missing mouth cavity or fused eyes is a generation problem, not a segmentation one. Not tested.

### Gaps
- No evidence on how well any segmenter separates eyes, eyelids or teeth on stylised heads.

## Pricing, API/CLI, commercial licence

### Takeaway
Meshy and Tripo have APIs; Rodin rigging is available via fal; Hunyuan is open (reduced) or invite-only. Meshy paid plans give a private licence with full commercial use; free is CC BY 4.0.

### Cited Findings
- Meshy: Free plan 100 credits/month, CC BY 4.0 (commercial with attribution); Pro/Premium/Ultra/Studio/Enterprise private licence, full commercial use, user owns output. Web-app page lists Image to 3D 20 credits (Meshy 7.1/6), retexture 10, rigging 0 credits and animation clips 0 in the web app. — [Meshy pricing and credits](https://docs.meshy.ai/en/webapp/pricing)
- Meshy API rigging sample shows `consumed_credits: 5`; creating a task needs a paid plan; failed tasks refunded. This conflicts with the 0-credit web-app figure (different surfaces; unresolved, and CLAUDE.md in this repo already says a rig costs 5). — [Meshy Rigging API](https://docs.meshy.ai/en/api/rigging-and-animation)
- Hyper3D rigging on fal: $0.2 per request. — [fal Hyper3D rigging](https://fal.ai/models/fal-ai/hyper3d/rigging/llms.txt)
- Tripo rig API sample 25 credits; rate not documented in the page. — [Tripo docs](https://developers.tripo3d.com/en/docs/animations-rig.md)
- Tripo licence terms and Hunyuan Studio pricing: not verified.

### Gaps
- Tripo/Rodin/Hunyuan licence terms and plan prices were not retrieved.

## Export formats and whether blend shapes survive glTF to Godot 4

### Takeaway
Generators export GLB/FBX; Godot 4 imports glTF morph targets as MeshInstance3D blend shapes, but with caveats. No generator is known to emit morph targets, so this only matters for a Blender step.

### Cited Findings
- Meshy rig outputs FBX and GLB (API also gives walk/run clips); Smart Rig models download GLB only; Tripo out glb/fbx; Hyper3D GLB/FBX/USDZ. — [Meshy Rigging API](https://docs.meshy.ai/en/api/rigging-and-animation); [Meshy rigging guide](https://docs.meshy.ai/webapp/guides/3d-model/rigging); [Tripo docs](https://developers.tripo3d.com/en/docs/animations-rig.md); [fal Hyper3D](https://fal.ai/models/fal-ai/hyper3d/rigging/llms.txt)
- Godot docs: for models with blend shapes, the Blender glTF export setting "Export Deformation Bones Only" needs configuring; Blender 3.5+ recommended. — [Godot importing 3D scenes](https://docs.godotengine.org/en/latest/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html) (search summary)
- Godot forum reports: normal-map interaction with blend shapes (4.3), odd normals on imported shape-keyed glTF mesh, extreme VRAM use for meshes with blend shapes, animated shape key keyframes loading for only one animation. — [normals](https://forum.godotengine.org/t/imported-gltf-mesh-with-shape-keys-has-strange-surface-normals/127136); [VRAM](https://forum.godotengine.org/t/extreme-vram-use-for-meshes-with-blendshapes/128808); [animated shape keys](https://forum.godotengine.org/t/importing-animated-shape-keys-from-blender/143752); [normal maps](https://forum.godotengine.org/t/blend-shapes-mess-up-normal-maps/96695)
- An Unreal forum report says glTF import renamed morph targets to generic names (Unreal, not Godot). — [Unreal forum](https://forums.unrealengine.com/t/can-i-preserve-morph-target-names-when-importing-glb-gltf-files/1892368)

### Gaps
- Not verified: ARKit-name preservation in Godot 4 specifically; whether any generator's GLB carries morph targets.

## Known failure modes

### Cited Findings
- Meshy rigging needs a textured model (untextured not suitable), face toward +Z, near T/A pose, at most 380k triangles (API) / 300k (web), Smart Rig no animation library; bas-relief unsupported. — [Meshy Rigging API](https://docs.meshy.ai/en/api/rigging-and-animation); [Meshy rigging guide](https://docs.meshy.ai/webapp/guides/3d-model/rigging)
- Tripo v1 rigger biped only; v2.5 humanoids re-rigged with v3.0; task inputs expire after 7 days. — [Tripo docs](https://developers.tripo3d.com/en/docs/animations-rig.md)
- Hyper3D rigging does not rotate the model; needs +Y up, +Z forward. — [fal Hyper3D](https://fal.ai/models/fal-ai/hyper3d/rigging/llms.txt)
- Mouth interior missing; eyes/teeth fused or wrong (see section 2).
- Vendor-claim risk: Tripo and Hyper3D blog posts are promotional; Meshy's marketing contradicts its own docs.

### Inferences
- Meshy's Rigging Check task (Nov 25, 2026) is a cheap-to-run gate for automating many characters.

### Gaps
- No quantified failure rates found.
