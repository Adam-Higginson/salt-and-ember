# Face drivers (audio/video/text/procedural) and what AI-assisted indie devs do for faces (2025-2026)

Research depth note: about 16 tool calls, mostly search snippets plus 3 page fetches. Many items are search-summary level, not read in full. Items marked UNVERIFIED rest on my background knowledge or on a single secondary source.

## (a1) Audio-to-face drivers: NVIDIA Audio2Face-3D, and what rig each needs

### Takeaway
NVIDIA open-sourced Audio2Face-3D in 2025 (SDK MIT, training framework Apache, models under the NVIDIA Open Model Licence, with plugins for Maya and UE5 only). It is the strongest audio-to-ARKit-blendshape option, but it is NVIDIA-GPU/Docker/C++-centric, has no Godot integration, and assumes a realistic ARKit-52 rig. For a cosy stylised game it fits only as an offline baking tool, and only if the faces carry the ARKit blendshapes.

### Cited Findings
- Released components: A2F-3D SDK (C++, Python source listed), training framework v1.0, regression v2.3 and diffusion v3.0 lip-sync models (Mark, Claire, James), Audio2Emotion v2.2 and experimental v3.0, Maya plugin, UE5 plugin (5.5/5.6), a NIM container exposing gRPC, and a Claire sample dataset. — [NVIDIA Audio2Face-3D README](https://raw.githubusercontent.com/NVIDIA/Audio2Face-3D/release/README.md)
- Licences: SDK MIT; training framework Apache; Maya and UE5 plugins MIT; models NVIDIA Open Model Licence; Audio2Emotion models custom licence, use allowed with Audio2Face only; NIM under the NVIDIA Software License Agreement; Claire dataset evaluation only. — [README](https://raw.githubusercontent.com/NVIDIA/Audio2Face-3D/release/README.md)
- The v2.3 Mark model card says it is usable commercially and non-commercially but requires compliance with the NVIDIA Open Model Licence. — [HF model card](https://huggingface.co/nvidia/Audio2Face-3D-v2.3-Mark/blob/main/README.md)
- Output: lip sync, emotion from speech tone, jaw/tongue/eye motion and skin deformation, driving a character by mesh deformation, joint transforms or blendshape weights. The README itself does not mention ARKit. — [README](https://raw.githubusercontent.com/NVIDIA/Audio2Face-3D/release/README.md)
- ARKit: the paper says post-processing blendshape decomposition yields ARKit blendshape weights usable by MetaHuman or custom rigs. — [Audio2Face-3D paper](https://arxiv.org/html/2508.16401v1). Release notes say optional tongue output adds 16 weights to the 52 face weights. — [NIM release notes](https://docs.nvidia.com/ace/audio2face-3d-microservice/2.0/text/changelog.html)
- Open-sourcing news with the Maya and UE5 plugins. — [TweakTown](https://www.tweaktown.com/news/107951/nvidia-ai-powered-audio2face-animation-model-is-now-open-source-for-all-developers/index.html), [NVIDIA dev blog](https://developer.nvidia.com/blog/nvidia-open-sources-audio2face-animation-model)
- Godot is not mentioned anywhere in the README. The SDK uses NVIDIA GPUs for acceleration and falls back to CPU. The Maya plugin exports Maya keyframes or FBX. — [README](https://raw.githubusercontent.com/NVIDIA/Audio2Face-3D/release/README.md)

### Inferences
- Plausible Godot route (my inference, not documented): run A2F-3D offline in Maya or via the SDK/NIM, export blendshape weight curves (FBX or JSON), convert to Godot blend-shape tracks. That needs a Maya licence or custom SDK scripting; heavy for a solo dev with dialogue shown as text.
- The models are trained on realistic faces; stylised or painterly faces with ARKit shapes will work in principle, but quality is not evidenced anywhere I found.

### Gaps
- Whether the runtime SDK builds and runs on Windows without the NIM. Not stated in what I read.
- Any Godot user reports of A2F-3D. Found none.

## (a2) Other audio-to-face and viseme drivers

### Takeaway
Cheapest paths: Rhubarb (offline, few mouth shapes, MIT per my recollection, one Godot 4 add-on "Baked Lipsync"), or TTS/forced-alignment timings mapped to a small viseme set. Oculus LipSync is end of life. Azure gives visemes plus ARKit-ordered blend shape frames but needs Azure TTS. Research models (UniTalker, EmoTalk, SAiD) output ARKit weights but have unverified licences and no Godot path.

### Cited Findings
- Godot "Baked Lipsync" (Godot 4.3, MIT, submitted 2025-01-13): editor tool uses Rhubarb to bake mouth-shape data for pre-recorded audio into resources; at runtime a node emits a signal on each mouth-shape change that your code uses; 2D and 3D examples; no live microphone input. — [Godot Asset Library](https://godotengine.org/asset-library/asset/3629), [Godot store page](https://store.godotengine.org/asset/fbcosentino/baked-lipsync/)
- A forum thread reports problems with Baked Lipsync on Godot 4.4 and 4.5 (I saw the title only, not the content). — [Godot forum](https://forum.godotengine.org/t/problems-with-baked-lipsync/128181)
- AniMesuro "Rhubarb Lip Sync Third Party Integration": asset page lists Godot 3.2 and is about five years old; Godot 4 support unconfirmed. Needs the Rhubarb binary separately. — [GitHub](https://www.github.com/AniMesuro/rhubarb-lipsync-tp-integration-godot), [Asset Library](https://godotengine.org/asset-library/asset/659)
- Rhubarb's mouth-shape count (about 9: A-H plus X) and MIT licence are from my background knowledge. UNVERIFIED in this session; check https://github.com/DanielSWolf/rhubarb-lip-sync.
- Oculus Lipsync: 15 visemes (sil, PP, FF, TH, DD, kk, CH, SS, nn, RR, aa, E, ih, oh, ou); plugin is end of life; Meta points to the Movement SDK and the OpenXR extension XR_META_face_tracking_visemes. — [Meta docs](https://developers.meta.com/vr/documentation/unreal/audio-ovrlipsync-viseme-reference/), [Meta docs (Unity)](https://developer.oculus.com/documentation/unity/audio-ovrlipsync-unity)
- Azure Speech: blend shape output is a JSON 2D matrix at 60 fps, 55 values per frame, requested via SSML `mstts:viseme`; one developer says naming/order matches ARKit and reports poor quality on one voice. — [Microsoft Learn](https://learn.microsoft.com/azure/ai-services/speech-service/how-to-speech-synthesis-viseme), [Q&A on quality](https://learn.microsoft.com/en-us/answers/questions/1185396/azure-speech-poor-viseme-blendshape-quality). The viseme-ID-to-shape table was not retrieved. Also a Q&A titled "Why does Viseme Callback no longer deliver blendshapes?" suggests behaviour changed (not read). — [Q&A](https://learn.microsoft.com/en-us/answers/a/1388858)
- ElevenLabs: I found no official viseme output. It offers character-level timestamps from `/v1/text-to-speech/{voice_id}/with-timestamps` and a separate Forced Alignment API; mapping to visemes is the developer's job (the viseme-mapping claim is from a third-party guide). — [ElevenLabs API ref](https://elevenlabs.io/docs/sv/api-reference/text-to-speech/convert-with-timestamps.md), [Forced alignment](https://elevenlabs.io/docs/capabilities/forced-alignment), [third-party guide](https://contra.com/p/3rseUAos-mastering-speech-sync-with-eleven-labs-api-a-comprehensive). Inworld TTS also documents timestamps. — [Inworld docs](https://docs.inworld.ai/tts/capabilities/timestamps.md)
- Research models: UniTalker (SenseTime) outputs several annotation conventions including 51-dim ARKit blendshapes, code and data on the project page; EmoTalk is blendshape-based but a later paper says its converter was not released; FaceDiffuser and SAiD produce ARKit-style blendshapes. Licences not confirmed for any. — [UniTalker paper](https://arxiv.org/pdf/2408.00762v1), [EmoTalk](https://arxiv.org/pdf/2303.11089), [SAiD](https://arxiv.org/pdf/2401.08655), [FaceDiffuser](https://arxiv.org/pdf/2309.11306)
- Lipsync Studio for Blender (Superhive) and Blender Rhubarb add-ons exist for baking mouth animation in Blender. — [Superhive](https://superhivemarket.com/products/lipsync-studio--audio-driven-mouth-animation-for-blender/docs), [blender_rhubarb_lipsync_ng](https://github.com/Premik/blender_rhubarb_lipsync_ng)

### Inferences
- Rhubarb-style 6-9 mouth shapes map directly to 2D texture mouths or a handful of shape keys; this is the lowest-rig-requirement driver. Baking offline from voice barks fits the "text dialogue + short barks" scope.
- For text-only dialogue, no audio exists; a procedural "talk flap" tied to typewriter characters (or vowel-based mouth shapes per letter) is the realistic option. I found no source for this; it is my inference.

### Gaps
- Not covered (no search done): uLipSync (Unity-only, as far as I recall, UNVERIFIED), JALI, SALSA, Convai/Inworld face output, Godot 4 live viseme add-ons other than Baked Lipsync.
- Licences for UniTalker, EmoTalk, SAiD, FaceDiffuser unconfirmed.

## (a3) Video-to-face capture and ARKit rig tooling

### Takeaway
MediaPipe Face Landmarker gives 52 ARKit-like blendshape scores from webcam/video, so it can drive an ARKit-52 rig, but it needs a human performer and there is no Godot integration found. The practical bottleneck is creating ARKit shape keys on a custom head: several Blender add-ons automate it, with realistic-head assumptions.

### Cited Findings
- MediaPipe Face Landmarker optionally returns 52 blendshape scores, "similar to ARKit". — [Google docs](https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker)
- Licence: model cards reference Apache 2.0, but a Nov 2026 forum post asks whether Apache 2.0 covers the whole `face_landmarker.task` bundle; unanswered in what I saw. — [Google AI forum](https://discuss.ai.google.dev/t/mediapipe-face-landmarker-license-coverage-and-third-party-hosting-clarification/197824.md)
- Blender ARKit shape-key tools: FaceKeys (automatic, Blender 4.2+, paid), RealFace Rig (realistic heads, paid), Faceit (semi-automatic, paid), ShapeKeyGen (paid), ARKit Blendshape Tools (Blender Extensions, 52 plus 18 extras to refine), ARKitBlendshapeHelper (GitHub, needs a Rigify meta-rig and 52 hand-posed frames). Users note no corrective shapes for combined shapes. — [FaceKeys](https://superhivemarket.com/products/facekeys), [RealFace Rig](https://superhivemarket.com/products/realface-rig), [Faceit docs](https://faceit-doc.readthedocs.io/), [ShapeKeyGen](https://superhivemarket.com/products/shapekeygen), [Blender Extensions](https://extensions.blender.org/add-ons/arkit-blendshape-tools/), [ARKitBlendshapeHelper](https://github.com/elijah-atkins/ARKitBlendshapeHelper)
- Research: OmniFaceRig (June 2026) takes a static mesh and produces a FACS-based rig with up to 155 blendshapes plus inner-mouth geometry; it frames facial rigging as still labour-intensive. — [arXiv 2606.08043](https://arxiv.org/html/2606.08043v1). Did not check for released code/licence.
- Tripo's own blog claims auto-rig with 50+ blendshapes and says raw generated meshes have asymmetries needing cleanup; vendor claims, unverified. — [Tripo blog](https://www.tripo3d.ai/blog/explore/blendshapes-facial-animation-for-ai-generated-heads)

### Inferences
- Video capture is overkill for a many-character cosy game; its value is baking a small library of reusable expression clips.

### Gaps
- Live Link Face, FaceCap, Rokoko Face, Move.ai: not searched. Godot import of baked ARKit curves via glTF (morph target animation tracks): not verified in this session (I believe Godot 4 imports glTF morph weights as blend-shape tracks, UNVERIFIED here).
- Meshy facial rig/blendshape support: found nothing.

## (a4) Minimal viable expressiveness in stylised games

### Takeaway
The best evidence found is Wind Waker: Nintendo went for more patterns of eyes and mouth, built from separate eye/brow/mouth pieces, not a full blendshape face. I found no shipped-game data or GDC talk on "blink + look-at + 5-8 presets + mouth flap" specifically.

### Cited Findings
- Wind Waker Link's eyes, brows, pupils and mouth are described as separate pieces/meshes; one commenter says eyes are a texture sheet. A blog's "dozens of mouth shapes" claim is unsourced. — [Link's Expressions (Medium)](https://medium.com/@gordonnl/links-expressions-eb7beae2c62c), [Polycount](https://polycount.com/discussion/comment/1655607)
- Nintendo designers said larger eyes led them to increase the number of eye and mouth patterns for richer expression. — [Iwata Asks](https://iwataasks.nintendo.com/interviews/wiiu/wind-waker/0/2)
- Pixar's Detached Facial Features paper uses a blank face surface with features placed on it, a comparison for modular faces. — [Pixar paper](https://graphics.pixar.com/library/DFF/paper.pdf)
- A devlog commenter reports clamping emotion animation scales so the face does not distort, a typical failure when blending blendshapes. — [itch.io post](https://itch.io/post/5497394) (summary only, not read in full)

### Inferences
- A rig supporting: eyelid close (blink), eye look direction, brow up/down/angry/sad, 3-5 mouth shapes (closed, open, wide, round, smile/frown) covers 5-8 presets plus flap. Texture/UV-swapped faces cover this with zero blendshapes.

### Gaps
- No GDC talk, Reddit thread or shipped-game postmortem located about minimum facial animation in cosy games.

## (b) What AI-assisted devs do for faces; agent pipelines

### Takeaway
I found almost no first-hand reports about faces from AI-3D-generator users. The visible pattern is: the workflow stops at body animation (Meshy or Mixamo), and faces are either avoided (faceless/stylised) or left as an open problem. Agent tools for VRM/VRoid exist but are mostly fragile and expression-poor.

### Cited Findings
- George Kal (Mar 2026) describes an ARPG scene: concept art, Meshy models, character animated in Meshy or Mixamo, Claude Code + Godot MCP to recreate the scene; no mention of faces. — [X post](https://x.com/georgevibing/status/2037115403130777731?lang=en)
- The Red Scarf (Claude Code + Tripo + Godot demo) uses a faceless statue as a character, per its description; a creative choice, page itself returned 403 on fetch so only the search snippet was seen. — [Tripo tutorial](https://www.tripo3d.ai/tutorials/the-red-scarf-claude-code-tripo-godot)
- Meshy's Godot bridge needs a paid plan; free plan is CC BY 4.0 (from a tools roundup, secondary). — [Ziva roundup](https://ziva.sh/blogs/best-ai-tools-for-godot-game-engine)
- VRoid MCP (mcp-vroid) drives VRoid Studio by GUI automation (new character, colours, export) and the author warns it is fragile. — [Glama listing](https://glama.ai/mcp/servers/nhodges/mcp-vroid)
- A DEV Community series drives avatar expressions in Unity from Cline/Cursor via MCP, mapping expression keys to emotions (sad, angry, surprised). — [DEV post](https://dev.to/webdeveloperhyper/how-to-make-ai-controled-avatar-2-vroid-mcp-cline-and-cursor-unity-2imk)
- Other VRM MCPs: VRMCP (Claude Desktop controls a VRM in a browser), agent-vrm-mcp (AgentVRM, speech and expressive animation), VRM Toolkit (inspect/validate). Charakuru builds a rigged VRM from one drawing; its creator says it still lacks expressions and eye movement. — [VRMCP](https://glama.ai/mcp/servers/lvncer/vrmcp), [agent-vrm-mcp](https://pypi.org/project/agent-vrm-mcp/), [VRM Toolkit](https://mcpservers.org/servers/dwarehouse1/vrm-toolkit-mcp), [Charakuru](https://alphasignal.ai/news/charakuru-turns-a-single-2d-drawing-into-a-rigged-3d-avatar)
- Reference: VRM models carry a standard expression set (happy, angry, sad, etc., blink, visemes aa/ih/ou/ee/oh) — from my background knowledge, UNVERIFIED here; check the VRM spec.

### Inferences
- VRM/VRoid heads are the one route that ships with a ready expression and viseme blend-shape set, which matches this project's existing VRoid work, but the agent-driven tools found are weak on face quality.

### Gaps
- No r/aigamedev, r/godot, r/IndieDev, HN or YouTube accounts of face handling found (search returned none; WebSearch is weak on Reddit). No Blender-MCP+Faceit report, no MPFB or Character Creator automation found. No consensus recommendations or common failure stories could be sourced; do not present any as established.
