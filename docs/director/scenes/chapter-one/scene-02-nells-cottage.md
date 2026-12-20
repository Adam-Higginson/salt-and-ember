# Chapter One, Scene 2

`chapter-one` · scene 2 · Nell's cottage: the kitchen, and the rooms upstairs

Read the scene with `py tools/director/director.py scene 2 --work chapter-one`. It is not
quoted here: the screenplay is Adam's unpublished writing.

**Status:** set built and approved (19 December 2026), and wired into the island (20 December
2026): you can walk in through Nell's door and out again. Not yet staged: no shot, blocking
or line has been directed.

## In the island

The cottage stands in `home_waters.tscn` as `NellsCottage`, 300 m above the island at
(40, 300, 0), where the approved set was lit; its windows are portals onto the real island
from the matching windows of `Cottage3` (the markers under `NellsCottageViews`).

- **In:** once your twin has gone in (`home_at_nells`), walking into Nell's door
  (`NellsDoorway`) plays `into_nells.dlg`: a fade, and you stand inside the door
  (`kitchen_player`). Until your twin has asked you about supper (`home_asked`), your twin
  is at `kitchen_twin` and Nell at `kitchen_nell`; nobody speaks.
- **Out:** walking to the inside of the door (`NellsCottage/KitchenDoorway`) plays
  `out_of_nells.dlg`: a fade, and you stand on her step facing out (`nells_step_out`).
- Both doors work every time. The cottage's floors are in the `walkable` group, so the
  island's walkers stand on them rather than on the terrain below.
- The cottage is hidden while you're outside: the doors show and hide it. A wall behind the
  inside of the door (`DoorBackstop`) keeps you in if the door can't take you out.
- Tested by `tests/scripts/intro/nells_cottage_test.gd`, with the art and without it.

## How the set loads its art

Like every scene in the game, the set never names a third-party file directly (CI and a fresh
clone have no art, and the island would fail to load). Each model is a `Model` node
(`ThirdPartyModel`, with `keep_placement` on) with a greybox `StandIn` box shown only when the
model is missing; each picture is put back by a node under `ArtTextures` (`ThirdPartyTexture`).
The plaster and floor materials live in `assets/placeholder/materials/` without their pictures.
The builders write it this way through `soft_art.py`, beside them in the private notes; the
conversion was checked by dumping every drawn piece of the set before and after (identical but
for the flames and lamps, which flicker).

In the editor the set's floors, walls and decals show untextured when you open the cottage on
its own: the pictures go on as the game runs, so that saving the scene never writes them back
in. The models do show.

## What is built

- `scenes/prototype/intro/nells_kitchen.tscn` and `nells_kitchen_dressing.tscn`: the kitchen,
  closed at Astra's round eight-d.
- `scenes/prototype/intro/nells_upstairs.tscn`: the landing and gallery, the twins' room and
  Nell's room, joined to the kitchen by the stair.
- The dressing pieces under `scenes/prototype/dressing/`. The models and paintings they wrap
  live in `assets/third_party/` (Tripo models under `tripo/`, Astra's paintings under
  `textures/nells_kitchen/paintings/`), so they are in the private art repo, not here.
- Three small materials and two prop scripts the set needs: `limewash_bulge`,
  `portal_pane` and `tint_overlay` shaders; `portal_window.gd` and `prop_tint.gd`.

Astra designed the whole set as a builder script, and Claude ran it unchanged. The builders,
the catalogue of measured props and the mounting scripts are kept in the private notes
(`salt-and-ember-notes/director/builders/chapter-one/scene-02/`). Change the set by changing
a builder and running it again, not by hand-editing the generated scenes.

## Parked, for when the scene is staged

- Kitchen: the towel is stiff; pale stubs from the stair treads show through the stringer;
  Nell's face reads subdued; the bottom treads are dark.
- Upstairs: the overhead plan camera does not yet give a usable plan.
- Two pictures touch open threads: the landing linocut of two children waiting for a boat
  (home), and a twin's lighthouse drawing (the beacon). Neither explains anything. Adam keeps
  or cuts them.
