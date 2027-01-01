# The studio: direction and how we work

Short on purpose. The GDD (`docs/gdd/`) says what the game is. This page says what it should feel like, how to judge a new idea, and how you (the director) and Claude work together. Claude reads it before any design or creative task.

For writing, `docs/voice.md` is the companion page: who each character is in one line, the rules a line has to pass, and the map of setups and payoffs a rewrite must not break. Read it before writing or rewriting dialogue.

## What it should feel like

| Where | The feeling |
|---|---|
| The last evening at home | Belonging: a place you know, people who know you |
| The chain breaking | Loss: the one thing you can't mend with your hands |
| The ship | Relief: the stove is lit and nothing can reach you |
| The fog, the deep and the night | Fear: something is there, and your light is small |
| A new island | Wonder, with something wrong underneath |
| The galley | Care: you made this for them, and they noticed |

**What makes it ours:** an Ocarina of Time where the map is a recipe and a song, and where the kitchen is warm because the sea is frightening.

For hearts, damage and healing, read **Living embers** in [Combat](gdd/combat.md#combat) before changing the HUD or hit effects. Painted glass holds the player's warmth. The fog reaches in from the edges as that warmth fades, and a meal brings it back. Keep the fight readable throughout.

For interface sound follow [Conversations](gdd/conversations-and-books.md) and [Player](gdd/player.md). Let the player hear their hands on cloth, wood and leather. People beep softly as their words type out, everywhere (#864): Adam compared it with silence and with murmured voices, and chose the beep. Keep closing silent. Save glass for the lantern. The original sounds live in `assets/audio/ui/` and play the same with or without the private pack.

For the toolbar, prompts and inventory, follow [Player](gdd/player.md#player) and reuse `HearthUI`. Keep the 12 item pictures and the active control legible in a bright sky or a dark room. Verify the 480 × 270 layout with keyboard, mouse and controller, including a wrapped action, a journal entry and a purse change together.

## Principles

The GDD's five pillars stand. Of the six principles first suggested, one is already a pillar (warmth against wilderness is *Warm hearth, frightening dark*). Two sharpen pillars (rituals: *Hands-on*; curiosity: *Wonder*), and three are new (attachment, silence, placed by hand). *More than one way* came later, from the test beach (#873). The two about fear came on 28 December 2026 and lead the list, because the rest of the feeling hangs on them. Each has a test.

1. **Cosiness comes from fear.** The stove is warm because of what's outside. Every warm place has a dark it keeps out, and every dark place makes you long for a warm one. So design them as pairs: a frightening place comes with its own homecoming (a lamp in a window, soup, somebody pleased to see you). Let the dark follow the player to the door, but never in. Let them see the light from far off before they reach it. Sometimes the warmth comes first, as on the last evening at home, or the pattern shows.
   *Test: what did the player just come in from?*
2. **Fear is earned.** Build it from quiet, darkness and things half seen. The player keeps control and can see a way back to the light. Every fright leads somewhere: to wonder, sadness, relief or a real threat. They can't all turn out to be friendly, or nobody stays afraid. Keep it rare: about one properly frightening place to an island, with real calm round it. Jump scares are allowed, but only after a build-up.
   *Test: is it still frightening before anything appears?*
3. **Attachment before loss.** Before the game takes something away, you have used it, been helped by it or helped it. You miss it because of what you did, not what you were told.
   *Test: what has the player done with this person or place before losing it?*
4. **Rituals, not chores.** Cooking, rowing, tending the lantern, fishing: small things done by hand. A ritual changes or means more each time; one that only repeats gets shortened or cut.
   *Test: is the fifth time still worth doing?*
5. **Silence is a choice.** The score runs underneath (see the GDD's Music), but quiet is a tool. Some moments land harder with only the place: sea, wind, bells, people. Then the music coming back is an event.
   *Test: would this moment be stronger with less sound?*
6. **Curiosity, not markers.** People, light and sound lead you. No markers, exclamation marks or quest log (the GDD's Quests). The one exception is the few handwritten words at the side of the screen that say what to do next (Adam, 23 December 2026): they say what, never where on the screen.
   *Test: would a player find it with the overlay off?*
7. **Placed by hand.** Every prop, path and person is somewhere for a reason. Models can be generated; where they go is authored.
   *Test: can you say why it's here?*
8. **More than one way.** An objective says what is wanted, never how to get it. A quest offers at least two real ways to finish, each good at something different: a net takes a few small fish quietly, the launcher takes one big one loudly, and buying one costs coins you earned somewhere else. The ways come from rules that hold everywhere (smell, noise, fire, the hook) rather than tricks scripted for one place, so players find ways we didn't plan. No way is marked as the right one, and any XP is for doing it well, not for which way was picked. Story moments that need one shape keep it: the chain breaking, the first fight with Stumpback.
   *Test: could two players finish this and have different stories to tell?*

## What we avoid

- Markers, logs, minimaps and checklists, beyond the one [objective slip](gdd/quests.md).
- Grind: tasks that repeat without changing.
- Music that never stops to breathe.
- A menu where a place could be.
- More stuff instead of better composition and light.
- Gore, cruelty for its own sake, strobing, and lingering on a child being hurt. (The twins can be knocked about in a fight; it is never dwelt on.)
- Anything frightening getting aboard once the stove is lit.

## Judging a new idea

1. Which feeling does it serve, and where?
2. Does it pass the tests above?
3. Can it be made from what exists (levers, cues, native Godot) before anything new is built?
4. Can you make it in the editor, or would it need Claude every time? If every time, a lever is missing.
5. Is it worth what it costs: time, Claude usage, Meshy credits?

## How we work

**You're the director.** You decide the design, play it, wire it and tune it. Claude is a partner with its own views, and says so when it disagrees.

**Name the mode** (if you don't, Claude asks):
- *Teach me:* Claude shows how, and you do it in the editor.
- *Advise:* Claude gives its view and objections; you decide.
- *Together:* you work in your editor, and Claude watches and suggests.
- *Do it:* Claude builds it, or makes two or three versions for you to switch between and pick.

**Two lanes.**
- *Studio:* your workspace (`salt-and-ember-studio`). Places, cutscenes, quests, looks. Save, checkpoint, and publish through Claude.
- *Engineering:* Claude's own copies. Scripts, tools and new levers, as pull requests. They reach you through `get-updates`.

**Claude in your editor** (godot-ai; first tried in the bells session, until then Claude uses only its own editor) only looks: your selection, the open scene, pictures, logs, the running game. It never runs the project, saves, opens scenes, changes the selection, moves your camera or edits, unless you ask at that moment.

**Honest notes.** Claude keeps what it saw apart from what it thinks, and never claims to have played something it didn't.

**No tools on spec.** A new tool or lever is built when real work hits a wall (the friction log below), not in advance. The editor workspace is the agreed exception: session 0 showed where the walls are, and it is built as one product (`docs/workspace/plan.md`).

## Now

- **Focus:** First Voyage (#1147), the opening a new game plays. Play it through from the title, then settle what is left.
- **Then:** join it to the storm, the lost ship and the first shore ([roadmap](gdd/mvp-and-roadmap.md)).
- **Finished:** the Salt & Ember editor workspace (#349 to #356, `docs/workspace/plan.md`).

## Decisions

- 3 Dec 2026: your own workspace with checkpoints, a private backup and publishing through Claude (#344).
- 3 Dec 2026: roles are flexible; you pick the mode each time.
- 4 Dec 2026: this page: the feelings, the line and the five principles agreed as drafted.
- 4 Dec 2026: build the Salt & Ember editor workspace, all six areas, as your main creative environment. Claude delivers it without plan approvals, interrupting you only for the five reasons in `docs/workspace/plan.md`.
- 13 Dec 2026: the dialogue plays it straight. The humour across the home-island files was lame and the lines were too clipped, so toppers and constructed gags come off and fragments open into full sentences. Crisis scenes stay sparse. See `docs/voice.md`.
- 13 Dec 2026: the captain keeps his dryness, as deliberate contrast to the lantern's eagerness. Nobody else gets to be dry.
- 13 Dec 2026: your twin is named **Clem** (unisex; the twin is written they/them throughout). The speaker id stays `twin`.
- 23 Dec 2026: objectives have more than one way to complete them (the principle *More than one way*). It came out of the test beach (#873), where a crab can be fought, baited, lured or sneaked past, and fishing will have both a net and the launcher. A fish can also be bought: that takes coins, from other quests or found around the island, while fishing is free but less direct.
- 28 Dec 2026: the game should have fear in it, and the cosiness comes from the fear (Adam). The pitch, pillar 2, the feelings and the first two principles say so. The ship stays safe once her stove is lit.

## Friction log

What got in the way in real work. Newest last; strike through when fixed.

1. ~~"Press F to fly there" did nothing with the Scene dock focused~~ (#347).
2. Saving a scene makes Godot rewrite files you didn't touch (IDs, material settings, terrain). Harmless, but noise when publishing. Open: publish Godot's tidying once?
3. The first import rewrites 168 of the art's `.import` files. `studio` ignores them. Open: save them in the art repo once?

From session 0 (4 Dec, directing a little scene together). The workspace answers each:

4. Two scenes with similar names: hard to know which to open (Home, Story).
5. A Marker3D shot shows nothing when selected. Preview is hidden until found, and it follows the selected camera, not the one playing (Direct).
6. The 3D view's shape doesn't match the game's 16:9 (Direct).
7. Adding a shot took six steps and typed names. Groups were in a tab you couldn't see (Direct).
8. Starting a beat loads twice (lag), and every run prints 12 red errors (Play).
9. F8 closed the game: it is Godot's Stop key (Play).
10. "Saved, I think?": no clear saved state (the status line).
11. Nothing shows what's playing; the music seemed missing (Play, Audio).
12. A new move and its RESET went into the shared Clips library (Direct).

From working on a film while it runs (#602, 16 Dec):

13. **A creative person would not use it on their own: it is JSON and coordinates in a file.** Claude drives it while they watch. Until that changes, this is the answer to whether it becomes a Studio panel.
14. Fixed: `restart` used to answer several seconds before the film was up again. It now answers when it is, and the driver waits for it.
15. A camera `position` means "here, now": sent during a move, it shifts the whole path by the difference from wherever the camera had got to. Hold first.
