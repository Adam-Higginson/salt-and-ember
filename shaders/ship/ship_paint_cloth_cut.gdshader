// Her sails while the light spreads: cloth, cut off at the light's edge.
shader_type spatial;
render_mode cull_disabled;

#define CUT
#define CLOTH
#include "res://shaders/ship/ship_paint.gdshaderinc"
