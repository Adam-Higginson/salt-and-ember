// The submerged back bends along its direction of travel. The low ridge
// on the surface follows the same outline as the moving dark water.
instance uniform vec4 sounding = vec4(0.0); // centre xz, heading, strength
instance uniform vec4 pilot = vec4(0.0); // guide xyz, strength
instance uniform vec4 blades = vec4(0.0); // two points where the blades bit
instance uniform float since_catch = 5.0;

vec2 below(vec2 world_xz) {
	vec2 dir = vec2(cos(sounding.z), sin(sounding.z));
	vec2 rel = world_xz - sounding.xy;
	float along = dot(rel, dir);
	float across = dot(rel, vec2(-dir.y, dir.x)) + sin(along * .51) * .6;
	return vec2(along * .093, across * .34);
}
