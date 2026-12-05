shader_type sky;
render_mode disable_fog;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D star_mask : source_color, filter_linear_mipmap, repeat_disable;

uniform vec4 tint : source_color = vec4(0.468, 0.468, 0.468, 1.0);
uniform float exposure = 1.0;
uniform float rotation_degrees = 225.0;
uniform float sky_brightness = 2.0;
uniform vec4 frame_color : source_color = vec4(0.7137255, 0.83137256, 0.90588236, 1.0);
uniform float frame_emission = 19.4;
uniform float voronoi_tex_z = 1.0;
uniform float gradient_z = -1.5;

uniform vec4 star_color : source_color = vec4(1.0);
uniform vec4 star_trail_color : source_color = vec4(0.6037736, 0.6037736, 0.6037736, 1.0);
uniform float star_trail_intensity = 0.0;
uniform float star_plane_scale = 0.8;
uniform float star_plane_rotation_degrees = 90.0;
uniform float star_rotation = 3.14159265;
uniform float star_horizon_blend = 0.073;

const vec2 FRAME_BLEND_KEYS[11] = {
	vec2(0.0, 0.0),
	vec2(0.0136, 0.4625),
	vec2(0.1045, 0.15),
	vec2(0.2227, 0.1187),
	vec2(0.2272, 0.5937),
	vec2(0.4159, 0.2062),
	vec2(0.6045, 0.1937),
	vec2(0.6363, 0.7375),
	vec2(0.8, 0.4312),
	vec2(0.931, 0.525),
	vec2(1.0, 1.0)
};

vec2 rotate_plane(vec2 point, float angle) {
	vec2 axis = vec2(cos(angle), sin(angle));
	return mat2(axis, vec2(-axis.y, axis.x)) * point;
}

vec3 hash_cell(vec3 cell) {
	vec3 seed = vec3(
		dot(cell, vec3(127.1, 311.7, 74.7)),
		dot(cell, vec3(269.5, 183.3, 246.1)),
		dot(cell, vec3(113.5, 271.9, 124.6))
	);
	return fract(sin(seed) * 43758.5453123) * 2.0 - 1.0;
}

float voronoi_distance(vec3 point) {
	vec3 cell = floor(point);
	vec3 local_point = fract(point);
	float nearest = 1.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 offset = vec3(float(x), float(y), float(z));
				vec3 feature = offset + 0.5 + hash_cell(cell + offset);
				vec3 delta = abs(local_point - feature);
				nearest = min(nearest, max(delta.x, max(delta.y, delta.z)));
			}
		}
	}
	return nearest;
}

float hash_value(vec3 point) {
	point = fract(point * vec3(443.897, 441.423, 437.195));
	point += dot(point, point.yzx + 19.19);
	return fract((point.x + point.y) * point.z);
}

float value_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 weight = smoothstep(vec3(0.0), vec3(1.0), fract(point));
	float near_x0 = mix(hash_value(cell), hash_value(cell + vec3(1.0, 0.0, 0.0)), weight.x);
	float near_x1 = mix(hash_value(cell + vec3(0.0, 1.0, 0.0)), hash_value(cell + vec3(1.0, 1.0, 0.0)), weight.x);
	float far_x0 = mix(hash_value(cell + vec3(0.0, 0.0, 1.0)), hash_value(cell + vec3(1.0, 0.0, 1.0)), weight.x);
	float far_x1 = mix(hash_value(cell + vec3(0.0, 1.0, 1.0)), hash_value(cell + vec3(1.0, 1.0, 1.0)), weight.x);
	return mix(mix(near_x0, near_x1, weight.y), mix(far_x0, far_x1, weight.y), weight.z);
}

float frame_blend(float factor) {
	for (int i = 1; i < FRAME_BLEND_KEYS.length(); i++) {
		vec2 next = FRAME_BLEND_KEYS[i];
		if (factor <= next.x) {
			vec2 previous = FRAME_BLEND_KEYS[i - 1];
			return mix(previous.y, next.y, (factor - previous.x) / (next.x - previous.x));
		}
	}
	return 1.0;
}

