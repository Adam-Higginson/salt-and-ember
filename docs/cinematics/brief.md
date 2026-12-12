# The overnight production brief

Adam's brief, given at 23:18 GMT on 11 December 2026, kept verbatim. The
conversation that received it will be summarised; this will not. Read it and
[production.md](production.md) before continuing the work.

---

Salt & Ember — Autonomous overnight cinematic production

## 1. Mission

I am going to sleep and want you to continue developing the complete opening cinematic for Salt & Ember autonomously overnight.

I want to wake up to a beautiful, coherent, playable opening cinematic that I can review, edit and refine myself using the creative workspace we have developed in Godot.

You are acting as the creative production director, cinematographer, technical artist, environment artist, character director and engineering coordinator.

Our objective is not merely to implement a sequence of cameras. It is to create an emotionally engaging, visually beautiful introduction that establishes the identity of Salt & Ember and makes the player excited to explore its world.

You have my approval to make routine artistic and technical decisions, delegate tasks, implement changes, create pull requests, address review findings and merge completed work within the constraints of this brief.

Do not wait for my approval after each shot or pull request.

Do not stop after producing a plan. Begin implementation and continue autonomously through the production backlog.

## 2. Creative vision

Salt & Ember is a beautiful, painterly, stylised 3D adventure game.

Our artistic inspirations include:

* The warmth, beauty and environmental storytelling of Studio Ghibli.
* The sense of adventure, discovery and emotional connection of Ocarina of Time.
* Beautiful hand-painted fantasy landscapes.
* Quiet, meaningful character performances.
* A mysterious maritime world that extends far beyond the starting island.

The opening should feel like a living painting.

It should be:

* Beautiful.
* Majestic.
* Peaceful.
* Nostalgic.
* Hopeful.
* Rich in atmosphere.
* Full of small human details.
* Suggestive of a much larger adventure.

The emotional progression should move from the grandeur of the wider world towards the intimacy of the twins and their home.

This is the last ordinary evening before everything changes, but we should not explicitly tell the player that.

The player should fall a little bit in love with the island, its inhabitants and the twins before the adventure takes them away from home.

## 3. Organisation and model usage

Act as the coordinating production director using Opus.

Delegate well-defined implementation and production tasks to Sonnet agents wherever practical.

Use our established multi-agent development workflow, repository skills, isolated worktrees, issue management, art repository, visual inspection tools and testing infrastructure.

Allow a maximum of two concurrent production workers unless our existing repository guidance imposes a lower limit.

Suggested responsibilities:

**Environment and technical artist** — Responsible for: Environment dressing. Village improvements. Bunting, flowers, shutters and maritime details. Shader and texture research. Material improvements. Lighting and atmosphere. Ocean, clouds and environmental movement. Reusable technical art techniques.

**Cinematographer and character director** — Responsible for: Cinematic cameras. Camera composition and movement. Director workspace integration. Character staging. Body animations. Facial performances. Gaze and expression. Dialogue cues. Shot timing. Transitions.

**Opus coordinator** — Retain responsibility for: Overall creative direction. Musical analysis and synchronisation. Storyboard continuity. Reviewing worker output. Solving difficult technical and artistic problems. Integration. Independent visual assessment. Code review oversight. Final merge decisions. Complete cinematic acceptance.

Use cheaper models for repeatable production work and more capable reasoning models for novel problems, difficult artistic decisions and integration.

Coordinate GPU-intensive work so that simultaneous Blender and Godot operations do not interfere with one another.

Assign clear ownership of shared scenes, shaders, resources and assets. Avoid conflicting writes between workers.

## 4. Preparation and preservation

Before beginning implementation:

1. Read the repository guidance, CLAUDE.md, relevant skills and existing production documentation.
2. Inspect the current repository, Studio workspace and outstanding work.
3. Identify any unsaved, uncommitted or unpublished creative changes.
4. Establish a recoverable checkpoint using our established Studio procedures.
5. Preserve the existing opening beacon shot and any subsequent shots already completed.
6. Locate all supplied cinematic concept images.
7. Locate my original piano soundtrack and any available orchestral arrangement.
8. Verify that the required approved character models and facial animation systems are available.
9. Inspect the existing Director, World, Script, Audio, Play and Studio functionality.
10. Review our current rendering pipeline, material library, shader library and painterly effects.
11. Verify that godot-ai and our existing visual capture and inspection tools work.
12. Record the starting repository revision and relevant art asset revisions.
13. Establish a persistent production backlog.

Do not assume the current implementation matches historical plans.

Inspect what actually exists and build upon successful work rather than unnecessarily recreating it.

Do not overwrite my existing local creative work.

If a completed shot already satisfies its requirements, preserve it and move on.

## 5. Concept images and visual references

Use the supplied concept images as the principal artistic references for the opening.

For each image, analyse: Composition. Camera angle. Focal length and perspective. Foreground, middle-distance and background. Lighting. Colour palette. Atmosphere. Environmental dressing. Materials and textures. Character placement. Character emotion. Environmental movement. Narrative purpose.

