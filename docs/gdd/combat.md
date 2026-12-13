# Game Design Document: Combat

Part of the GDD. Index: [README.md](README.md).

## Combat
OoT-style duels: lock on, read the enemy, strike at the opening.
- **Lock-on:** the lantern flies to the target and hovers over it, and the player strafes around it. His glow shows the fight's state: he flickers before the enemy strikes and brightens at an opening.
- **The cook's kit is the adventure kit:**
  - The **knife** strikes quickly and precisely.
  - The **frying pan** parries. Time it right for a big *clang* that staggers the enemy.
  - Later, the **ladle** sweeps, the **pepper grinder** makes creatures sneeze, and the lantern lights dark places and burns webs.

  The toolbar is the item bar, and new utensils open new parts of old islands.
- **Hearts:** the player's health. They grow over the game, mainly from outfits and cooked meals; see "Outfits and growing stronger" under Player.
- **Enemies have rhythms:** a readable windup, an attack, then an opening. Learning a fight is like learning a recipe.

Both twins settle into a guard while locked on. Their feet follow their direction of travel, and a sidehop leads with the knee on the side they move towards. A hit cuts short a swing and its recovery. The crab reaches full extension as its blow lands, with the last part of the windup showing its move forward.

**The first duel (greybox, #66).** Open `scenes/prototype/islands/duel_arena.tscn` and press F6: a patch of island with a landing and two crabs, until an island can be sailed to (#67).
- **Lock-on is held** (Q, middle click or the left trigger). It takes the nearest living creature within 9 m and lets go when you release it, when the creature is more than 12 m away, or when it dies. While it's held you face the creature, so left and right circle it and forward closes the gap, even as the camera swings around; the camera swings round behind you, a little to one side so you don't hide what you're fighting, and can't be turned; and the lantern hovers over it. With nothing in reach, the button turns the camera to look the way you face. (Hold or toggle is one setting on the player's `LockOn` node, for a settings menu later.)
- **The knife is Use tool (#108).** It's found in the galley's chest (#152; the duel arena hands you one). With nothing in front of you for a tool to work on, Use tool cuts with the knife at any creature in reach, each cut's damage times the knife's own. At a chopping board it still chops. Each cut lands a moment into its swing, not as it starts.
  - **The combo:** taps chain three cuts. First a sideways **chop** (a quarter of a second, 2 m, 10 damage), then a backhand **slice** (the same), then an overhead **cleave** (2.4 m, a narrower arc, 20 damage, the longest freeze and the biggest step in). Each steps you in a little. A tap during a cut waits for it to end, so tapping in rhythm never drops one. Pause for 0.4 s and the chain starts again from the chop; after the cleave it always does. (The Quaternius animations had no thrust, so the third cut is a cleave, its heavy overhead slam.)
  - **The charged fillet:** keep holding Use tool after a cut and it charges. The knife glints, more and more, and a swish rises in pitch; at a full second it chimes, and letting go **fillets**: a full spin that hits all round (2.6 m, 20 damage) and knocks crabs back hard. Let go before the chime for a feeble spin (1.5 m, 10 damage). Charging leaves you open: you walk at half speed, can't dodge, and a blow that lands breaks the charge (so does raising the pan).
  - **The flipped crab:** a fillet that reaches a crab mid-lunge flips it onto its back. It reaches further than the lunge, so you charge, stay just out of reach, and let go as you hear the rush. So does a **perfect parry**: the pan raised no more than 0.12 s before the blow lands. On its back its legs scrabble at the air and clatter, and for 3 s every strike counts, as a **critical** for double damage.
  - Each cut is a file in `data/combat/` (`chop.tres`, `slice.tres`, `cleave.tres`, `fillet.tres`, `weak_spin.tres`), to tune in the Inspector.
- **Dodging (#108), as in OoT.** Interact, with nothing in front of you to use, jumps out of the way. Locked on, the stick picks the move against the way you face the target: left or right **sidehops** (about 2 m), back or no direction **backflips** (about 2.5 m, head over heels), and forward **rolls**. Not locked on, Interact rolls the way you're walking; standing still it does nothing. Locked on, the action prompt names the dodge. There's no moment of being untouchable: a dodge works by really getting you out of the way. You can't dodge mid-cut or while charging, and a dodge breaks off the knife's chain. Each move is a file in `data/combat/` (`sidehop.tres`, `backflip.tres`, `roll.tres`).
- **The pan is Parry** (R or the right trigger), and you must be carrying a frying pan, in any toolbar slot. It goes up for the pan's parry window (the frying pan's is 0.3 s, a setting on the pan's data, see Tools that matter); a hit that lands in that time is turned away with a clang and staggers the creature. Then it's down for 0.4 s, so mashing the button doesn't work, unless it parried, when it's ready again at once.
- **Three hearts,** in the top-left corner of the HUD. A crab's hit costs half a heart.
- **The crab** is a low-poly crab (CC0, OpenGameArt). It plays its own idle and walk, and its claws rise through its arm bones as it rears up. It notices you within 7 m. It rears up, shaking, for 0.8 s (the tell), creeping closer and turning to follow you; for the last 0.2 s it's **committed**: it stops turning and stops creeping. Then it lunges straight ahead: the hit lands as the lunge starts, on you if you're within 2 m and inside a 70° arc in front of it. Back away, sidehop or backflip out of that, and it misses. Then it sags for 1.2 s (the opening). A parried lunge staggers it for 1.5 s instead, and a perfectly parried one flips it for 3 s. Strikes only count while it's open, staggered or flipped.
- **Health, levels and damage numbers (#109).** A crab has a **level** ("Lv 1" floats over its head), and its level sets its health: 80 for each level, so a level-1 crab takes about two good openings. Each hit that counts takes its damage off and pops the number up from the crab, drifting up and fading in under a second: white for an ordinary hit, bigger and gold for a **critical** (a hit on a crab on its back does double). A hit that doesn't count shows no number, just the tink. Levels only set health and meat for now; scaling more by level comes later.
- **The kill (#109).** When its health is gone the crab dies: the longest freeze of all, its shell cracks, it rolls onto its back and its legs go still. It lies there for 4 s, then sinks into the sand and is gone. It leaves its **crab meat** on the ground where it died: Interact picks it up ("Pick up Crab Meat ★"), unless the toolbar is full. The meat's quality is the crab's level (level 1 gives ★, up to ★★★). The lantern is pleased about supper.
- **Blows land with weight (#107),** in the spirit of Hollow Knight:
  - **Lantern accents (#526).** A successful chop, slice and cleave sound D, E and A over the impact. One note per swing, even through a crowd. A kill resolves the phrase. A perfect parry answers an octave higher. Misses keep the swish and glances keep the shell sound. A cream and amber star hangs at contact through the freeze, then sheds sparks along the blow. A perfect parry leads with sea-green and decisive blows add a second fan.
  - **Hitstop.** Every blow that counts freezes the whole game for a beat: each cut its own (4 frames for the chop and slice, 7 for the cleave, 8 for the fillet, 3 for the feeble spin), 3 more for a critical, 14 for the cut that kills a crab, 12 for flipping a crab (a fillet mid-lunge or a perfect parry), 6 for a parry, 8 for a blow taken.
  - **Strikes.** A strike that counts knocks the crab back about a metre and flashes it white, and chips of shell burst off it.
  - **Parries.** A parry throws sparks off the pan.
  - **The knife and camera.** The knife leaves a pale trail through its arc, and the camera gives a small shake, biggest when you're hurt.
- **Getting hurt is unmistakable:**
  - **The moment it lands.** The game freezes, the screen flashes white, and grey fog closes in at its edges. The sound muffles for a moment.
  - **The knock.** You're thrown back away from the blow and stumble for a moment, deaf to the stick. That puts you out of knife reach, so you step back in to punish the opening.
  - **The moment after.** For a second after, you flicker and nothing can hurt you; a crab's blow in that second doesn't stagger it either.
  - **The hearts.** The heart you lost shivers with a crack across it.
  - **The last heart.** On your last heart the colour drains from the world and your heart thumps.
- **The lantern's light is the fight's state:** it flickers hard while the creature you're locked on to rears up, and burns bright and steady while it's open (staggered or flipped too).
- **Defeat:** with no hearts left, the lantern pulls you back to the island's landing with your hearts full. You keep your tools (the knife), and lose half the items you carry, rounded down, from the last toolbar slots first; a utensil counts as an item, so the pan can go. The creature that beat you forgets the strikes it took. (The arena hands the pan back if you lose it, so there's always a way to parry there.)
- **A duel can be read by ear.** The crab's claws rattle faster and faster as it rears up, and there's a rush as it lunges, so you can time a parry with your eyes shut. The knife whooshes on every swing (lower and heavier for the cleave, a cloth swish for the spins), slices when a strike counts and tinks off a crab that isn't open. A charge swishes up in pitch and chimes like glass when it's full. A dodge rustles as you go and lands with a footstep. The pan rustles as it goes up and clangs when it turns a blow away; a blow that lands thumps. A flipped crab lands on its back with a thud and its legs clatter. A kill cracks the shell (its claw clacks, deep) and thuds. Each sound is a few recordings picked at random, at a slightly varied pitch, from Kenney's CC0 Impact Sounds, RPG Audio and Interface Sounds packs (`assets/audio/combat/`). The crab's sounds come from where it stands.
- Every number above is a setting on the `Duellist`, `Dodge`, `LockOn` or `Crab` node, or in a cut's or dodge's file in `data/combat/`, to tune in the Inspector.

### Preparation
- **Dinner is the briefing:** crew gossip at the table tells you what's on tomorrow's island ("the crabs hate pepper", "the tide goes out at four bells").
- **Tonight's meal is tomorrow's blessing:** what the crew eats at dinner shapes the next day ashore (a hearty stew for an extra heart, ginger soup against the cold).
- **Packing:** going ashore is a real choice: healing buns, a jar of honey to lure something, pepper. What you take is what fits on your toolbar next to your tools, so space is the limit.
- **Taste weaknesses:** creatures react to food (pepper makes them sneeze, honey distracts, smoke makes them sleepy), so cooking knowledge is combat knowledge.

### Defeat

On the home island a fatal fall gets a lantern rescue without inventory loss. The fall thresholds and landing rules are in [Player](player.md). This exception applies to falls only.
When you lose a fight, **the lantern pulls you out**, echoing how you met. You reappear at the island's landing with half of what you were carrying. (Later: each rescue dims him a little, and a warm meal by the stove rekindles him.)

