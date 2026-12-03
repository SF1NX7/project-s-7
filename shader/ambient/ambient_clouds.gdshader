shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 cloud_color : source_color = vec4(0.93, 0.95, 1.0, 1.0);
uniform float cloud_opacity : hint_range(0.0, 1.0) = 0.22;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.65;
uniform float cloud_scale : hint_range(0.3, 12.0) = 2.5;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.14;
uniform float cloud_pixel_size : hint_range(1.0, 32.0) = 2.0;
uniform float cloud_edge_blur : hint_range(0.0, 1.0) = 0.42;
uniform float cloud_warp_strength : hint_range(0.0, 2.0) = 0.65;

uniform int cloud_direction_mode = 0;
uniform float cloud_speed = 0.055;
uniform bool cloud_random_movement = true;
uniform float cloud_random_strength = 0.35;
uniform float cloud_random_frequency = 0.15;

uniform vec2 cloud_offset = vec2(0.0);
uniform vec2 viewport_size = vec2(640.0, 360.0);
uniform bool cloud_texture_enabled = false;
uniform sampler2D cloud_texture : source_color, filter_nearest, repeat_enable;
uniform float cloud_texture_tiles = 2.0;
uniform float cloud_texture_alpha_cutoff = 0.02;

// Continuous gradient noise, no flat value-noise squares or grid-cell boundaries.
vec2 gradient(vec2 cell) {
    float angle = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453) * 6.2831853;
    return vec2(cos(angle), sin(angle));
}

float gradient_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f*f*f*(f*(f*6.0 - 15.0) + 10.0);
    float n00 = dot(gradient(i), f);
    float n10 = dot(gradient(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
    float n01 = dot(gradient(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
    float n11 = dot(gradient(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
    return mix(mix(n00, n10, u.x), mix(n01, n11, u.x), u.y);
}

float fbm(vec2 p) {
    float total = 0.0;
    float weight = 0.54;
    mat2 rotation = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
    for (int i=0; i<4; i++) {
        total += gradient_noise(p) * weight;
        p = rotation * p * 2.07 + vec2(1.7, -2.9);
        weight *= 0.5;
    }
    return total;
}

float clouds(vec2 uv) {
    vec2 bend = vec2(
        fbm(uv * 0.63 + vec2(7.3, 2.1)),
        fbm(uv * 0.63 + vec2(-5.2, 9.7))
    ) * cloud_warp_strength;
    // Smoothly warped fBm; avoid axis-aligned hard geometric cloud edges.
    return fbm(uv + bend) * 0.78 + fbm(uv * 0.54 - bend * 0.4) * 0.22;
}

vec2 drift() {
    float t = TIME;
    float f = max(cloud_random_frequency, 0.01);
    vec2 v = vec2(1.0, 0.0);
    if (cloud_direction_mode == 1) v = vec2(-1.0, 0.0);
    if (cloud_direction_mode == 2) v = vec2(0.0, -1.0);
    if (cloud_direction_mode == 3) v = vec2(0.0, 1.0);
    if (cloud_direction_mode == 4) v = vec2(0.0);
    vec2 o = v * cloud_speed * t;
    // Bounded smooth wandering. Never samples the camera or world position.
    if (cloud_random_movement || cloud_direction_mode == 4) {
        float strength = cloud_random_strength;
        if (cloud_direction_mode == 4) strength = max(strength, 0.3);
        o += vec2(
            sin(t*f*1.13 + 0.5) + sin(t*f*0.48 + 1.8)*0.7,
            cos(t*f*0.97 + 1.1) + cos(t*f*0.57 + 0.3)*0.7
        ) * strength * cloud_speed / max(f, 0.03);
    }
    return o + cloud_offset;
}

void fragment() {
    vec2 res = max(viewport_size, vec2(1.0));
    vec2 uv = UV * vec2(res.x / res.y, 1.0);
    float px = max(cloud_pixel_size, 1.0);
    // The pixel grid is anchored to screen, not world, and can be softened.
    vec2 snapped = (floor(UV * res / px) + 0.5) * px / res;
    vec2 pixel_uv = mix(UV, snapped, clamp((px - 1.0) / 7.0, 0.0, 1.0));
    vec2 motion = drift();
    vec2 p = pixel_uv * vec2(res.x / res.y, 1.0);
    vec3 rgb = cloud_color.rgb;
    float mask = 0.0;

    if (cloud_texture_enabled) {
        vec4 texel = texture(cloud_texture, fract(p * cloud_texture_tiles + motion));
        rgb *= texel.rgb;
        mask = smoothstep(cloud_texture_alpha_cutoff,
                          cloud_texture_alpha_cutoff + max(cloud_softness, 0.01), texel.a);
    } else {
        vec2 sample_p = p * cloud_scale + motion;
        float v = clouds(sample_p);
        // Coverage changes the threshold of a continuous, zero-centred field.
        float threshold = mix(0.36, -0.28, cloud_coverage);
        float soft = max(0.02, cloud_softness) * 1.7 + cloud_edge_blur * 0.13;
        mask = smoothstep(threshold - soft, threshold + soft, v);
        // Small spatial blur on *noise samples*, no hard square seams.
        if (cloud_edge_blur > 0.001) {
            vec2 step_uv = vec2(cloud_edge_blur * 0.055);
            float a = smoothstep(threshold - soft, threshold + soft, clouds(sample_p + vec2(step_uv.x, 0.0)));
            float b = smoothstep(threshold - soft, threshold + soft, clouds(sample_p - vec2(step_uv.x, 0.0)));
            float c = smoothstep(threshold - soft, threshold + soft, clouds(sample_p + vec2(0.0, step_uv.y)));
            float d = smoothstep(threshold - soft, threshold + soft, clouds(sample_p - vec2(0.0, step_uv.y)));
            mask = mix(mask, (mask * 4.0 + a + b + c + d) / 8.0, cloud_edge_blur);
        }
    }
    COLOR = vec4(rgb, cloud_color.a * cloud_opacity * clamp(mask, 0.0, 1.0));
}