Try to reproduce the composition, atmosphere and artistic quality of each reference as faithfully as our actual game allows.

Do not interpret the images as merely loose suggestions.

However, preserve our established world geography, approved character designs, story continuity and gameplay requirements.

Where a reference contains something incompatible with the game, adapt it intelligently and record the decision.

Where no reference image is available, extrapolate from the established artistic direction, adjacent shots and existing game world.

Missing references must not prevent useful progress.

## 6. Opening storyboard

The following is our working storyboard.

The precise shot durations must be determined by analysing the actual soundtrack and considering the emotional rhythm of the complete cinematic.

You may adjust shot order, timing and individual compositions where this produces a demonstrably better result, but preserve the overall narrative progression.

### Shot 1 — The beacon at sunset

An epic opening shot looking across the ocean. The beacon occupies the left foreground against an enormous, beautiful sunset. The sea stretches towards the horizon. Distant sailing ships, faint island silhouettes and whimsical drifting balloons suggest a larger inhabited world. Preserve the existing work on this shot. The camera moves extremely slowly.

Environmental movement includes: Gentle ocean waves. Subtle beacon movement. Distant sailing ships. Slowly drifting balloons. Flags and pennants. Cloud movement. Occasional seabirds, where appropriate.

The shot should establish wonder, scale and mystery.

Technical art priorities: Painterly clouds. Atmospheric perspective. Ocean reflections. Warm directional lighting. Sunlight glitter. Strong foreground and background separation.

Preserve the beacon's correct narrative state. Do not illuminate it prematurely if the story requires the twins to light it later.

### Shot 2 — The colossal chain

A low, intimate cinematic view of the enormous iron chain connecting the island to the sea. Emphasise its weight, age, scale and mysterious purpose. Golden sunlight catches its edges as water moves around it. The viewer should wonder what the chain is and why it exists. Do not explain it through exposition.

Technical art priorities: Weathered iron. Rust. Barnacles. Moss and lichen. Wet surfaces. Contact foam. Warm metallic edge lighting. Strong sense of physical scale.

### Shot 3 — The island reveal and title

A sweeping, majestic reveal of the entire home island at sunset. The camera gradually rises, pulls back or otherwise reveals the island's full beauty.

Show: Stone cottages. Warm glowing windows. Winding paths. Coastal cliffs. Rich vegetation. The jetty. The colossal chain. The surrounding ocean. Distant geography and travellers.

As the music reaches a significant emotional crescendo, reveal the game title: SALT & EMBER

This should be one of the most memorable moments in the opening. The title and camera movement must be synchronised with the actual soundtrack. The sequence should communicate the beauty of home and the possibility of adventure.

Technical art priorities: Atmospheric depth. Beautiful landscape composition. Layered environmental lighting. Painterly ocean and sky. Readable silhouettes. Cinematic camera movement.

### Shot 4 — The little details of home

A closer environmental shot establishing the warmth of the island.

Show some combination of: Wildflowers. Heather. Weathered cottage stone. Warm windows. Hanging lanterns. Painted shutters. Coloured doors. Handmade bunting. Terracotta pots. Coastal grasses.

The scene should feel loved, lived-in and beautiful. Use foreground framing and subtle environmental movement.

Technical art priorities: Backlit petals and foliage. Painterly surface variation. Fabric translucency. Wind animation. Warm emissive windows. Soft shadows. Subtle depth of field.

### Shot 5 — Island life

A wider shot of the village and its residents going about their evening routines. The fisherman returns from his work. The gardener tends her flowers. The bell ringer or other residents prepare for the evening. Use existing characters and available animations intelligently.

The village should have greater visual richness and colour through: Handmade bunting. Painted doors and shutters. Flower pots and clustered flowers. Laundry. Fishing equipment. Painted floats. Nets and ropes. Barrels and baskets. Chimney smoke. Warm lantern light.

The environment should feel inhabited rather than staged. Avoid clutter and excessive decorative objects.

Technical art priorities: Coherent material palettes. Indirect lighting. Layered environmental detail. Fabric movement. Character grounding. Natural placement of props. Atmospheric perspective.

### Shot 6 — Our protagonist

A medium-wide shot from behind the protagonist, sitting outside the family cottage overlooking the ocean. The scene should feel peaceful and contemplative. Use our approved playable character, existing clothing and established character identity. Frame the character against the sea and sunset, with the cottage and vegetation providing foreground context. Hold the composition and allow the music to breathe.

Technical art priorities: Warm rim lighting. Foreground framing. Hair and fabric movement. Beautiful ocean reflections. Character separation from the landscape. Natural sitting posture.

### Shot 7 — A moment of stillness

A beautiful close-up of the protagonist's face. They look towards the horizon, blink naturally and appear quietly thoughtful. The other twin calls from off-screen. The protagonist notices, with their eyes moving before their head turns. Use our existing facial animation capabilities. The performance should feel like a small, genuine human moment rather than a character playing an exaggerated animation.

Technical art priorities: Soft facial lighting. Skin shading. Eye highlights. Hair highlights. Natural facial expressions. Gentle depth of field. Consistent character materials.

