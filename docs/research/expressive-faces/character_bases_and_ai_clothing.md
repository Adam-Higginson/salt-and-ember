# Character-creator bases with animatable faces, combined with AI-generated clothing/hair (as of Dec 2026)

Method note: about 24 searches and fetches. Many claims come from search-result summaries of vendor pages, forum posts and marketing blogs. Primary-source quality is flagged where known. Many items in the brief were not researched; they are listed under Gaps.

## 1. Bases: face rig, stylisation, licence, price, scriptability, Godot export

### Takeaway
No base found gives a painterly, non-anime, ARKit-ready face with a clean commercial licence and a headless pipeline in one package. The closest fits:
- **VRoid/VRM**: the only path already working for the user. Face rig and Godot importer exist; the look is the problem.
- **MPFB2 (MakeHuman)**: CC0, scriptable through bpy, has viseme and ARKit-style shape-key packs. Its bodies are realistic, not stylised.
- **Reallusion CC4/CC5**: best tooling, but the licence is hostile to a game with swappable outfits.
- **MetaHuman**: now legal outside Unreal, but realistic only, and heavy.
- **Ready Player Me**: dead.

### Cited Findings

**VRoid Studio / VRM / XWear**
- XWear is both VRoid Studio's dress-up feature and the data format for outfits and accessories (`.xwear`). VRoid Studio v2.0.0 (Nov 2024) introduced it, and it is Windows/macOS only — [VRoid official notice](https://vroid.com/en/studio/notice/3rgHw1j8oCVkdWM0LKHBH6); [Game*Spark](https://www.gamespark.jp/article/2024/11/29/147353.html)
- The XWear Packager is a Unity Editor extension, installed via VRChat Creator Companion, that converts VRChat-ready avatars, costumes and accessories to XAvatar or XWear. It runs in Unity, not headless Blender, so it is not a natural fit for a Godot pipeline. The search summary said it didn't re-check whether the packager has changed since — [VRoid News](https://vroid.com/en/news/26gn98sTuPJQ53LxDQRyFg); [MoguraVR](https://www.moguravr.com/?p=259783)
- XWear costumes are sold on BOOTH, and a small number of free ones are on itch.io — [BOOTH example](https://booth.pm/en/items/8275074); [itch.io example](https://scaerietale.itch.io/festive-sweaters-xwear)
- pixiv's guidelines: unless a special clause applies, any individual or company may sell or commercially use meshes, textures and preset items from VRoid Studio, including modified presets. Third-party data keeps its own licence. The exact VRM-format terms and Article 11 of the Terms of Use were not retrieved — [VRoid Studio Guidelines](https://vroid.com/en/studio/guidelines)
- Blender round trip: VRM Add-on for Blender imports VRoid models and keeps the existing shape keys. Re-exporting an edited mesh can change it, so blendshape libraries should be added before the round trip. Pose or accessory edits may not survive a direct VRM export; the suggested workaround is FBX or a linked .blend. Keep the original `.vroid` file. A heavily edited VRM may no longer meet VRoid Studio's own restrictions — [Blender VRM add-on](https://extensions.blender.org/add-ons/vrm/); [CG Paws: replacing VRM mesh in Blender](https://cgpaws.substack.com/p/replacing-vrm-model-mesh-in-blender); [STYLY tutorial](https://styly.cc/tips/blender-vrm-export2/); [Tripo blog](https://www.tripo3d.ai/blog/blender-vrm); [Steam discussion](https://steamcommunity.com/app/1486350/discussions/0/3128289322284013436)
- Booth tooling warns that edited blendshapes can change vertex and polygon counts when brought back to Unity — [HANA_Tool v4](https://booth.pm/en/items/2604269)
- I found no source on how to de-anime a VRoid face by textures, proportions or sliders while keeping the blendshapes. See Gaps.

**godot-vrm (V-Sekai)**
- Supports Godot 4.0+ (asset library lists 4.1+). Imports VRM 0.0 and 1.0; exports VRM 1.0 only — [GitHub](https://www.Github.com/V-Sekai/godot-vrm)
- Expressions (mood and viseme blend shape binds) are implemented as animation tracks meant for a `BlendTree` `Add2`. Look-at only creates animation tracks, so the application builds a `BlendSpace2D`. Spring bones are implemented but "need optimization". MToon is implemented. Humanoid retargeting works. `VRMC_node_constraint` is buggy with retargeting. `.gltf` export can corrupt materials — [GitHub](https://github.com/V-Sekai/godot-vrm)
- A community fork targets Godot 4.3+ with performance work. I did not verify which Godot 4.7 builds each version supports — [awesome.ecosyste.ms listing](https://awesome.ecosyste.ms/projects/github.com%2Fv-sekai%2Fgodot-vrm)

**MakeHuman / MPFB2 (Blender)**
- MPFB 2.0.15 added "Face operations" with three shape-key packs: visemes01 (22 Microsoft-style), visemes02 (15 Meta-style, named `viseme_aa`, `viseme_CH`, `viseme_sil`…), faceunits01 (54 ARKit face units). They load as zero-weight shape keys on the base mesh, and each pack must be installed separately — [MPFB 2.0.15 notes](https://static.makehumancommunity.org/mpfb/releases/release_2015.html); [MPFB lip-sync docs](https://static.makehumancommunity.org/mpfb/docs/lipsync.html)
- 54 faceunits01 keys are not the standard 52 ARKit names. Verify before wiring a tracking pipeline — same sources.
- MPFB drives Blender shape keys directly, where MakeHuman used bone pose units — [MPFB 2.0.16 notes](https://static.makehumancommunity.org/mpfb/releases/release_2016.html)
- The docs page does not state a licence for the asset packs. The CC0 claim comes from third-party vendor pages (RealFace Rig and FaceKeys sample heads made with MPFB or MakeHuman and described as CC0). Verify before shipping — [RealFace Rig](https://superhivemarket.com/products/realface-rig); [FaceKeys](https://superhivemarket.com/products/facekeys)
- Paid add-ons that auto-generate ARKit 52 shape keys on a custom head: RealFace Rig ($29, realistic heads only), FaceKeys (also supports anime heads, 15 VRChat visemes), Faceit — [RealFace Rig](https://superhivemarket.com/products/realface-rig); [FaceKeys](https://superhivemarket.com/products/facekeys?variant=25300); [Faceit docs](https://faceit-doc.readthedocs.io/)
- Not verified: whether bpy scripting of MPFB is documented enough for headless batch use, and stylised targets. MPFB is chiefly realistic.

**Reallusion Character Creator 4 / 5**
- CC5 launched Aug 2025. A $199 ActorMIXER Pro add-on gates advanced features; a $499 bundle combines the core tools — [CG Channel](https://www.cgchannel.com/2025/08/reallusion-releases-character-creator-5/); [Digital Production](https://digitalproduction.com/2025/08/28/heres-character-creator-5-now-in-hero-quality-maya-friendly-metahuman-friendly-and-armed-with-actormixer/)
- Reallusion's magazine shows stylised-character workflows using the Headshot 3 AI plugin on CC5 — [Reallusion magazine](https://magazine.reallusion.com/post_tag/tools/page/8/)
- Headshot 3 "Mesh Workflow" turns a static 3D head into a rigged character, with 24 auto-detected alignment points. The page says eye blinks and expressions work on stylised characters but does not state that a custom head inherits the CC expression/blendshape set. Price not stated — [Reallusion Headshot](https://www.reallusion.com/character-creator/headshot/3d-head-from-mesh.html)
- glTF export is an open feature request in Reallusion's tracker, so the usual route is FBX. A community add-on, GoDNA Lite, imports CC4/CC5 FBX into Godot — [Reallusion tracker](https://www.reallusion.com/FeedBackTracker/Issue/glTF-export-support); [GoDNA Lite](https://store.godotengine.org/asset/danikakes/godna-lite/)
- Export to Unity/Unreal needs the "export licence" version of iContent — [Reallusion content page](https://www.reallusion.com/contentstore/charactercreator-official.html)
- Licence (forum, informal): under Standard or Extended you may not use Reallusion content in a character creation or customisation system. A user says in-game clothing switching needs an Enterprise licence. A Reallusion staff member (Peter) is quoted on the first point; the Enterprise claim is from a non-staff user — [Reallusion forum](https://forum.reallusion.com/PrintTopic550716.aspx); [Reallusion forum, Steam thread](https://forum.reallusion.com/PrintTopic549933.aspx)
- ARKit shapes can be generated with Reallusion's `rl_export_arkit_objs.py` script (NVIDIA guide) — [NVIDIA ACE docs](https://docs.nvidia.com/ace/omniverse-renderer-microservice/1.1/avatar-customization/reallusion-character-preparation.html)
- A CC-to-Blender pipeline plugin exists (soupday) — [GitHub](https://github.com/soupday/CCiC-Blender-Pipeline-Plugin)
- Scriptability of CC itself (headless/CLI) was not found.

**MetaHuman**
- From June 2025 MetaHumans can be used in Unity and Godot and sold in other engines. Free under US$1M annual revenue; above that, seat licences (reported at $1,850/yr). In non-Unreal engines the 5% Unreal royalty does not apply. UE 5.6+ is governed by the Unreal EULA; the older cloud MetaHuman Creator EULA applies to UE 5.5 and earlier — [CG Channel](https://www.cgchannel.com/2025/06/you-can-now-sell-metahumans-or-use-them-in-unity-or-godot/); [Digital Production](https://digitalproduction.com/2025/06/05/metahumans-graduate-ready-for-unity-godot-and-the-fab-cash-register/); [Epic licence page](https://www.metahuman.com/license). Seat price and threshold came from articles, so check the licence page.
- A direct CG Channel re-fetch returned HTTP 403, so the exact EULA wording was not read. Stylised limits were not researched; MetaHuman is a realistic system.

**Ready Player Me**
- Netflix announced the acquisition on 19 Dec 2025. RPM services, including the Avatar Creator SDK and PlayerZero, were scheduled to shut down around 30–31 Jan 2026. I did not confirm they actually went offline — [TechCrunch](https://techcrunch.com/2025/12/19/netflix-acquires-gaming-avatar-maker-ready-player-me/); [Road to VR](https://roadtovr.com/netflix-acquires-xr-avatar-startup-ready-player-me/); [BetaNews](https://betanews.com/2025/12/22/netflix-jumps-further-into-gaming-with-acquisition-of-ready-player-me/). Treat as not viable.

**Daz Genesis**
- A 3D game using Daz store content needs an Interactive Licence, which each product's creator may or may not offer. A bundle licence may cover bundle items (forum, conflicting thread). The Godot-via-Blender route (Diffeomorphic) is reported, with Iray materials not importing correctly — [Daz interactive licence info](https://www.daz3d.com/interactive-license-info); [Daz forum](https://www.daz3d.com/forums/discussion/686221/question-about-interactive-licenses). Not researched: Genesis 9 stylisation and face-rig details.

**Mixamo / Fuse**
- Fuse was discontinued in 2020. Its blendshape face rig could not be exported, and Mixamo itself provides no facial blendshapes — [Adobe Fuse FAQ](https://helpx.adobe.com/fuse/faq.html); [Wikipedia](https://en.wikipedia.org/wiki/Adobe_Fuse_CC); [Adobe community](https://community.adobe.com/t5/mixamo/can-i-add-facial-expressions-with-mixamo/m-p/11479675). Not a face solution; body animations only.

**Quaternius Universal Base Characters**
- Six models (Superhero, Regular, Teen; male and female), about 13k tris, CC0, FBX/glTF, humanoid rig compatible with retargeting; standard download is name-your-price, Source (rigged .blend) is $19.99. The page lists 20 hairstyles plus eye and skin colour options and does not mention facial blendshapes — [Quaternius page](https://quaternius.com/packs/universalbasecharacters.html); [itch.io](https://quaternius.itch.io/universal-base-characters)
- Modular Character Outfits – Fantasy (12 outfits, 62 parts) is described as compatible with the base heads — [itch.io](https://quaternius.itch.io/modular-character-outfits-fantasy)
- Probably no face rig, so you would add shape keys yourself (inference).

**Other**
- Free ARKit-ready stylised heads: no free, CC0, stylised head with all 52 ARKit shapes was found. Leads: Blender Studio stylised base meshes (CC0, no ARKit stated) and an OpenGameArt stylised female head (CC0). A free MetaHuman-derived ARKit head is for study only. Paid: stylised boy/girl heads with mouth shape keys, and TurboSquid/Superhive ARKit stylised characters (e.g. $79 TurboSquid nut mascot, Casual Female, Cartoon Baby Girl) — [Blender Studio](https://studio.blender.org/training/stylized-character-workflow/base-meshes/); [OpenGameArt](https://opengameart.org/content/free-3d-model-face-5-woman); [Dragonboots](https://dragonboots.gumroad.com/l/metahumanhead); [Superhive stylised heads](https://superhivemarket.com/products/stylized-male-and-female-head-base-mesh-3d-model-facial-rig-mouth-shape-keys-rigged-game-animation-ready); [TurboSquid](https://www.turbosquid.com/zh_cn/3d-models/stylized-cartoon-character-fully-rigged-arkit-face-rig-nut-mascot-3d-model-2499401). Licences of the Superhive/TurboSquid items were not checked.
- Avaturn: GLB export, a web SDK on npm, a GLB-to-FBX converter. Blendshape export and commercial licence terms not verified. The ARKit/visemes parameters that surfaced belong to Avatar SDK (MetaPerson), not Avaturn — [Avaturn blog](https://avaturn.me/blog/convert-glb-to-fbx); [npm](https://www.npmjs.com/package/@avaturn/sdk); [Avatar SDK curl exports](https://api.avatarsdk.com/samples/curl_exports)
- UMA (Unity): free, MIT/open source, Unity-only; face blendshape handling not verified. Not useful for Godot — [Unity Asset Store UMA 2](https://assetstore.unity.com/packages/3d/characters/uma-2-35611)

### Inferences
- Because the user's VRM faces already work in Godot, the cheapest face path is to keep VRoid or VRM face rigs and change the look in the head mesh, textures and MToon material. That path is unproven in these sources.
- CC's licence rules out reusing Reallusion content in a customisation system, and a swappable-outfit game may be read that way. This is an inference from forum posts and needs Reallusion's written answer.
- MPFB2 is the only scriptable, permissively licensed route found, but it needs a stylised head sculpted on top of its shape-key packs.

### Gaps
- Not researched: Synty, Blender Human Base Meshes, Union Avatars, in3D, Didimo/Popul8, Character Creator AI plug-ins beyond Headshot 3, VRM Add-on sample models, Daz Genesis 9 face rig.
- CC5 ARKit support and CC5 scriptability not confirmed.
- MetaHuman stylisation limits not covered.
- VRM format licence text and VRoid Terms of Use Article 11 not read.
- How to de-anime a VRoid face (textures, sliders, mesh edit) found no source.

## 2. Attaching AI or separately made clothing without tearing or clipping

### Takeaway
The best-evidenced fix for the user's problem is not shrinkwrap plus weight transfer on loose AI meshes. It is either (a) generating or fitting the outfit on the base body itself and hiding covered skin, or (b) treating hair and rigid accessories as bone-parented pieces. Paid Blender fitting add-ons target exactly this problem, but none documents a scripting API.

### Cited Findings
- **Outfit Refit 2.0 (Meshwright)** is a Blender add-on, Blender 4.2 LTS and 5.2, pure Python. Standard $19, Pro $29. It refits garments between humanoid rigs (VRM/VRoid, Mixamo, Rigify, Auto-Rig Pro, Character Creator, Daz Genesis, MakeHuman). It produces target-weighted copies, shows clearance in red, and hides covered skin with a Mask modifier. Developer-measured accuracy: tight cloth 0.6 mm median, loose cloth 2.9 mm (95th percentile 22 mm). Limits: hair cannot be fitted without the source avatar; fitting is rest-pose only; Pro rejects garments already using the target armature; Mirror, Array and Screw modifiers must be applied first. No scripting API or CLI is mentioned. Its requirement of a source body for the outfit means it fits garments made for another body, which an AI garment lacks (inference) — [Digital Production](https://digitalproduction.com/2026/11/24/outfit-refit-2-0-new-body-same-wardrobe-fewer-tears/); [Superhive docs](https://superhivemarket.com/products/outfit-refit/docs)
- Superhive also lists RadFit ("fit any outfit to any body") and a bundle with ClipFix and TightWear — [RadFit](https://superhivemarket.com/products/radfit--fit-any-outfit-to-any-body); [Dress Your Avatar Set](https://superhivemarket.com/products/dress-your-avatar-set/faq)
- **Blender Data Transfer / weight copying**: copy skin weights from a well-weighted body to the garment; automatic transfer is a starting point, and high-deformation areas and loose fabric need manual cleanup — [Tripo blog: clothes on a VRChat avatar](https://www.tripo3d.ai/blog/vrchat-how-to-add-clothes-to-avatar-easy)
- **Robust Weight Transfer** (Sent From Space): free or pay-what-you-want add-on based on a SIGGRAPH Asia 2023 paper on robust skin-weight transfer via weight inpainting, aimed at transfers across differing topology. Sources do not confirm clothing-specific use, and I did not confirm whether it is headless-callable — [80.lv](https://80.lv/articles/grab-this-one-click-blender-tool-for-effortless-weight-transfers); [Digital Production](https://digitalproduction.com/2025/04/04/weight-no-more-streamlining-blenders-weight-painting-with-robust-weight-transfer/); [paper code](https://github.com/rin-23/RobustSkinWeightsTransferCode)
- Other paid weight-transfer add-ons: WeightForge/WeightForge Pro (voxel skinning, clothing transfer, detects Auto-Rig Pro rigs but does not fix their weights), Weight Transfer, Weightflow Pro, Adaptive Auto Skinning (Auto-Rig Pro only, with a companion tool that carries shape keys onto outfits) — [WeightForge Pro](https://superhivemarket.com/products/weight-forge-pro-voxel-skinning-clothing-weight-transfer); [Adaptive Auto Skinning](https://superhivemarket.com/products/adaptive-auto-skinning)
- **Auto-Rig Pro**: community practice is one master skeleton with each outfit weighted to it and exported as a separate mesh. I found no official source for a "Smart skin"-to-clothing feature — [Unreal forum](https://forums.unrealengine.com/t/best-workflow-for-a-clothing-swap-system-in-ue5-blender-auto-rig-pro/2763194)
- **MochiFitter** (VRChat): Unity plugin with a Blender component, uses per-avatar profiles sold on BOOTH, requires ownership of the source outfit and target avatar, and a profile notes shoulder and hip weight issues to be fixed by recomputing weights in Blender. It also needs VRCFury or Modular Avatar to use. Unity-bound — [MoguraVR](https://www.moguravr.com/?p=280445); [BOOTH profile](https://booth.pm/en/items/8566970)
- **Lattice refit** in Blender is documented as a manual method — [80.lv](https://80.lv/articles/using-blender-s-lattice-modifier-to-fit-clothing-on-a-character)
- **Head and neck seams** are a known modding problem. Fixes: shared seam vertex group with normal transfer, matching material settings, overlapping neck geometry, and seam-matching scripts. A detached head needs neck/head weights or it will not bend with the body — [BG3 wiki: fixing neck seams](https://bg3.wiki/wiki/Modding:Fixing_neck_seams); [Nexus Mods socket method](https://forums.nexusmods.com/topic/8835348-good-bye-neck-seam-the-socket-method)
- **Tripo** segmentation splits a character into head, torso, limbs, clothing and accessories. Hair is the weak spot: generated hair often fuses with the scalp. Segmentation v1 retires on 1 Dec 2026 in favour of v2; an independent quality test was not found — [Scenario help](https://help.scenario.com/articles/9861107995-tripo-segmentation-the-essentials); [Tripo blog](https://www.tripo3d.ai/blog/auto-split-model-into-parts)
- **Meshy**: rigs humanoid models and exports FBX or GLB; its docs say to rig by hand for a custom skeleton. Nothing found on fitting its garments to a base body — [Meshy rigging docs](https://docs.meshy.ai/webapp/guides/3d-model/rigging)
- **Research garment generators**: DressCode (text to sewing patterns; texture limited to simple repetitive patterns), ChatGarment (images or text to GarmentCode JSON), GarmentDiffusion (faster sewing-pattern generation), Garment3DGen (template deformation; only a secondhand description found). Academic papers; none verified as a usable tool, and none was shown to export game-ready rigged meshes — [DressCode](https://arxiv.org/html/2401.16465v4); [ChatGarment](https://arxiv.org/html/2412.17811v3); [GarmentDiffusion](https://arxiv.org/html/2504.21476v3); [paper on joint human and garment generation](https://arxiv.org/pdf/2503.12052)
- Hide-covered-skin options: Outfit Refit's Mask modifier; or, in a Godot-oriented workflow, cut holes in a body copy and Data Transfer normals and weights to keep smooth shading at the seams — [Godot forum: RPG clothing system](https://forum.godotengine.org/t/3d-rpg-clothing-and-inventory-system-using-godot-4-and-blender/114842)

### Inferences
- The user's tearing is typical: proximity-based transfer from a body to a baggy generated garment gives wrong weights at armpits and hems. The sources point to checking and cleaning weights or fitting from a matching source body.
- Hair and hats as rigid head-bone pieces sidestep the whole problem, as the user found. Extending that idea to whole rigid pieces (collar, cape, pauldrons) is consistent with the sources, though none demonstrates it for AI meshes.
- The "whole clothed body with the base's head attached" approach is consistent with the neck-seam and Headshot 3 material, but I found no source showing an indie dev shipping it with an AI-generated body.

### Gaps
- Not found: scripting or CLI documentation for Outfit Refit, RadFit, WeightForge, Robust Weight Transfer, Mesh Data Transfer, Cloth Weaver, KiseteNe, Modular Avatar, AvatarTools, Dresstools. Marvelous Designer, Rodin and Hunyuan3D clothing were not researched.
- No source tested "generate the outfit from a turnaround of the dressed base" with Meshy/Tripo.
- Style3D AI not researched.

## 3. Evidence of indie devs shipping a hybrid (creator head plus AI or kitbashed body, clothes, hair)

### Takeaway
I found no documented shipping example of the exact hybrid. Adjacent material is thin.

### Cited Findings
- Meshy markets an avatar use case (Roblox avatars, 3D avatars) but offers no case study of a creator-base-plus-Meshy-clothing game — [Meshy 3D avatar use case](https://www.meshy.ai/ko/use-cases/3d-avatar)
- A Godot plugin, Configura, markets a character-creation tool supporting blendshapes, bone deforms and swappable meshes, and imp0str sells a "Modular 3D Character System" for Godot 4.7 on itch.io. Neither is shown with AI clothing; their quality was not tested — [Configura forum post](https://forum.godotengine.org/t/plugin-release-configura-a-character-creator-creation-tool/141683); [itch.io](https://imp0str.itch.io/modular-3d-character-system)

### Gaps
- Reddit (r/godot, r/aigamedev, r/VRoid, r/blender) and YouTube were not reachable or searched in this pass. No evidence either way.

## 4. Modular outfits in Godot 4: skeleton sharing, hiding skin, blend shape cost

### Takeaway
The standard pattern is one shared skeleton, one MeshInstance3D per outfit part, toggled by visibility or instantiated on demand. Shape keys are the known cost.

### Cited Findings
- Common approach: rig every outfit to the body skeleton in Blender, export rig, body and clothes, then show or hide items. A code variant reparents the cloth mesh under the body skeleton and sets its `skeleton` path — [Godot forum: scalability of skeleton, animation and outfits](https://forum.godotengine.org/t/managing-scalability-of-skeleton-animation-and-outfits-for-3d-characters-from-blender-to-godot/130681); [Godot forum: character customization](https://forum.godotengine.org/t/character-customization-in-godot-3d/59840)
- One user reports that hidden outfits are not rendered but remain loaded in VRAM, and argues for instantiating the equipped outfit at runtime from separate files — [Godot forum: scalability thread](https://forum.godotengine.org/t/managing-scalability-of-skeleton-animation-and-outfits-for-3d-characters-from-blender-to-godot/130681)
- Same bone names do not make animations shareable across separate Skeletons; use a BoneMap with `SkeletonProfileHumanoid` — [Godot docs: retargeting](https://docs.godotengine.org/en/latest/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- A forum answer warns that too many shape keys significantly reduce performance, and suggests head swap as a "clothing item", split body materials for skin colour, and hiding body parts by cutting the mesh — [Godot forum: NPCs with interchangeable clothes and heads](https://forum.godotengine.org/t/making-npcs-with-interchangeable-clothes-and-heads/145616)
- Occlusion groups: name Blender meshes with group lists and let a prefixed "-" group hide others when shown — [Godot forum: RPG clothing system](https://forum.godotengine.org/t/3d-rpg-clothing-and-inventory-system-using-godot-4-and-blender/114842)
- Blender-to-VRM tooling already assumes the same one-skeleton, many-meshes layout; face blend shapes live on the head mesh only (inference from VRM conventions, not cited).

### Inferences
- Keep facial blend shapes on one head mesh and keep outfits as separate skinned meshes with no shape keys. That limits shape-key cost and lets clothing swap without touching the face.
- The head-neck seam then becomes the main visual risk, as in section 2.

### Gaps
- No measurements of blend-shape cost in Godot 4.7 for a VRM-sized face (about 50–60 shapes). The forum claim is anecdotal.

## 5. Known failure modes

### Cited Findings
- VRM: blendshape libraries must be added before the Blender round trip; direct VRM export can drop edits; the result may no longer satisfy VRoid Studio's limits — see section 1 sources.
- godot-vrm: look-at needs user-built blend spaces; spring bones need optimisation; node constraints buggy with retargeting; `.gltf` export can corrupt materials — [GitHub](https://github.com/V-Sekai/godot-vrm)
- CC: licence bar to runtime customisation; no native glTF; ARKit via script — section 1.
- Daz: per-product interactive licence; Iray materials fail in Godot — section 1.
- RPG/VRChat fitting: weights at shoulders and hips; loose cloth and hair not fitted; fitting only in rest pose — [Digital Production](https://digitalproduction.com/2026/11/24/outfit-refit-2-0-new-body-same-wardrobe-fewer-tears/); [MoguraVR](https://www.moguravr.com/?p=280445)
- Source-free fits (no original body) exposed about 30% more skin under animation in the developer's own tests — [Digital Production](https://digitalproduction.com/2026/11/24/outfit-refit-2-0-new-body-same-wardrobe-fewer-tears/)
- Tripo hair merges with the scalp — [Tripo blog](https://www.tripo3d.ai/blog/auto-split-model-into-parts)

### Gaps
- Failure modes for MPFB, Quaternius and MetaHuman in a Godot pipeline were not found.
