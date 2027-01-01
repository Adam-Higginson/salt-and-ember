shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform float heat : hint_range(0.0, 4.0) = 1.0;
uniform vec3 amber : source_color = vec3(1.0, 0.58, 0.16);

varying float wing;

void fragment() {
    wing = COLOR.g;
    vec3 ink = texture(paint, UV).rgb;
    // The artist's mask travels with the skinned surface. R abdomen, G wings.
    float flame = COLOR.r * heat;
    float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
    ALBEDO = ink;
    ROUGHNESS = 0.92;
    EMISSION = flame * (ink * 0.58 + amber * 0.52) +
        (0.055 + 0.12 * rim) * COLOR.g * ink;
}

void light() {
    float facing = dot(NORMAL, LIGHT);
    float diffuse = smoothstep(-0.18, 0.45, facing);
    float transmitted = wing * max(-facing, 0.0);
    DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION *
        (0.16 + 0.72 * diffuse + 0.5 * transmitted) / PI;
}
