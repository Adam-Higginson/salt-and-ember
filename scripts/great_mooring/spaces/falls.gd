extends "res://scripts/great_mooring/spaces/space.gd"
## Behind the mill stream's fall: wet steps down to the shutter.

signal left_for_home

const MOUTH: Vector3 = Vector3(-12, 10.4, 35)
const TOP: Vector3 = Vector3(-12, 10.4, 41)
const FOOT: Vector3 = Vector3(-12, 6, 49.4)


func build() -> void:
	hew(cave("mouth", "n"), 0.85, 0.9)
	var rock: Cave = cave("falls")
	crag(rock, Vector3(-14.5, 6, 37.5), Vector3(-9.5, 10.4, 41))
	hewn_flight(rock, TOP, FOOT, 5.0)
	_kerb(rock)
	var back: Transform3D = rock.into.affine_inverse()
	rock.arch(back * Vector3(-12, 10.4, 37.7), Vector3.RIGHT, 3.0, 2.6)
	hew(rock, 0.4, 0.8)
	hew(cave("way_in"), 0.1, 0.5)
	# Stone either side of the shutter.
	for side: float in [-1.0, 1.0]:
		mass(Vector3(-4 + side * 1.9, 6, 53.8), Vector3(-4 + side * 2.6, 11.5, 54.2), DARK)
	mass(Vector3(-5.9, 10.3, 53.8), Vector3(-2.1, 11.5, 54.2), DARK)
	_water()
	_light()
	drone(&"fall", Vector3(-12, 11.6, 31), 0.0, 34.0)


# Boulders along the drop, so nobody walks off the stairs without meaning to.
func _kerb(rock: Cave) -> void:
	var kerb: Vector3 = (TOP + FOOT) * 0.5 + Vector3(2.4, 0.5, 0)
	var slope: Basis = Basis.looking_at((FOOT - TOP).normalized())
	barrier(kerb, Vector3(0.24, 0.9, TOP.distance_to(FOOT)), slope)
	barrier(Vector3(-9.6, 10.85, 39.2), Vector3(0.2, 0.9, 3.5))
	var back: Transform3D = rock.into.affine_inverse()
	for i: int in 16:
		var at: Vector3 = Vector3(-9.9, 10.4, 37.9).lerp(Vector3(-9.9, 10.4, 41), i / 6.0) if i < 7 \
				else TOP.lerp(FOOT, (i - 6.5) / 9.3) + Vector3(2.2, 0, 0)
		var wide: float = 0.34 + 0.12 * sin(i * 2.3)
		rock.boulder(back * at, Vector3(wide * 0.9, 0.38 + 0.12 * sin(i * 5.1), wide * 1.3),
				i * 1.9)
	# Fallen from the roof, out of the way of the walk to the shutter.
	for fallen: Vector4 in [Vector4(1.2, 47.6, 1.1, 0.4), Vector4(2.4, 46.4, 1.6, 2.0),
			Vector4(-13.4, 49.6, 1.3, 1.1), Vector4(-12.3, 50.6, 0.7, 2.6), Vector4(2.6, 49.2, 0.8, 0.9)]:
		rock.boulder(back * Vector3(fallen.x, 6.1, fallen.y), Vector3(1.0, 0.8, 0.9) * fallen.z, fallen.w)
		barrier(Vector3(fallen.x, 6.4, fallen.y), Vector3(1.5, 1.2, 1.4) * fallen.z)


# The mill stream's own fall, from behind.
func _water() -> void:
	barrier(Vector3(-12, 12, 29.8), Vector3(6, 4, 0.3))
	var fall: Waterfall = Waterfall.new()
	add_child(fall)
	fall.build([Vector2(-12, 30.5), Vector2(-12, 30.1), Vector2(-12, 29.6)], 14.2, 4.6, 3.3, 7)


func _light() -> void:
	var sun: SpotLight3D = SpotLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3(-13.5, 14.8, 25.5), Vector3(-11, 10.0, 41), Vector3.UP)
	sun.light_color = Color("ffe9c4")
	sun.light_energy = 26.0
	sun.spot_range = 30.0
	sun.spot_angle = 24.0
	sun.shadow_enabled = true
	lamp(Vector3(-12, 12.0, 31.6), Color("bfe9f2"), 9, 2.2)
	lamp(Vector3(-3, 10.4, 43), Color("8fa8a4"), 13, 1.5)
	_lamp(Vector3(-1.6, 8.6, 51.1), 9)
	_lamp(Vector3(-6.4, 8.6, 51.1), 9)


func tick(_delta: float) -> void:
	if done("chain") and here().z < 32.2:
		left_for_home.emit()
