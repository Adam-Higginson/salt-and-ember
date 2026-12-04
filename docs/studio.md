# The studio: direction and how we work

Short on purpose. The GDD (`docs/gdd/`) says what the game is. This page says what it should feel like, how to judge a new idea, and how you (the director) and Claude work together. Claude reads it before any design or creative task.

## What it should feel like

| Where | The feeling |
|---|---|
| The last evening at home | Belonging: a place you know, people who know you |
| The chain breaking | Loss: the one thing you can't mend with your hands |
| The ship | Relief: the stove is lit and nothing can reach you |
| A new island | Wonder, with a little danger |
| The galley | Care: you made this for them, and they noticed |

**What makes it ours:** a cosy Ocarina of Time where the map is a recipe and a song.

## Principles

The GDD's five pillars stand. Of the six principles first suggested, one is already a pillar (warmth against wilderness is *Safe hearth, dangerous shore*). Two sharpen pillars (rituals: *Hands-on*; curiosity: *Wonder*), and three are new (attachment, silence, placed by hand). Each has a test.

1. **Attachment before loss.** Before the game takes something away, you have used it, been helped by it or helped it. You miss it because of what you did, not what you were told.
   *Test: what has the player done with this person or place before losing it?*
2. **Rituals, not chores.** Cooking, rowing, tending the lantern, fishing: small things done by hand. A ritual changes or means more each time; one that only repeats gets shortened or cut.
   *Test: is the fifth time still worth doing?*
3. **Silence is a choice.** The score runs underneath (see the GDD's Music), but quiet is a tool. Some moments land harder with only the place: sea, wind, bells, people. Then the music coming back is an event.
   *Test: would this moment be stronger with less sound?*
4. **Curiosity, not markers.** People, light and sound lead you. No markers, exclamation marks or quest log (the GDD's Quests).
   *Test: would a player find it with the overlay off?*
5. **Placed by hand.** Every prop, path and person is somewhere for a reason. Models can be generated; where they go is authored.
   *Test: can you say why it's here?*

## What we avoid

- Markers, logs, minimaps and checklists.
- Grind: tasks that repeat without changing.
- Music that never stops to breathe.
- A menu where a place could be.
- More stuff instead of better composition and light.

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

**No tools on spec.** A new tool or lever is built when real work hits a wall (the friction log below), not in advance.

## Now

- **Focus:** the sundown bells, made together.
- **Then:** what the bells teach us about cutscenes, sound and light.

## Decisions

- 3 Dec 2026: your own workspace with checkpoints, a private backup and publishing through Claude (#344).
- 3 Dec 2026: roles are flexible; you pick the mode each time.
- 4 Dec 2026: this page: the feelings, the line and the five principles agreed as drafted.

## Friction log

What got in the way in real work. Newest last; strike through when fixed.

1. ~~"Press F to fly there" did nothing with the Scene dock focused~~ (#347).
2. Saving a scene makes Godot rewrite files you didn't touch (IDs, material settings, terrain). Harmless, but noise when publishing. Open: publish Godot's tidying once?
3. The first import rewrites 168 of the art's `.import` files. `studio` ignores them. Open: save them in the art repo once?
