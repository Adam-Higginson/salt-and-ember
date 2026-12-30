extends Control
## A page beside the two bowls. All numbers come from the meal just served.
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const PAPER: Texture2D = preload("res://assets/first_voyage/broth_card.png")
const INK := Color("462d22")
const SEA := Color("16545b")
const RUST := Color("834029")
const GOLD := Color("d48a26")
const PAGE := Vector2(162, 243)

var food: Broth


func reveal(result: Broth) -> void:
	food = result
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = PAGE
	get_viewport().size_changed.connect(_place)
	_place()
	modulate.a = 0.0
	var appear: Tween = create_tween()
	appear.tween_property(self, "modulate:a", 1.0, 0.32)
	queue_redraw()


func _place() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var fit: float = minf(view.y * 0.9 / PAGE.y, view.x * 0.38 / PAGE.x)
	scale = Vector2.ONE * fit
	position = Vector2(view.x * 0.026, (view.y - PAGE.y * fit) * 0.48)


func _draw() -> void:
	if food == null:
		return
	draw_texture_rect(PAPER, Rect2(Vector2(2, 3), PAGE), false, Color(0.17, 0.08, 0.04, 0.34))
	draw_texture_rect(PAPER, Rect2(Vector2.ZERO, PAGE), false)
	_line(food.dish_name(), 101, 17, INK)
	for i: int in 3:
		_star(Vector2(81 + (i - 1) * 17, 115), i < food.stars)
	var finish: String = "Wild thyme" if food.seasoned else "From the bay"
	if food.caught_gold:
		finish += "  ·  Golden finish"
	_line(finish, 137, 11, RUST)
	draw_line(Vector2(25, 145), Vector2(137, 145), Color("ae754c"), 0.65, true)
	if food.before_supper:
		_line("Double underwater breath", 164, 12, SEA)
		if food.healing() == 0:
			var bonus: String = "Stamina refills %d%% faster" % food.recovery_bonus()
			if food.swim_discount() > 0:
				bonus = "Swim fast for %d%% less stamina" % food.swim_discount()
			_line(bonus, 183, 12, SEA)
			_line("Until supper", 215, 13, RUST)
		else:
			_line("Until supper", 180, 11, RUST)
	else:
		_line("Supper has been called", 169, 12, RUST)
	if food.healing() > 0:
		var amount: int = food.hearts_restored if food.hearts_restored > 0 else food.healing()
		var healing: String = ["½ heart", "1 heart", "1½ hearts", "2 hearts"][amount - 1]
		if food.hearts_restored > 0:
			_line("Restored " + healing, 210, 14, SEA)
		else:
			_line("Restores up to " + healing, 205, 12, SEA)
			_line("Hearts already full", 221, 11, RUST)


func _line(text: String, baseline: int, point_size: int, ink: Color) -> void:
	var face: Font = get_theme_default_font()
	var width: float = PAGE.x - 16.0
	while point_size > 9 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, point_size).x > width:
		point_size -= 1
	draw_string(face, Vector2(8, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, width, point_size, ink)


func _star(at: Vector2, filled: bool) -> void:
	var points := PackedVector2Array()
	for i: int in 10:
		var radius: float = 6.4 if i % 2 == 0 else 3.15
		points.append(at + Vector2.UP.rotated(i * PI / 5) * radius)
	draw_colored_polygon(points, GOLD if filled else Color("edd0a2"))
	points.append(points[0])
	draw_polyline(points, RUST, 0.7, true)
