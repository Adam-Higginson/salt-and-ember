class_name EveningLook
extends Resource
## One of the home island's lights before dusk (#298): what the sun, sky,
## fog, grade and sea look like at one step of the evening, and how far the
## lamps and windows are lit. [EveningLight] blends from one look to the next.
##
## A look only holds what it changes. Anything it leaves out is as the scene
## has it at dusk, which is the last step and isn't a file at all: it is the
## scene as built, read when the scene starts.
##
## Each value is keyed "<part>:<property>". The parts are:
## [code]sun[/code], [code]fill[/code] and [code]sky_sun[/code] (the three
## DirectionalLight3D nodes, any property: rotation, light_color,
## light_energy), [code]env[/code] (the Environment, any property),
## [code]sky[/code] and [code]water[/code] (a shader parameter of the sky's or
## the sea's material), and [code]grade:colors[/code] (the colour ramp's
## colours). Values may be numbers, colours, vectors or colour lists.

## A short name for the step, shown in captions and debug output.
@export var label: String = ""
## What this step changes, as "<part>:<property>" to value.
@export var values: Dictionary[String, Variant] = {}
## How far the lamp posts are lit, 0 (all out) to 1 (all burning). They come
## on one after another up the path as this rises.
@export_range(0.0, 1.0) var lamps: float = 0.0
## How brightly the cottage windows glow, 0 (dark panes) to 1 (as at dusk).
@export_range(0.0, 1.0) var windows: float = 0.0
