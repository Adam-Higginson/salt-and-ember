shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://shaders/rain_rings.gdshaderinc"

uniform bool west_only = false;
uniform sampler2D shingle : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.39, 0.72, 0.70);
uniform vec3 deep : source_color = vec3(0.13, 0.42, 0.49);
// While it rains (the wetness global), each drop draws a pale ring (#747),
// as on the sea: how strong, how far apart (metres) and their colour.
uniform float ring_paint : hint_range(0.0, 1.0) = 0.7;
uniform float ring_size = 0.35;
uniform vec3 ring_colour : source_color = vec3(0.72, 0.8, 0.84);

// Positions are relative to the landing. The broad pool faces the mooring.
varying vec3 point;
varying vec3 eye;
varying float bank;

void vertex() {
	point = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	bank = COLOR.r;
}

float arch(vec2 p) {
	float x = p.x;
	float rock = 0.56 - 0.24 * x*x - 0.32 * smoothstep(0.34, 0.81, abs(x));
	rock += 0.023 * sin(x*17.0) + 0.012 * cos(x*37.0);
	float gap = length(vec2(x+0.02, (p.y-0.02)*1.12));
	return smoothstep(0.299, 0.322, gap) * smoothstep(-0.02, 0.02, p.y)
		* (1.0 - smoothstep(rock-0.014, rock+0.014, p.y));
}

void fragment() {
	if (west_only && point.x > 0.0) {
		discard;
	}
	vec2 q = point.xz;
	float t = TIME * 0.73;
	float swell = sin(q.x*9.0 + sin(q.y*5.0+t) - t);
	float ripple = sin(q.x*28.0 + 1.6*swell + sin(9.0*q.y-t) + t);
	float edge = bank + 0.012*swell + 0.007*ripple;
	// The beach texture seen through a thin layer of water. Keep the bed local
	// to avoid refracting the open sea underneath the outcrop.
	vec2 slope = vec2(swell, cos(q.y*8.0 - t + 0.3*ripple));
	vec3 bent = normalize(vec3(slope.x*0.024, 1.0, slope.y*0.024));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	float sky = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float shoal = smoothstep(0.22, 0.92, edge);
	vec3 bed = texture(shingle, q*0.58 + slope*0.008).rgb;
	vec3 water = mix(deep, shallow, shoal*0.8);
	water *= mix(vec3(1.0), clamp(bed*3.8, vec3(0.48), vec3(1.48)), 0.38+shoal*0.42);
	water = mix(water, vec3(0.51, 0.32, 0.43), sky);
	if (point.x > 0.0) {
		vec2 centre = vec2(5.78,7.99);
		vec2 offset = eye.xz - vec2(0.0,7.55);
		float visible = 1.0 - smoothstep(2.15,4.6,length(offset));
		visible *= 1.0 - smoothstep(-0.3,1.3,eye.y);
		visible *= smoothstep(-3.05,-2.0,eye.y);
		vec2 p = vec2(q.y-centre.y, (centre.x-q.x+0.61)*0.69) / 1.47;
		p += vec2(0.032*offset.y,0.021*offset.x);
		p.y += 0.014*swell + 0.007*ripple;
		float haze = exp(-4.0*p.y*p.y);
		water = mix(water,vec3(0.68,0.36,0.26),0.62*haze*visible);
		water = mix(water,vec3(0.035,0.045,0.105),visible*arch(p)*0.89);
		// One amber point in the arch goes out as the viewer reaches the pier.
		float wick = smoothstep(1.25,1.64,-offset.y);
		float distance_to_wick = length((p - vec2(-0.429,0.21))*vec2(1.0,0.72));
		float lamp = exp(-25.0 * distance_to_wick)
			+ 2.5 * (1.0 - smoothstep(0.008,0.027,distance_to_wick));
		water += vec3(3.2,1.32,0.29) * lamp * wick * visible;
	}
	water += vec3(0.42,0.36,0.26) * smoothstep(0.94,0.99,ripple)
		* smoothstep(0.35,0.83,cos(q.y*11.0 + 2.0*swell + t));
	water = mix(water,vec3(0.012,0.045,0.069),smoothstep(0.81,1.0,edge)*0.85);
	water += vec3(0.29,0.42,0.39) * (1.0-smoothstep(0.0,0.022,abs(edge-0.935)))
		* smoothstep(-0.4,0.3,swell);
	float rain_here = clamp(wetness, 0.0, 1.0);
	water = mix(water, ring_colour, rain_ring_line(q, ring_size, rain_here) * ring_paint * rain_here);
	ALBEDO = water * 0.67;
	EMISSION = water * 0.27;
	ROUGHNESS = 0.23;
	SPECULAR = 0.31;
}
