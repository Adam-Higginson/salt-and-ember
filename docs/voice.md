# The voice: how the game should sound

`docs/look.md` says how the game should look. This page says how it should sound: who each character is in one line, the rules a line has to pass, and the map of setups and payoffs that a rewrite must not break. It came out of the dialogue pass of 13 December 2026, which read every file in `data/dialogue/` and the player-facing text in `data/quests/`.

Read this before writing or rewriting any dialogue.

## The cast, one instrument each

The failure this guide exists to prevent is every character sharing one register. Before the pass, four unrelated speakers all deflected with "Don't tell", and five used "...this time" as a teasing suffix, so the twin and the harbourmaster sounded like the same dry person. Each voice below is deliberately a different instrument.

| Who | The instrument |
|---|---|
| **Clem** (your twin) | Plain and observant. Notices *things*: the string, the hinge, the notes under the lid. Full sentences when they mean something. No deflecting toppers. |
| **Nell** (harbourmaster) | Warm and practical. Notices *people*: Tom's coat, Ada waving, thyme on the air. She counts people off her island. |
| **Heron** (the captain) | Dry. Understatement, never a constructed pun. "Probably wet." |
| **Lantern** | Eager, and wants things of his own — warmth, the bells, the long way home. He plays down what things cost him. |
| **The islanders** | Each cares about one specific thing. Kit the coat, Tess her signature, Fern Bea's beans, May the blue tile, Mara the knocking in the wood, Ada her father's mark, Dot her mother's name, Sol the greenhouse, Orrin the night watch, Ivo the rope. |

Heron's dryness is deliberate contrast and stays (decided 13 December 2026). It is not a licence for anybody else to be dry.

## The rules

1. **Cut the topper, keep the information and the feeling.** Most weak lines are a good line with a joke bolted on the end. Take the joke off rather than rewriting the line.
2. **Loosen fragments into full sentences — except in crisis.** The clipped two-beat sentence was the house rhythm and it made the cosy scenes feel brittle. But `the_break.dlg`, `ship_finds_you.dlg` and `voyage.dlg` are deliberately sparse (`ship_finds_you` has one spoken line in seventy-five), because sound and staging carry them. Do not loosen those.
3. **Never invent a fact, a path, a landmark or a movement.** Use only what the files already establish. "Not one of them turned" was invented during the pass, means nothing without sailing knowledge, and had to come out again.
4. **Before cutting a light line, grep the flag behind it and its distinctive phrase.** This is the most important rule here. A running thread gated on one flag looks like an isolated quip at every instance. Four proposals in the pass were retracted because of it — the socks, the breakfast, the salt and "a bit dimmer" were all three- to five-beat threads. See the map below.
5. **A child's logic is character, not a gag.** Otis growing since breakfast, Ash talking in his sleep, Dot hoping they run out of ink. Keep all of it.
6. **Journals are private first-person notes.** Nobody writes themselves directions to their own hideout.
7. **Observed comedy is not a written joke.** Vale's "Both of you. Feet flat, please." is an officer being an officer. It stays.

## Lines to measure against

When a new line is working, it sounds like these.

- `home_ambient.dlg` is the reference file for the whole game. Nell: "I was there, love. Both times." Ada: "Leave it. Someone might come." Kit: "Grandad will."
- Lantern at the chain: "Hand flat. Feel that? That's us, being held on to." / "All night long, that. Even when nobody's listening."
- Lantern in the boat: "Halfway. I counted." / "I lost count when you looked back."
- Lantern on a meal: "You cook like someone who's been missed."
- Clem: "Go and do the chain first. You always do the chain."
- Fern: "I thought Bea would try to talk me out of signing. / She just took my bag and stood beside me in the queue."
- Heron: "Wherever that lamp of yours says. Again." / "He's been sure before."
- Vale: "We light our lamps and ask if anyone needs bringing out. / This spring somebody said yes."

## Setups and payoffs: do not break these

Rule 4 in practice. **If you change anything on the left, check the right.** A line that looks disposable on its own is often the first beat of a thread.

### The lantern's arc

