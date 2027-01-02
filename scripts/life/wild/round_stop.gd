class_name RoundStop
extends Marker3D
## One stop in an animal's day (#1240): when it sets off for here, and what it does when it
## comes. Put it under a [DailyRound].
##
## Put markers under this one, and it uses those instead, a different one each day in turn.

## The hour it sets off for here, 0 to 24. It stays until the next stop's.
@export_range(0.0, 24.0, 0.05) var from: float = 0.0
## What it does here. Each kind of animal says which of these it knows.
@export var doing: StringName = &"sit"
