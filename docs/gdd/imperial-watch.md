# The Imperial Watch

**Built.** The harbour garrison: three people who live in the small stone house on the shelf below the top path, and keep the
post on its deck day and night. You can follow any one of them for a whole day and come away knowing who they are, what they
care about, who they know and why they are there. They protect people and they make people uneasy, and both are true.

There is no quest, no arrest, no fight and no XP in it, and nothing in the journal: it is life going on, not a rule to learn.
Nobody explains the politics. It shows in a flag, a form, a pause.

## What the Watch is

- 117 years ago the mainland was given up to the fog. The harbour office that ran the evacuation kept running it, and became the
  **Admiralty**, and the Admiralty became the **empire**. It still sends oil, rope and letters to every beacon, and writes down every sail.
- Its badge is a gold **lighthouse under an arch** on dark blue. The Returners fly a **white arch** on blue: the old harbour gate. It is
  the same gate. One side kept the light and the other kept the way back. Only Bram ever comes near saying so.
- The Returners have an **old right** to call at an island and ask for volunteers. The Admiralty can't stop them. It wants to be told.
- Three people can keep a light, log a ship and send a signal. They could not stop anybody from doing anything.
- **Left open on purpose:** who made the chains, why the light fails, and whether the Admiralty or the Returners are right.

## The three

| | Commander Imogen Sarr | Bram Tully | Wilf Ames |
|---|---|---|---|
| On watch | 12:00 to 20:00 | 04:00 to 12:00 | 20:00 to 04:00 |
| She or he | she, 46 | he, 63 | he, 18 |
| How they talk | Exact. Asks real questions and waits for the answer. | Slow and neighbourly. About the work in his hands and other people's families. | Quick, starts again halfway, reports too much. |
| Before this | Commanded the cutter *Steadfast*. Once wrote a failing light down as sound because its keeper begged one more night. | Sent here for two years, nineteen years ago. Taught Kit to swim. | Five weeks here, from crowded Lowmoor. |
| What they keep to themselves | Her returns say our light burns lower each month. The replies thank her for reporting it *steady*. | A letter with the Admiralty's seal, unopened. He knows what it says. | Terribly homesick, and sure everybody can tell. |
| What is theirs | A brass compass in a lidded case | A white enamel mug with a blue band | A red book, half signals and half letters home |
| Their friends | Nell, who corrects her harbour ledger | Tom, over the nets | Tess, who keeps him a heel of bread; Ivo, who teaches him the bells |

Everybody on the island already knows them. Bram's person and dialogue id is `tully`, because `bram` is the blacksmith.

## Their day

In First Voyage the clock moves them, like the rest of the village ([The whole day at home](whole-day-at-home.md)). An hour is 75 real seconds.

| | Sarr | Bram | Wilf |
|---|---|---|---|
| Before dawn | up at 04:50; breakfast and letters | up at 03:20, his mug; relieves Wilf at 04:00 | a bite by the stove; bed at 05:00 |
| Morning | up to look at the great chain; the harbour entries with Nell; the washing | **on watch** | asleep |
| Noon | relieves Bram | dinner on the quay with the fishermen | up at 13:00 |
| Afternoon | **on watch** | nets beside Tom; stores home; signals with Wilf at 16:25 | bread from Tess; bells with Ivo; signals with Bram |
| Evening | relieved at 20:00; supper, her report | supper with Wilf; his mug outside; bed at 19:10 | writes home; fusses with his jacket; relieves Sarr at 20:00 |
| Night | bed at 21:40 | asleep | **on watch** |

On watch they go between the telescope, the rail, the signal lamp, the ledger and, on a cold hour, the stove.

### The relief

The post is never empty. The relief sets off in time and comes up to the post, the two face each other, the watch is reported in a line
or two that fits the hour, and only then does the old guard go. Who is **on duty** comes from the clock. Who **holds the post** is a fact of
its own, so if you keep the relief talking the old guard simply waits, and says so once. After a time jump, a sleep or a load, whoever
should be on duty is at the post and nobody is halfway through a handover.

### With the village

Each of them has something they share with somebody, which happens whether or not you are there: Sarr and Nell over the ledger, Bram and
Tom over the nets, Wilf with Tess and with Ivo, and Bram teaching Wilf his signals on the terrace. Come close and you overhear it. What
they say changes with the hour, with who has the watch, with what has happened, and with how often you have spoken.

**One private thing a day.** Each of them will tell you something of their own (`TOLD` in `watch_facts.gd`), but only one a day, so who they
are comes out over a voyage and not from one long talk. On the last evening, with no clock, it is one each. Nobody is talked to through a wall.

## When the Returners come

The Watch sees the white arch when the twins do. Whoever has the post stays at it and somebody who is free goes to the signal lamp; if Wilf
has the watch he sends it himself. His book's page for that pennant reads: *White arch on blue. Report at once. Do not answer.*
It changes them for good: Sarr writes the ships down and is more careful with Nell, Wilf is thrilled and then unsure why he mustn't wave
back, and Bram goes quiet. The arch is chalked on the slate that hangs on their deck door, and stays there. Vale, Orrin and the twins' discovery are untouched.

On the **last evening** (older voyages and rehearsals, which have no clock) the story's flags say what the three of them are doing instead. It
comes out the same whether the announcement was watched, skipped or had already happened when the voyage was loaded.

## The watch house

Whitewashed stone, a low slate roof, a copper chimney, an ochre door, blue frames and a timber deck with a telescope, a signal lamp and the
Admiralty's flag. The watch room has the stove, the table and a desk under the harbour window. A passage leads off it to the bunk room, which Bram and Wilf share, and to Sarr's own cabin, with a bed, a desk for letters and the peg for the officer's cap. The passage is one wide, so whoever is second waits for the other. You can walk in at any hour. It stands on the
shelf below the top path, where it keeps clear of the two ships in the twins' promise (`docs/imperial-watch/site.md` has the trials). The flag comes in at last light (21:00, or when the
twins are sent to bed) and goes up again at 05:30. Two people who meet at a doorway take turns.

## Saving

The clock says where everybody is, so little is kept: who holds the post, the day each of them last told you something private, and the
two flags for having seen and reported the arch (`home_watch_seen`, `home_watch_sent`). If a voyage is put away between the two, somebody goes to the lamp again when it is loaded.
