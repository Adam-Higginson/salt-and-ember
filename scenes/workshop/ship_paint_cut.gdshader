// Pieces only the ghost or only the kept ship has, cut off at the edge of the
// light while it spreads: see ship_paint.gdshaderinc.
shader_type spatial;
render_mode cull_disabled;

#define CUT
#include "res://scenes/workshop/ship_paint.gdshaderinc"
