shader_type spatial;
// One thin layer of a furred body, out at "height". See fur_coat.gdshaderinc.
render_mode cull_back, blend_mix, depth_draw_never;
#define SHELL
#include "res://shaders/fur_coat.gdshaderinc"
