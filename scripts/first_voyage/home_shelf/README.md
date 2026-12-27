# The Shelf: what other work needs to know

Finds change the twins' hut. This folder owns the finds, what they do, Clem at the hut, and Jo's counter in First Voyage.
Branch `1154-the-shelf`, from `12ea3a5c`.

## For the hut, the private beach and the jetty (`1154-woodland-bay`)

Nothing here knows where the hut is. It looks for one node with `hut_points.gd` (class `HutPoints`), and works from the `Marker3D` children by name. To move everything into the new hut:

1. Add a `HutPoints` node to the hut, turned so its +Z points out of the front.
2. Set `floor_area` to the hut's floor in that node's own space. Window light is kept inside it.
3. Add a marker for each name below. Any you leave out falls back to where today's hideout has it.

| Marker | What goes there | How to place it |
|---|---|---|
| `Window` | The amber | In the pane, on a side the low evening sun reaches, with clear floor behind it |
| `Beam` | The glass float | On a beam, about 2 m up, near the middle |
| `Shelf` | The clockwork crab | Middle of a level shelf 1.5 m long, along its X |
| `Tin` | The paired button | At the keepsake tin |
| `Drawings` | Clem's drawings | Top of a bare strip of wall 0.5 m wide and 1 m high, +Z out of the wall |
| `RoofDrip`, `Bucket` | The leak, and what catches it | One above the other |
| `Bed` | Resting | Beside the bed |
| `Mug` | Clem's mug | Where it usually stands |
| `ClemStands` | Clem | On the floor, clear of the way in, 0.5 m free around |
| `Mooring` | The float, outdoors | By the boat but over 3.2 m from where you board (the boat always gets the button there), reachable on foot, with at least 2 m of water towards its -Z |

**`TwinsDen` needs none of this.** Its own markers (`window`, `shelf_2`, `roof_drip`, `bed`, `float_hook` and the rest) are read by `HutPoints._from_den()`, which places the few it hasn't got. A trial merge with `4ec9efb1` had two small conflicts, in `beach.gd` and in the constants at the top of `island.gd`: keep this branch's side of the first (the brass button is in the gull's nest now, not under the tin), and in the second take `BEACH` from the bay and keep the `HomeShelf` line.

Still open: on the new pier the boat takes the button everywhere over deep water, so the float hangs at the landward end, over sand, and its fish have nowhere to swim. A `float_hook` over water but further from the boat would settle it.

Reserved for the next pass, so they can be built now: `Shelf2`, `Shelf3`, `Wall`, `Draught`, `Stove`, `Seat`, `WaterButt`, `Plot`, `Veranda`, `JettyEnd`.

If the new hut has its own shelf, put `has_shelf` in the `HutPoints` node's metadata and the stand-in plank isn't made. Three things are still found by path in the hideout, and are skipped if absent: `ShrineWood/Hideout`, and its `Shelter/CupNeat` and `Shelter/Bucket`. The keepsake tin is not touched.

## For the clock (`first-voyage-whole-day`)

`voyage_days.gd` is a stand-in, and the only file here that knows about time. Replace the insides of `morning_day()`, `part()`, `jo_is_in()` and `is_raining()`, and forward `morning_came`. Regrowth is worked out from `morning_day()`, so skipped mornings and loading are safe. `rest()` and `rest_prompt()` go when the clock brings its own way to rest.

## Saving

`Logbook.sections` is one dictionary per system, written and read in one go. Add a section in `HomeShelf.pack()` and read it in `unpack()`, or set `book.sections["clock"]` yourself. A missing section reads as `{}`. A section nobody knows is carried through unchanged.

Sections here: `flags`, `pockets`, `crafts`, `toolbar`, `loose`, `shelf_days`, `finds`, `hut`, `clem_at_hut`, `shelf_page`.

## Adding to the hut

One `HutPiece` file in `data/first_voyage/hut/`: the item, where it can go, what it `needs` there first, and an `effect` script. A purchase and a find go up the same way, so a bigger upgrade is an item on Jo's counter plus a piece here. Items in `data/items`, prices in `data/shops/voyage_store.tres`.
