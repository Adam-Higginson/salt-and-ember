extends "res://scripts/first_voyage/bay_meadow.gd"
## The bay uses the campaign's toolbar heather, flames and bee senses. Only the pit
## needs a spark. A lit stick can carry fire all the way to the meadow's heather.

signal hint(text: String)
signal gathered
signal smoked
signal harvested

const SMOKE := preload("res://scenes/prototype/props/heather_smoke.tscn")
const BASKET := preload("res://scenes/prototype/dressing/log_basket.tscn")
const FIREWOOD := preload("res://data/items/firewood.tres")
const COLD := "Inspect the cold fire"
const SPARK := "Strike a spark"
const KINDLE := "Light the campfire"
const TORCH := "Light Clem’s stick"
const DRY := "Light the kindling"
const LEAVES := "Light the heather"
const PICK := "Gather heather"
const SMOULDER := "Light fresh heather"
const SPLINTER := "Take dry kindling"
const WARN := "Check the bees"
const WAX := "Take beeswax"
const FIRE_REACH := 1.85

var smoke := SMOKE.instantiate() as HeatherSmoke
var lit: bool = false
var torch_lit: bool:
	get:
		return _burn > 0
var kindling: Vector3
var _hero: Player3D
var _duel: Duellist
var _swimmer: ReefSwimmer
var _fire: Node3D
var _stick: Node3D
var _coals: MeshInstance3D
var _ember_surface: int
var _hot: Material
var _wick := Node3D.new()
var _dry: ItemInstance
var _burn: float = 0.0
var _known: bool = false
var _picked_once: bool = false
var _sting := OptionalSound.new()
var _strike := OptionalSound.new()
var _crackle := AudioStreamPlayer3D.new()


func setup(world: ReefWaters, hero: Player3D, pit: Node3D) -> void:
	plant(world.get_node(^"Island/Terrain") as Terrain3D, hero, pit.global_position)
	kindling = to_global(_foot(to_local(pit.global_position + Vector3(0.89, 0, 2.1))))
	var basket := BASKET.instantiate() as Node3D
	basket.position = to_local(kindling) - Vector3.UP * 0.03
	basket.scale = Vector3.ONE * 1.36
	basket.rotation.y = -0.3
	add_child(basket)
	bind_fire(hero, world.swimmer, pit)


## The cooking pot and the beach share a single source of heat.
func bind_fire(hero: Player3D, swimmer: ReefSwimmer, pit: Node3D) -> void:
	_hero = hero
	_duel = hero.get_node(^"Duellist") as Duellist
	_swimmer = swimmer
	_fire = pit
	smoke.player = hero
	add_child(smoke)
	swarm.lifted.connect(_warn)
	swarm.stung.connect(_sting_player)
	_sting.recording = "res://assets/third_party/elevenlabs/bees/sting.ogg"
	_sting.volume_db = -5
	add_child(_sting)
	_strike.recording = "res://assets/third_party/elevenlabs/bees/light.ogg"
	add_child(_strike)
	var crackle := preload("res://assets/audio/ship/stove_fire.ogg").duplicate() as AudioStreamOggVorbis
	crackle.loop = true
	_crackle.stream = crackle
	_crackle.bus = &"Ambience"
	_crackle.volume_db = -13
	_crackle.max_distance = 10
	pit.add_child(_crackle)
	_wick.hide()
	_wick.add_to_group(Flames.GROUP)
	add_child(_wick)
	_wick.top_level = true
	for part: String in ["Flame1", "Flame2", "Flame3", "Embers", "Glow"]:
		var effect := pit.get_node(part).duplicate() as Node3D
		effect.position *= 0.54
		effect.scale *= 0.58
		if effect is OmniLight3D:
			(effect as OmniLight3D).omni_range = 2.5
		_wick.add_child(effect)
	# The ring also has a permanent orange bed painted into the mesh.
	for child: Node in pit.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		var ring := child as MeshInstance3D
		for i: int in ring.mesh.get_surface_count():
			var paint := ring.mesh.surface_get_material(i)
			if paint != null and paint.resource_name == "Ember":
				_coals = ring
				_ember_surface = i
				_hot = ring.get_surface_override_material(i)
	_set_fire(false)


func _set_fire(on: bool) -> void:
	lit = on
	if _coals != null:
		_coals.set_surface_override_material(_ember_surface, _hot if on else colour("2d2425"))
	for part: String in ["Flame1", "Flame2", "Flame3", "Embers", "Glow", "Smoke"]:
		var effect := _fire.get_node(part) as Node3D
		effect.visible = on
		if effect is GPUParticles3D:
			(effect as GPUParticles3D).emitting = on
	if on and not _fire.is_in_group(Flames.GROUP):
		_fire.add_to_group(Flames.GROUP)
	elif not on and _fire.is_in_group(Flames.GROUP):
		_fire.remove_from_group(Flames.GROUP)
	_crackle.playing = on


func action(tinderbox: bool, has_wax: bool) -> String:
	if not is_instance_valid(_fire) or _swimmer.is_swimming():
		return ""
	var feet := _hero.global_position
	var hand := _hero.toolbar
	var held := hand.top()
	if not has_wax and swarm.guards and feet.distance_to(global_position) < 2.4:
		return WAX if swarm.lets_you_pick() else WARN
	var by_fire := feet.distance_to(_fire.global_position) < FIRE_REACH
	if by_fire and not lit:
		if torch_lit:
			return KINDLE
		return SPARK if tinderbox else COLD
	if not torch_lit and (_duel.stick_selected() or smoke.can_light(held) \
			or (held != null and held.item == FIREWOOD)):
		if by_fire or Flames.near(get_tree(), feet) != null:
			if _duel.stick_selected():
				return TORCH
			return LEAVES if smoke.can_light(held) else DRY
	if not by_fire and (feet.distance_to(patch) < 1.8 or feet.distance_to(flowers) < 1.8):
		if torch_lit and not smoke.is_lit():
			return SMOULDER
		if not hand.has_item(HeatherSmoke.HEATHER.id):
			return PICK
	if not by_fire and feet.distance_to(kindling) < 1.3 and not hand.has_item(FIREWOOD.id):
		return SPLINTER
	return ""


