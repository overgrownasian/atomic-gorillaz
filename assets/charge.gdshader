shader_type canvas_item;
render_mode unshaded;

uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float effect_time = 0.0;
uniform vec4 charge_color : source_color = vec4(0.33, 0.94, 0.92, 1.0);
uniform bool animate = true;
uniform sampler2D charge_art : source_color, filter_nearest;

float alpha_at(vec2 uv) {
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	return texture(charge_art, uv).a * inside;
}

void vertex() {
	// Expand the sprite quad so the halo can extend past its silhouette.
	VERTEX += (UV * 2.0 - 1.0) * 4.0;
}

void fragment() {
	vec2 uv = (UV - 0.5) * (vec2(1.0) + TEXTURE_PIXEL_SIZE * 8.0) + 0.5;
	vec4 base = texture(charge_art, uv);
	base.a = alpha_at(uv);
	vec2 pixel = floor(uv / TEXTURE_PIXEL_SIZE);
	float t = animate ? effect_time : 0.0;
	float tick = floor(t * 9.0);
	float pulse = animate ? 0.8 + 0.2 * sin(t * 7.0) : 0.85;
	float reach = 1.0 + floor(charge * 2.0);
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x * reach, 0.0);
	vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y * reach);
	float halo = max(max(alpha_at(uv + dx), alpha_at(uv - dx)),
		max(alpha_at(uv + dy), alpha_at(uv - dy)));
	halo = max(halo, max(max(alpha_at(uv + dx + dy), alpha_at(uv - dx - dy)),
		max(alpha_at(uv + dx - dy), alpha_at(uv - dx + dy))));
	float arm_path = 32.0 + floor(sin(floor(pixel.x / 5.0) + tick * 0.8) * 3.5);
	float body_path = 60.0 + floor(sin(floor(pixel.y / 5.0) - tick * 0.7) * 4.5);
	float bolt = max(1.0 - step(1.2, abs(pixel.y - arm_path)), 1.0 - step(1.2, abs(pixel.x - body_path)));
	float wave = 1.0 - smoothstep(0.0, 5.0, abs(mod(pixel.y + pixel.x * 0.4 - t * 28.0, 29.0) - 14.5));
	float light = charge * (0.14 + wave * 0.24 + pulse * 0.09);
	vec3 lit = mix(base.rgb, charge_color.rgb, light);
	lit += charge_color.rgb * wave * charge * 0.22;
	lit = mix(lit, vec3(0.91, 1.0, 1.0), bolt * charge * 0.88);
	vec3 color = mix(charge_color.rgb, lit, base.a);
	float alpha = max(base.a, halo * (1.0 - base.a) * charge * (0.32 + pulse * 0.25));
	COLOR = vec4(color, alpha);
}
