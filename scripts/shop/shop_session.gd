class_name ShopSession
extends RefCounted
## One visit to a [Shop]: what is on the shelf now and the buying. All the
## rules are here; the [ShopDisplay] shows them and calls [method buy] and [method sell].
##
## The purse is [member Pockets] (never negative: a sale that can't be paid is
## refused before anything changes). What has been sold is counted in flags on
## the [DialogueState] (see [method Shop.sold_flag]), so it saves with the
## voyage. Tests give it their own purse and flags; the game's are
## [code]Game.pockets[/code] and [code]Game.dialogue[/code].

## Emitted after anything changes (a purchase, the purse, a flag).
signal changed

## What buying or selling one thing came to.
enum Result { BOUGHT, TOO_POOR, SOLD_OUT, NOT_FOR_SALE, SOLD, NOTHING_TO_SELL }

## One row as the shopper sees it now.
class Offer extends RefCounted:
	## The row it was made from.
	var row: ShopStock = null
	## The item, or null if the file can't be read.
	var item: Item = null
	## How many are left, or -1 for no limit.
	var left: int = -1
	## Whether the purse covers it and there's some left.
	var affordable: bool = false
	var prepaid: bool = false
	## What it costs this shopper now (see [member ShopStock.short_while]).
	var price: int = 0

	## Whether none are left.
	func sold_out() -> bool:
		return left == 0

## One thing the shop would buy from you now.
class Bid extends RefCounted:
	## The row it was made from.
	var want: ShopWant = null
	## The item, or null if the file can't be read.
	var item: Item = null
	## How many you are carrying and could sell.
	var carried: int = 0

## The shop being visited.
var shop: Shop = null
## What the shop remembers. Tests set their own; otherwise [code]Game.dialogue[/code].
var dialogue: DialogueState = null
## The purse. Tests set their own; otherwise [code]Game.pockets[/code].
var pockets: Pockets = null
## Who gets what is bought. Null: nobody (a test of the sums alone).
var player: Player3D = null
## The scene tree, for actions that look for the player, the lantern and so on.
var tree: SceneTree = null
# Whether the last thing bought was put by for somebody (see [member ShopStock.put_by_while]).
var _put_by: bool = false


func _init(shop_to_visit: Shop, state: DialogueState = null, purse: Pockets = null) -> void:
	shop = shop_to_visit
	dialogue = state if state != null else Game.dialogue
	pockets = purse if purse != null else Game.pockets
	dialogue.flag_changed.connect(_on_flag_changed)
	pockets.coins_changed.connect(_on_coins_changed)


## Stops listening, so a display that closed doesn't keep this alive.
func close() -> void:
	if dialogue.flag_changed.is_connected(_on_flag_changed):
		dialogue.flag_changed.disconnect(_on_flag_changed)
	if pockets.coins_changed.is_connected(_on_coins_changed):
		pockets.coins_changed.disconnect(_on_coins_changed)


## The rows on the shelf now, top to bottom: those whose [member ShopStock.requires]
## holds. A sold-out row is still there (it greys out).
func offers() -> Array[Offer]:
	var found: Array[Offer] = []
	for row: ShopStock in shop.stock:
		if row == null or not _on_shelf(row):
			continue
		var offer: Offer = Offer.new()
		offer.row = row
		offer.item = _item_file(row.item)
		offer.left = _left(row)
		offer.prepaid = _prepaid(row)
		offer.price = _price(row)
		offer.affordable = offer.left != 0 and (offer.prepaid or pockets.coins >= offer.price)
		found.append(offer)
	return found


## How many of [param item_id] the shop has sold.
func sold(item_id: StringName) -> int:
	return dialogue.value(Shop.sold_flag(shop.id, item_id))


## Buys one of [param item_id]. Refuses, changing nothing, if the row isn't on
## the shelf, none are left or the purse is short. Otherwise takes the coins,
## counts the sale, hands the item to [member player] and runs the row's
## [member ShopStock.on_bought].
func buy(item_id: StringName) -> Result:
	var row: ShopStock = shop.row_for(item_id)
	if row == null or not _on_shelf(row):
		return Result.NOT_FOR_SALE
	if _left(row) == 0:
		return Result.SOLD_OUT
	var cost: int = 0 if _prepaid(row) else _price(row)
	if cost > 0 and not pockets.spend(cost):
		return Result.TOO_POOR
	dialogue.set_flag(Shop.sold_flag(shop.id, item_id), sold(item_id) + 1)
	_put_by = not row.put_by_while.is_empty() \
			and DialogueCondition.holds(row.put_by_while, dialogue)
	if _put_by and _buys_back(row.item):
		# Nell has that one, so it isn't one you could bring back to sell.
		var back: StringName = Shop.bought_flag(shop.id, row.item)
		dialogue.set_flag(back, dialogue.value(back) + 1)
	if not row.worn and not _put_by:
		_hand_over(row.item, row.quality)
	_run(row)
	changed.emit()
	return Result.BOUGHT


