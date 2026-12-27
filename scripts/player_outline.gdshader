shader_type canvas_item;

uniform float outline_pixels = 3.0;
uniform vec4 edge_color : source_color = vec4(1.0, 0.28, 0.56, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.92, 0.75, 1.0);
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	sprite.rgb = mix(sprite.rgb, vec3(1.0), hit_flash);
	vec2 step_uv = TEXTURE_PIXEL_SIZE * outline_pixels;
	float near_alpha = 0.0;
	float far_alpha = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.78539816;
		vec2 d = vec2(cos(a), sin(a)) * step_uv;
		vec2 uv1 = UV + d * 0.45;
		vec2 uv2 = UV + d;
		if (all(greaterThanEqual(uv1, vec2(0.0))) && all(lessThanEqual(uv1, vec2(1.0)))) {
			near_alpha = max(near_alpha, texture(TEXTURE, uv1).a);
		}
		if (all(greaterThanEqual(uv2, vec2(0.0))) && all(lessThanEqual(uv2, vec2(1.0)))) {
			far_alpha = max(far_alpha, texture(TEXTURE, uv2).a);
		}
	}
	vec4 outline = mix(edge_color, hot_color, smoothstep(0.1, 0.7, near_alpha));
	outline.a *= max(near_alpha, far_alpha);
	COLOR = mix(outline, sprite, sprite.a) * tint;
}
