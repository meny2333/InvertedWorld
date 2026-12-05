// Adapted from Unity's built-in Skybox/Procedural shader.
// Copyright (c) 2016 Unity Technologies
//
// Permission is hereby granted, free of charge, to any person obtaining a copy of
// this software and associated documentation files (the "Software"), to deal in
// the Software without restriction, including without limitation the rights to
// use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
// of the Software, and to permit persons to whom the Software is furnished to do
// so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

shader_type sky;
render_mode disable_fog;

uniform vec4 sky_tint : source_color = vec4(0.0062299734, 0.13788126, 0.26415092, 1.0);
uniform vec4 ground_color : source_color = vec4(0.0, 0.05490196, 0.101960786, 1.0);
uniform float atmosphere_thickness = 0.97;
uniform float exposure = 1.0;

const float ATMOSPHERE_RADIUS = 1.025;
const float CAMERA_HEIGHT = 0.0001;
const float ATMOSPHERE_SCALE = 40.0;
const float DENSITY_SCALE = 160.0;
const float MIE_SCATTERING = 0.001;
const float HORIZON_WIDTH = 0.02;
const vec3 CAMERA_POSITION = vec3(0.0, 1.0 + CAMERA_HEIGHT, 0.0);

float air_mass(float cosine) {
	float x = 1.0 - cosine;
	return 0.25 * exp(-0.00287 + x * (0.459 + x * (3.83 + x * (-6.80 + x * 5.25))));
}

vec3 sky_scattering(vec3 ray, vec3 sun_direction, vec3 extinction) {
	float distance_to_space = sqrt(ATMOSPHERE_RADIUS * ATMOSPHERE_RADIUS - 1.0 + ray.y * ray.y) - ray.y;
	float sample_length = distance_to_space * 0.5;
	vec3 sample_ray = ray * sample_length;
	vec3 sample_position = CAMERA_POSITION + sample_ray * 0.5;
	float start_offset = exp(-DENSITY_SCALE * CAMERA_HEIGHT) * air_mass(ray.y);
	vec3 scattered = vec3(0.0);

	for (int sample_index = 0; sample_index < 2; sample_index++) {
		float height = length(sample_position);
		float density = exp(DENSITY_SCALE * (1.0 - height));
		vec3 normal = sample_position / height;
		float depth = start_offset + density * (air_mass(dot(sun_direction, normal)) - air_mass(dot(ray, normal)));
		scattered += exp(-clamp(depth, 0.0, 50.0) * extinction) * density;
		sample_position += sample_ray;
	}
	return scattered * sample_length * ATMOSPHERE_SCALE;
}

vec3 ground_scattering(vec3 ray, vec3 sun_direction, vec3 rayleigh, vec3 extinction) {
	float distance_to_ground = CAMERA_HEIGHT / max(-ray.y, 0.001);
	vec3 ground_position = CAMERA_POSITION + distance_to_ground * ray;
	float camera_mass = air_mass(dot(-ray, ground_position));
	float sun_mass = air_mass(dot(sun_direction, ground_position));
	float height = length(mix(CAMERA_POSITION, ground_position, 0.25));
	float density = exp(DENSITY_SCALE * (1.0 - height));
	float depth = density * (sun_mass + camera_mass) - exp(-4.0 * CAMERA_HEIGHT) * camera_mass;
	vec3 attenuation = exp(-clamp(depth, 0.0, 50.0) * extinction);
	vec3 scattered = attenuation * density * distance_to_ground * 0.5 * ATMOSPHERE_SCALE;
	return ground_color.rgb * attenuation + scattered * (rayleigh + vec3(MIE_SCATTERING)) * 20.0;
}

void sky() {
	vec3 tint_gamma = pow(sky_tint.rgb, vec3(1.0 / 2.2));
	vec3 wavelength = vec3(0.65, 0.57, 0.475) + 0.15 - 0.3 * tint_gamma;
	vec3 rayleigh = 0.0025 * pow(atmosphere_thickness, 2.5) / pow(wavelength, vec3(4.0));
	vec3 extinction = (rayleigh + vec3(MIE_SCATTERING)) * (4.0 * PI);
	vec3 sun_direction = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);

	vec3 ray = EYEDIR;
	float ground_blend = clamp(-ray.y / HORIZON_WIDTH, 0.0, 1.0);
	if (ground_blend == 1.0) {
		COLOR = ground_scattering(ray, sun_direction, rayleigh, extinction) * exposure;
	} else {
		vec3 sky_ray = normalize(vec3(ray.x, max(ray.y, 0.0), ray.z));
		float eye_cosine = dot(sun_direction, sky_ray);
		float phase = 0.75 * (1.0 + eye_cosine * eye_cosine);
		vec3 sky_color = sky_scattering(sky_ray, sun_direction, extinction) * rayleigh * (20.0 * phase);
		if (ground_blend > 0.0) {
			sky_color = mix(sky_color, ground_scattering(ray, sun_direction, rayleigh, extinction), ground_blend);
		}
		COLOR = sky_color * exposure;
	}
}
