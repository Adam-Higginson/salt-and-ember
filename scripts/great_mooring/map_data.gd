extends RefCounted
## Made by tools/mooring/map.py --write from map.json. Don't edit it by hand.
##
## A room is its centre (x, z), half its width and depth, its turn in degrees, the
## height people walk at, its lowest ground and its roof, all in island metres.

const ROOMS: Dictionary[String, Array] = {
	"mouth": [-12.0, 33.5, 3.0, 4.0, 0.0, 10.4, 10.4, 13.0],
	"falls": [-5.5, 44.5, 9.0, 7.0, 0.0, 6.0, 6.0, 13.0],
	"way_in": [-4.0, 53.5, 2.6, 2.0, 0.0, 6.0, 6.0, 11.5],
	"porch": [-4.0, 57.75, 4.7, 2.25, 0.0, 6.0, 6.0, 11.9],
	"hall": [-4.0, 83.0, 23.0, 23.0, 0.0, 6.0, 2.5, 20.0],
	"well": [-4.0, 83.0, 16.5, 16.5, 0.0, -1.0, -2.5, 2.5],
	"to_sluices": [-21.7, 65.3, 2.0, 2.4, 45.0, 6.0, 6.0, 10.5],
	"sluices": [-28.4, 58.6, 8.0, 7.5, 45.0, 6.0, 6.0, 14.5],
	"crossing": [29.5, 81.0, 7.5, 12.0, 0.0, 6.0, -4.4, 16.5],
	"to_crossing": [20.3, 88.9, 2.0, 2.0, 0.0, 6.0, 6.0, 10.5],
	"pier_way": [18.9, 72.0, 3.6, 1.6, 0.0, 6.0, 6.0, 10.0],
	"culvert": [17.0, 84.0, 5.2, 1.7, 0.0, -1.0, -1.0, 2.0],
	"stair": [11.2, 99.25, 1.6, 8.25, 0.0, -9.0, -9.0, 2.2],
	"vault": [20.7, 102.0, 7.0, 7.0, 0.0, -9.0, -9.0, -2.6],
	"nest": [-4.0, 110.5, 13.0, 10.5, 0.0, -9.0, -10.0, 2.0],
	"root_way": [-18.9, 101.7, 2.4, 1.7, 0.0, -9.0, -9.0, -5.0],
	"swallow": [-21.5, 114.5, 4.5, 3.6, 0.0, -9.0, -9.0, -3.6],
	"shaft": [-21.5, 114.5, 3.4, 3.4, 0.0, -50.0, -51.0, -9.0],
	"gullet": [-21.5, 77.0, 33.0, 33.0, 0.0, -50.0, -58.0, -16.0],
	"chamber": [-33.0, 88.0, 12.4, 17.0, 0.0, -9.0, -14.0, 2.0],
	"hoist": [-23.0, 88.0, 1.6, 1.6, 0.0, 2.0, 2.0, 10.5],
}
const JOINS: Dictionary[String, Vector3] = {
	"mouth/falls": Vector3(-12.0, 10.4, 37.5),
	"falls/way_in": Vector3(-4.0, 6.0, 51.5),
	"way_in/porch": Vector3(-4.0, 6.0, 55.5),
	"porch/hall": Vector3(-4.0, 6.0, 60.0),
	"hall/to_sluices": Vector3(-20.3, 6.0, 66.7),
	"to_sluices/sluices": Vector3(-23.1, 6.0, 63.9),
	"hall/to_crossing": Vector3(18.4, 6.0, 88.9),
	"to_crossing/crossing": Vector3(22.1, 6.0, 88.9),
	"crossing/pier_way": Vector3(22.2, 6.0, 72.0),
	"pier_way/hall": Vector3(15.7, 6.0, 72.0),
	"crossing/culvert": Vector3(22.1, -1.0, 84.0),
	"culvert/well": Vector3(12.2, -1.0, 84.0),
	"well/stair": Vector3(10.0, -1.0, 91.5),
	"stair/nest": Vector3(9.3, -9.0, 106.0),
	"stair/vault": Vector3(13.25, -9.0, 105.7),
	"nest/root_way": Vector3(-16.9, -9.0, 101.7),
	"nest/swallow": Vector3(-17.0, -9.0, 114.5),
	"shaft/gullet": Vector3(-21.5, -50.0, 110.6),
	"root_way/chamber": Vector3(-20.8, -9.0, 101.7),
	"chamber/hoist": Vector3(-23.0, -9.0, 88.0),
	"hoist/hall": Vector3(-23.0, 6.0, 88.0),
}
const CHAIN_TOP: Vector3 = Vector3(0.0, 39.9, 70.0)
const CHAIN_END: Vector3 = Vector3(-33.0, 2.0, 78.5)
const AXLE: Vector3 = Vector3(-3.2, 9.66, 82.3)
const WHEEL_YAW: float = -32.7
