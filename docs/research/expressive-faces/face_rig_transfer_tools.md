# Face rig / blendshape transfer tools for AI-generated stylised heads (as of Dec 2026)

Coverage note: about 20 tool calls. Almost no independent user reports on painterly/Ghibli-like AI heads were found; most evidence is vendor docs. Prices are from listing pages fetched in this session and may change (some Superhive sales end 9 Dec 2026).

## 1. What does each tool need as input, and how do AI heads fail those needs?

### Takeaway
Nearly every tool needs real eyelids, a mouth that can open, and a neutral, connected face mesh. AI heads with painted-on eyes/mouth, fused lips and no interior fail this. The common fix is a preparation step: retopo or wrap a clean head with real eyes/teeth onto the AI head, then rebake texture. A fully automatic route that preserves a painterly flat-eye face does not exist among the sources found.

### Cited Findings
- Faceit needs a single connected face skin mesh, the character centred and facing -Y, a neutral expression with eyes open and mouth closed, applied mirror modifiers and clean topology with no double vertices. Eyes, teeth, tongue and hair can be separate or merged — [Faceit geometry docs](https://faceit-doc.readthedocs.io/en/latest/geometry/)
- Faceit says it handles realistic, cartoon and anthropomorphic models; hard-surface models are not intended — [Faceit geometry docs](https://faceit-doc.readthedocs.io/en/latest/geometry/)
- Faceit FAQ: flat eye geometry is "very common for many anime models"; it recommends moving eye-bone pivots further inside the head — [Faceit FAQ](https://faceit-doc.readthedocs.io/en/latest/FAQ/)
- FaceKeys (Superhive) states faces without eyelids cannot blink, a painted-on mouth cannot open, raw scans and AI-generated busts need a clean head first, and welded lips need Cut Lips. Low-poly avatars with painted-on eyes/mouths get only their own shapes plus the jaw. Automatic and Guided modes are meant for realistic and semi-realistic heads — [FaceKeys](https://superhivemarket.com/products/facekeys)
- HeadWrap says AI-generated heads with fused eyes may need manual cleanup, hair merged into the head must be removed (template is a bald adult head), and very cartoony proportions may not fit well — [HeadWrap](https://superhivemarket.com/products/headwrap)
- Reallusion Headshot mesh mode needs a forward-facing, complete humanoid face with mouth closed and teeth hidden. Non-human or creature heads won't give good results. Hair, accessories and merged beards must be removed. FBX below 2018 only — [Headshot source mesh requirements](https://manual.reallusion.com/Headshot_for_CC/ENU/2.0/06-Mesh-Mode/Source-Mesh-Requirements.html)
- Mesh to MetaHuman (From Custom Mesh): any topology accepted, but heavily stylised or extreme-proportion meshes may not solve well. Eyes must be open with visible eye/eyelid separation; empty sockets track poorly; sclera should be distinguishable by texture — [Epic docs, search summary via dev.epicgames.com](https://dev.epicgames.com/documentation/metahuman/from-mesh). (I read this only through a search-result summary, not the page itself.)
- Mesh to MetaHuman output is always standard MetaHuman topology; a forum user reports a cartoon face with photoreal skin and preset hair — [Unreal forums](https://forums.unrealengine.com/t/metahuman-creator-changes-my-custom-face-mesh-after-mesh-to-metahuman-is-this-normal/2844122) (summary only; not opened)
- Tripo's own guide: raw AI heads are static neutral models without movement structure; dense or tangled topology makes vertices collide when morphing, causing jagged mouth artefacts. Vendor source — [Tripo blendshape fix](https://www.tripo3d.ai/media-production/fix-ai-blendshape-errors-animated-short-rigging)
- Academic: OmniFaceRig takes a surface-only character mesh with no oral cavity and synthesises teeth, gums, tongue (a VLM picks one of four archetypes: human, canine, monster, flat). Reports 99.0% success on screened humanoid assets, but success rates apply only to screened inputs; no separate cartoon-only numbers — [arXiv 2606.08043](https://arxiv.org/html/2606.08043v1)

### Inferences
- A Meshy-style head with a painted face will fail Faceit/FaceKeys automatic modes. The practical path is a wrap/retopo step that builds real lids and mouth, or hand-modelled shapes.
- For a flat painted-eye look, bones or UV/texture-swap tricks (not blendshapes) may suit better; none of the cited tools targets this directly except FaceKeys' Anime mode, which reuses existing keys.

### Gaps
- No source tested these tools on a Ghibli-style painterly AI head.
- Hunyuan3D- and Rodin-specific topology behaviour was not found.

## 2. Is "wrap a rigged base head onto the AI head, then bake the AI texture" used in practice?

### Takeaway
Yes, it is a productised workflow (HeadWrap, Reallusion Headshot, MetaWrap, Superhive AI Retopo), but each is aimed at realistic or semi-realistic faces. Shrinkwrap retopo plus texture bake is also the standard manual technique. Evidence for stylised painterly faces is thin.

### Cited Findings
- HeadWrap ($29, Blender 4.2 to 5.2, offline pure Python, Win/Mac/Linux): auto-detects the face, fits a template head, adds eyes, teeth, tongue and UVs; Base level 4,262 vertices. Stylised heads need Guided mode (10 manual clicks). It does not create shape keys; FaceKeys does — [HeadWrap](https://superhivemarket.com/products/headwrap)
- HeadWrap docs describe "Bake Texture" moving the head's look onto clean UVs — [HeadWrap docs](https://superhivemarket.com/products/headwrap/docs) (seen via search snippet only)
- Reallusion Headshot 2/3 generates a CC head from a photo or custom mesh; a CG Channel item lists Headshot 3 perpetual at $299 — [Reallusion Headshot page](https://www.reallusion.com/character-creator/headshot/3d-head-from-mesh.html); [CG Channel](https://www.cgchannel.com/?p=175693) (price from search snippet; not opened)
- MetaWrap (Blender add-on, $158 one-time founder edition): accepts Tripo, Meshy, Rodin, Hi3D, Hunyuan3D meshes, wraps to MetaHuman topology with texture transfer. Rigging is completed in Unreal and it does not make arbitrary AI meshes animation-ready on its own. Windows only, Blender 5.0 to 5.2, NVIDIA RTX 8 GB tested, internet activation — [DigitalProduction, Nov 2026](https://digitalproduction.com/2026/11/10/metawrap-from-blender-mesh-to-metahuman.md)
- Manual approach: a clean cage mesh projected with a Shrinkwrap modifier, then baking detail back; shrinkwrap alone can drift on the face and needs manual edge-flow work around eyes and mouth. Mostly vendor blogs — [Tripo shrinkwrap workflow](https://www.tripo3d.ai/blog/explore/ai-3d-model-generator-and-shrinkwrap-cleanup-workflow)
- Superhive "AI Retopo & Optimization Studio" ($39, Blender 5.2 to 5.3): retopo, bake, auto-rig, WAV lip-sync, shape-key transfer; generates 3D eyes and interior mouth geometry with 10 viseme and 5 expression shapes. Not full ARKit; lip sync is approximate; no stylised claims — [listing](https://superhivemarket.com/products/ai-retopo-optimization-studio)

### Inferences
- The most realistic indie pipeline: AI head to HeadWrap (or manual cage) to FaceKeys, then bake the AI painting onto the new UVs. Painted-on eyes/mouth would have to be repainted or masked onto the new eyes and mouth.
- A rigged-template wrap loses the AI head's unique silhouette (big eyes, small mouth) unless the template is deformed to match, so shapes may need hand correction.

### Gaps
- No tutorial or user report found of this pipeline on a stylised (non-realistic) AI head. No Reddit/Blender Artists threads were retrieved.

## 3. Automation: headless Blender, CLI, API, manual landmarks

### Takeaway
All Blender add-ons here are pure Python, so scripting via bpy is plausible, but none of the listings document an API or headless mode. Landmark placement is manual in Guided modes. Plain Blender transfer (Surface Deform, Data Transfer) is fully scriptable.

### Cited Findings
- FaceKeys: "Pure Python, nothing compiled"; Automatic mode (realistic), Guided (about 10 clicks) for stylised, Anime mode needs no clicks. No scripting API documented — [FaceKeys](https://superhivemarket.com/products/facekeys)
- Morphbridge ($20, Blender 4.2 to 5.2, GPL): projects each target vertex onto the closest source triangle (barycentric blend of 3 points), with strength, smoothing, max distance. Meshes must overlap closely; no Python API documented — [Morphbridge](https://superhivemarket.com/products/shapekey-transfer-addon)
- Blender's built-in Data Transfer / Mesh Data Transfer can transfer shape keys when geometry is very similar — [Hantnor docs](https://hantnor.github.io/HanDocs/docs/Face%20Tracking/Advanced/Mesh%20Data%20Transfer)
- Faceit: GPL, Blender 3.0 to 5.2; headless/scripting not documented — [Faceit on Superhive](https://superhivemarket.com/products/faceit)
- Polywink: upload model, delivery in about 24 hours — [Polywink](https://www.polywink.com)
- MetaHuman Mesh to MetaHuman needs Unreal Editor plus cloud services (autorigging and texture synthesis) — [DigitalProduction](https://digitalproduction.com/2025/06/05/metahumans-graduate-ready-for-unity-godot-and-the-fab-cash-register/)

### Inferences
- Claude/an agent can drive Data Transfer, Surface Deform and Shrinkwrap in headless bpy with no clicks. Add-ons with click-placed landmarks would need either their internals scripted (unsupported) or a human step.

### Gaps
- Whether any of these add-ons' operators run under `blender -b --python` was not verified.
- Faceit/ARP API and CLI not verified. Rigify face rig is bone-based and I did not research it.

## 4. Price and licence (including shipping meshes in a game)

### Takeaway
Blender add-ons are cheap one-offs under GPL (the add-on code, not your output). Polywink and Reallusion cost more; MetaHuman is free for under $1M revenue and now usable outside Unreal. Output-redistribution terms for add-ons were not stated on the pages read.

### Cited Findings
- Faceit: $78 (ARKit, 1.8), $99 (unlimited expressions, 2.3), $289 studio; GPL — [Faceit](https://superhivemarket.com/products/faceit)
- FaceKeys: Full $35 regular ($24.50 on sale to 9 Dec), Lite $15, Face Tracking Set $45; GPL 3+, Google landmark models Apache 2.0 — [FaceKeys](https://superhivemarket.com/products/facekeys)
- HeadWrap $29 (bundle $59); template from CC0 MakeHuman assets — [HeadWrap](https://superhivemarket.com/products/headwrap)
- Morphbridge $20 — [Morphbridge](https://superhivemarket.com/products/shapekey-transfer-addon)
- MetaWrap $158 one-time, commercial indie use, 1 person / 2 devices — [DigitalProduction](https://digitalproduction.com/2026/11/10/metawrap-from-blender-mesh-to-metahuman.md)
- Polywink Blendshapes On Demand listed at EUR 499; the page says nothing on commercial use (links to terms) — [Polywink](https://www.polywink.com). An older 2018 report said $499 per model for commercial use — [CG Channel 2018](https://www.cgchannel.com/2018/07/polywink-creates-blendshapes-and-rigs-for-any-head-model/) (outdated; from search snippet)
- MetaHuman (June 2025): governed by the Unreal EULA; under $1M revenue free; large studios $1,850 per seat per year; finished characters can be used in Unity or Godot; using MetaHumans as AI training data is not allowed. Secondary source — [DigitalProduction](https://digitalproduction.com/2025/06/05/metahumans-graduate-ready-for-unity-godot-and-the-fab-cash-register/); official terms: [metahuman.com/license](https://www.metahuman.com/license) (not opened)
- Reallusion: forum admin says games can get a free Mass Distribution License on request; forum quotes are dated and unofficial — [Reallusion forum](https://forum.reallusion.com/456684/Mass-Distribution-License) (snippet only)

### Inferences
- Whether the meshes produced by the GPL add-ons can be shipped is generally not restricted by GPL (it covers the code), but I did not find explicit vendor statements.

### Gaps
- Official MetaHuman EULA text, Reallusion current EULA for custom-head export, Polywink's current terms and price (the EUR 499 page says "On Demand", not clearly the ARKit product) were not read.
- Auto-Rig Pro price was not retrieved.

## 5. Output format and Godot 4 compatibility

### Takeaway
Blendshape output (ARKit 52, VRChat 102, VRM, 10 visemes) exports via glTF as morph targets, but Godot 4 has a memory problem with many blendshapes. Keep the shape count small and the shapes confined to a face-only mesh.

### Cited Findings
- FaceKeys: 52 ARKit keys, 102 VRChat keys, 15 visemes (Make Visemes), VRM 1.0 presets (blink, look, vowels, emotions) — [FaceKeys](https://superhivemarket.com/products/facekeys)
- Faceit: 52 ARKit shape keys; "Phonemes" expression preset, visemes not explicitly listed; no engine export feature described — [Faceit](https://superhivemarket.com/products/faceit)
- Godot 4.5.1 forum test: 237-blendshape mesh used 97.39 MB VRAM versus 10.99 MB in Unity; without blendshapes Godot was lower than Unity. Suspected cause: Godot stores blendshape data for every vertex. Workarounds: skin instead, split the face into a small mesh, remove unneeded keys, bake with `bake_mesh_from_current_blend_shape_mix()` — [Godot forum](https://forum.godotengine.org/t/extreme-vram-use-for-meshes-with-blendshapes/128808)
- Godot forum reports of odd normals on imported glTF meshes with shape keys (4.4) and blendshapes with normal maps (4.3) — [thread 1](https://forum.godotengine.org/t/imported-gltf-mesh-with-shape-keys-has-strange-surface-normals/127136); [thread 2](https://forum.godotengine.org/t/blend-shapes-mess-up-normal-maps/96695) (titles/snippets only)
- glTF stores morph targets as per-vertex displacement accessors, with sparse accessors available — [Vulkan glTF tutorial](https://docs.vulkan.org/tutorial/latest/Advanced_glTF/Morph_Targets_Facial_Animation/01_introduction.html)
- MetaHuman Stylized rig = bones plus blendshapes; DCC export gives DNA files and textures; individual parts export as FBX. Pipeline example uses Maya — [Epic stylised docs](https://dev.epicgames.com/documentation/metahuman/metahuman-stylized-character-character-geometry-and-rig-creation)
- MetaHuman Maya/Houdini plug-ins export Alembic — [DigitalProduction](https://digitalproduction.com/2025/06/05/metahumans-graduate-ready-for-unity-godot-and-the-fab-cash-register/)
- Reallusion: game base characters keep only the standard 60 facial blendshapes on export (forum staff reply, older) — [Reallusion forum](https://forum.reallusion.com/PrintTopic400155.aspx) (snippet only)

### Inferences
- A MetaHuman head is photoreal-rigged and heavy (hundreds of shapes, DNA), a poor fit for a cheap painterly Godot game.
- For Godot, 10 visemes + blink + a few emotions (about 20 shapes) on a face-only submesh is a safer target than 52 or 102.

### Gaps
- No tested confirmation that Godot 4.7 caps morph count; the Godot VRAM issue was on 4.5.1 and may have been improved.

## 6. Neural / academic options

### Takeaway
Research exists (NFR, RigAnyFace, OmniFaceRig, Neural Face Skinning, TopoRig) but I found no evidence of released, usable tools for a solo dev.

### Cited Findings
- NFR (SIGGRAPH 2023): automatic rigging and retargeting of in-the-wild face meshes without manual blendshapes or correspondence — [arXiv 2305.08296](https://arxiv.org/abs/2305.08296)
- Later work reports NFR inverse rigging added unintended expressions such as closed eyes — [arXiv 2505.22416](https://arxiv.org/pdf/2505.22416) (snippet only)
- RigAnyFace (arXiv 2511.18601): neutral mesh plus FACS parameters in, linear blendshape rig out; handles varied topology and disconnected eyeballs; training included stylised assets; the paper does not state code/weights release. Limits: shell-like meshes, faces split into disconnected parts — [arXiv HTML](https://arxiv.org/html/2511.18601v1)
- OmniFaceRig (arXiv 2606.08043): up to 155 shapes with generated teeth/gums/tongue; code release not stated; authors say RigAnyFace's code is unavailable — [arXiv HTML](https://arxiv.org/html/2606.08043v1)
- TopoRig (arXiv 2609.15746) is listed as topology-agnostic facial rigging — [arXiv](https://arxiv.org/pdf/2609.15746) (title only; not read)

### Gaps
- Code/model availability and licences for all of these were not verified; I did not find UniRig, Anything-to-ARKit, or ARKit-from-image open projects (UniRig is body skeleton and I did not search it).
- Auto-Rig Pro: marketed as cartoon-compliant with a face rig, but it is a bone rig; in 80.lv an example drove eyelids by bones, not shape keys — [80.lv](https://80.lv/articles/stylized-3d-facial-rig-made-in-blender-with-auto-rig-pro). Not verified in depth.
- Not researched at all: Daz, KeenTools, Rigify face, Wrap4D/R3DS Wrap (Faceform) pricing and licence, Mixamo (known to have no face rig, not sourced here).
- No user reviews on big-eyed stylised faces beyond vendor statements (FaceKeys: anime heads with flat-texture eyes blink poorly; keep the model's own blink shapes).
