class_name BuildWatch
extends RefCounted
## Keeps a loading screen moving while a place is built (#903, #964). Building one
## takes seconds in one go, with no frames in between, so this draws some from
## inside it, as the nodes get ready.
##
## Nothing the tree does by itself happens in those frames: no
## [method Node._process], no tweens and no redraws. So [member frame] must change
## the picture directly, by shader parameters or by moving nodes.
##
## A node whose own set-up is long calls [method breathe] from its loops, so there are
## frames inside that too (#974).

## The least time between frames drawn while a place is being built, in milliseconds.
const FRAME_MS: int = 33
## How many times as long as a frame took to draw is spent building before the next. Where
## drawing is slow, frames at a fixed rate would leave no time to build at all.
const BUILD_TO_DRAW: int = 2
## The least a part of the place takes to be worth noting, in milliseconds.
const SLOW_MS: int = 100

## Called before each frame drawn, with how much of the place is built (0 to 1) and
## the seconds since the frame before.
var frame: Callable
## Watches even with no window, so the tests can see what it does.
static var always: bool = false
## The parts that were slow to come in or get ready, and what each took in milliseconds,
## without the frames drawn meanwhile. For the log (#1053).
var slow_parts: Dictionary[String, int] = {}
## The longest a frame took to draw, in milliseconds.
var slowest_frame: int = 0
# The one watching now, if any.
static var _current: BuildWatch = null

var _root: Window
var _nodes: int = 0
var _built: int = 0
# When the last frame was finished, when it was begun, and what it took, in milliseconds.
var _drawn_at: int = 0
var _begun_at: int = 0
var _cost: int = 0
var _is_built: bool = false
# When the part before this one was done, and the time spent drawing since.
var _part_at: int = 0
var _drawing: int = 0


func _init(root: Window, on_frame: Callable) -> void:
	_root = root
	frame = on_frame


## Whether frames can be drawn from inside a load: not without a window, nor where
## every run must be the same.
static func can_draw() -> bool:
	return always or (DisplayServer.get_name() != "headless" and not Seeding.is_on())


## Lets a frame be drawn from inside a long piece of set-up, if one is due. It costs
## nothing to speak of otherwise, and does nothing when no place is being built.
static func breathe() -> void:
	if _current != null and OS.get_thread_caller_id() == OS.get_main_thread_id():
		_current._draw_if_due()


## Call before [param place] is added to the tree. [method settle] ends it.
func watch(place: Node) -> void:
	if not can_draw():
		return
	_nodes = 0
	_built = 0
	_is_built = false
	var waiting: Array[Node] = [place]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		waiting.append_array(node.get_children(true))
		node.tree_entered.connect(_on_built.bind(node), CONNECT_ONE_SHOT)
		node.ready.connect(_on_built.bind(node), CONNECT_ONE_SHOT)
		# Each comes in, and then gets ready.
		_nodes += 2
	_drawn_at = Time.get_ticks_msec()
	_begun_at = _drawn_at
	_cost = 0
	_part_at = _drawn_at
	_drawing = 0
	_current = self
	# Half a place can't answer a key press, nor be drawn.
	_root.gui_disable_input = true
	_root.disable_3d = true


## Also draws as nodes the place makes for itself come in, which [method watch] couldn't
## count (#1216). Call after [method watch]. It lasts until [method settle].
func watch_what_it_makes() -> void:
	if _nodes > 0 and not _root.get_tree().node_added.is_connected(_on_made):
		_root.get_tree().node_added.connect(_on_made)


## The place is in the tree, so the tree draws its own frames again. It still isn't seen
## or played until [method settle].
func built() -> void:
	_is_built = true
	if _current == self:
		_current = null


## The place is built, and may be drawn and played again.
func settle() -> void:
	if _nodes == 0:
		return
	_nodes = 0
	if _root.get_tree().node_added.is_connected(_on_made):
		_root.get_tree().node_added.disconnect(_on_made)
	if _current == self:
		_current = null
	_root.gui_disable_input = false
	_root.disable_3d = false


func _on_made(_node: Node) -> void:
	_draw_if_due()


func _on_built(node: Node) -> void:
	# A node that gets ready later, once the place is in, has nothing to draw for.
	if _nodes == 0:
		return
	_built += 1
	_note(node)
	_draw_if_due()


func _note(node: Node) -> void:
	var now: int = Time.get_ticks_msec()
	var took: int = now - _part_at - _drawing
	_part_at = now
	_drawing = 0
	if took >= SLOW_MS:
		var part: String = "%s/%s" % [node.get_parent().name, node.name] \
				if node.get_parent() != null else String(node.name)
		slow_parts[part] = took + (slow_parts[part] if slow_parts.has(part) else 0)


func _draw_if_due() -> void:
	if _nodes == 0 or _is_built:
		return
	var now: int = Time.get_ticks_msec()
	if now - _drawn_at < maxi(FRAME_MS, _cost * BUILD_TO_DRAW):
		return
	var delta: float = (now - _begun_at) / 1000.0
	_begun_at = now
	# Something in the place, or a stage put away, may have turned it back on.
	_root.disable_3d = true
	frame.call(float(_built) / _nodes, delta)
	# So the system doesn't take the game for one that has stopped.
	DisplayServer.process_events()
	RenderingServer.force_draw(true, delta)
	_drawn_at = Time.get_ticks_msec()
	_cost = _drawn_at - now
	_drawing += _cost
	slowest_frame = maxi(slowest_frame, _cost)
