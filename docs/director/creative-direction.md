# Standing creative direction

What holds across every scene, so no session has to be told twice.

Adam's own words are in his screenplay's development notes, which stay in private storage.
**Read them first, every session:** `py tools/director/director.py notes --work <work>`.
They govern; this file only summarises what they bind us to, so that a session without the
store still knows the shape of the rules.

## What Adam's notes bind us to

Paraphrased deliberately — the wording is his and is not reproduced in this public
repository.

- **Preserve four things** named in his notes: a recurring three-note motif, the twins'
  promise to each other, the warmth of the cottage, and the sister's final light. These are
  load-bearing. Do not redesign a scene in a way that loses one.
- **The chapter's shape** runs from ordinary home life, through discovery and hope, to
  catastrophe and mutual rescue. Warmth comes first so that the loss costs something.
- **The beacon is not a chore.** It has always burned and it keeps the fog off the island.
  Lighting it is an emergency.
- **Several decisions are provisional**, including the guardian's role, how the shrine
  opens, and who stays behind. His notes say in terms that these are *not yet confirmed
  canon*. Treat them as changeable, not settled.
- **A list of lore is deliberately unresolved** — among it why the beacon failed, what
  broke the chain, why the lanterns slept, and what becomes of the island. His notes say
  not to resolve these prematurely in this chapter.

That last one binds hardest. A session that helpfully explains why the beacon failed has
damaged the chapter, however good the line is. If a scene seems to need one of those
answers, say so and stop — it is Adam's to decide.

His notes also carry a list of continuity items he has already spotted for the next
revision. Read them from the tool rather than trusting a copy here; a copy goes stale and
this one would.

## How it should feel

`docs/studio.md` is the fuller account and governs. In short: in the spirit of
Ocarina of Time; an island you want to live on; a sea that is truly frightening, and a kitchen
that is warm because of it. Cosiness comes from fear (28 December 2026). `docs/look.md`
describes the painted environments and stylised character materials, and `docs/voice.md`
the way people speak.

The bar Adam has set for anything a player sees is that it should make someone want to
play. "Technically correct" is not the test.

## Decisions that recur, and are not yet made

Written down so they are not re-litigated each session. None is settled; none should be
settled by an agent.

**The sibling's name and gender.** The screenplay calls her the sister. The game says
*twin*, and ships both `twin_boy.json` and `twin_girl.json` so the player's twin can be
either. These are not the same choice, and the screenplay may simply be writing one
instance of it.

**Scene 1's conversation.** The built montage and the screenplay agree on the shape of the
scene and disagree on what the two of them say and where it sends the player. See
[scenes/chapter-one/scene-01-beyond-the-horizon.md](scenes/chapter-one/scene-01-beyond-the-horizon.md).

**The guardian.** Present in the game as `nell.dlg` and several story flags, and in the
screenplay as the twins' guardian, but marked provisional in Adam's own notes.

## Rules an agent must not break

- Do not advance through the screenplay on your own. One scene at a time, at Adam's pace.
- Do not iterate until you or Astra are satisfied. Satisfaction is Adam's.
- Do not persist a creative change without his approval — not to a scene file, not to a
  `.dlg`.
- Do not resolve the lore his notes leave open.
- Do not copy the screenplay, or quote it at length, into this public repository. Point at
  `director.py scene` instead. This file and the scene records are written to that rule.
- **Dialogue in a cutscene uses the full dialogue banner.** Speech bubbles are only for lines said
  while the player has control (Adam, 22 December 2026).
- **Your own lines are always chosen.** Whatever the player's character says is a reply to pick,
  even when there is only one, so it feels like you speaking (Adam, 22 December 2026).
- **No big objective text.** Somebody says what to do next, and while you explore a few
  handwritten words at the side of the screen keep it (`ui/objective_slip.gd`; Adam, 23 December 2026).
  A button that does something in a shot gets the same small corner prompt as everywhere else (`night_notice.gd`; Adam, 22 December 2026).
- **Cooking is done with the hands.** Adam really likes how the hot chocolate is made: the thing
  you chose is lifted over the pot, tipped or shaken in, and the pot is picked up and poured. Use
  that wherever the game cooks, instead of an item vanishing into a pan. It lives in
  `scripts/night/night_kitchen.gd` (Adam, 22 December 2026).
- Do not judge a look in a session where `py tools/art/art.py check` says NOT READY.
- When you and Astra disagree, show Adam both. Do not average them into a recommendation.
