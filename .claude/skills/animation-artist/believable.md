# Is it alive? The bar for every animation

Adam's bar (25 December 2026): characters that move like a Pixar film's. That means the **acting**, not the rubber: appealing, weighted, thinking bodies in this game's painted Ghibli look. A clip with clean numbers can still be rough. This page is for the part no number can see; whoever makes a clip and whoever reviews it use the same page.

## Before you pose anything
1. **Say what the character wants**, in one line: "She's cross, but she's checking he isn't hurt". A clip that only says what the hands do ("reaches for the mug") comes out as a robot reaching for a mug.
2. **Find out how a real person does it.** Do the move in your head in slow time and write the order down: what looks first, where the weight goes, what pushes off, what arrives last. For anything you can't describe (climbing, rowing, casting a net), look up real reference first and note what it shows.
3. **Say who.** A child bounces and overshoots; an old net-mender saves every movement. If another character could use the clip unchanged, it isn't acting yet.
4. **List the contacts:** which foot, hand or seat touches what, from which frame to which.

## Build it in this order
1. **Story poses** (3 to 5): each readable as a black shape, with a line of action through the whole body. Look at them as stills. If the poses don't tell it, no smoothing will.
2. **Weight:** the hips first. Before a foot lifts, the hips are over the other one. Sitting, standing and lifting start by leaning.
3. **Timing:** anticipation, action, settle. Quick through the middle, slow at the ends, and never all one speed.
4. **Overlap:** eyes, head, chest, arm, wrist, fingers, each 2 to 4 frames after the last. Hips lead a step. Left never matches right.
5. **Arcs:** hands, head and hips travel in curves.
6. **Hands and fingers:** see below.
7. **Feet:** see below.
8. **Life in the holds:** breath, a shift of weight, a look. Nothing ever stops dead.

## Hands, fingers and feet
Adam sees these first (25 December 2026), and they are where most of our clips are weakest. Judge them in close-up, every one, in every clip, even when the clip is "about" something else.

**A hand at rest** hangs with the thumb forward and the palm to the thigh. The fingers curl a little more each, index to little, and never match. The thumb lies near the index finger: out at a right angle, it's a claw.
**Look at the skin, not the joints.** Every joint of a hand can be within range while the hand is a stump: Adam sent back a drink whose thumb was torn off at the root and whose finger went through the palm, and the angles all passed. Before you say a hand is fine, photograph it square on: `motion_film.tscn -- PARTS OUT CLIP --hands=RightHand:1.4` draws its back, its palm and its thumb's side. Then ask: can I count four fingers and a thumb, and would I know it for a hand with the rest covered up?
**Colour the fingers.** `py tools/anim/hand_picture.py FOLDER CLIP RightHand:1.4 OUT.png` draws the hand from five sides with each finger its own colour, in a second. In a photograph a bad fist is a brown lump; in colour you see at once which finger is straight, buried or out of line. Do it first, whenever a hand looks wrong and you can't say why, and while you work a hand out. (Adam asked for this to be kept, 25 December 2026.)
**The same bends don't fit every finger or every hand.** The twins' knuckle joints don't sit in a row, so a fist with equal bends leaves one finger straight and pushes another through the palm. Work each finger out until the knuckles line up.
**Don't invent a hand shape** if a good one exists. Take it from a clip where it looks right on the same character, and ease into it. Judge a grip with the thing in it (`--thing=`).

**A hand on its way** is led by the wrist, and the fingers trail behind it. It opens before it arrives, a little wider than the thing, shaped to it.
**A hand taking hold:** the palm or the finger pads touch first, then the fingers close one after another, 1 to 2 frames apart, each as far as the thing lets it, and the thumb closes against them. Then the weight comes: the grip tightens and the arm gives.
**Letting go** is the same backwards: thumb first, fingers peel off, and they ease to rest over 4 to 8 frames. They never open in one.
**The wrist** bends about 70 degrees down and up, 20 to 30 side to side. The palm turns over from the forearm and elbow, not the wrist.
**What the other hand does:** something, and not the same thing.

**A foot that lands** comes down on the heel (a walk), the ball (a run, a creep, a step down) or flat (tired, old, careful), and rolls. It never lands level all at once.
**A foot that leaves** peels: heel, ball, toes, with the toes bent back 15 to 30 degrees until the last moment.
**A foot that is down** doesn't move: not a slide, not a turn on the spot unless the heel or ball is the pivot and the other is lifted.
**Feet at rest** are never parallel: one takes the weight, the other turns out. Sitting children tuck, cross or swing theirs.
**Knees go where the toes go.**

## Score it
Look at the film sheet (front, side, both hands, both feet), then score each line **0** wrong, **1** passable, **2** good, with the moment that shows it.

| | Ask | A 0 looks like |
|---|---|---|
| **Intent** | With no words and no prop, can you tell what they want and feel? | Limbs moving; nobody home |
| **Weight** | Could they stand in every pose? Do the hips carry the move? | Floating, leaning on nothing, arms moving on a statue |
| **Timing** | Is there a before and an after? Fast and slow? | One speed, starts and stops dead |
| **Overlap** | Do parts arrive at different times? | Everything sets off and lands together |
| **Pose** | Is each key moment clear in outline, and not symmetrical? | Straight back, matching arms, a shop dummy |
| **Hands** | Do wrists and fingers move as a person's do, and really take hold? | Paddles, claws, a thumb stuck out, fists for no reason, fingers through things or snapping open |
| **Feet** | Do they land, carry weight and peel off? Do they stay where they are put? | Skating, sinking, hovering, stiff boots, knees and toes pointing apart |
| **Character** | Would you know who it is from the movement? | Anybody |

- **12 or more, and no 0:** good enough to show Adam.
- **Any 0, or under 12:** redo it, starting from the highest line in the table that is wrong. Don't polish the fingers of a pose with no weight.
- Mark a line "can't tell" when the pictures don't show it, and get pictures that do. Don't guess it up to a 1.
- Compare it with the best clip we have for that sort of move, side by side. "Better than before" isn't the bar.

## What pictures can't show
Stills show poses, order and spacing. They don't show whether it *feels* smooth. Send Adam the film (`motion.py video`) and name the moments to watch. Only he can call it finished.