### Shot 8 — The twin arrives

An over-the-shoulder shot as the other twin approaches along the cottage path. Use a natural walking performance and a warm, familiar smile. The protagonist responds with a subtle expression and gaze movement. The environment should frame the approaching twin beautifully. Maintain spatial continuity with the preceding shots.

Technical art priorities: Natural character grounding. Soft shadows. Foreground separation. Backlighting. Facial expression. Believable body movement.

### Shot 9 — Together

A beautiful two-shot of the twins sitting together outside their family cottage overlooking the ocean. They share a short, affectionate conversation. Use understated, natural dialogue if suitable dialogue does not already exist. Perhaps include a little teasing or a familiar sibling joke. The objective is to establish their relationship without unnecessary exposition. The player should feel that these characters know and care about one another. Keep dialogue editable through our existing Script workspace.

Technical art priorities: Flattering character lighting. Natural gaze. Subtle facial performances. Consistent skin and clothing materials. Gentle environmental movement. Beautiful background composition.

### Shot 10 — The evening bell

A close cinematic shot of the island bell ringing against the evening sky. The sound carries across the island and out to sea. This marks the transition from peaceful contemplation to the evening responsibility. Use existing environmental and audio systems.

Technical art priorities: Weathered bronze. Patina. Wood grain. Warm metallic highlights. Subtle bell movement. Beautiful environmental lighting.

### Shot 11 — The beacon awaits

A view towards the distant beacon. The twins turn towards it. The player begins to understand that they have an evening responsibility. Preserve the correct narrative state of the beacon. Avoid heavy-handed exposition.

Technical art priorities: Atmospheric perspective. Distant silhouettes. Ocean reflections. Continuity of sunset lighting. A sense of distance and anticipation.

### Shot 12 — Time to go

The twin stands and encourages the protagonist to follow. A small, natural performance with a smile, gesture and brief dialogue. Suggested dialogue, if appropriate: "Come on. It'll be dark soon." The protagonist responds naturally. Use existing body and facial animation systems. Do not introduce unnecessary bespoke animation systems.

### Shot 13 — Gameplay begins

The protagonist stands. The cinematic transitions naturally into our ordinary third-person gameplay camera. Control passes to the player. The twin begins moving towards their next destination. The player is free to explore the island, interact with residents and prepare for the evening journey.

The transition must: Restore normal player input. Restore the correct gameplay camera. Preserve character identity and state. Preserve story and quest progression. Avoid abrupt lighting changes. Avoid a noticeable drop in environmental quality. Feel like a natural continuation of the cinematic.

Verify this through actual playtesting.

## 7. Musical direction

Use my original piano composition as the emotional foundation of the opening. Locate and analyse the actual soundtrack.

Identify: Musical phrases. Changes in dynamics. Crescendos. Harmonic developments. Moments of tension and release. Musical resolutions. Suitable points for camera cuts. Suitable points for significant character actions. The strongest appropriate moment for the title reveal.

Create a simple musical cue sheet with timestamps and descriptions.

Do not assign arbitrary shot durations without considering the music. Do not assume where the musical swell occurs. If necessary, adjust the storyboard timing to suit the actual composition.

The opening should gradually progress from grand environmental compositions towards intimate character moments. Allow shots enough time to breathe. Avoid excessive cuts and camera movement.

Preserve the soundtrack's musical integrity rather than repeatedly restarting or abruptly cutting it between shots.

Use our existing Audio and cinematic systems. Ensure there are no unintended overlapping music tracks.

## 8. Title reveal

The title reveal should be a major emotional moment, not simply a logo displayed at an arbitrary timestamp.

My preferred placement is during the sweeping island reveal following the beacon and colossal chain shots.

Begin revealing the title slightly before the chosen musical peak so that it reaches full visibility at the most beautiful moment in the music. Hold it through the musical resolution and fade naturally into the village sequence.

If the soundtrack suggests a substantially better moment, make that decision and document the reasoning.

### Typography

Use existing approved logo artwork if suitable.

Otherwise, investigate an elegant cinematic title treatment featuring: Distinctive serif lettering. Generous letter spacing. Warm ivory or pale golden colours. Subtle handcrafted details. Restrained animation. An optional understated maritime or lantern-inspired motif.

Avoid: Generic fantasy fonts. Excessive glow. Dramatic particle explosions. Unnecessary subtitles. Elaborate logo animations. Typography that obscures the landscape.

Verify the licence of any font introduced.

### Editability

Implement the title using existing Godot UI, animation and cinematic systems.

I must be able to adjust: Text or logo artwork. Position. Alignment. Scale. Colour. Opacity. Appearance time. Fade-in duration. Hold duration. Fade-out duration.

Ensure it behaves appropriately across supported resolutions and aspect ratios.

Do not create a separate title-authoring framework.

Capture the reveal in motion with the actual soundtrack.

## 9. Use the existing Director workspace

We have invested considerable effort in building a creative workspace precisely for this kind of production.

