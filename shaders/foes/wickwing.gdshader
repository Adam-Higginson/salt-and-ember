shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform float heat : hint_range(0.0, 4.0) = 1.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform vec3 amber : source_color = vec3(1.0, 0.58, 0.16);

varying float wing;

void fragment() {
    wing = COLOR.g;
    vec3 ink = texture(paint, UV).rgb;
    // The artist's mask travels with the skinned surface. R abdomen, G wings.
    float flame = COLOR.r * heat;
    float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
    // Let the wing edges catch first. Use the paint UVs so the embers
    // stay attached to the folding surface throughout the last few beats.
    float edge = 0.0;
    if (burn > 0.0) {
        float grain = 0.5 + 0.25 * (sin(UV.x * 152.0) + sin(UV.y * 185.0));
        float fuel = 0.12 + grain * 0.41 + (1.0 - wing) * 0.30 + COLOR.r * 0.14;
        if (fuel < burn) {
            discard;
        }
        edge = 1.0 - smoothstep(0.0, 0.12, fuel - burn);
    }
    ALBEDO = ink;
    ROUGHNESS = 0.92;
    EMISSION = amber * edge * 2.1 + flame * (ink * 0.58 + amber * 0.52) +
        (0.055 + 0.12 * rim) * COLOR.g * ink;
}

void light() {
    float facing = dot(NORMAL, LIGHT);
    float diffuse = smoothstep(-0.18, 0.45, facing);
    float transmitted = wing * max(-facing, 0.0);
    DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION *
        (0.16 + 0.72 * diffuse + 0.5 * transmitted) / PI;
}