vec2 circle_mask(vec3 direction) {
	float radius = (direction.x + 0.70710678118 * gradient_z) * 20.0;
	// Voronoi distance is in [0, 1] and the noise perturbation is in [-0.125, 0.125].
	if (radius <= -1.125) {
		return vec2(1.0);
	}
	if (radius >= 0.525) {
		return vec2(0.0);
	}

	vec3 voronoi_point = direction + vec3(voronoi_tex_z, 0.0, 0.0);
	vec3 noise_point = (direction + 3.0 * voronoi_point) * 2.0;
	float noise = (value_noise(noise_point) + 0.5 * value_noise(noise_point * 2.0)) / 1.5;
	float value = voronoi_distance(voronoi_point * 30.0) - radius - (noise - 0.5) * 0.25;
	float factor = clamp((value - 0.6) / 0.4, 0.0, 1.0);
	return vec2(step(0.9, factor), frame_blend(factor));
}

vec3 inner_sky_color(vec3 rgb) {
	const vec4 HUE_OFFSETS = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 sorted_bg = mix(vec4(rgb.bg, HUE_OFFSETS.wz), vec4(rgb.gb, HUE_OFFSETS.xy), step(rgb.b, rgb.g));
	vec4 sorted = mix(vec4(sorted_bg.xyw, rgb.r), vec4(rgb.r, sorted_bg.yzx), step(sorted_bg.x, rgb.r));
	float chroma = sorted.x - min(sorted.w, sorted.y);
	float hue = abs(sorted.z + (sorted.w - sorted.y) / (6.0 * chroma + 1e-10));
	float saturation = clamp(0.54 * chroma / (sorted.x + 1e-10), 0.0, 1.0);
	float value = clamp(1.3 * sorted.x, 0.0, 1.0);
	vec3 hue_rgb = clamp(abs(fract(hue + 0.039 + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return 2.0 * value * mix(vec3(1.0), hue_rgb, saturation);
}

vec3 stars(vec3 direction) {
	direction.y = abs(direction.y);
	float fade = clamp(direction.y * direction.y / star_horizon_blend, 0.0, 1.0);
	direction.xz = rotate_plane(direction.xz, radians(star_plane_rotation_degrees));
	vec2 uv = clamp(rotate_plane(direction.xy, star_rotation) * (0.5 / star_plane_scale) + 0.5, 0.0, 1.0);
	uv.y = 1.0 - uv.y;
	vec2 mask = texture(star_mask, uv).rg;
	return fade * (star_color.rgb * mask.r + star_trail_color.rgb * mask.g * star_trail_intensity);
}

void sky() {
	// Apply the Unity panorama orientation in the level's mirrored coordinates.
	vec3 direction = EYEDIR * vec3(-1.0, 1.0, 1.0);
	direction.xz = rotate_plane(direction.xz, radians(-rotation_degrees));
	float longitude = atan(direction.z, direction.x) / TAU + 0.5;
	// Unity's shader samples latitude from the bottom of the source image.
	float latitude = acos(clamp(direction.y, -1.0, 1.0)) / PI;
	vec2 uv = vec2(longitude, 1.0 - latitude);
	// The panorama wraps in longitude. Clamp latitude to the centers of the polar texels.
	float half_texel = 0.5 / float(textureSize(panorama, 0).y);
	uv.y = clamp(uv.y, half_texel, 1.0 - half_texel);
	vec3 panorama_color = texture(panorama, uv).rgb;
	if (AT_CUBEMAP_PASS) {
		// Use the panorama for environment lighting and draw the animated details in the background.
		COLOR = panorama_color;
	} else {
		vec3 tinted = panorama_color * tint.rgb * exposure * 4.5947938;
		vec2 mask = circle_mask(direction);
		vec3 inner = mix(inner_sky_color(tinted), frame_color.rgb * frame_emission, mask.x);
		vec3 background = mix(inner, tinted * sky_brightness, mask.y);
		COLOR = clamp(background + stars(direction), 0.0, 1.0);
	}
}
