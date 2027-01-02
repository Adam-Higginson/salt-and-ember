# Game Design Document: Crew and meals, cooking, storage

Part of the GDD. Index: [README.md](README.md).

## Crew and meals
- For now you cook **for the crew only**. There are no paying customers. **Money comes in with the home island's side jobs (planned, decided 2026-11-29):** islanders pay you a few coins, kept in a purse that survives the sea, to spend on the voyage. What there is to buy, and where, is a separate design task; until then the coins only count up.
- **Mealtimes:** dinner in the galley every evening. The crew sit at the galley table, and you serve each of them a dish.
- Each crew member has tastes (loves, likes, dislikes) and a dish that means home to them. Getting it right, without being told how, is how you become family.
- **Dinner gives:**
  - gossip (tomorrow's briefing),
  - tomorrow's blessing,
  - the crew's mood,
  - the next pieces of each crew member's story.
- **Music at the table:** crew members play instruments (the accordion-playing lantern, for one). Each recruit can add a part to the galley's song.
- Still to design: whether meals other than dinner exist, how crew mood works, and what quality does now that there are no tips (probably a stronger blessing).

## Cooking

**Show the hands doing it (#834, for every later cooking change).** Adam really likes how the hot chocolate is made on the storm night, and wants it used elsewhere. The player holds the ingredient, and it is lifted over the pot and tipped or shaken in: milk pours, powder falls out of the holes in the tin. Then both hands pick the pot up and pour it, with the liquid moving inside. The galley doesn't do this yet. For the galley's hand movements and pours, reuse `scripts/night/night_kitchen.gd` (`_add`, `_pour_milk`, `_shake_in`, `take_up`, `pour`) and keep the cooking rules in the shared session.
Cooking is hands-on and works like a small chemistry system, in the spirit of Breath of the Wild: food reacts to where you put it. Every state food can be in is a named, designed item (tomato, sliced tomato, diced tomato, boiling water, tomato soup), so only combinations someone designed exist. Anything else simply doesn't react.

### The fireside cooking foundation

**Start with the tomato soup example.** Run [the garden soup scene](../../scenes/prototype/first_voyage/garden_soup.tscn) to try the shared bench. Make plain soup, then either ladle it or add chilli. Taking the pot off the heat preserves the finish while you choose. The fish tutorial has its own rehearsal in `fireside.tscn`. The [rehearsal guide](../../scenes/prototype/first_voyage/README.md) covers controls and saves.

When porting to another branch, check the resource dependencies too. The session preloads `data/items/sea_salt.tres`, which needs the seasoning field in `scripts/data/item.gd`. The tests also check the preparation field in `scripts/cooking/item_instance.gd`. Verify the toolbar and save format before connecting the bench to a live voyage.

**Adding a dish with familiar techniques**

1. Reuse or author Item, Reaction and Recipe resources. `Catalog.reactions` and `VesselContents` decide what transforms, in which vessel, at what quality. A Recipe supplies the illustrated instructions and identifies the dish. Opening the book is optional.
2. Use `data/cooking/garden.tres` as the example for `scripts/cooking/station_setup.gd`. Set a unique save ID, tools, liquid, solids, tray positions and sizes, reaction IDs including intermediate steps, shortcut tips and serveable recipes. Check pan capacity. The example supports one of each solid, a single cut sequence per solid, one board and a jug.
3. Keep preparation, valid destinations, heat, quality and snapshots in `scripts/cooking/cooking_session.gd` and `recipe_session.gd`. The fish variation rules live in `scripts/first_voyage/camp_broth.gd`. A new technique may need code. Keep dish IDs and recipe rules out of input, animation and UI.
4. In `scripts/first_voyage/`, `fireside.gd` asks the session what the player can do. `cook_gesture.gd` handles gestures, `fire_board.gd` presents the worktop and `fireside_book.gd` uses the existing 3D journal. `bay_lunch.gd` connects the bench to the player, supplies, discoveries and XP. Keep those voyage dependencies outside the shared session. The study's free supplies and separate checkpoint are rehearsal conveniences.

**Protect these behaviours when integrating**

- Highlighting and picking up are reversible. Commit an ingredient once on placement. Reject early chilli without spending it. Preserve partial cuts on returning food to the tray and on reload.
- Water alone is never a meal. From a saved plain soup, try serving, adding whole chilli and adding chopped chilli. Discover both recipes in cooking order even when the player skips the book. Clear each badge entry only on viewing that spread. Keep story flags independent.
- A full belt must leave the dish available. Pack one portion and grant Cooking XP once. Save inventory and cooking state together. Apply healing and benefits on swallowing. Only the tutorial fish preparations grant 50% more underwater time for five minutes.
- Run `tests/scripts/cooking/recipe_session_test.gd` with the existing tomato and spicy tomato suites. For the voyage integration also run the `camp_broth`, `bay_lunch` and `supper_watch` suites under `tests/scripts/first_voyage/`. Try mouse and controller, leave during preparation, reload, finish and eat.

### Reactions
A **reaction** is a rule: when everything it needs is present together, for long enough, it becomes something else. Its inputs are:

- **Consumed items:** the food that gets used up.
- **Required items:** things that must be present but aren't used up. This includes the **vessel** it happens in (chopping board, frying pan, saucepan, plate or bowl), and kept food like the boiling water a potato boils in.
- **Elements:** things the surroundings provide rather than physical items (see below).
- **Amount:** how much of the driving element it takes. With no elements, the reaction is **immediate**.
- **Result:** the item that comes out, and the reaction's **quality** (see below).

**Elements** come in two kinds:
- **Instant** elements arrive in one-off steps and don't stay. Each press of Use tool with the knife adds one **cut**. Cuts chain through cut levels: lettuce → chopped lettuce (3 cuts); tomato → sliced tomato (2 cuts) → diced tomato (3 more). You choose where to stop.
- **Timed** elements stay while their source does and count seconds. A lit stove provides **fire** to the pan on it, so any heat source (the galley stove now, a campfire ashore later) works for any fire recipe. Turning the heat off pauses reactions without losing progress.

A vessel keeps checking its contents. **Every reaction whose items are all present runs**, each with its own progress, moving forward while its elements are present, so a potato and a carrot can boil side by side in the same water. Consumed food is claimed by its reaction; required items can be shared. If two reactions want the same food, the one that uses more items wins, even taking over from a smaller reaction that already started. Taking food out of a vessel cancels its reactions, losing their progress. When a reaction finishes, its consumed food is swapped for the result, which may let the next reaction start.

**Building up beats dumping in.** Because each step makes a new intermediate item, the order you add things matters without the game tracking it. A sauce built up step by step (oil, then garlic, then tomato) goes through the proper reactions. Dumping everything in at once triggers a separate, designed **shortcut reaction** that gives the same dish at a lower quality. Cooking never fails outright and never burns.

### Fish stock and Gran’s stew

A whole herring simmers in boiling water for eight seconds to make fish stock. In the cottage Nell has already made three-star stock. Her pot starts with one portion, leaving two places for the herring fillet and thyme. Together they simmer over fire for five seconds. Serving takes the pot off the heat. Catching the golden moment improves the stew by the usual rule. Missing it still lets the family sit down to eat.

### Quality: how well you make each step (#152)
- Each piece of food has a quality from ★ to ★★★. Gathered ingredients and water are ★, the normal quality.
- **A step starts from its ingredients' stars** (their average, rounded to the nearest; a half rounds up), and **how well it was made nudges it**: made at its best adds a star, made well keeps it, made badly or by a shortcut takes one away. It never goes below ★ or above ★★★.
- **How well a step is made:**
  - **Cuts:** each cut is timed on the chop meter (below): perfect, good or ragged. A cut step is as good as its cuts on average, rounded to the nearest.
  - **Frying and boiling a dish:** caught at its golden moment is at its best; left to be merely done, it's made well.
  - **Anything else** (assembling a salad, boiling water) is made at its best when done the proper way, and badly as a shortcut.
- **Naming what counts (#772).** A reaction may list `quality_from`: only those ingredients set where the result's stars start (the golden-moment catch uses the same list). Gran's stew names just the fillet, so Nell's ★★★ stock and a ★ thyme don't wash the cut out: a perfect, good or ragged cut makes a ★★★, ★★ or ★ fillet (Tom's herring arrives at ★★), and the stew is ★★★, ★★★ or ★★ caught on time, ★★★, ★★ or ★ if served late.
- So **three careful steps take a ★ ingredient to a ★★★ dish**, and every press counts. Quality only ever adds.
- **Better food pays more Cooking XP (#743).** At the family table the fillet and the stew each pay by their stars, and even ★ food reaches Cooking level 2 between them (see Crafts and XP in [player.md](player.md)). What it adds now there are no tips is still open: most likely a stronger blessing and a happier crew.

Worked example: a ★ herring filleted with perfect cuts is a ★★ fillet; fried and caught at its golden moment, a ★★★ Pan-fried Herring; left in the pan past it, ★★. A ★ tomato sliced with good cuts stays ★. Chopped lettuce and sliced tomato (both ★★), assembled on a plate, make a ★★★ Garden Salad; whole lettuce and tomato (the shortcut) make a ★ one.

(This replaced the first rule, where a step's quality was its ingredients averaged with the method and rounded up: with ★ ingredients a perfect cut came out the same as a good one, and catching the golden moment made no difference.)

### The chop meter (#152)
**Chopping is something you start (#207).** Knife in hand (the selected slot), facing a board with food to cut, Use starts it: you stand at the board, leaning in over it in a chopping stance (head down, the left hand steadying the food, the knife held still until you press Use), the camera moves in beside the knife hand, and a **chop meter** shows, held still below the middle of the screen (it used to sit over the board and shook as the ship rocked it), like Stardew Valley's fishing bar: a small brass-rimmed bar with a **sweet spot** in its middle (bright gold for a perfect cut, paler either side for a good one) and a white **marker sweeping** back and forth. Each Use is a cut, graded by where the marker is: **perfect**, **good** or **ragged** (anywhere else). A miss never fails: the cut still happens, just badly. Pips under the bar count the cuts made and the cuts this step takes (slicing a tomato takes 2). Interact ("Stop chopping") or Esc stops; so does putting the knife away, and it stops by itself after the last cut there is. Facing food to cut without the knife in hand, the bar says "Take out your knife". Interact ("Stop chopping") or Esc stops; so does putting the knife away, and it stops by itself after the last cut there is. Facing food to cut without the knife in hand, the bar says "Take out your knife". Interact ("Stop chopping") or Esc stops; so does putting the knife away, and it stops by itself after the last cut there is. Facing food to cut without the knife in hand, the bar says "Take out your knife".

- **It feels like a blow in the duel:** from the first cut you step up to the board and the camera moves in beside the knife hand (back as soon as you walk away). At the high galley counter a low wooden step slides out under your boots and tucks away when you finish or cancel. The blade stays poised between cuts, pointing away from the player, clear of the curled guide hand. Each press grades the cut immediately. The knife lifts, strikes and rebounds, revealing the changed food on impact. Successful cuts sound D, E and A in turn, restarting after a ragged cut or leaving the board. As the blade lands, a perfect cut freezes the game a beat (hitstop) with a bright slice, a knock on the board and a glassy chime, a spray of juice in the food's colour, gold glints and a handwritten gold “Perfect”. A good cut gets a shorter freeze. A ragged cut gets a dull low knock. Only perfect cuts show words. The meter's rim flashes with each cut.
- **Without a knife** the board says "You need a knife".
- The knife's sweet spot is a setting on the knife (see Tools that matter).

### The golden moment (#152)
When something proper finishes cooking over the heat (frying a fillet or searing crab, a Tomato Soup's last boil, the chilli boiled into a Spicy Tomato Soup), it's at its best for a moment: the **golden moment**. The food glows gold, pulsing faster as the moment runs out, with a glint and a chime, and its bubble says "Now!". **Take it off the heat inside the window** (take the food out, lift the pan off the hob, or turn the heat off) and it's caught at its best, with a sparkle and a brighter chime; leave it and it's simply done, a star short. Nothing ever burns. The window is the pan's (1.5 s for the frying pan), and only counts down while the heat's on.

**The pan's bubble.** Over a pan that's cooking floats a bubble in the crew's speech bubbles' style (it faces you, shrinks with distance and fades far away): a small ring filling round a flame as the food cooks, gold and pulsing with "Now!" at the golden moment, and then the dish and its stars for a few seconds ("Pan-fried Herring ★★★", gold if caught). Steam rises from the pan, thickening as it cooks, and it will sizzle, rising in pitch (the recording is still to come).

### Tools that matter (#152)
Tools are found, not bought, and a better one is more forgiving, at the board and in a fight:
- **A knife** has a **sweet spot** (how much of the chop meter is perfect, and how much at least good) and a **damage** multiplier for its cuts in a duel. The **Grandad's Knife**: a narrow sweet spot (12% perfect, 34% good) and ×1 damage.
- **A pan** has a **golden window** (how long its golden moment lasts) and its **parry** windows (how long it's up, and how soon a blow must land for a perfect parry). The frying pan: 1.5 s, 0.3 s and 0.12 s.
- Better tools come later, three ways: as treasure in chests ashore, as gifts from the crew, and kept sharp (fights dull a blade, the whetstone brings it back).

**The knife in the galley chest.** You start the voyage with no knife. (Since #207 every treasure held up stands on end and turns slowly on the spot, as in Zelda: the knife point up and hand-sized, the pot and pan handle up, the book upright.) A **treasure chest**, a big gold-banded one, is tucked half-hidden in the galley's port corner between a sack and a barrel, beside the bookshelf; nobody points it out. Open it (Interact) for a moment out of Ocarina of Time: you step up and the camera looks over your shoulder as you lift the lid; it creaks up and a short beam of soft green light pours out with green sparkles, lighting your face; you turn round and throw both arms up (the Meshy clip "Cheer with Both Hands", held still at one moment), looking up into the camera, which is above you, in front, looking down; the knife appears just over your raised hands and floats there, bobbing gently, in a small green halo, to a fanfare (it never flies out of the chest; #176, green and the held cheer since #172). Afterwards the camera is back as it was before you opened it: "You got the *Grandad's Knife*!" The lantern: "A cook's first treasure! Mind your fingers." The chest stays open afterwards, and its light goes out once you've taken the treasure. Gifts (the pot, the recipe book) are held up the same way, the camera above you. (The fanfare and the creak are stand-ins until the real ones: the user composes the fanfare.) Every chest in the game is the same scene with its treasure as a setting; a smaller, plainer sea-worn chest is ready for lesser finds on the islands.

### How food looks (#152)
Food is modelled, not cubes: the vegetables are KayKit's (tomato, slices, lettuce and chopped lettuce, onion and chopped onion, cheese, a bun for bread); the herring, the fillet and the crab claw are Meshy models drawn as made, the mackerel and the cooked dishes being the same models tinted (greener; golden brown). Without the model files (a fresh clone, CI) each food is the old cube in its colour. Diced tomato is a single slice and the soup is still a cube, for now.

### Vessels and fittings
- **Counter:** holds one item, food or a utensil.
- **Chopping board:** holds one food item. Use puts the food you hold on it; with the knife in hand, Use starts chopping (see The chop meter). Interact takes the food off (losing progress towards the next cut level), and only an empty board is picked up itself. Holding a plate or bowl, Use slides the board's food onto it, if it fits.
- **Plate and bowl:** hold up to 3 food items, and assemble what's on them instantly when it matches a reaction (chopped lettuce + sliced tomato on a plate → Garden Salad). Food goes on while the plate sits on a counter. Interact always takes the plate whole, with its food; Use puts what you hold on it. A rack gives clean ones without limit.
- **Vessels don't nest:** only food goes into a board, plate, bowl or pan, never another utensil.
- **Cooking pot (the saucepan) and frying pan:** hold up to 3 food items, and cook on the galley stove. The captain gives you the pot (#186); the frying pan is found ashore (#187). Use puts what you're holding into the pan if it fits. Finished food waits in the pan. A bubble over the pan shows how it's cooking (see The golden moment). The frying pan's hob is at the front of the hearth, clear of the flue.
- **The water butt** on deck (#207): holding the pot, Use dips it in: you stoop to it, the water splashes, and the pot comes up with one lot of rainwater. A pot only ever holds one lot (boiling water counts), and with nothing but water in it, Use at the butt pours it back. Water and soup are drawn as a glossy, rippling surface filling the pot or bowl (`shaders/liquid_surface.gdshader`), not as a piece of food. The dip and pour sounds are gitignored recordings still to come (`assets/third_party/audio/water_dip.ogg`, `water_pour.ogg`); until then only the splash shows.
- **A pot shows what it's becoming (#207).** The look comes from the reaction system (`VesselLook`): as soon as everything a liquid dish needs is in the pot (water, diced tomato, chopped onion), its reaction is matched and the water is tinted a little towards the result (tomato water), even off the heat. On the fire, as the reaction progresses, the liquid blends the rest of the way to the result's colour and the food it's using shrinks and sinks into it, until the soup replaces it. Food sits on the pot's floor, or down in the water. Any reaction with a liquid result looks after itself (water boiling, the spicy soup), from the recipe data alone.
- **Once it's in the soup, it's in (#207).** Nothing comes back out of a pot with water or soup in it by hand: Interact picks up the whole pot. Ladle it into a bowl, or pour water back at the butt.
- **Getting food out of a pan:** Interact takes the top solid item. Bring a plate or bowl and the pan's whole contents, liquids and solids, are tipped into it.
- The intended fun is juggling: the stove cooks on its own while you chop, plate and serve.

### Dishes so far
| Dish | Proper (★★★) | Shortcut |
|---|---|---|
| Garden Salad | Chop lettuce, slice tomato, put both on a plate | Whole lettuce and tomato on a plate |
| Tomato Soup | Fill the pot with rainwater at the water butt on deck, boil it on the hearth (4s) → boiling water. Add diced tomato and chopped onion (3 cuts), boil (8s). Ladle it into a bowl from the stack on the table. | Diced tomato and chopped onion into cold water, then heat (12s) |
| Spicy Tomato Soup (planned: the first quest) | As Tomato Soup, with a chilli chopped in alongside the tomato and onion | Everything into cold water, then heat |
| Grilled Cheese | Bread + cheese on a plate → sandwich. Melt butter in the hot frying pan (2s), add the sandwich, fry (6s). | Sandwich straight into the frying pan without butter (6s) |
| Pan-fried Herring | Catch a herring, fillet it on the board (3 cuts), fry the fillet in the pan on the hob (6s). | A whole herring straight into the pan (9s) |
| Pan-seared Crab | Hunt a crab ashore and pick up its meat; sear it in the pan on the hob (5s). The meat's quality is the crab's level. | None |
| Hot Chocolate (the storm night only, #834) | Milk and chocolate in the pot on Nell’s range, then pour. It is never judged. The last of it goes in a flask and fills every heart (#950). | None |
| Honeyed Milk (First Voyage, the inn's fire, #1239) | Milk from the big goat and meadow honey, warmed in the long pan. Off the fire at the golden moment for ★★★, and ★★ if you miss it. | None |
| Ember Eggs (First Voyage, the inn's fire, #1239) | An egg from Bea's basket, cracked into the long pan. Judged the same way. | None |

Garden Salad, Tomato Soup, Spicy Tomato Soup, Pan-fried Herring and Pan-seared Crab work today, and the **journal** (reopen with J or View/Back) opens to show how to make each, a page a dish (`data/recipes/`; see Books). The hearth has two hobs (the soup hob, empty until you set the captain's pot on it, and the frying pan's); bowls are stacked on the crew table. Grilled Cheese still needs butter and the sandwich step.

**Spicy Tomato Soup (#154), the first quest's remedy:** make a Tomato Soup and leave it on the hob, chop a **chilli** on the board (2 cuts) and stir it in, and boil it 4 seconds more (★★★). A whole chilli stirred in works too, slower and lumpier (6 s, the shortcut). It's two steps rather than one pot, so the soup you learn first is the one you build on. The pantry keeps chillies and onions alongside the lettuce, tomatoes and crab. (Herbs from a planter on deck went in with #186 and came out in #207: their model wasn't good enough. They can come back.) The recipe book's Tomato Soup page says only "Fill the pot with water": where the water comes from is the first quest's quiet puzzle (see Quests).

**Caught, not bought:** a **herring** (at night; at dawn, a **mackerel**, which fillets and fries the same way) from a rod at the rail. (The rod is off the deck for now, #207: it confused players, and with no heaving to it would rarely bite. The fishing itself is kept, and tested, for when it comes back.) Fillet it on the chopping board (3 cuts) for a **herring fillet**, fried in the pan on the galley **hob** (the hearth's hot iron top, which gives fire to whatever vessel sits on it; lift the pan off and cooking pauses). The fish keep in the fridge.

**Hunted, not bought (#109):** crab meat comes from crabs you hunt ashore (see Combat), seared in the frying pan on the hob for **Pan-seared Crab**. A level-1 crab's ★ meat, seared and caught at its golden moment, makes a ★★ dish. Until an island can be sailed to (#67), one ★ crab meat waits in the galley pantry, as if brought back from the shore.

## Storage

Meadow honey from the island hives keeps in the cupboard.
- The galley **pantry** (and later the hold) stores ingredients. Containers have a fixed number of slots, and each item uses one.
- Use on a container while holding food it accepts (and there's room) puts it away. Interact opens a small panel showing its contents, and picking an item puts it on your toolbar if there's a free slot. The pantry's panel is a wooden cupboard: a weathered wood back, each row a plank shelf, and its name on a paper label (#207).
- Browsing a container's panel pauses the game (the ship stops and cooking waits), like OoT's item screen. Esc or Close shuts it.
- The galley pantry holds 16 pieces and starts stocked with 3 lettuce, 3 tomatoes, a crab's meat, 2 onions and 2 chillies (#154) for now. Chillies and onions keep in the cupboard; chopped, in the fridge.
- Containers hold any **solid** food, raw or prepared, so you can prep ahead. Liquids can't be stored yet.
- Whether chilled and dry storage stay separate aboard a ship (an ice box?) is still open.