func use(choice: String) -> bool:
	var hand := _hero.toolbar
	match choice:
		COLD:
			hint.emit("Cold ashes. We left the tinderbox by our chart.")
		SPARK, KINDLE:
			_set_fire(true)
			_strike.play()
			hint.emit("Dry wood catches fast. What about that purple heather?")
		TORCH, DRY:
			_dry = hand.top()
			_burn = 65.0 if _dry == null else 35.0
			_strike.play()
			_follow_torch()
			hint.emit("Carry the flame to a patch of heather. Keep it dry!")
		PICK, SMOULDER:
			if not _select_heather():
				hint.emit("Make room for the heather first.")
				return true
			if choice == SMOULDER:
				_extinguish()
				_light_bundle()
			elif not _picked_once:
				hint.emit("Fresh heather. Try holding it to the fire.")
			if not _picked_once:
				_picked_once = true
				gathered.emit()
		SPLINTER:
			if hand.add(ItemInstance.new(FIREWOOD)):
				hint.emit("A dry stick. It’ll carry a flame.")
			else:
				hint.emit("Make room for the kindling first.")
		LEAVES:
			_light_bundle()
		WARN:
			hint.emit("They’re guarding the wax. Smoke would calm them.")
		WAX:
			if not swarm.guards or not swarm.lets_you_pick():
				return false
			_record_smoke()
			set_picked(true)
			harvested.emit()
		_:
			return false
	return true


func _select_heather() -> bool:
	var hand := _hero.toolbar
	if hand.is_carrying():
		return false
	for slot: int in Toolbar.SLOT_COUNT:
		var item := hand.get_item(slot)
		if item != null and item.item == HeatherSmoke.HEATHER:
			hand.select(slot)
			return true
	return hand.add(ItemInstance.new(HeatherSmoke.HEATHER))


func _light_bundle() -> void:
	smoke.light(_hero.toolbar.top())
	_strike.play()
	hint.emit("All that smoke! Keep it out in the open.")


func _record_smoke() -> void:
	if swarm.mood == BeeSwarm.Mood.DROWSY and not _known:
		_known = true
		smoked.emit()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_fire):
		return
	_record_smoke()
	if _swimmer.is_swimming() and (torch_lit or smoke.is_lit()):
		_extinguish()
		smoke.put_out()
		hint.emit("Soaked through. We can light it again on shore.")
	if not torch_lit:
		return
	if not _holding_torch():
		_extinguish()
		return
	if _hero.controls_enabled:
		_burn -= delta
	if _burn <= 0:
		if _dry != null:
			_hero.toolbar.take_top()
		_extinguish()
		hint.emit("Burnt out. There’s more kindling beside the fire.")


func _holding_torch() -> bool:
	if _dry != null:
		return _hero.toolbar.top() == _dry
	return _duel.stick_selected()


func _extinguish() -> void:
	_burn = 0.0
	_dry = null
	_wick.hide()


func _process(_delta: float) -> void:
	if torch_lit:
		_follow_torch()


func _follow_torch() -> void:
	if _dry != null:
		var stack := _hero.get_node(^"CarriedStack") as CarriedStack3D
		var piece_held := stack.shown()
		_wick.visible = piece_held != null and piece_held.is_visible_in_tree()
		if _wick.visible:
			_wick.global_position = piece_held.to_global(Vector3(0.15, 0.07, 0))
		return
	# Duellist makes the driftwood at the first swing or selection.
	if not is_instance_valid(_stick):
		_stick = _hero.find_child("ClemStick", true, false) as Node3D
	_wick.visible = is_instance_valid(_stick) and _stick.is_visible_in_tree()
	if _wick.visible:
		_wick.global_position = _stick.to_global(Vector3(1.78, 0.28, 0))


func _warn() -> void:
	hint.emit("Hear that? They don’t want us near the wax.")


func _sting_player() -> void:
	if _duel.hearts.halves > 1:
		_duel.sting()
	_sting.play()
	hint.emit("Ouch! Back away. Try bringing smoke.")


func record() -> Dictionary:
	return {"lit": lit, "learned": _known, "gathered": _picked_once,
			"burn": _burn, "kindling": _dry != null, "smoke": smoke.left()}


func restore(data: Dictionary, has_wax: bool = false) -> void:
	var burning: bool = data.get("lit", false)
	_set_fire(burning)
	_known = data.get("learned", false)
	_picked_once = data.get("gathered", false)
	set_picked(has_wax)
	_extinguish()
	smoke.put_out()
	var seconds: float = data.get("burn", 0.0)
	var held := _hero.toolbar.top()
	if seconds > 0:
		var dry: bool = data.get("kindling", false)
		if dry and held != null and held.item == FIREWOOD:
			_dry = held
			_burn = seconds
		elif not dry and _duel.stick_selected():
			_burn = seconds
	# Only a carried bunch travels with the checkpoint. A thrown one can
	# always be replaced by gathering a new one from either patch.
	var fraction: float = data.get("smoke", 0.0)
	if fraction > 0:
		for slot: int in Toolbar.SLOT_COUNT:
			var item := _hero.toolbar.get_item(slot)
			if smoke.can_light(item):
				smoke.light(item)
				smoke._left = smoke.burn_seconds * fraction
				break
