shader_type sky;
render_mode disable_fog;

uniform sampler2D panorama : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(0.6698113, 0.6698113, 0.6698113, 1.0);
uniform float exposure = 0.58701635; // Linear value of Unity's gamma exposure of 0.79.
uniform float rotation_degrees = 130.0;

void sky() {
	// Reflect X to match the level's Unity-to-Godot coordinate conversion.
	vec3 direction = EYEDIR * vec3(-1.0, 1.0, 1.0);
	float angle = radians(-rotation_degrees);
	vec2 axis = vec2(cos(angle), sin(angle));
	direction.xz = mat2(axis, vec2(-axis.y, axis.x)) * direction.xz;
	// Mirror the crop in longitude so each edge meets its own reflection.
	float longitude = atan(direction.z, direction.x);
	float latitude = acos(clamp(direction.y, -1.0, 1.0));
	vec2 uv = vec2(1.0 - abs(longitude) / PI, latitude / PI);
	COLOR = texture(panorama, uv).rgb * tint.rgb * exposure * 4.5947938;
}
