# Game Design Document: Player

Part of the GDD. Index: [README.md](README.md).

## Player
- A young chain-tender (planned, #233; the build still has them as a castaway, rescued at sea), about 11 or 12, in the look below. On a new voyage, after you press a button on the title (her nameboard), you're asked who you are, a boy or a girl, in the title's lettering under her name; the save remembers. Their name is to be decided. (Planned: the new opening starts on home waters, so where this is asked changes; open, #232.)
- **The look (decided 2026-11-28, planned):** the chain-tender is about 11 or 12. You choose a boy or a girl, and they are the same character: the same style, proportions and clothes, with blue eyes and freckles. The boy has messy, wind-tousled dark brown hair. The girl has dark brown hair in a short, practical braid, with loose strands. Both wear:
  - a loose cream linen shirt with rolled sleeves
  - a worn deep red wool scarf
  - patched dark brown trousers, rolled at the ankle
  - sturdy leather boots
  - a canvas satchel and a small coil of rope at the hip (separate props, not part of the body)

  The design sheet is kept outside the repo, in the coordinator's notes. The models are planned: Meshy, one rig each, with the existing Quaternius animations retargeted so both move identically.
- **Outfits and growing stronger (decided 2026-11-28, planned):** there is no armour and no defence stat. Instead there are a handful of **functional outfits**, as in Ocarina of Time's tunics and boots. Each is gifted or earned on an island and tied to its people. Each changes how you look and unlocks somewhere new. Examples, not final: an oilskin coat to go out in gales, a wool jumper against frost, diving gear for exploring underwater. They are mostly looks and partly ability. **Cooked meals are your buffs before a fight**: a hearty stew, say, for extra hearts. That puts cooking at the heart of combat. **Hearts are the main growth.** Each garment is made once and fits both kids, since they share body proportions. This builds on the outfit-layer system started in #173.
- **Their body** is a Quaternius character (CC0): the Peasant outfit with a base character's head, made younger (a bigger head on a shorter body). It animates from Quaternius's Universal Animation Libraries 1 and 2: a relaxed idle, a walk that becomes a jog from 3 m/s, sword cuts for the knife's combo (each a stretch of a sword animation, sped up to fit the cut, then its recovery if nothing follows), a spinning slash for the fillet, a sword-ready stance while charging, a shield stance for the pan (they hold the knife and pan in their hands), and a hop, a jump and a roll for the dodges, with the body turned head over heels in code for the backflip. The walk and jog play as fast as the feet must go, so they never slide. You move at a gentle jog, about Breath of the Wild's pace: 3.5 m/s everywhere, aboard and ashore, so landing doesn't change how you move (it was 2 m/s aboard and 5 m/s ashore). The camera sits close, 2.2 m behind your shoulder.
- 3D movement relative to the camera, turning to face the way they walk.
- Acts on the thing in front of them: counters, the pantry, the stove, pans, the bell, the gangplank, plants, people.
- **Toolbar (like Stardew Valley):** 12 slots that hold hand tools and items together: ingredients, prepared food and utensils (chopping board, frying pan, saucepan, plate, bowl). A plate or bowl carries whatever is on it. One slot is selected at a time, and **the selected slot is what you hold**: an item there sits in your left hand (until #206 it floated over your head, a leftover from the restaurant game; with no hand to hold it, on the greybox body, it isn't shown), and Interact uses it. Each slot shows a picture of the thing's real model, taken once in an off-screen studio (`ItemIcons`, #206); a dish shows what's in it. The toolbar steps aside for any conversation or cutscene, and for an open book. Picking anything up puts it in the first free slot and selects it. The knife starts in slot 1. (Before this, the 2D prototype had a stack of 3 with a rotate button, then the 3D prototype briefly had one item in hand; both were confusing in playtests, #76.)
- **Only what you hold is used (#207).** Use works the selected slot and nothing else on the toolbar: the knife chops or swings only when it's the selected slot; holding a tomato, Use puts it down; holding nothing, Use does nothing.
- **In your hands (#207):** what you hold is shown in them and turns with you. Food sits in your left palm; a pot or pan is carried by its handle, the bowl out in front; the knife, when it's the selected slot, is in your right hand; the recipe book in your left.

### Camera
- **Free third-person camera** everywhere you walk: on deck, below deck in the galley, and on islands, orbited with the right stick or mouse. A spring arm pulls it in when a wall or the mast is in the way. Where that would bring it close (a bank or a wall behind you), it first rises and looks down over the obstacle (out in the open only, never under a ceiling), and if it still ends up right on top of you your character fades out, so it never looks into the back of your head (#467). People don't stop the camera: one standing between it and you goes see-through. Cutscene shots, zone shots and lock-on are neither raised nor faded. It keeps its direction in the world when the ship turns, rather than turning with the deck. With a mouse, the cursor is captured while playing: Esc frees it and a click captures it again.
- **The galley is roomy enough for the free camera** (a plank ceiling 2.65 m up and the full width of the hull), so cooking uses the same camera and controls as everywhere else. Below deck, the ceilings and their beams stop the camera's spring arm, so it's pulled in under them rather than rising into the space below the deck. We tried a fixed shot there first (#63), but it looked at the player's back while they cooked at the counters.
- **Fixed, framed shots** are kept for spaces too tight for the free camera, like your bunk or an island shop, as in OoT's houses. A *camera zone* blends to its shot as you walk in, and back to the free camera's angle from before as you leave. The camera can't be turned in a fixed shot. Movement always follows the active camera, except that if the camera switches while you hold a direction, you keep walking the same way until you let go or swing the stick, so a switch never turns you round.
- **Lock-on** frames the player and the target together: the free camera swings round behind the player and a little to one side (see Combat). A fixed shot wins over it.

### Controls
Two buttons work the thing in front of you, as in Stardew Valley (#207):

- **Use** (left click) uses what you hold on it: put the tomato down, put food on the board, chop with the knife, fill the pot, set the soup on the table.
- **Interact** (right click) works the thing itself: pick it up, take food off it, open it, ring it, talk to it.

Every object follows these, so new ones need no new buttons.

**The action prompt:** the top-right corner of the HUD always says what Interact and Use tool would do right now, like OoT's A-button text: `[RMB] Take Lettuce` above `[LMB] Chop`. A line hides when its button would do nothing. On keyboard and mouse it names the mouse buttons, as in Stardew (E and F still work); after a controller press it names Xbox buttons (`[X]`, `[B]`) until the keyboard or mouse is used again. Along the bottom of the HUD are the toolbar and the name and quality of the selected item.

| Action | Keyboard / mouse | Controller (Xbox naming) | Does |
|---|---|---|---|
| Move | WASD / arrows | Left stick | Walk, relative to the camera |
| Camera | Mouse (Esc frees the cursor) | Right stick | Orbit the free camera |
| Interact | E or Space / right click | X or A | Pick up, take, open, ring, talk, gather. In a conversation: next line, or pick the reply. Chopping: stop |
| Move (in a conversation) | W and S / arrows | Left stick or D-pad | Move between replies |
| Skip a cutscene | Hold Tab | Hold Start | Held for a second, runs the cutscene to its end |
| Use | F / left click | B | Use what you hold on what you face: put it down or in, fill, set out; the knife starts chopping, and each press is a cut. Esc also stops chopping |
| Select toolbar slot | 1–9, 0, -, = / scroll | Bumpers (cycle) | Choose what you hold |
| Use (knife in hand, nothing in front) | F / left click | B | Cut with the knife: taps chain chop, slice, cleave; hold to charge and let go to fillet |
| Interact (nothing to use) | E or Space / right click | X or A | Dodge. Locked on: sidehop (left/right), backflip (back or no direction), roll (forward). Not locked on: roll the way you walk |
| Lock-on (hold) | Q / middle click | Left trigger | Face and circle the nearest creature; with none near, look the way you face |
| Sprint (hold) | Shift | Click the left stick | Run: 1.6 times as fast as the jog, about 5.6 m/s |
| Parry | R | Right trigger | Raise the frying pan for a moment, if you carry one |

Each action is a named action in Godot's Input Map with keyboard and controller bound, so gameplay code never checks a specific key. Panels must be usable with the D-pad. While a panel is open the mouse cursor is freed so it can be clicked, and it's captured again when the panel closes.

