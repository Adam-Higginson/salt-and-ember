# The free hour: several ways to get what Nell asks for

*Agreed 23 December 2026 between Adam's goal, a game designer reviewer and an art director reviewer. Each piece says whether it is **built** or **planned**. It covers the time between Nell's step and cooking supper. Nothing after that changes.*

**East you buy, west you get it yourself.** The village and its shops are on the east side. The west coast faces the sunset and is wild. Any order, any mix, and everything the story needs can be had for nothing.

**One exception, on purpose (Adam, 25 December 2026, #1029): the herring is earned from Tom, and there's no other way.** Fetching his crab pots teaches the launchers, which everybody needs to have learned. The spice and the thyme keep their choices.

| For the stew | Buy it | Or get it yourself |
|---|---|---|
| A herring | | Bring in Tom's two crab pots with the launchers. Nothing else does it |
| The spice | Jo, 4 coins | A crab has her crate on the west beach |
| Gran's thyme | | Follow the bees, then get past the ones guarding it |

## One thing at a time, with Clem (built, #1036)
Playtesters met a wall of dialogue about shopping, lost track of why they were doing it, and bought everything. So Nell asks for one thing, and Clem comes with you.
1. **Nell asks for Gran's thyme** and nothing else. Clem runs ahead to the hives and waits whenever you fall behind.
2. **With the thyme found, Clem meets you by the hives,** says the stew also wants a herring from Tom, gives you Nell's two coins, and runs down to the jetty with you.
3. **While you see to Tom's pots, Clem goes for the spice** and comes back without it: there's a huge crab on Jo's crate, and it hears you coming. Then they show you the west beach. They mention that Jo sells it too. Before going they come and tell you, and afterwards they say that crabs go for fish, with some to be netted in the cove. Going in at a door, or saving, leaves them where they'd got to (#1062).
4. **Home to Nell,** together if you're near each other.
- **Any order still works.** Nothing needs Clem: ask Tom or Jo first and they answer, and Nell says the rest herself if you come home with the thyme without meeting Clem. The list on screen and the journal page only name what you've heard about.
- **A stew worth making:** a ★★★ stew gives one extra heart for the night. Clem hints at it before you cook. The fight that night is fair without it.
- **Saving:** which part you're at comes from the story's flags, and where Clem stands is saved. An extra heart comes back with the save.
- **No new XP or journal page:** the cooking already pays, and the supper page covers it. It starts with only the thyme on it, and each line is added, with the book icon, as you hear of it (`tools/art/supper_pages.py` makes the versions from the whole page).

## The launchers (built, #904)
- **Where:** on a lit board beside Tom's stall. Gran lent them to him. He hands them over himself, when he asks for his crab pots (#1029): see below. They go straight into your hand; with a full toolbar the pots stay put and say to make room.
- **What they're for afterwards:** two rings above the mill put you on the path outside Ivo's, which is the way to the hives. Tom says so when he pays you. The heather is learned later, at the far end, so the two are never taught together.
- **The second hop is shown (#996):** the ring by Ivo's is nearly overhead from the first landing, so the view turns and tilts up to it as you're set down (`Grip.shows`). It holds for a moment even if you walk on, and you carry on the way you were going. Moving the view takes it back.
- **Grips have one look:** a gold ring on a black disc, on a post bound in cream rope with one loose tail. The ring has a little light of its own, because dark iron vanished against the evening sky. The hook holds these and the slides' ropes, and nothing else on the island. The binding means "this leads somewhere", so it is never decoration.
- **Routes:** up from the mill to Ivo's cottage, along the path to the bell, and on up to the summit; one ring back up from the garden and one from the hives. Each is at most about 12 m off (the hook reaches 15), and where a landing doesn't show the next ring, a path leads to it. Slides run to the village, the west side and the hives. A missed hop lands on walkable ground. Every third hop ends somewhere worth standing. Every slide has a walk back.
- **Teasers (built, #908):** three rings 15 to 19 m off (over the mill, over the garden lane, back from the west), so a player wants the longer chain before seeing it for sale.
- **Closed to them, even with the longer chain (20 m):** Shrine Wood and its gate. No grip points at the thyme ledge or gives a view of it.
- **The great chain** rings with its own note and doesn't hold.
- **They're yours until you go to bed (#1060).** Zipping round the island is part of the fun, so they stay through supper, the telescope, the wood and the walk home, and the slides stay open too. They're back on the board once you're asleep. The net still goes back when cooking starts.

## Tom's crab pots (built, #1029)
Playtesters were lost in the old job (haul two pots, carry two crabs to a barrel), and the launchers were easy to walk past. Now it is one job that everybody does, and it teaches both halves of the launchers.
- **The ask:** the boats came back with nothing. Tom has one herring left, and it's bait for his pots. Bring both in and Nell can have it. His trays are bare and his counter stays shut until then.
- **The first pot teaches pulling things to you.** Reach for it and the crab swims off with the pot, about 8 m out. Hook it, lean against it, yank when it tires: one good yank.
- **The second teaches pulling yourself across.** It won't be touched before the first is in. The big crab makes off round a low rock 11 m off the jetty and wedges the pot behind it. A gold ring on the rock takes you over. Pull the pot free, hook it from there (two yanks), and the ring on the jetty brings you back.
- **Nobody can lose.** The line never breaks, an early yank only lets out chain, and every miss makes the pot easier to hit and brings it nearer. Both rings are easier to hit than any other. A pot that's in stands on the jetty and counts at once: there is nothing to carry or drop.
- **Tom pays when you greet him,** without being asked: the herring, three coins, and the loan of his net. The list on screen counts the pots, then says to tell him.
- **In the journal:** once the second pot is in, both halves of the launchers are drawn on the supper page, and they stay there. Supper itself goes on a page of its own when it is served.
- **Saving:** each pot has its own flag. One still in the water when you quit hangs from its arm again. Both rings are up for the supper hour only, until cooking starts, so nobody is left on the rock.
- **No craft XP:** it is a lesson, and hooking isn't one of the three crafts.

## The cove under the falls (built, #905)

**Separate experiment (#1151).** [First Voyage](../../scenes/prototype/first_voyage/README.md) uses this shore and its own checkpoint. Any one of pine resin, beeswax or pitch seals the leak. Players can find the material before they know it is useful. The approach from the mill and the crab beach both reward detours. The first offshore discovery follows the boat home and adds a note to the twins’ sketch. The supper rules below still apply in the campaign.

- A crescent of sand opening north between the stack and the headland, with a shallow shelf and a sharp drop. The sea is calm and clear there.
- **The way in** is a gap in the wall by Tom's stall: boards along the foot of the cliff, then a trodden path round the headland. A second path climbs the west bank. A small fish is drawn there on Nell's map once Tom's pots are in, and stays.
- First seen from the lip of that path: the fall, the smoke of a fire burnt low, sand, the net on its rack, fish.
- **The net is lent**, like the launchers: Tom hands it over once his crab pots are in, and it's back on its rack when cooking starts. For the hour before that the rack is empty, because he has it with him.
- **Creeping is taught here:** the noise meter shows only with something near to creep up on, and the first time it says "Creep up on the herring". A fright lasts six seconds and they hurry back.
- By then Nell has her herring from Tom, so what you catch is yours. Tom buys back only what he sold.
- Creep, scoop whatever herring show inside the ring (they light up, and a good swing can take a whole shoal), then choose: some to grill, one for the crab. The mackerel is a dare for launcher owners. No way to fail.

## The west beach (built, #906)
- A pocket of sand, about 11 by 9 m, in a ring of rock. The spur on its seaward side is cut low so the evening sun lands on Jo's split crate. First seen from the path above, out of the crab's sight. A small crab marks it on Nell's map.
- **Three ways, and all of them work:** creep round behind the rocks on the south side, throw the crab something to eat (any herring), or hook the packet. It lies behind the crate, so you can't see it from the way in.
- **No fight:** the player is unarmed and the first duel comes later. A nip costs one heart, never the last, and puts you back up the path, where the crab can't see you.
- The spice is Nell's the moment you have it. She notices the sand in the packet.
- Jo sells the lamp for the wood (#1063), whoever the spice came from.
- Food can be thrown on the island for the free hour only.

## The bees (#907)
- The bees that show the way never hurt. A dense swarm sits on the patch. Within about 3 m it lifts and the hum climbs for a second and a half; step back and it settles. The first time, a line says they don't want you this close (nobody in particular says it, since Clem waits up by the hives). Stay, and stings take hearts until you're knocked out. They stop within three seconds of leaving, never follow up the steps and never push you.
- **Smoke:** a bundle of heather lit at **any lamp or fire** (#996: whatever looks lit, Nell's range and candles too) smokes for about a minute, and bees near it go drowsy. No one lamp is special: Use lights it wherever a flame is in reach, before it would throw it. The pulled heather, the guarded patch, the sting, a swung net and Nell all say that it burns and that smoke makes bees sleepy, and while it's in hand the words above the toolbar say what to do with it. The journal's bees page records it. **The people by the hives help too (#1007):** heather smoulders on a small fire by Mara and Ash's door, with a bunch beside it you can take, and it lights yours. While the thyme is wanted Ash says what smoke does and that heather is the purple plant by the path, and says it again more plainly once the bees have risen at you. Mara says they are gentle at the hives, but not to crowd them over something really sweet. Nobody says where the thyme is: following the bees stays the puzzle. **Something sweet**, thrown, draws them off for about 15 seconds. **A launcher** can hook a sprig from the lip.
- **Tom's net** swung at the bees gets an answer: they go through the mesh, but smoke slows them.
- **Once the thyme is found** the honey jars are only looked at, and the hives are no longer asked.
- Knocked out, you wake on the path by the hives with all you carried, with the heather in view. A burnt end of it lies on the flat stone by the thyme, and from the first sting Nell will tell you what your gran did. Lit heather is spent after its minute; pull some more. Once you have the thyme they stay calm for good.

## Money (built, #908)
**The money is Tideglass (#1208):** green sea-worn glass in a brass band. One piece is worth one of the old coins, so every number below stands, and "coins" in these pages and in the code (`Pockets.coins`) means Tideglass. Wherever it lies, you walk into it to pocket it. The twins' passage money in Nell's chest is still gold, as their journal page draws it. The green *Sea Glass* is a keepsake, not money.

- Nell's two coins come with the news that the stew wants spice (from Clem, or from her), or with the knife if you brought everything home first. The spice costs four. Tom's three make up the rest, or Jo mentions the crate on the beach. Ask either again and they still say what to do.
- The island holds about 35 coins: Nell's 2, cleaning 6, side jobs 5, blackberries 8, lost coins 8, one mackerel sold to Tom 6. The shops sell about 51: herring 6, spice 4, longer chain 14, clockwork crab 10, kite 8, strong bait 4, lamp oil 3, loaf 2. You choose.
- **The rule:** with an empty purse all three things can still be had, and nothing can be sold without end. Tom buys back only herring he sold you (not the one he gave you for Nell), and one mackerel. The spice leaves the counter once Nell has hers, and the chain and the bait once the cooking starts. The spice you buy is put by for Nell and never reaches your hands, so it can't be lost.
- **Longer chain:** 15 m to 20 m, remembered with the launchers. **Clockwork crab:** wind it up and the crab follows it for as long as it runs (18 seconds) and never eats it; run down, it lies there to pick up, and you can't save until it has. **Strong bait:** three pinches; it works in water, holds the crab longer, does nothing to bees and never shortens the fight with the mackerel. **Kite:** fly it, or tie it to a post where it stays up until bed: by the mill, on the summit, or above the shops.

## Before each piece ships
Both reviewers look at real pictures of it from the player's camera. The first three are the view from the mill peg, the crab beach from its ledge and the swarm at the patch in evening light.
