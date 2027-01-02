# Game Design Document: index

The design is split into topic files so a session reads only what it needs. **Read this index, then open only the files for your task.** To find a section, grep the headings: `grep -rn "^##" docs/gdd` (the list below also maps every heading to its file).

Sections are marked **built** (in the game today), **planned** (decided, not built) or **open** (not decided). Section headings are unchanged from the old single file `docs/GDD.md` (still there as a short pointer), so "see the Combat section" still means the *Combat* heading, now in `combat.md`. When the design changes, update the file that holds the section, and this index if a file or heading is added or renamed.

## [Overview: pitch, pillars, the world, the story](overview.md)

What the game is: the one-paragraph pitch, the pillars, the drifting-islands world, the story and the cast. Start here for the big picture. Also the "how to read this document" legend (built / planned / open).

- Pitch
- Pillars
- The world (#233)
- Story

## [How it begins (the opening as first built)](how-it-begins.md)

The first opening as it is built today (the castaway wakes aboard, the captain, the memory book, "A Little Warmth"). Being replaced by the Unmooring (see unmooring.md).

- How it begins (first sketch)
  - A Little Warmth (#224)

## [A day is a song, and the ship](ship-and-day.md)

The four-part day (morning ashore, afternoon sailing, evening in the galley, night on deck), and the ship: the deck (forecastle, waist, quarterdeck, masts), below deck, and the rooms as scenes of their own.

- A day is a song
- The ship
- The Salt and Ember, lost (prototype)

## [Islands](islands.md)

How islands work (each is a verse), and the first island, the cove.

- Islands
  - The first island: the cove (#163)

## [The free hour](the-free-hour.md)

Between Nell's step and cooking supper: several ways to get the fish, the spice and the thyme, the chain launchers and their routes, the cove, the crab beach, the bees, and the money (all built but the money, #904 to #907; that is planned, #908).

- The launchers
- The cove under the falls
- The west beach
- The bees
- Money
- Before each piece ships

## [Combat](combat.md)

OoT-style duels: lock-on, enemy reading, dodges, the creatures, preparation (dinner as briefing) and defeat (game over, and back to your last save).

- Combat
  - Things to smash (#1209)
  - Getting hearts back
  - Preparation
  - Defeat

## [Player](player.md)

The player character, crafts and XP, the pause and inventory screens, the free third-person camera and the Controls table (what each button does, both input devices).

- Player
  - Crafts and XP (#743)
  - Ways round a problem (sneaking, throwing, the launchers, fishing; the launchers are in the game, the rest is not yet)
  - The pause screen (#582)
  - Inventory screen (#546)
  - Camera
  - Controls

## [Conversations and books](conversations-and-books.md)

Proper conversations (you face each other, people remember), overheard bubbles, cutscene cues, and reading books.

- Conversations
- Startles
- Books

## [Quests](quests.md)

Quests without markers or logs, and the first quest, warming the lantern.

- Quests (first sketch)
  - The first quest: warming the lantern

## [Crew and meals, cooking, storage](crew-cooking-storage.md)

The hands-on cooking system: crew and meals, reactions, step quality and the chop meter, the golden moment, tools, vessels and fittings, the dishes so far, and storage.

- Crew and meals
- Cooking
  - The fireside cooking foundation
  - Reactions
  - Quality: how well you make each step (#152)
  - The chop meter (#152)
  - The golden moment (#152)
  - Tools that matter (#152)
  - How food looks (#152)
  - Vessels and fittings
  - Dishes so far
- Storage

## [Music and look and feel](look-and-music.md)

The music (the mix, the memory melody) and the look: lanterns, lighting, particles, placeholder cloth and paper, third-party models and characters, sea and sky, and the rainy night.

- Music
- Look and feel
  - The rainy night (the opening's atmosphere)

## [The opening as intended: the Unmooring](unmooring.md)

The original route, still to be joined to First Voyage: rowing out to the chain, it breaks, the Grave of the Lanterns, the ship. Scene by scene, with what is built (#227 to #232). Large.

- The opening as intended (partly built)
  - The Unmooring (planned, #227 to #232; #227, #228, #230 and #231 built as greyboxes)

## [A whole day at home (First Voyage)](whole-day-at-home.md)

Day and night on the First Voyage island: the clock, resting, everybody's timetable and where they sleep, what comes out after dark, and how the story borrows an hour. Built there only. A new game opens here (#1201).

- What the day is for
- Time
- Resting
- The village's day
- The Needle & Net
- After dark
- The story

## [The Imperial Watch](imperial-watch.md)

The harbour garrison (built): Commander Sarr, Bram and Wilf, their watches and reliefs, who they know, and what the Returners' arrival does to them.

- What the Watch is
- The three
- Their day
  - The relief
  - With the village
- When the Returners come
- The watch house
- Saving

## [The day the ships came](day-of-the-fleet.md)

The original route's story, no longer what a new game plays. The twins spot the Returners and help the village prepare before the Fleet lands.

- Six households
- From the lookout to the landing
- From the landing to the ship
- Delivery and play checks

## [The last evening at home](last-evening.md)

The ten minutes on foot on the home island before the Unmooring (built as the errand, #297): the twin, the fish stew, three islanders, the herbs, the chain and the bells. Also the island at night, the set for the beacon going out (#747).

  - The last evening at home (planned, decided 2026-11-29)
  - The hideout (built, #446)

## [The Prologue's beats, the rescue, the title screen](prologue-beats.md)

The twelve Prologue beats as first drafted (her name, the rail, the rescue ... the first shore), the rescue in full, and how the title screen keeps your voyage.

  - The Prologue's beats, as first drafted
  - The rescue in full
  - The title screen keeps your voyage

## [The lantern's face](lantern-face.md)

The lantern spirit's body, eyes, flame and glass: how he shows feeling at each distance.

  - The lantern's face

## [MVP, out of scope, open questions, roadmap](mvp-and-roadmap.md)

The MVP from First Voyage to the first shore (what is built and what is not joined yet), what comes next, what is out of scope, the open design questions and the future roadmap.

- MVP: First Voyage to the first shore
  - What comes next
  - Already in the game, once listed as out of scope
- Out of scope for the MVP
- Open questions
- Future roadmap

## [Publishing builds](publishing-builds.md)

How builds are published to the Releases page (#143).

- Publishing builds (#143)

## [Architecture notes](architecture.md)

How each built feature is put together in code: conversations, the first quest, the clear day and leaping fish, the voyage to the cove, islanders, crew walking, books, model loading, builds.

- Architecture notes
  - Animals: owls, the echo wren, fishing gulls, hens, goats, and adding one (#1238, #1239)
  - Things to smash, in code (#1209)
