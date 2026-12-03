shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 cloud_color : source_color = vec4(0.92, 0.94, 1.0, 1.0);
uniform float cloud_opacity : hint_range(0.0, 1.0) = 0.22;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.53;
uniform float cloud_scale : hint_range(0.3, 12.0) = 2.5;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.18;
uniform float cloud_pixel_size : hint_range(1.0, 32.0) = 4.0;
uniform vec2 cloud_offset = vec2(0.0, 0.0);
uniform vec2 viewport_size = vec2(640.0, 360.0);

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float cloud_noise(vec2 p) {
    float n = value_noise(p) * 0.58;
    n += value_noise(p * 2.03 + vec2(4.19, 9.37)) * 0.28;
    n += value_noise(p * 4.09 - vec2(6.23, 1.77)) * 0.14;
    return n;
}

void fragment() {
    vec2 res = max(viewport_size, vec2(1.0));
    float block = max(cloud_pixel_size, 1.0);
    vec2 pixel_pos = floor(UV * res / block) * block;
    vec2 sample_pos = pixel_pos / res;
    // Stable aspect ratio: shapes do not stretch when viewport is wide.
    vec2 cloud_uv = vec2(sample_pos.x * (res.x / res.y), sample_pos.y) * cloud_scale;
    float n = cloud_noise(cloud_uv + cloud_offset);
    float threshold = mix(0.79, 0.29, cloud_coverage);
    float mask = smoothstep(threshold, threshold + max(cloud_softness, 0.01), n);
    COLOR = vec4(cloud_color.rgb, cloud_color.a * mask * cloud_opacity);
}
