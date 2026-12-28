// The home island's sea over the reef (#1143): water_clear.gdshader's sea, with REEF_WATER to let
// you see down through it with the reef's own light (reef_optics.gdshaderinc).
shader_type spatial;
render_mode cull_back, depth_draw_always;

#define CLEAR_WATER
#define REEF_WATER
#include "res://shaders/water.gdshaderinc"
