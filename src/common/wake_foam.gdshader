shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

// UV.x runs from the stern (0) to the tail (1), UV.y across the wake.
varying vec3 world_position;
instance uniform float strength = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	// World-space noise keeps each foam patch in place while the ship sails on.
	float noise = value_noise(world_position.xz * 1.3 + TIME * 0.08) * 0.6;
	noise += value_noise(world_position.xz * 3.4 - TIME * 0.11) * 0.4;
	float arms = smoothstep(0.35, 0.75, across) * (1.0 - smoothstep(0.8, 1.0, across));
	float churn = (1.0 - smoothstep(0.0, 0.45, UV.x)) * (1.0 - smoothstep(0.35, 0.95, across));
	float density = max(arms, churn) * (1.0 - UV.x) * strength;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	ALBEDO = COLOR.rgb;
	ALPHA = smoothstep(1.0 - density, 1.35 - density, noise) * COLOR.a;
}
