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
@export var thrown_warning: float = 0.45
## Somebody flying past is noticed this near, in metres.
@export var flying_near: float = 12.0
## Only somebody going at least this fast counts as flying past, in metres a second.
@export var flying_speed: float = 6.0

@export_group("Keeping it funny")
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
