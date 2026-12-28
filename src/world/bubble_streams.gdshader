shader_type particles;
render_mode keep_data;

uniform vec3 emitter_extents = vec3(10.0, 0.25, 10.0);
uniform float rise_speed : hint_range(0.1, 6.0) = 1.8;
uniform float wave_amplitude : hint_range(0.0, 1.0) = 0.16;
uniform float wave_frequency : hint_range(0.0, 8.0) = 2.1;
uniform float grow_factor : hint_range(1.0, 3.0) = 1.45;
uniform float stream_count : hint_range(1.0, 12.0, 1.0) = 6.0;


float hash(float value) {
	return fract(sin(value * 91.3458 + 17.13) * 47453.5453);
}


void start() {
	float id = float(NUMBER) + 1.0;
	float random_x = hash(id * 1.17) * 2.0 - 1.0;
	float random_z = hash(id * 2.43) * 2.0 - 1.0;
	float base_scale = mix(0.55, 1.0, hash(id * 4.91));
	float stream_id = floor(hash(id * 5.63) * stream_count);
	float stream_angle = (stream_id / stream_count) * 6.283185 + 0.31;
	vec2 vent_center = vec2(cos(stream_angle) * emitter_extents.x, sin(stream_angle) * emitter_extents.z) * 0.58;
	vec2 vent_jitter = vec2(random_x, random_z) * 0.48;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = vec3(vent_center.x + vent_jitter.x, hash(id * 7.31) * emitter_extents.y, vent_center.y + vent_jitter.y);
	VELOCITY = vec3(0.0, rise_speed * mix(0.78, 1.22, hash(id * 3.77)), 0.0);
	CUSTOM = vec4(hash(id * 8.21) * 6.283185, base_scale, 0.0, 0.0);
}


void process() {
	CUSTOM.z = clamp(CUSTOM.z + DELTA / max(LIFETIME, 0.001), 0.0, 1.0);
	float phase = TIME * wave_frequency + CUSTOM.x;
	// A pair of phase-offset sine waves creates a small helical current while
	// the positive Y velocity performs the main buoyant rise.
	VELOCITY.x = sin(phase) * wave_amplitude;
	VELOCITY.z = cos(phase * 0.83) * wave_amplitude;
	float current_scale = CUSTOM.y * mix(1.0, grow_factor, CUSTOM.z);
	TRANSFORM[0].xyz = normalize(TRANSFORM[0].xyz) * current_scale;
	TRANSFORM[1].xyz = normalize(TRANSFORM[1].xyz) * current_scale;
	TRANSFORM[2].xyz = normalize(TRANSFORM[2].xyz) * current_scale;
	COLOR = vec4(0.72, 0.94, 1.0, mix(0.28, 0.06, CUSTOM.z));
}
