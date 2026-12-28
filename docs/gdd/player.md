# Game Design Document: Player

Part of the GDD. Index: [README.md](README.md).

## Player
- A kid (planned, #233; the build still has them as a castaway, rescued at sea), about 11 or 12, in the look below. On a new voyage, after you press a button on the title (her nameboard), you're asked who you are, a boy or a girl, in the title's lettering under her name; the save remembers. **Your name (#867, built):** then you're asked what you're called, typed or picked from letters, up to 12 of them. Robin if you don't say. It shows over your replies. People use it sparingly, where it means something: Nell's "love" stays. (Planned: the new opening starts on home waters, so where this is asked changes; open, #232.)
- **The look (decided 2026-11-28, planned):** you are about 11 or 12. You choose a boy or a girl, and they are the same character: the same style, proportions and clothes, with blue eyes and freckles. The boy has messy, wind-tousled dark brown hair. The girl has dark brown hair in a short, practical braid, with loose strands. Both wear:
  - a loose cream linen shirt with rolled sleeves
  - a worn deep red wool scarf
  - patched dark brown trousers, rolled at the ankle
  - sturdy leather boots
  - a canvas satchel and a small coil of rope at the hip (separate props, not part of the body)

  The design sheet is kept outside the repo, in the coordinator's notes. The models are planned: Meshy, one rig each, with the existing Quaternius animations retargeted so both move identically.
- **Outfits, crafts and growing stronger (decided 2026-11-28, crafts added 2026-12-21):** there is no armour and no defence stat. Instead there are a handful of **functional outfits**, as in Ocarina of Time's tunics and boots. Each is gifted or earned on an island and tied to its people. Each changes how you look and unlocks somewhere new. Examples, not final: an oilskin coat to go out in gales, a wool jumper against frost, diving gear for exploring underwater. They are mostly looks and partly ability. **Cooked meals are your buffs before a fight**: a hearty stew, say, for extra hearts. That puts cooking at the heart of combat. **Hearts are the main growth.** Each garment is made once and fits both kids, since they share body proportions. This builds on the outfit-layer system started in #173. **Crafts grow what you can do, never a stat** (see Crafts and XP below): hearts and outfits stay the only stat growth.
- **Their body** is a Quaternius character (CC0): the Peasant outfit with a base character's head, made younger (a bigger head on a shorter body). It animates from Quaternius's Universal Animation Libraries 1 and 2: a relaxed idle, a walk that becomes a jog from 3 m/s, sword cuts for the knife's combo (each a stretch of a sword animation, sped up to fit the cut, then its recovery if nothing follows), a spinning slash for the fillet, a sword-ready stance while charging, a shield stance for the pan (they hold the knife and pan in their hands), and a hop, a jump and a roll for the dodges, with the body turned head over heels in code for the backflip. The walk and jog play as fast as the feet must go, so they never slide. You move at a gentle jog, about Breath of the Wild's pace: 3.5 m/s everywhere, aboard and ashore, so landing doesn't change how you move (it was 2 m/s aboard and 5 m/s ashore). The camera sits close, 2.2 m behind your shoulder.
- Movement follows the camera. The character accelerates into a jog and brakes over a short distance. Turning the body takes a fraction of a second while interactions follow the new direction immediately. The feet follow actual travel speed. Both twins dip into a start, plant a boot through a sudden reversal, favouring the outside foot when it’s down, brace at a stop and tuck their knees near the top of a jump. They take shorter, quicker strides uphill and reach farther downhill at the same travel speed. These poses leave the controls responsive throughout.
- On foot, the twins lean into climbs and brace on descents. Each boot follows the solid ground under it, including uneven steps. The grass springs back behind them. In the shallows each stride leaves a ripple, with a little spray on faster steps and landings. The waves change where the boots get wet without changing where it is safe to walk.
- Tap Space or A for a short hop. The longer you hold during the rise, the higher you go, up to about 0.8 m (#506, #520). You can steer a little in the air. A press just after leaving a ledge or just before landing counts. Hold to jump once, then release and press again for another jump.
- The coast on the home island checks for ground or a solid landing such as the jetty while moving and steering in the air. Movement eases near deep water. Shallows up to 0.5 m deep are passable. If the player still gets through, the shore guard puts them back on the last safe foothold.
- On the home island, keep pressing into a low ledge for a tenth of a second to scramble up automatically. Only outdoors: nobody climbs on Nell's furniture. The top must be within 1.12 m, with room for the player above and beyond the lip. Turning past the wall, focusing an interaction or locking on prevents an accidental climb.
- The shared player times footsteps to the walk and run clips. Underfoot, meadow rustles, earth scuffs, shingle crunches, timber knocks and the shallows splash. Faster movement, hard stops, pivots and landings throw up a little of what the boots touch. Riding the ship or standing in dialogue stays quiet.
- For a new area, give the supporting collision body or a parent String metadata named `step_surface`. Use `grass`, `earth`, `stone`, `shingle`, `wood`, `sand`, `water` or `wet_rock`. A nearer tag wins. Terrain3D reads the dominant painted texture at each plant. The home palette uses its existing slot order. For other palettes, name textures after the surface (e.g. Meadow, Flagstones, Wet rock). Unknown ground defaults to earth.
- Falls measure the drop from the last foothold, excluding the extra height of a jump. A 3 m drop gives a heavy landing with bent knees, dust, a heavier footstep and a small camera jolt. From 5 m you lose half a heart, from 8 m one heart, and from 12 m two hearts. Beyond 18 m or when a fall takes your last half-heart, the lantern intervenes. At home you go back to the takeoff spot with full hearts and keep everything you carry. Elsewhere the usual defeat rules apply.
- Acts on the thing in front of them: counters, the pantry, the stove, pans, the bell, the gangplank, plants, people.
- **Toolbar (like Stardew Valley):** 12 slots that hold hand tools and items together: ingredients, prepared food and utensils (chopping board, frying pan, saucepan, plate, bowl). A plate or bowl carries whatever is on it. One slot is selected at a time, and **the selected slot is what you hold**: an item there sits in your left hand (until #206 it floated over your head, a leftover from the restaurant game; with no hand to hold it, on the greybox body, it isn't shown), and Interact uses it. Each slot shows a picture of the thing's real model, taken once in an off-screen studio (`ItemIcons`, #206); a dish shows what's in it. The toolbar steps aside for any conversation or cutscene, and for an open book. Things that are the same **stack** on one slot, with the count in its corner (#1061): picking one up adds to the stack, and using, throwing, selling or giving takes one off it. Only things nothing could tell apart share a slot, so a dish and a fillet of another quality keep their own, and vessels, food eaten by the helping and the lit heather never stack. Otherwise picking anything up puts it in the first free slot; either way it becomes the selected one. The knife starts in slot 1. (Before this, the 2D prototype had a stack of 3 with a rotate button, then the 3D prototype briefly had one item in hand; both were confusing in playtests, #76.)
- **Sound (#816).** A visible slot change brushes leather. Rapid scrolling lets the first brush finish. Opening Things rustles the satchel, including when turning to it from another page. A refill while alive rekindles the ember. Resetting from zero is silent. Craft levels ring a short brass note. A treasure held up plays its own longer sound (`treasure`), with the brass note standing in where the private recordings are missing.
- **Living Embers HUD (#793).** Recess each item in dark leather. Keep empty slots quiet. Lift the selected one and light the point below it, even when empty. Use the same amber cue for what is equipped in the inventory, with a separate ivory outline for navigation. The caption names the tool or describes the held item and follows changes to a vessel. Align device-specific keycaps beside wrapping action text. Preserve the action order and leave the centre free for the board and its timing marks.
- **Only what you hold is used (#207).** Use works the selected slot and nothing else on the toolbar: the knife chops or swings only when it's the selected slot; holding a tomato, Use puts it down; holding nothing, Use does nothing.
- **A scene can put something in your hand (#918).** Nell's candle at night takes the knife's slot for as long as you hold it. You can still select ingredients, but no other tool, and the pan can't be raised. The knife comes back when the candle is put down, and a save never holds the candle.
- **In your hands (#207):** what you hold is shown in them and turns with you. Food sits in your left palm; a pot or pan is carried by its handle, the bowl out in front; the knife, when it's the selected slot, is in your right hand; the recipe book in your left. A scripted action that takes both hands, like pouring from the pot, puts it away until they're free.
- **The pan on your back (#561):** the frying pan has a home of its own, outside the twelve slots, holding one **empty** pan. It hangs across the kid's back with its handle over the right shoulder, held by a leather strap. A pan you're given or pick up empty goes there by itself; a pan with food in it is supper, carried in the hands and a slot like anything else, and it slips back to your back when it's emptied, if the back is free. A second pan is an ordinary item. It comes down only at a counter or hob: with nothing at all in hand (an empty slot selected; a knife is something held), Interact offers **Put down your Frying Pan**, and it goes straight down. A slung pan is never what you hold, so nothing else uses it.

### Crafts and XP (#743)
Cleaning, Combat and Cooking each earn XP and level up on their own. **A level brings a new ability, never a stronger stat.** Until each craft's first ability is chosen (each in its own change, with its line in the journal spread for that moment), a level-up names only the craft and its level.

- **XP pays for quality, not repetition.** Each piece of work has its own source. It pays in full the first time and half as much each time it's repeated, so grinding soon pays nothing. Better work pays more: Cooking by the dish's stars, Combat by clean play (in the Stumpback duel, every blow you take costs part of it). A lost attempt at a fight pays nothing.
- **The home island takes you to level 2 in all three, even done poorly:** the kitchen window and the boards by the door for Cleaning, if you take up Nell's cleaning (a favour since #862), with emptying the bucket paying towards level 3; felling the Stumpback for Combat; the fillet and Gran's stew at the family table for Cooking. A test holds this.
- **On the HUD:** XP rises from where the work was done, in the painted floating words of the chopping board, with the craft's small glyph ("+12 Cleaning"). A small brass ring in the bottom-right corner shows for a few seconds how far the craft is from its next level, then fades.
- **A level reached** gets a slate ribbon across the top, the craft's icon in its brass medallion, its name and the level, with a chime and the lantern brightening. Ribbons come one at a time and wait until you're free: not in a conversation or cutscene, over a book or the pause screen, nor while the HUD is away (a close-up of the work, the family at supper). Loading a voyage replays none.
- XP itself gets no journal spread: the Crafts page is the record.
- The crafts and their numbers (thresholds, what each source pays, how much less a repeat pays and how little the poorest work earns) are data in `data/crafts/`, a draft to tune. Saved in the voyage; a save from before crafts starts at level 1, and a new voyage resets them. The console's `crafts` lists them and `crafts give <craft> <source>` pays one, for testing.

### Ways round a problem (#873, #897)
*Built and tried on the test beach (`scenes/prototype/islands/test_beach.tscn`, F6). The launchers are on the home island (#904), with rings and slides placed for them. **The rest isn't in the real game yet:** the fish and the crab each arrive in a change of their own, and crouching stays off until then.*

- **Sneaking and noise.** C crouches, or ease the stick gently. Everything you do carries so many metres, shown on a small brass meter, and anything with ears within that hears it (`scripts/senses/`).
- **Smell and throwing.** Hold Use with food in hand to throw it, further the longer you hold. Food smells, stronger once cooked, and each kind of creature has a list of what tempts it (`data/appetites/`). A creature that is after you is not distracted.
- **Rockclaw** patrols the crate on the test beach. He follows noises and food, but needs to see you to start a slam. Break sight and slip away quietly and he returns to his post. Once he circles and snaps twice, dodge across his swing or parry. The first slam of each encounter gives you extra time to step aside. His claw sticks in the sand and he heaves his belly up in a panic. Ordinary cuts can finish the fight and won�t knock him away while the claw is stuck. A perfect parry tips him onto his back for critical hits.
- **The chain launchers.** Hold Interact to aim and Use to fire: the hook bites wood, rope or iron within 15 m and hauls you to it. The chain takes the strain for a beat, pulls hardest at the start and turns you down onto the landing. Hold a direction to run straight on. From there climb, drop, or fire the other hand. Only a body tagged with a `step_surface` of `wood`, `rope` or `iron` can be gripped, so the island decides where they work. Hook lines are ridden down (`scripts/grapple/`).
- **Fishing.** The net is quiet and gets up to three herring. The launcher hooks one big mackerel: lean against its run to tire it, yank when it splashes, three times. Losing it costs nothing (`scripts/fishing/`). On the home island the net is lent for the free hour ([the-free-hour.md](the-free-hour.md)).

### The pause screen (#582)
`Esc` or Start pauses into one screen with four pages; the same buttons close it. Page one is **Inventory** (below), page two **Crafts**, page three **Settings** and page four **Voyage**. Q and E, the bumpers, or a click on a tab turn the page one at a time. `I` goes straight to the inventory.

- **Crafts** (#743) is the board with one pinned parchment card for each craft: its hand-drawn icon, its level in pencil, a brass bar for how far it is to the next, and its abilities, the learned ones ticked and the next one faint ("next: ?" for now). It only shows, so like Settings it opens anywhere.

- **Settings** is the same painted board with a slate pinned to it: sound, how loud people's talking beeps are (#864), fullscreen, the graphics preset, Quit to title and Quit to desktop. The settings are kept between runs.
- **Graphics presets (#928).** **Graphics** steps through Low, Medium, High and Ultra (the game as it was made to look). **Advanced graphics** turns the slate over to every picture setting on its own: resolution (#1010: in fullscreen how finely the 3D world is drawn, with menus still sharp; in a window, the window's size), render scale (a share of that resolution), frame rate cap, shadows, lamp shadows, pebble shadows, draw distance, grass and effects. Changing one by hand makes the preset read Custom; Back, Esc or B turns the slate back. The title's Settings has the same rows. In a build with DLSS on a GeForce RTX card there is also NVIDIA DLSS (#962), off until chosen, which takes over the resolution in fullscreen and the render scale while it is on. A preset never touches sound, the HUD, fullscreen, the resolution, DLSS or the frame rate cap. A new player starts on High, or Low on built-in graphics; settings already saved are kept. What each preset sets is in `scripts/app/graphics_preset.gd`.
- **Comfort (#796).** In pause settings, Steady HUD & camera removes shake, moving heart effects, slot animation and the pulsing dialogue cursor. The last heart stays lit, and the fog at the edges holds still. Gameplay movement and the chopping needle keep their timing. High contrast HUD adds dark backing to hearts, contextual actions and held-item names and makes empty slots more visible. Both options start off, save independently of the voyage and can be changed while playing.
- **Leaving is honest.** Both ways out ask first, and say how long ago your last save was ("Your last save was 3 minutes ago.").
- **Voyage** (#878) saves where you are now, in one of ten places of your own or the quick save, or goes back to any save, newest first, with what you were doing and when. It asks before writing over a save, and before loading if anything would be lost. Where you can't save it says so, and you can still load.
- **Nobody is trapped.** Settings and Crafts open anywhere, conversations and cutscenes included, and the scene stands still behind them, its music included. The inventory stays locked there, its tab greyed, and the page turns past it. In a cutscene Start opens it when you let go; holding Start still skips.
- It won't open over another panel, or while the title is asking you something (it has its own settings and Quit). The Esc that stops chopping or closes a panel does only that.

### The HUD fades away
While you explore, the HUD shows only what matters now (Adam, 23 December 2026). **Hearts** show while you're hurt or in a fight, **coins** when they change and at a shop's counter, and **the toolbar** when what you hold changes, when Use would do something to what's in front of you, and while your hands are busy. Each stays about three seconds more, then fades. **What to do next** fades once read, and comes back when it changes or after you have stood still for eight seconds. The action prompt and the unread book and pot come and go as they always have.

- **One button shows it all** for about four seconds: H, or up on the D-pad. The first time the toolbar fades, the button is named in its place, until you've used it once.
- **It all stays up on the walk to Nell's**, while a new player learns what's there.
- **HUD: Always on** in Settings keeps it all in sight, and so does the high contrast HUD.
- The rules are in `ui/hud_presence.gd` and `ui/hud_3d.gd`.

### Inventory screen (#546)
Page one of the pause screen. `I` jumps straight to it, as `Esc` and Start do when you're free to act; the world pauses behind it and the cursor is freed. It can't be opened in a conversation or cutscene, over a book or while chopping.

- **You, in the middle:** the kid as they're dressed now, lit, turned with a mouse drag or a stick.
- **What you wear, in frames:** outfit, boots, keepsake and off hand, each a picture of the real thing. The off hand shows the pan on your back, and the figure wears it; a pan you're carrying instead is named on its card. Nothing is put on or taken off here.
- **The toolbar** is the first of three rows of boxes. The other two are locked: there's no bag yet.
- **Pick anything** (click it, or move to it with the D-pad) for a card with its name, the numbers the game really uses, and a line of lore. The lore lives with each thing's definition under `data/`.
- Coins sit under the figure.

### Camera
- The free camera looks slightly ahead, softens changes in height and widens during a sprint. A sustained forward run gently steers the view. Moving the mouse or right stick suspends this assistance.
- **Free third-person camera** everywhere you walk: on deck, below deck in the galley, and on islands, orbited with the right stick or mouse. A spring arm pulls it in when a wall or the mast is in the way. The look-ahead stops short of walls, so running along one never flips the view out through it, and the lantern spirit fades before he can cross the lens. Where that would bring it close (a bank or a wall behind you), it first rises and looks down over the obstacle (out in the open only, never under a ceiling), and if it still ends up right on top of you your character fades out, so it never looks into the back of your head (#467). People don't stop the camera: one standing between it and you steps out of the picture until they are clear, because a half-faded face looks horrible. Cutscene shots, zone shots and lock-on are neither raised nor faded. It keeps its direction in the world when the ship turns, rather than turning with the deck. With a mouse, the cursor is captured while playing: the pause screen (Esc) and every panel free it, and a click captures it again.
- **The galley is roomy enough for the free camera** (a plank ceiling 2.65 m up and the full width of the hull), so cooking uses the same camera and controls as everywhere else. Below deck, the ceilings and their beams stop the camera's spring arm, so it's pulled in under them rather than rising into the space below the deck. We tried a fixed shot there first (#63), but it looked at the player's back while they cooked at the counters.
- **Fixed, framed shots** are kept for spaces too tight for the free camera, like your bunk or an island shop, as in OoT's houses. A *camera zone* blends to its shot as you walk in, and back to the free camera's angle from before as you leave. The camera can't be turned in a fixed shot. Movement always follows the active camera, except that if the camera switches while you hold a direction, you keep walking the same way until you let go or swing the stick, so a switch never turns you round.
- **Lock-on** frames the player and the target together: the free camera swings round behind the player and a little to one side (see Combat). A fixed shot wins over it.

### Controls
Two buttons work the thing in front of you, as in Stardew Valley (#207):

- **Use** (left click) uses what you hold on it: put the tomato down, put food on the board, chop with the knife, fill the pot, set the soup on the table.
- **Interact** (right click) works the thing itself: pick it up, take food off it, open it, ring it, talk to it.

Every object follows these, so new ones need no new buttons.

**The controller is laid out as one thing (#1061):** the right trigger does, the left trigger targets or aims. So the right trigger uses whatever is in hand: the knife, the net (hold, let go to scoop), a throw (hold for further), toys, food, putting things down, chopping and firing the launchers. In a duel: left trigger locks on, right trigger cuts, Y raises the pan, X dodges. A pull of a trigger counts as one press (`scripts/input/pad_press.gd`); new code reading one of these actions from an event uses `PadPress.pressed`.

**Teaching the controls (#997):** walking and looking are named when you first get your feet. Nell's map, changing what you hold and running are each named above the toolbar the first time they would help, one at a time, never during talk, and never again once you have used them; one you ignore rests while the others have their turn, and stops after three showings until you next come in by the title screen (loading from inside the game, as after a lost fight, doesn't bring it back). Running isn't mentioned while the noise meter has something to creep up on (`ui/control_lessons.gd`; what you have learnt is remembered in the save). The map lesson says to hold the button on a pad. Once you have learnt a recipe, the journal's button shows under the pot icon, and the open journal points at its Recipes button, until you have been to your recipes (#1100); it keeps quiet in talk, in a fight and while another lesson is up.

**The action prompt:** the top-right corner of the HUD always says what Interact and Use tool would do right now, like OoT's A-button text: `[RMB] Take Lettuce` above `[LMB] Chop`. A line hides when its button would do nothing. On keyboard and mouse it names the mouse buttons, as in Stardew (E and F still work); after a controller press it names that controller's buttons until the keyboard or mouse is used again. Releases, keyboard repeats and idle mouse events keep the current prompts. Along the bottom of the HUD are the toolbar and the name and quality of the selected item.

**Which buttons are named (#1050):** every prompt, menu and line of dialogue names the buttons of what was last used. A controller is Xbox, PlayStation or Nintendo, told by its maker and name (one it can't tell is shown as Xbox); **Button icons** in Settings overrides it, for a pad that Steam or an adapter disguises. Unplugging the pad in use goes back to the keyboard. Buttons are matched by where they are:

| Position | Xbox | PlayStation | Nintendo |
|---|---|---|---|
| Bottom | A | Cross | B |
| Right | B | Circle | A |
| Left | X | Square | Y |
| Top | Y | Triangle | X |
| Shoulders | LB / RB | L1 / R1 | L / R |
| Triggers | LT / RT | L2 / R2 | ZL / ZR |
| Menu buttons | View / Menu | Create / Options | - / + |

Every button, stick, D-pad direction, key and mouse button is shown as a picture of our own, a brass and dark enamel cap, never a console maker's art. They are drawn by `tools/glyphs/draw_glyphs.py` (change it and run `py tools/glyphs/draw_glyphs.py`, don't edit the SVGs), and `scripts/input/glyph_art.gd` is the one table that says which picture is which. The table below uses the Xbox names.

| Action | Keyboard / mouse | Controller (Xbox naming) | Does |
|---|---|---|---|
| Move | WASD / arrows | Left stick | Walk, relative to the camera |
| Jump | Space | A | Tap to hop or hold for a full jump. In a conversation these buttons still advance the line or choose a reply. |
| Camera | Mouse | Right stick | Orbit the free camera |
| Zoom the camera | Mouse wheel | Click the right stick | Each click steps through near, middle and far |
| Interact | E / right click | X | Pick up, take, open, ring, talk, gather. In a conversation: next line, or pick the reply. Chopping: stop |
| Move (in a conversation) | W and S / arrows | Left stick or D-pad | Move between replies |
| Skip a cutscene | Hold Tab | Hold Start | Held for a second, runs the cutscene to its end |
| Use | F / left click | Right trigger | Use what you hold on what you face: put it down or in, fill, set out; the knife starts chopping, and each press is a cut. Esc also stops chopping |
| Select toolbar slot | 1–9, 0, -, = / scroll | Bumpers (cycle) | Choose what you hold |
| Use (knife in hand, nothing in front) | F / left click | Right trigger | Cut with the knife: taps chain chop, slice, cleave; hold to charge and let go to fillet |
| Interact (nothing to use) | E / right click | X | Dodge. Locked on: sidehop (left/right), backflip (back or no direction), roll (forward). Not locked on: roll the way you walk |
| Lock-on (press) | Q / middle click | Left trigger | Face and circle the nearest creature; with none near, look the way you face. With the chain launchers in hand it takes aim instead |
| Sprint (hold) | Shift | Hold B | Run: 1.6 times as fast as the jog, about 5.6 m/s |
| Sneak | C | Click the left stick (or ease it gently) | Crouch and creep; click again to stand |
| Parry | R | Y | Raise the frying pan for a moment, if you carry one |
| Local map at home | M | Hold Select / View | Open or close the map while exploring; holding View from inside the journal goes to the map, and tapping it shuts the map. Pan with movement or drag, zoom with the wheel or bumpers, centre with Space or A and close with Esc or B. |
| Show the HUD | H | D-pad up | Bring back the hearts, coins, toolbar and what to do next for a moment. |
| Journal | J | Tap Select / View, or Y on the map | Read the twins' journal, or shut it (or the map). With the map but no journal yet, a tap shows the map. Aboard ship there is no map, so holding does nothing (#1100). |
| Lean in to read (journal held up) | Space / scroll | A | Bring the handwritten journal close and hold it back again (#720). Close up, movement looks over the spread: left and right go to the other page first, then turn it; up and down go to the top or the foot of the page. |
| Pocket flute | P | D-pad down | Play on foot after borrowing the flute. |
| Fullscreen | F11 / Alt+Enter | Settings, then Fullscreen | Switch between fullscreen and a window |
| Pause | Esc | Start | Open or close the pause screen |
| Quick save | F5 | Voyage, then Quick save | Save where you stand, over the last quick save |
| Quick load | F9 | Voyage, then Quick load | Go back to the quick save; it asks first |
| Inventory | I | Start | Open the pause screen on the inventory |
| Choose (menus) | Enter / Space / click | A | Press the lit button |
| Back (menus) | Esc | B | Close the pause screen, map, journal, a box or a question; step away from the telescope or a window you are washing |
| Turn the page (paused) | Q and E | Bumpers | Between Inventory and Settings |

Each action is a named action in Godot's Input Map with keyboard and controller bound, so gameplay code never checks a specific key. Panels must be usable with the D-pad. While a panel is open the mouse cursor is freed so it can be clicked, and it's captured again when the panel closes.
