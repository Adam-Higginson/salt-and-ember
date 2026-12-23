// The island's see-through dusk sea (water_clear.gdshader), sliding aft past a
// ship that never moves: the reimagined Salt and Ember. The body, and how the
// two differ, is in water.gdshaderinc (PASSING_WATER).
shader_type spatial;
render_mode cull_back, depth_draw_always;

#define CLEAR_WATER
#define PASSING_WATER
#include "res://shaders/water.gdshaderinc"
