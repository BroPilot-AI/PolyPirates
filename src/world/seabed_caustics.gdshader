shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// Two independent seamless Simplex noise fields are supplied by
// UnderwaterMicroDetails.gd. Their different rotations and scroll velocities
// keep the pattern from reading as a translated texture.
uniform sampler2D noise_primary : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_secondary : repeat_enable, filter_linear_mipmap;
uniform vec3 caustic_color : source_color = vec3(0.42, 0.92, 1.0);
uniform float caustic_scale : hint_range(0.02, 1.0, 0.01) = 0.18;
uniform float caustic_speed : hint_range(0.0, 3.0, 0.01) = 0.32;
uniform float caustic_sharpness : hint_range(1.0, 12.0, 0.1) = 5.5;
uniform float brightness_intensity : hint_range(0.0, 8.0, 0.05) = 0.9;
uniform float edge_softness : hint_range(0.0, 0.5, 0.01) = 0.16;
uniform float surface_height = 0.0;

varying vec3 world_position;


mat2 rotate_2d(float angle) {
	float cosine = cos(angle);
	float sine = sin(angle);
	return mat2(vec2(cosine, -sine), vec2(sine, cosine));
}


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	vec2 world_uv = world_position.xz * caustic_scale;
	vec2 primary_uv = rotate_2d(0.34) * world_uv
		+ vec2(0.071, 0.037) * TIME * caustic_speed;
	vec2 secondary_uv = rotate_2d(-0.71) * world_uv * 1.37
		+ vec2(-0.043, 0.083) * TIME * caustic_speed * 0.73;

	float primary = texture(noise_primary, primary_uv).r;
	float secondary = texture(noise_secondary, secondary_uv).r;
	// Intersecting noise ridges approximate the bright focal curves created
	// where moving surface-wave lenses concentrate sunlight.
	float ridge_a = 1.0 - abs(primary * 2.0 - 1.0);
	float ridge_b = 1.0 - abs(secondary * 2.0 - 1.0);
	float concentrated_light = pow(clamp(ridge_a * ridge_b, 0.0, 1.0), caustic_sharpness);

	vec2 centered = abs(UV * 2.0 - 1.0);
	float edge_fade = 1.0 - smoothstep(1.0 - edge_softness, 1.0, max(centered.x, centered.y));
	// Additive emissive geometry can otherwise bleed through Godot's transparent
	// ocean pass and resemble cyan coral floating on the surface. Caustics are an
	// underwater camera detail; fade them completely as the camera breaches.
	float underwater_view = 1.0 - smoothstep(
		surface_height - 0.25,
		surface_height + 0.05,
		CAMERA_POSITION_WORLD.y
	);
	float light_energy = concentrated_light * brightness_intensity * edge_fade * underwater_view;
	ALBEDO = caustic_color;
	EMISSION = caustic_color * light_energy;
	ALPHA = clamp(light_energy * 0.55, 0.0, 0.82);
}