Use the existing systems for: Cinematic camera creation. Camera naming. Camera positioning. Framing and focal length. Camera movement. Shot transitions. Character placement. Movement marks. Body animation. Facial expressions. Gaze. Dialogue. Cinematic cues. Music and environmental audio. Timeline authoring. Shot previews. Sequence playback. Saving. Checkpointing. Publishing.

Inspect the actual implementation before deciding how to achieve each effect.

The complete cinematic must remain editable by me using the existing Salt & Ember workspace and native Godot tools.

Do not: Create a competing cinematic framework. Hard-code the entire opening into a bespoke script. Create disconnected demonstration scenes that cannot be integrated into the game. Introduce one-off systems where existing authoring tools can achieve the result. Build another large editor programme.

Where an essential capability genuinely does not exist, implement the smallest appropriate extension. Keep those extensions reusable and consistent with our architecture.

Our objective is to make the game itself.

## 10. Maintain one coherent cinematic

All shots must belong to the same opening sequence.

Maintain an ordered sequence containing: Shot identifiers. Cameras. Durations. Transitions. Character positions. Movement. Performances. Dialogue. Musical cues. Environmental conditions.

I should be able to: Preview an individual shot. Play from an appropriate point in the sequence. Watch the complete opening. Adjust camera framing. Change shot duration. Rearrange or remove shots. Modify character performances. Adjust dialogue. Synchronise cuts with the music. Change the title reveal.

Ensure continuity between adjacent shots.

Avoid: Characters teleporting. Sudden pose changes. Inconsistent gaze. Incorrect character positions. Abrupt changes in sun direction. Inconsistent wind direction. Props appearing or disappearing. Unexpected lighting changes. Music restarting. Gameplay state becoming inconsistent.

Preserve completed shots when developing later shots.

## 11. Visual research and technical art

For every important shot, conduct focused research into techniques that could improve its visual quality.

Do not restrict yourself to our existing shaders, materials or textures.

Investigate modern real-time rendering techniques that could help achieve the painterly beauty of our reference images.

Appropriate research sources include: Official Godot documentation. Godot rendering examples. Godot Shaders. Relevant open-source repositories. Technical art articles. GDC presentations. Stylised game art breakdowns. Non-photorealistic rendering research. Blender material workflows. Procedural texture techniques.

Prioritise compatibility with our actual Godot version and Forward+ rendering pipeline.

Verify licences before incorporating third-party code, fonts, textures or assets.

Do not blindly copy internet shaders. Understand the technique, assess its suitability and adapt it to our rendering architecture.

For each shot, identify the two or three techniques most likely to produce the greatest visual improvement.

Prefer small, controlled experiments over wholesale rendering changes.

## 12. Lighting and atmosphere

Investigate relevant techniques including: Warm directional sunlight. Cool ambient fill. Atmospheric perspective. Distance-dependent colour. Volumetric fog. Subtle shafts of sunlight. Contact shadows. Ambient occlusion. Indirect lighting. Global illumination. Warm character rim lighting. Localised lighting from lanterns and windows. Exposure. Colour grading. Tone mapping. Restrained bloom.

Objects should feel grounded in their surroundings rather than individually illuminated.

Maintain consistent lighting throughout the cinematic.

Avoid making the environment excessively dark, oversaturated or visually noisy.

## 13. Painterly materials and textures

Research how beautiful stylised games create rich, handcrafted surfaces.

Consider: Hand-painted albedo textures. Procedural colour variation. Macro and micro texture blending. World-space projection. Subtle brushstroke variation. Directional shading. Baked colour gradients. Edge highlights. Selective weathering. Moss, dirt and lichen accumulation. Roughness variation. Controlled normal maps. Material blending. Texture atlases. Reusable trim sheets.

Stone should feel like stone. Wood should feel weathered by the sea. Fabric should feel soft, handmade and faded by the sun. Metal should have weight, age and material character.

Avoid excessive procedural noise, overly sharp textures and generic photorealistic PBR materials.

Investigate whether our existing painterly screen filter improves or flattens material quality. Where appropriate, compare results with and without it under identical conditions.

Do not rely on post-processing to compensate for weak geometry, textures, materials or lighting.

## 14. Vegetation and flowers

Research and experiment with: Backlit foliage. Simulated light transmission. Soft subsurface-like shading. Translucent petals. Wind animation. Variation between individual plants. Height-dependent movement. Natural colour variation. Improved vegetation normals. Terrain blending. Golden rim lighting. Natural planting clusters.

The vegetation should feel alive, soft and rich in colour.

Avoid uniform scattering and repetitive placement. Group flowers into readable colour clusters. Use pinks, purples and white flowers to enrich the environment without overwhelming the palette.

## 15. Fabric, bunting and environmental movement

Introduce handmade bunting in appropriate places around the village. Consider strings between cottages, porches, fence posts and communal areas.

The bunting should feel: Handmade. Slightly irregular. Weathered. Sun-faded. Naturally curved. Gently animated by the wind.

