# Mill Hall (#1180)

For the playable arrival, open `expedition.tscn`, select Expedition and set
**Preview Room** to 2. Run the current scene. The view at the waterfall
entrance leaves the camera free to orbit. Set the preview back to 0 after
testing.

The private Studio pack under `assets/third_party/tripo/great_mooring/`
provides the wheel, piers, trestle, arcade, doors, bridge and cavern ledges.
Without it the room uses the earlier geometry.

Open `great_mooring.tscn` in this folder and run the current scene. Walk out to
the junction, circle the wheel, try both gates, check the lift and walk back.
Clem looks at the wheel until the player moves, then follows their trail.
The room starts dormant. In the running game's Remote scene tree select
`GreatMooring/MillHall/GreatWaterwheel` and tick **Restored Preview** to turn
the rotor. Untick to stop. Restart to reset. Only rotation is previewed here.

## Connecting later rooms

Instance `rooms/02_mill_hall.tscn` once. The standalone parent supplies the
twins. All distances below are in metres in MillHall local coordinates.
The walking surface is Y = 0. Each marker under `Connections` faces **out**
of the hall along its local −Z. A traveller arriving from 01 faces the
opposite way, along hall −Z. The four approaches have 4 m decks and 3.84 m
between rail colliders. Allow a 3.6 m clear path after removing the end caps.

| Marker | Position X, Y, Z | Yaw | Outward direction X, Y, Z |
| --- | --- | ---: | --- |
| From01 | 0, 0, 27 | 180° | 0, 0, 1 |
| To03 | −19.6083, 0, −5.25403 | 75° | −0.96593, 0, −0.25882 |
| To04 | 19.6083, 0, −5.25403 | −75° | 0.96593, 0, −0.25882 |
| LiftC | 9.85, 0, 17.0607 | −150° | 0.5, 0, 0.86603 |

The exits are capped. The caps include the last barrier in `walkway.gd`,
the passage end in `hall.gd`, both gate assemblies in `route.gd` and the
lift grille in `hall.gd`. The landing markers are alignment planes. The
underlying rock wall needs openings for onward passages. The weights and
sluice machinery occupy part of the final approach while closed.

## Room 09 clearance

`Below09` at (-0.82, -7, 0.67) is the alignment marker below the axle.
Its yaw matches the wheel (-0.57 radians). The axle is at (-0.82, 3.66, 0.67).
Reserve a cylinder of radius 10.54 and half-width 2.56 along wheel-local Z
for the turning rim, plus the hub out to 3 and the axle out to 7.88 on each side.
The fixed bearing piers are at 6.62 on either side along that axis. The inner
rail radius is 11.7. The lower chamber still uses the earlier rotor and cradle
spacing. Only Mill Hall enables **Hall Assembly** on the shared wheel scene.
