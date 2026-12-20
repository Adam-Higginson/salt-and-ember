extends Resource
## Trailing edge in clip space, sampled across both flukes in Blender at 24 Hz.
## Only the dive needs samples. The mesh and this bake travel together in private art.

const FIRST: int = 295
const WIDTH: int = 65

@export var points: PackedVector3Array