Research inexpensive real-time techniques for: Vertex shader wind animation. Anchored vertices. Different motion phases along fabric. Subtle translucency. Woven material textures. Faded dyes. Weathered edges. Consistent wind direction.

Use successful techniques across bunting, laundry, flags, sails, scarves and other suitable objects.

Avoid expensive cloth simulation where a simpler shader creates an equally convincing result.

The wider environment should include appropriate subtle motion: Wind in vegetation. Fluttering bunting. Drifting clouds. Moving water. Swaying lanterns. Chimney smoke. Distant ships. Balloons. Occasional birds.

The world should feel alive even when the characters are still.

## 16. Ocean, coastline and sky

Investigate relevant ocean techniques: Layered waves. Fresnel reflections. Sunlight glitter. Broad specular highlights. Depth-dependent colour. Shoreline foam. Contact foam around rocks, boats and the beacon. Stylised caustics where visible. Atmospheric blending towards the horizon. Painterly reflections. Reduced high-frequency noise in distant water.

The ocean should feel vast and alive, with convincing depth and scale.

For the sky, investigate: Painterly procedural clouds. Layered cloud textures or geometry. Volumetric-looking shading. Illuminated cloud edges. Light scattering. Sunset colour gradients. Subtle sunlight rays. Atmospheric haze.

The sky should feel like an enormous hand-painted landscape.

Avoid excessive bloom, repetitive cloud patterns and generic procedural backgrounds.

Preserve our existing ocean and sky systems where practical. Significant replacements require evidence that they produce a meaningful artistic improvement without unacceptable regressions.

## 17. Village colour palette

Enrich the village through a controlled, repeated accent palette.

Our principal environmental colours should include: Warm stone and weathered wood. Olive and sage greens. Deep ocean blues. Lavender and violet shadows. Peach, coral and golden sunlight.

Repeated accent colours: Rust red. Dusty teal. Mustard ochre. Cream linen.

Smaller highlights: Heather purple. Foxglove pink. Flower white. Warm amber lantern light.

Apply colour through: Bunting. Doors. Shutters. Flower pots. Laundry. Fishing floats. Painted signs. Boat details. Scarves and aprons.

Use the approximate 80/15/5 principle: mostly natural background colours, smaller repeated accents and restrained bright highlights.

Do not make the village look like a theme park or permanent festival.

The objective is richness, warmth and evidence of everyday life.

## 18. Distant ships, balloons and geography

Preserve and improve the sense of a wider inhabited world established by the opening shot.

Distant sailing ships should have romantic, readable silhouettes, subtle movement and convincing atmospheric depth.

Balloons should feel appropriate to our maritime fantasy setting. Use weathered fabric in muted ochre, cream, burgundy and similar colours. Avoid modern-looking balloons and elaborate steampunk machinery.

Where appropriate, include distant island silhouettes, unusual rock formations or natural sea arches.

Use layered geography and atmospheric haze to establish scale.

Maintain the remote character of the starting island. Preserve open ocean and negative space.

Ensure these objects remain consistent across shots where they should be visible.

## 19. Characters and performances

Use our approved character assets, character production pipeline, facial animation capabilities and shared animation library.

Do not replace approved character designs.

Create performances using existing capabilities wherever possible.

Layer: Body animation. Facial expression. Expression intensity. Blinking. Gaze. Head movement. Mouth movement where supported. Breathing. Natural transitions.

Prioritise subtle emotional acting over exaggerated movement.

The twins should feel like people who know one another.

Investigate character rendering improvements where appropriate: Soft stylised skin shading. Warm rim lighting. Skin translucency approximations. Eye highlights. Hair shading. Fabric texture. Consistent environmental lighting. Natural facial shadowing.

Preserve compatibility with our existing character rigging and facial animation systems.

If a required body animation is missing:

1. Search our existing animation library.
2. Investigate whether an existing clip can be reused or adapted.
3. Use the established animation workflow if possible.
4. Use an appropriate placeholder if necessary.
5. Record the missing animation for future work.

Do not spend Meshy credits or purchase animations without my explicit approval.

Do not let one missing animation prevent completion of the entire cinematic.

## 20. Environment improvements and reuse

When a reference exposes weaknesses in our existing environment, improve the actual environment where appropriate.

The bunting, flowers, painted shutters, richer materials and maritime details should remain part of the playable village after the cinematic.

Do not construct fake sets that only look good from one camera angle unless a genuinely cinematic-specific technique is justified.

Distinguish between: Permanent world improvements. Reusable shader and material improvements. Temporary cinematic staging. Shot-specific lighting and camera adjustments.

Keep permanent changes consistent across the island.

New environmental elements should remain editable through our existing World tools and normal Godot editing.

Expose meaningful artistic controls where practical. Examples: Wind strength. Fabric colour. Atmospheric haze. Lantern warmth. Flower density. Material variation.

Do not overwhelm the creative workspace with unnecessary low-level parameters.

Every completed shot should leave the game itself a little more beautiful.

## 21. Production passes

Complete the work in coordinated passes.

Do not polish the first few shots indefinitely while leaving the remainder unfinished.