## What the shop would buy that [member player] is carrying, top to bottom.
func bids() -> Array[Bid]:
	var found: Array[Bid] = []
	for want: ShopWant in shop.wants:
		if want == null or not DialogueCondition.holds(want.requires, dialogue):
			continue
		var bid: Bid = Bid.new()
		bid.want = want
		bid.item = _item_file(want.item)
		bid.carried = _to_spare(want)
		if bid.carried > 0:
			found.append(bid)
	return found


## Sells the shop one [param item_id] from the player's toolbar. Refuses,
## changing nothing, if it isn't wanted or they have none.
func sell(item_id: StringName) -> Result:
	var want: ShopWant = shop.want_for(item_id)
	if want == null or not DialogueCondition.holds(want.requires, dialogue):
		return Result.NOT_FOR_SALE
	if _to_spare(want) <= 0:
		return Result.NOTHING_TO_SELL
	player.toolbar.take_item(_carried(item_id)[0])
	var tally: StringName = Shop.bought_flag(shop.id, item_id)
	dialogue.set_flag(tally, dialogue.value(tally) + 1)
	pockets.earn(want.pays)
	changed.emit()
	return Result.SOLD


## The words for a result, for the counter: "Bought Loaf." and so on.
func describe(result: Result, item_id: StringName) -> String:
	var item: Item = _item_file(item_id)
	var name: String = item.display_name if item != null else String(item_id)
	match result:
		Result.BOUGHT:
			if _put_by:
				return shop.row_for(item_id).put_by_words
			return "Bought %s." % name
		Result.TOO_POOR:
			var row: ShopStock = shop.row_for(item_id)
			var short: int = row.price - pockets.coins if row != null else 0
			return "A coin short for the %s." % name if short == 1 \
					else "%d coins short for the %s." % [short, name]
		Result.SOLD_OUT:
			return "No more %s today." % name
		Result.SOLD:
			return "Sold %s." % name
		Result.NOTHING_TO_SELL:
			return "You haven't any %s." % name
		_:
			return "That isn't for sale."


# The toolbar slots holding [param item_id].
func _carried(item_id: StringName) -> Array[int]:
	var slots: Array[int] = []
	if player == null:
		return slots
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if held != null and held.item.id == item_id:
			slots.append(index)
	return slots


# How many the player could sell, less any they need themselves.
func _to_spare(want: ShopWant) -> int:
	var kept: int = want.keep if DialogueCondition.holds(want.keep_while, dialogue) else 0
	var spare: int = -kept
	for index: int in _carried(want.item):
		spare += player.toolbar.count(index)
	if want.only_its_own:
		spare = mini(spare, sold(want.item) - dialogue.value(Shop.bought_flag(shop.id, want.item)))
	if want.most > 0:
		spare = mini(spare, want.most - dialogue.value(Shop.bought_flag(shop.id, want.item)))
	return maxi(0, spare)


func _buys_back(item_id: StringName) -> bool:
	var want: ShopWant = shop.want_for(item_id)
	return want != null and want.only_its_own


func _prepaid(row: ShopStock) -> bool:
	return not row.prepaid_when.is_empty() and sold(row.item) == 0 \
			and DialogueCondition.holds(row.prepaid_when, dialogue)


func _price(row: ShopStock) -> int:
	if not row.short_while.is_empty() and DialogueCondition.holds(row.short_while, dialogue):
		return mini(row.price, pockets.coins)
	return row.price


func _on_shelf(row: ShopStock) -> bool:
	return DialogueCondition.holds(row.requires, dialogue)


func _left(row: ShopStock) -> int:
	if row.stock_count < 0:
		return -1
	return maxi(0, row.stock_count - sold(row.item))


func _item_file(item_id: StringName) -> Item:
	# ResourceLoader, not FileAccess: an exported build remaps resource files.
	var path: String = "res://data/items/%s.tres" % item_id
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Item


# Onto the toolbar, or at the player's feet when their hands are full.
func _hand_over(item_id: StringName, quality: int = ItemInstance.MIN_QUALITY) -> void:
	var found: Item = _item_file(item_id)
	if player == null or found == null:
		return
	var thing: ItemInstance = ItemInstance.new(found, quality)
	if not player.toolbar.add(thing):
		Pickup3D.spawn(player.get_parent(), player.global_position + player.facing * 0.6, thing)


func _run(row: ShopStock) -> void:
	if row.on_bought.is_empty():
		return
	var context: QuestContext = QuestContext.make(null, dialogue, tree)
	context.set_player(player)
	for action: QuestAction in row.on_bought:
		if action != null:
			action.perform(context)


func _on_flag_changed(_flag: StringName, _value: int) -> void:
	changed.emit()


func _on_coins_changed(_coins: int, _change: int) -> void:
	changed.emit()
