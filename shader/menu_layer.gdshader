shader_type canvas_item;
render_mode unshaded;

uniform sampler2D layer_texture : source_color, repeat_enable, filter_nearest;
uniform vec2 movement_uv_per_second = vec2(0.0, 0.0);
uniform vec2 tiles = vec2(1.0, 1.0);
uniform float layer_opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 sample_uv = UV * max(tiles, vec2(0.01)) - TIME * movement_uv_per_second;
	vec4 pixel = texture(layer_texture, sample_uv);
	COLOR = vec4(pixel.rgb, pixel.a * layer_opacity);
}