**Pass A — Complete rough cut.** Establish all essential cameras, character positions, shot transitions, music and the title reveal. Get the entire opening playing continuously. Use placeholders where necessary. Establish the transition into gameplay. The first major milestone is a complete, coherent, editable cinematic.

**Pass B — Environment and composition.** Improve shot composition, foreground framing, environmental dressing and visual continuity. Add suitable vegetation, bunting, flowers, coloured shutters, maritime details and other established elements. Make the village feel inhabited and beautiful.

**Pass C — Technical art.** Research the largest remaining visual weaknesses. Experiment with suitable shader, texture, material and lighting techniques. Capture comparisons and preserve successful approaches. Prioritise changes with the greatest artistic impact.

**Pass D — Character performances.** Improve body animation, gaze, facial expressions, blinking, dialogue and natural transitions. Make the twins and villagers feel alive. Address distracting animation issues.

**Pass E — Musical and cinematic refinement.** Refine: Shot duration. Camera movement. Musical synchronisation. Title reveal timing. Environmental continuity. Character acting. Emotional progression. Watch the entire cinematic as a continuous experience.

**Pass F — Integration and verification.** Verify the integrated game. Test the transition into gameplay. Confirm Director editability. Check for regressions. Run relevant performance assessments. Complete the review, merge and handover process.

If some shots are already finished, adapt these passes accordingly.

## 22. Autonomous visual refinement loop

For every significant shot or artistic improvement, follow this process.

**Baseline** — Capture the actual existing Godot rendering using the cinematic camera.

**Diagnose** — Compare it with the supplied concept image. Identify the three largest differences affecting artistic quality. Rank those differences by visual impact.

**Research** — Investigate techniques that could close the most important gaps. Determine which improvements can be achieved with existing assets and which require new materials, shaders or original assets.

**Implement** — Make small, targeted improvements. Where practical, change one major technique at a time.

**Render** — Capture the actual in-game result. Use our established godot-ai and visual inspection tools. Do not substitute descriptions of code changes for visual evidence.

**Critique** — Assess the result independently. Ask: Is the composition strong? Is the intended focal point clear? Does the scene have sufficient depth? Are the colours harmonious? Do materials feel handcrafted? Does light interact convincingly with surfaces? Does the environment feel alive? Do characters look natural? Is the shot consistent with neighbouring shots? Does it match the emotional purpose of the reference? Does it genuinely look beautiful?

**Refine** — Address the most significant remaining weaknesses. Repeat the cycle while meaningful improvements remain achievable.

The coordinator should independently review important worker results.

Passing automated tests does not establish artistic quality.

Do not accept the first implementation merely because it technically works.

However, avoid endless minor refinement. Prioritise a complete cinematic and the largest artistic improvements.

## 23. Reusable technical art knowledge

Whenever you discover a successful technique, preserve the knowledge so future agents do not have to rediscover it.

Record: The artistic problem. The technique researched. Relevant research sources. Licence information. Implementation location. Editable source files. Important parameters. Before-and-after evidence. How to apply it to other scenes. Performance implications. Known limitations. Rejected alternatives and why they failed.

Where appropriate, integrate reusable shaders and materials into our existing libraries.

Follow the same philosophy as our character production pipeline. Expensive research and reasoning should happen once. Cheaper agents should be able to reuse successful techniques through documentation, skills, recipes and deterministic tools.

Extend existing art skills with proven knowledge where useful.

Do not create an elaborate new technical art framework. Capture knowledge through real production work.

## 24. Performance and rendering safety

Salt & Ember is a playable real-time game, not an offline-rendered film.

Assess the performance impact of significant rendering changes.

Consider: GPU frame time. Shader complexity. Transparent material overdraw. Shadow-casting lights. Draw calls. Texture memory. Vegetation density. Expensive screen-space effects. Volumetric rendering. Asset complexity.

Establish a baseline before introducing particularly expensive effects. Compare before and after using consistent conditions.

Do not assume that acceptable performance on my RTX 4090 means a technique is suitable for all target machines.

Prefer efficient techniques that produce the desired artistic result.

Isolate expensive cinematic-only effects where appropriate. Avoid unnecessary global rendering changes.

Verify that permanent environment improvements remain suitable for gameplay.

## 25. Persistent production backlog

Create and maintain a production document in the repository, using our existing conventions.

It should contain: The overall objective. The complete storyboard. The musical cue sheet. Production passes. Individual tasks. Dependencies. Assigned workers. Current status. Relevant branches and pull requests. Art asset revisions. Visual evidence. Test results. Blockers. Remaining artistic weaknesses. Next actions.

Each task should have a clear acceptance criterion.

Use statuses such as: Pending. In progress. Ready for review. Needs remediation. Integrated. Blocked. Complete.

Do not rely on conversation context as the only record of progress.

The repository must be the source of truth.

After context compaction, reread the production brief and backlog before continuing.

Ensure another agent can resume the work without rediscovering the current state.

## 26. Continuous execution protocol

This is an autonomous production programme.

Repeat the following execution cycle:

1. Read the persistent backlog and current repository state.
2. Review the status of active workers.
3. Identify the highest-priority actionable unfinished task.
4. Assign it to an appropriate worker or implement it directly.
5. Inspect the implementation.
6. Render the actual game.
7. Critique the visual result.
8. Research and implement meaningful improvements.
9. Run relevant technical checks.
10. Commit and preserve completed work.
11. Review the pull request.
12. Resolve review findings.
13. Merge when all quality gates are satisfied.
14. Verify the integrated result.
15. Update the backlog and evidence.
16. Immediately select the next unfinished task.

Do not end the programme merely because: A plan has been produced. An individual shot is complete. A worker has finished. A pull request has been opened. A pull request has merged. Automated tests have passed. The rough cinematic is playable. A progress report has been written. An initial rendering looks acceptable. One task is blocked.

If implementation is complete, proceed to artistic refinement, musical synchronisation, character performances, continuity checks, performance verification and handover.

Do not repeatedly announce what you intend to do instead of doing it.

Continue making useful progress.

Do not start duplicate workers or builds.

If an approach fails twice without meaningful progress, record the blocker, try a materially different approach or move to another useful task.

Avoid infinite retry loops.

## 27. Handling blockers

A single blocker must not stop the entire production programme.

If a shader experiment fails, preserve the working rendering and try a simpler alternative. If an animation is unavailable, use a suitable placeholder. If a reference is missing, extrapolate from adjacent references and our established artistic direction. If an asset requires expenditure, record it and continue with other work. If a Sonnet worker encounters a difficult technical problem, escalate it to the Opus coordinator. If a task requires an approval not granted in this brief, record the issue and move on. If Codex becomes unavailable, follow the review fallback described below. If a worker reaches a usage or context limit, preserve its work and resume the task through another available agent where practical.

Do not lose completed work because an individual task is incomplete.

## 28. Autonomous code review and merging

You have my explicit approval to review and merge pull requests created as part of this overnight cinematic production programme without waiting for additional approval from me, provided the following quality gates are satisfied.

### Mandatory review cycle

For every pull request:

1. Complete the implementation.
2. Run relevant automated tests and validation checks.
3. Perform visual verification in Godot where applicable.
4. Open or update the pull request.
5. Request a Codex review using our established review workflow.
6. Inspect every finding.
7. Fix every valid finding, regardless of severity.
8. Rerun relevant tests.
9. Request another review of the updated implementation.
10. Repeat until all findings are resolved and the final revision is ready to merge.

Do not dismiss findings because they are low priority, inconvenient or outside the happy path.

If a finding is demonstrably incorrect, record the evidence and have the coordinator independently verify that conclusion before resolving it.

Do not treat the absence of a review response as approval.

Do not merge while a required review is still pending.

### Codex limits and fallback

If Codex reaches its usage limits, becomes unavailable or cannot complete a review, do not stop the production programme.

Instead:

1. Launch a separate Claude reviewer agent with a fresh context.
2. Provide the requirements, relevant architecture, repository guidance and complete pull request diff.
3. Require an independent review rather than relying on the implementing agent's conclusions.
4. Identify correctness issues, regressions, architecture problems, data loss risks, security problems, performance concerns and missing tests.
5. Fix all valid findings.
6. Repeat the review against the updated implementation.
7. Have the Opus coordinator perform the final review and make the merge decision.

If a separate reviewer cannot be launched, the coordinator must perform a dedicated self-review of the complete diff. Explicitly record that independent review was unavailable.

The fallback does not authorise bypassing any required repository review or branch protection mechanism.

Do not lower the quality standard simply because Codex is unavailable.

Record the review mechanism used for every pull request.

### Merge criteria

You may merge a pull request when: All required CI checks have passed. All valid review findings have been resolved. Relevant automated tests have passed. Visual changes have been verified using actual Godot rendering. There are no unresolved merge conflicts. Existing gameplay and cinematic functionality remain intact. New art assets have been backed up according to our established procedures. Architecture, licensing and security requirements are satisfied. The coordinator has reviewed and approved the final implementation.

Review results and test evidence must correspond to the actual revision being merged.

Do not bypass branch protection, required reviews, required checks or repository safety mechanisms.

### Post-merge verification

After merging:

1. Verify the merge succeeded.
2. Update dependent branches through our established safe workflow.
3. Confirm the integrated game still builds and runs.
4. Check previously completed cinematic shots.
5. Verify relevant gameplay and authoring functionality.
6. Update the persistent production backlog.
7. Immediately continue with the next highest-priority unfinished task.

If an integration regression is discovered, prioritise fixing it before continuing with dependent work.

## 29. Scope of my approval

You may autonomously: Create issues. Create production branches and worktrees. Delegate tasks to Sonnet workers. Create and modify cinematic scenes. Add original shaders and materials. Produce original procedural textures and environmental assets. Reuse approved character and environmental assets. Run Godot, Blender and our established tools. Conduct focused technical research. Run tests. Capture visual evidence. Commit changes. Open pull requests. Address review findings. Merge qualifying pull requests. Back up new art through our established private art repository procedures.

