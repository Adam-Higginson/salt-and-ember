class_name LookChoice
extends CanvasLayer
## "Who are you?": a boy or a girl, then your name, asked once when a new voyage
## begins. It says which through [signal chosen], with the name in
## [member called]; whoever asked puts the answers into the game.
##
## Display only: it doesn't change the game itself.

## Emitted when the player has answered both, after the screen has closed.
signal chosen(body: PlayerLook.Body)

## The name given, once [signal chosen] is out.
var called: String = PlayerName.DEFAULT

var _body: PlayerLook.Body = PlayerLook.Body.BOY

@onready var _who: Control = %Who
@onready var _boy_button: Button = %BoyButton
@onready var _girl_button: Button = %GirlButton
@onready var _naming: NameEntry = %Naming


func _ready() -> void:
	hide()
	_boy_button.pressed.connect(ask_name.bind(PlayerLook.Body.BOY))
	_girl_button.pressed.connect(ask_name.bind(PlayerLook.Body.GIRL))
	_naming.named.connect(_on_named)
	_naming.backed_out.connect(_ask_who)


## Shows the question, with the first answer ready to press.
func ask() -> void:
	called = PlayerName.DEFAULT
	_body = PlayerLook.Body.BOY
	show()
	# The camera holds the mouse; let it go so the buttons can be clicked.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ask_who()


## Whether either question is showing.
func is_open() -> bool:
	return visible


## You're [param body]: goes on to ask your name. Pressing a button does this.
func ask_name(body: PlayerLook.Body) -> void:
	if not visible:
		return
	_body = body
	_who.hide()
	_naming.ask()


## Answers everything at once with [param body] and the name in
## [member called], and closes.
func choose(body: PlayerLook.Body) -> void:
	if not visible:
		return
	_naming.hide()
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	chosen.emit(body)


func _ask_who() -> void:
	_naming.hide()
	_who.show()
	var button: Button = _girl_button if _body == PlayerLook.Body.GIRL else _boy_button
	button.grab_focus()


func _on_named(name_given: String) -> void:
	called = name_given
	choose(_body)
