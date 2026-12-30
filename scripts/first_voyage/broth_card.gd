extends Control
## A page beside the two bowls. All numbers come from the meal just served.
const Session = preload("res://scripts/cooking/cooking_session.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const PAPER: Texture2D = preload("res://assets/first_voyage/broth_card.png")
const INK := Color("462d22")
const SEA := Color("16545b")
const RUST := Color("834029")
const GOLD := Color("d48a26")
const PAGE := Vector2(162, 243)

var food: Session


func reveal(result: Session) -> void:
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
	if food is Broth:
		_broth(food as Broth)
		return
	var recipe: Recipe = food.setup.for_item(food.portion.item)
	var art: Texture2D = recipe.spread
	var size_px: Vector2 = art.get_size()
	draw_texture_rect_region(art, Rect2(6, 4, 150, 82), Rect2(size_px.x * 0.505, size_px.y * 0.055,
			size_px.x * 0.48, size_px.y * 0.395))
	_line("Quick method" if food.shortcut else ("Golden finish" if food.caught_gold else "Slow simmer"), 139, 13, RUST)
	_line("Packed in your flask", 164, 13, SEA)
	var halves: int = Eater.halves_from(food.portion, 100)
	var amount: String = "%d" % (halves * 0.5) if halves % 2 == 0 else str(halves * 0.5)
	_line("Restores up to %s %s" % [amount, "heart" if halves == 2 else "hearts"], 185, 12, SEA)
	_line(food.tip if food.shortcut else "Drink when hurt", 215, 12, RUST)


func _broth(broth: Broth) -> void:
	var finish: String = "Wild thyme" if broth.seasoned else "From the bay"
	if broth.salted():
		finish = "Salt & thyme" if broth.seasoned else "Sea salt"
	elif broth.careful():
		finish = "Gently stirred"
	if broth.caught_gold:
		finish += "  ·  Golden finish"
	_line(finish, 137, 11, RUST)
	draw_line(Vector2(25, 145), Vector2(137, 145), Color("ae754c"), 0.65, true)
	_line("Double underwater breath", 164, 12, SEA)
	if broth.healing() == 0:
		var bonus: String = "Stamina refills %d%% faster" % broth.recovery_bonus()
		if broth.swim_discount() > 0:
			bonus = "Swim fast for %d%% less stamina" % broth.swim_discount()
		_line(bonus, 183, 12, SEA)
		_line("For 5 minutes after eating", 215, 13, RUST)
	else:
		_line("For 5 minutes after eating", 180, 11, RUST)
	if broth.healing() > 0:
		var healing: String = ["½ heart", "1 heart", "1½ hearts", "2 hearts"][broth.healing() - 1]
		_line("Restores up to " + healing, 205, 12, SEA)
		_line("When eaten", 221, 11, RUST)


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