You may not: Spend money. Spend generation credits. Purchase assets or animations. Install unapproved software. Introduce unresolved licensing risks. Disable security protections. Expose private credentials. Force-push or rewrite shared history. Bypass branch protection or required checks. Delete approved source assets. Replace approved character designs without approval. Destroy or overwrite my local creative work. Merge unrelated changes. Publish a public game release. Build an unrelated editor or infrastructure programme.

Merging development changes into the repository does not constitute final artistic approval.

It also does not authorise overwriting my active Studio workspace.

Preserve a recoverable checkpoint and follow our normal safe update procedures.

## 30. Acceptance criteria

Prioritise these outcomes in order.

**Essential:** A complete opening cinematic that plays from beginning to end. All principal storyboard beats represented. Existing completed shots preserved. Original soundtrack integrated. A musically synchronised title reveal. Approved characters present. Coherent character staging. Working transition into gameplay. Existing story and quest systems preserved. Shots editable through our Director workspace. All completed work safely backed up. Relevant tests and review gates satisfied.

**Artistic:** A spectacular opening ocean composition. A majestic island and title reveal. Rich, colourful, inhabited village environments. Beautiful sunset lighting. Consistent painterly materials. Convincing atmospheric depth. Natural environmental movement. Expressive characters. A believable relationship between the twins. Coherent visual storytelling.

**Polish:** Refined musical synchronisation. Strong individual shot compositions. Smooth camera movement. Natural character performances. Convincing transitions. Reusable shader and texture improvements. Good real-time rendering performance. Minimal continuity errors.

Complete the essential requirements before spending disproportionate resources on polish.

I would rather wake up to a complete, editable first cut with a few imperfect shots than three beautiful shots and an unfinished cinematic.

## 31. Final cinematic review

Once the rough cinematic is integrated, watch it from beginning to end as a player.

Assess the experience independently of implementation details.

Ask: Does the opening inspire wonder? Does the world feel larger than the starting island? Does the title reveal feel emotionally connected to the music? Does the village feel beautiful and inhabited? Do the characters feel alive? Does the relationship between the twins feel genuine? Is the pacing appropriate? Are there any distracting transitions? Does the player want to explore the island? Does the gameplay transition feel natural? Does the entire sequence have a coherent artistic identity?

Identify the most significant remaining weaknesses.

Address those weaknesses in priority order while resources remain available.

Do not assume a complete cinematic is automatically a good cinematic.

## 32. Morning handover

Maintain the handover documentation throughout the production programme.

By the end of the session, prepare:

1. A playable version of the complete opening.
2. Exact instructions for accessing and previewing it in Godot.
3. The location of each shot in the Director workspace.
4. Instructions for changing shot composition, timing and movement.
5. Instructions for adjusting character performances.
6. Instructions for adjusting the title reveal.
7. The musical cue sheet.
8. A numbered contact sheet showing the complete cinematic.
9. Before-and-after comparisons against supplied references.
10. A full cinematic recording with the soundtrack, if supported by our existing capture tools.
11. A summary of environmental improvements.
12. A summary of shader, texture and material improvements.
13. Useful research sources and reusable techniques.
14. Relevant test and performance results.
15. A list of placeholders, limitations and unfinished work.
16. Outstanding artistic decisions requiring my attention.
17. Repository branches, commits, pull requests and merge commits.
18. Relevant private art repository revisions.
19. Safe instructions for obtaining the integrated work in my Studio workspace.

For every merged pull request, additionally record: PR number and purpose. Review mechanism used. Findings raised. How findings were resolved. Number of review iterations. Final test and CI results. Visual verification evidence. Final merge commit. Known limitations.

Be candid about what has and has not been achieved.

Do not describe unverified functionality as complete.

Do not claim that visual comparisons or motion captures exist unless they were actually produced.

## 33. Stopping conditions

Continue autonomously until one of the following applies: The complete acceptance criteria have been satisfied and verified. The agreed overnight deadline has been reached. Available model usage has been exhausted. A genuine blocker prevents all remaining useful work. Continuing would violate the safety, licensing or spending constraints.

The overnight deadline is 07:30 UK local time.

Check the time periodically.

As the deadline approaches, prioritise preserving work, completing safe integration and preparing the handover rather than starting large new tasks.

If the programme finishes early, perform a final cinematic and technical review.

Do not invent unrelated work simply to consume the remaining time.

Do not enter an infinite loop.

## 34. Begin immediately

Start by inspecting the existing opening cinematic, current repository state, concept references, soundtrack, Director workspace and available character assets.

Preserve the current work.

Establish the persistent backlog.

Identify completed work and remaining requirements.

Create a practical production plan and delegate appropriate tasks.

Then begin implementation immediately.

Continue through the production, research, rendering, critique, review, remediation, merge and integration cycles autonomously.

Do not wait for routine artistic, technical or merge approval from me.

Our objective tonight is to make Salt & Ember's opening feel like the beginning of a beautiful, emotionally engaging adventure.
