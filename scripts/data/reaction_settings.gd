class_name ReactionSettings
extends Resource
## How people react to the player's knife, thrown food and flying past (#949):
## every distance and wait, in one file ([code]data/reactions.tres[/code]) to tune
## in the Inspector. See [Onlooker] for what each one does.

@export_group("Who notices")
## A swing this near is noticed, in metres.
@export var knife_reach: float = 3.0
## Something thrown that will pass this near their head is ducked, in metres.
@export var thrown_near: float = 1.6
## How far ahead of the throw they see it coming, in seconds.
@export var thrown_warning: float = 0.7
## Somebody flying past is noticed this near, in metres.
@export var flying_near: float = 12.0
## Only somebody going at least this fast counts as flying past, in metres a second.
@export var flying_speed: float = 6.0
## Somebody hanging or climbing this far over their feet is looked up at, this near, in
## metres.
@export var aloft_above: float = 2.5
@export var aloft_near: float = 16.0
## Somebody landing this near makes them jump, coming down at least this fast, in metres
## and metres a second.
@export var landing_near: float = 3.5
@export var landing_speed: float = 7.0
## Something heavy rolling will pass this near their feet, in metres.
@export var heavy_near: float = 1.3

@export_group("Keeping it funny")
## How long they'll stand looking up at somebody hanging about, and how long before they
## look again, in seconds.
@export var aloft_seconds: float = 6.0
@export var aloft_wait: float = 25.0
## How long before the same sort of noise turns their head again, in seconds.
@export var heard_wait: float = 12.0
## The least time between one start and the next, in seconds.
@export var body_wait: float = 1.6
## The least time between one person's lines, in seconds.
@export var line_wait: float = 5.0
## This many provocations and they give up on you.
@export var enough: int = 4
## One provocation is forgotten every this many seconds.
@export var forget_seconds: float = 15.0
## After this many fly-pasts in a row they only look; after twice as many, nothing.
@export var fly_tired_of: int = 3
## One fly-past is forgotten every this many seconds.
@export var fly_forget_seconds: float = 20.0
## How long between one fly-past and the next they notice, in seconds.
@export var fly_wait: float = 6.0
