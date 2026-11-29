@tool
class_name LanternFlight
extends Path3D
## The lantern's first flight of the evening (#294): from his hook on the
## rowboat's bow pole, up in a loop over the boat, a swoop down past the
## jetty, round in front of you and in to his place at your shoulder.
##
## The way is this node's curve: select the node and drag its points in the
## 3D view to change it. Only the points matter: the handles are worked out
## from them (here in the editor too), so the curve runs smoothly through
## every point. When the flight starts, the first point is moved to where he
## hangs and the last to where he's going, so it always starts on him and
## ends on his spot.
##
## How fast he goes is a timeline clip, not this script: the clip
## ([code]lantern_wakes_and_flies[/code] in the scene's [code]Clips[/code])
## keys the [code]Along[/code] child's [code]progress_ratio[/code] from 0 to
## 1, and [BowLantern] follows [code]Along[/code]. Scrub the clip and the
## little [code]StandIn[/code] ball shows where he'd be; it's hidden in the
## game.

## Where he is along the way: the clip moves it.
@onready var along: PathFollow3D = $Along


func _ready() -> void:
	smooth()
	if curve != null and not curve.changed.is_connected(_on_curve_changed):
		curve.changed.connect(_on_curve_changed)
	var stand_in: Node3D = get_node_or_null("Along/StandIn") as Node3D
	if stand_in != null and not Engine.is_editor_hint():
		stand_in.visible = false


## Moves the first point to [param from] and the last to [param to] (both in
## the world), and smooths the curve through them.
func prepare(from: Vector3, to: Vector3) -> void:
	var count: int = curve.point_count
	if count < 2:
		return
	curve.set_point_position(0, to_local(from))
	curve.set_point_position(count - 1, to_local(to))
	smooth()


## Sets every point's handles so the curve runs smoothly through the points:
## each points from the one before to the one after.
func smooth() -> void:
	if curve == null:
		return
	var count: int = curve.point_count
	for i: int in count:
		var before: Vector3 = curve.get_point_position(maxi(i - 1, 0))
		var after: Vector3 = curve.get_point_position(mini(i + 1, count - 1))
		var handle: Vector3 = (after - before) / 6.0
		var wanted_in: Vector3 = -handle if i > 0 else Vector3.ZERO
		var wanted_out: Vector3 = handle if i < count - 1 else Vector3.ZERO
		# Only when they change: setting them emits changed, which calls this.
		if not curve.get_point_in(i).is_equal_approx(wanted_in):
			curve.set_point_in(i, wanted_in)
		if not curve.get_point_out(i).is_equal_approx(wanted_out):
			curve.set_point_out(i, wanted_out)


func _on_curve_changed() -> void:
	smooth()