| Setup | Payoff |
|---|---|
| `first_light` "I'm still getting the hang of up." | Open. It paid off in `into_the_grave`, in a line the reworked scene no longer has: find it a new home or let it be a joke. |
| `first_light` / `twin` the lamp dropping into your hands | `into_the_grave` you catch him in both hands as he's dragged off, and won't let go. |
| `first_light` "The glass mists up from the inside." | `remedy` "Just like it did by the cottage door." |
| `into_the_grave` "Here.", and his hand held out. | `remedy` "I remember you reaching for me. I'm glad you did." |
| `the_break` "I can still see the kitchen window." | `into_the_grave` "I could. I can't see it now." |
| `home_waters` "Do you reckon I could swim?" | He dives the Grave. |
| `home_waters` "There's no light in her. / Don't worry. I've got plenty." | He gives all of it away. |
| `home_waters` "Just a little. Doesn't hurt." (the buoy lamp) | `awakening` "Just a little. It doesn't hurt." (the ship's stove) |
| `home_waters` "I'm a bit dimmer, that's all." | `awakening` "That's... a bit dimmer than I'd planned." |

### The chain and the omen

| Setup | Payoff |
|---|---|
| `home_waters` / `home_errand` the hum, felt twice as the sound of everything being fine | `the_break` "...It stopped." |
| `under_the_bells` the note played back from underfoot | `home_waters` "It's the same note we heard under the bells." |
| `home_errand` the single knock down the chain (#440) | Mara's shutter, Ash's "I get four. Dad says three.", `home_ambient` "It's doing it with the door open.", and Ash's "Who was doing the other bit?" |

### Gran's tune

`twin` "A, C, B. The B has a crooked little tail." → `remedy` (he hums two notes, the captain whistles the third) → `deck_talk` "Three notes, in the margin. Took me years to realise they were music."

Also `twin` "Its door is sticky with jam" → `home_stew_done` "Got jam in the works."

### Your name

`heron` "...Who... are you?", and he passes out before you can say → `deck_talk` "I asked who you were. I don't believe I stayed awake for the answer."

`{name}` is rare on purpose (#867). Nell's "love" and the lantern's "chain-tender" are part of their voices, and the lantern says your real name once, in the Grave. Clem asks for the promise twice, and only the one on the jetty has your name in it. Don't spend it on ordinary lines.

### The two of you

| Thread | Beats |
|---|---|
| **Two bowls** (five beats) | `home_ambient` → `home_stew_done` → `awakening` → `remedy` "At home there were two bowls." → `home_errand.tres` journal |
| **Two names on one line** | `vale` "Can you fit two names on one line?" → `home_stew_done` → `deck_talk` "You write two names on the same line: Clem, and {name}." |
| **The socks** (three beats) | `home_stew_hand` "Well. Socks." → `home_stew_done` → `deck_talk` |
| **The breakfast** (three beats) | `vale` "We're having breakfast up the hill tomorrow." → `home_stew_done` → `deck_talk` |
| **The book in the shoe** | `home_ambient` "The book's part of my shoe." → `twin` "a book short" |

All four of the gated threads above hang on one flag value (`home_crossing_reply`, or `home_first_watch`), which is exactly why each beat reads as a throwaway in isolation.

### Ashore

- **The blue tile:** May wedges it under the table leg → Ada "My mother's kitchen is holding it up" → Ada "My dad painted it on every tile he made at the old harbour". The thing propping up her supper table is a piece of the place the Returners are sailing back to reclaim.
- **Adventure and supplies:** `arrival` "Adventure!" / "Supplies." → `chest` "Now we're ready for anything. Adventure, and supplies!" — he only gets to merge the two words once he has the pan in his hands.
- **The thyme:** Fern's garland → Nell "Is that thyme I can smell from here?" → Lantern "I can smell the garden from here. Can you?"

## Two mechanical traps

**Single-variant reactions repeat word for word.** A moment-tagged section with no explicit cooldown gets a cooldown of zero (`remark.gd`), and the picker "would rather not repeat the one said last, but will if it's the only one that fits" (`remark_picker.gd`). So a moment with one variant repeats verbatim, on an idle timer, at a player who has stopped moving. **Give every `[on ...]` moment at least two sections.**

**Skipping a cutscene auto-takes a single choice.** `conversation.gd` takes a lone choice for the player while skipping and carries on, with every line flashing past unread. So a section with one choice shows the player nothing if they skip — never put load-bearing information only there. The opening film's bench scene is the case in point: a skipping player reads none of it, though every cue still fires.

## Writing a direction

Vague directions were the pass's other systemic fault: "past the high cottage" appeared in eight places from four speakers, two of whom were telling the twins where their own hideout is.

- **Name the place consistently.** The spyglass is at **the shelter** (the node is `Hideout/Shelter`), up the hill, with the paper lanterns. Not "the ridge", "the hideout" and "the shelter" in turn.
- **Give something visible, not just a name.** "Follow the paper lanterns" beats a landmark the player may never have been shown.
- **Don't have locals explain local places to locals.** Nell can say "you've the glass up at your shelter". She cannot give the twins directions to it.
- **Only one spoken carrier has to be followable.** Check each path separately: film watched, film skipped, `home_sails`, and coming back to a character later.
- **Some things dialogue cannot fix.** If the player is facing the sea and the place is behind them, uphill, no line solves that. The paper lanterns need to be *visible* from the bench and the jetty. Put that in the staging notes, not in a line.
