shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

group_uniforms color;
uniform vec3 shallow_color : source_color = vec3(0.045, 0.86, 0.75);
uniform vec3 mid_color : source_color = vec3(0.02, 0.47, 0.64);
uniform vec3 deep_color : source_color = vec3(0.004, 0.1, 0.155);
uniform vec3 reflection_color : source_color = vec3(0.34, 0.76, 0.96);
uniform vec3 foam_color : source_color = vec3(0.9, 0.98, 1.0);
uniform vec3 storm_color : source_color = vec3(0.075, 0.16, 0.185);

// Set by AtmosphereDirector: 0 = clear sky, 1 = full storm; 0 = night, 1 = noon.
uniform float storm : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float daylight : hint_range(0.0, 1.0, 0.01) = 1.0;

group_uniforms waves;
uniform float wave_height : hint_range(0.0, 2.0, 0.01) = 0.52;
uniform float wave_speed : hint_range(0.0, 3.0, 0.01) = 0.72;
// Whole-sea height in a full storm. The haven pier is walked at 1.25 m, so the
// highest crest (wave_height * storm_swell) has to stay below that.
uniform float storm_swell : hint_range(1.0, 2.0, 0.01) = 1.7;
// 64 looping frames of a simulated sea: slope in RG, height in B, breaking foam in A.
uniform sampler2DArray wave_frames : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wave_steepness : hint_range(0.0, 1.0, 0.01) = 0.46;
// Swell flattens with distance from the camera. Ocean.gd keeps the camera in
// the centre tile, so its undivided skirt tiles start at least
// inner_rings * plane_size (200 m) away: fade_end must stay below that or the
// displaced fine grid cracks against the flat skirt.
uniform float wave_fade_start : hint_range(0.0, 400.0, 1.0) = 140.0;
uniform float wave_fade_end : hint_range(0.0, 400.0, 1.0) = 190.0;
// Middle (x, z) and half length of the hulls nearest the camera; set by Ocean.gd.
const int MAX_CALM_SPOTS = 8;
uniform vec3 calm_spots[MAX_CALM_SPOTS];
uniform int calm_spot_count = 0;
// The waterline each of those hulls rides at: height in the middle, rise per metre along x and z.
uniform vec3 calm_waterlines[MAX_CALM_SPOTS];
// Seconds the waves have been running; Ocean.gd reads the same waves for the ships.
uniform float sea_time = 0.0;
// Micro ripples (~2 m) go sub-pixel past ~100 m and alias into moire rings;
// fade them out and widen the sun path instead, standing in for the ripples
// a pixel can no longer resolve.
uniform float micro_fade_start : hint_range(0.0, 600.0, 1.0) = 35.0;
uniform float micro_fade_end : hint_range(0.0, 600.0, 1.0) = 160.0;
uniform float glitter_far_tightness_scale : hint_range(0.02, 1.0, 0.01) = 0.15;

group_uniforms optics;
uniform float refraction_strength : hint_range(0.0, 0.08, 0.001) = 0.022;
uniform float absorption_distance : hint_range(0.5, 30.0, 0.1) = 4.8;
uniform float shallow_visibility : hint_range(0.0, 1.0, 0.01) = 0.74;
uniform float optical_density : hint_range(0.1, 4.0, 0.05) = 2.2;
uniform float fresnel_power : hint_range(1.0, 10.0, 0.1) = 4.5;
uniform float shore_foam_width : hint_range(0.1, 5.0, 0.05) = 1.35;
// The swimming captain: place and reach. Shore foam would paint a body near the surface white.
uniform vec4 swimmer = vec4(0.0);
uniform float foam_noise_scale : hint_range(0.05, 2.0, 0.01) = 0.55;
uniform float shore_surge_speed : hint_range(0.0, 4.0, 0.05) = 1.1;

group_uniforms reflections;
uniform float ssr_strength : hint_range(0.0, 1.0, 0.01) = 0.52;
uniform float ssr_step : hint_range(0.25, 3.0, 0.05) = 0.85;
uniform float ssr_max_distance : hint_range(0.0, 50.0, 0.5) = 18.0;
uniform float ssr_thickness : hint_range(0.1, 5.0, 0.05) = 1.4;

group_uniforms glitter;
// Continuous specular path from the viewer toward each sky light. Replaces the
// default GGX ping, whose alignment with only two micro-wave directions was the
// cause of sparkle firing in isolated patches instead of along the sun path.
uniform float glitter_path_strength : hint_range(0.0, 4.0, 0.01) = 0.9;
uniform float glitter_path_tightness : hint_range(8.0, 1200.0, 1.0) = 300.0;
uniform float glitter_path_stretch : hint_range(0.0, 0.95, 0.01) = 0.72;
// Stochastic glint pins layered on the path: world-space cells with jittered
// normals and per-cell twinkle phase. HDR strength intentionally exceeds 1.0 so
// the Forward+ glow pass blooms individual pins into visible shimmer.
uniform float sparkle_strength : hint_range(0.0, 12.0, 0.05) = 3.2;
uniform float sparkle_density : hint_range(0.2, 12.0, 0.05) = 2.6;
uniform float sparkle_spread : hint_range(0.0, 1.2, 0.01) = 0.42;
uniform float sparkle_threshold : hint_range(0.5, 0.999, 0.001) = 0.965;
// Radius on a 720-pixel-high picture; scales with the window.
uniform float sparkle_pixels : hint_range(0.5, 6.0, 0.05) = 1.5;
uniform float sparkle_twinkle_speed : hint_range(0.0, 10.0, 0.05) = 2.3;
uniform float sparkle_view_distance : hint_range(10.0, 600.0, 1.0) = 180.0;

varying vec3 world_position;
// Worked out once in fragment() and read again by light().
varying vec3 surface_normal_world;
varying vec4 world_to_pixels;
varying float glint_radius;


vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}


float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash22(cell).x;
	float b = hash22(cell + vec2(1.0, 0.0)).x;
	float c = hash22(cell + vec2(0.0, 1.0)).x;
	float d = hash22(cell + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Two octaves drifting different ways: lacy foam that never lines up into bars.
float foam_noise(vec2 p, float t) {
	float n = value_noise(p * foam_noise_scale + vec2(t * 0.11, t * 0.07)) * 0.62;
	n += value_noise(p * foam_noise_scale * 2.7 - vec2(t * 0.09, -t * 0.13)) * 0.38;
	return n;
}

const float FRAME_COUNT = 64.0;
const float LOOP_SECONDS = 12.8;
const float LOOP_TILE = 45.0; // metres at which the loop plays at natural speed

// One patch of sea at the given size in metres, turned by an angle. Bigger waves
// roll more slowly. Returns world slope (x, z), height and foam.
vec4 sea_patch(vec2 p, float tile, float angle) {
	vec2 axis = vec2(cos(angle), sin(angle));
	vec2 uv = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x))) / tile;
	float frame = fract(sea_time / LOOP_SECONDS * sqrt(LOOP_TILE / tile) + angle) * FRAME_COUNT;
	float first = floor(frame);
	vec4 wave = mix(texture(wave_frames, vec3(uv, first)),
		texture(wave_frames, vec3(uv, mod(first + 1.0, FRAME_COUNT))), frame - first);
	wave.xyz = wave.xyz * 2.0 - 1.0;
	wave.xy = axis * wave.x + vec2(-axis.y, axis.x) * wave.y;
	return wave;
}


float micro_detail(vec3 world_pos, vec3 camera_world) {
	return 1.0 - smoothstep(micro_fade_start, micro_fade_end, distance(world_pos, camera_world));
}


vec3 reconstruct_view_position(vec2 uv, float depth, mat4 inverse_projection) {
	vec4 position = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return position.xyz / max(position.w, 0.00001);
}


vec2 project_view_position(vec3 position, mat4 projection) {
	vec4 clip_position = projection * vec4(position, 1.0);
	return clip_position.xy / clip_position.w * 0.5 + 0.5;
}


float reflection_edge_fade(vec2 uv) {
	vec2 edge = 4.0 * uv * (1.0 - uv);
	return smoothstep(0.0, 0.24, edge.x * edge.y);
}


vec4 trace_screen_reflection(
		vec3 surface_position,
		vec3 normal_view,
		vec3 view_direction,
		vec2 starting_uv,
		mat4 projection,
		mat4 inverse_projection) {
	if (ssr_max_distance <= 0.0) {
		return vec4(0.0);
	}
	vec3 ray_direction = normalize(reflect(-view_direction, normal_view));
	vec3 ray_position = surface_position + ray_direction * ssr_step;
	vec2 hit_uv = starting_uv;
	float hit = 0.0;
	for (float travel = 0.0; travel < ssr_max_distance; travel += ssr_step) {
		hit_uv = project_view_position(ray_position, projection);
		if (hit_uv.x <= 0.001 || hit_uv.x >= 0.999 || hit_uv.y <= 0.001 || hit_uv.y >= 0.999) {
			break;
		}
		float sample_depth = texture(depth_texture, hit_uv).r;
		vec3 scene_position = reconstruct_view_position(hit_uv, sample_depth, inverse_projection);
		float depth_delta = scene_position.z - ray_position.z;
		if (depth_delta >= 0.0 && depth_delta < ssr_thickness) {
			hit = 1.0;
			break;
		}
		ray_position += ray_direction * ssr_step;
	}
	vec3 reflected_scene = textureLod(screen_texture, hit_uv, 0.0).rgb;
	return vec4(reflected_scene, hit * reflection_edge_fade(hit_uv));
}


void vertex() {
	vec3 world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world_vertex.xz;
	vec4 long_waves = sea_patch(p, 190.0, 0.4);
	vec4 waves = sea_patch(p, 67.0, 2.3);
	float h = clamp(long_waves.z * 0.8 + waves.z * 0.55, -1.0, 1.0);

	float swell = wave_height * mix(1.0, storm_swell, storm) * (1.0 - smoothstep(
		wave_fade_start, wave_fade_end, distance(world_vertex.xz, CAMERA_POSITION_WORLD.xz)));
	// Decks lie close to the water, so crests at a ship sink to the waterline she
	// rides at. The normals keep the full wave, so this does not show as a disc.
	float rise = h * swell;
	for (int i = 0; i < calm_spot_count; i++) {
		vec3 spot = calm_spots[i];
		float crest = max(rise - calm_waterlines[i].x - dot(calm_waterlines[i].yz, p - spot.xy), 0.0);
		rise -= crest * (1.0 - smoothstep(spot.z, spot.z * 2.0, distance(p, spot.xy)));
	}
	VERTEX.y += rise;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	float t = TIME * wave_speed;
	vec2 p = world_position.xz;
	vec4 long_waves = sea_patch(p, 190.0, 0.4);
	vec4 waves = sea_patch(p, 67.0, 2.3);
	vec4 chop = sea_patch(p, 13.0, 4.4);
	vec2 slope = (long_waves.xy * 0.7 + waves.xy + chop.xy) * wave_steepness * (1.0 + storm * 0.6);
	surface_normal_world = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(surface_normal_world, 0.0)).xyz);
	// The far side of a wave is never seen. Lean such normals back towards the viewer,
	// or whole patches turn into one flat reflection with an outline around them.
	float towards = dot(NORMAL, VIEW);
	NORMAL = normalize(NORMAL + VIEW * (0.5 * sqrt(towards * towards + 0.04) - 0.5 * towards));
	vec2 across = dFdx(p);
	vec2 down = dFdy(p);
	float area = across.x * down.y - across.y * down.x;
	area = abs(area) < 1e-7 ? 1e-7 : area;
	world_to_pixels = vec4(down.y, -across.y, -down.x, across.x) / area;
	glint_radius = sparkle_pixels * VIEWPORT_SIZE.y / 720.0;

	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	scene_view.xyz /= max(scene_view.w, 0.00001);
	float scene_depth = -scene_view.z;
	float surface_depth = -VERTEX.z;
	float water_column = max(scene_depth - surface_depth, 0.0);
	float depth_mix = clamp(water_column / absorption_distance, 0.0, 1.0);

	vec2 refract_offset = NORMAL.xy * refraction_strength * clamp(water_column, 0.0, 2.5);
	vec2 refract_uv = clamp(SCREEN_UV + refract_offset, vec2(0.002), vec2(0.998));
	vec3 refracted_scene = textureLod(screen_texture, refract_uv, clamp(water_column * 0.8, 0.0, 4.0)).rgb;

	vec3 water_tint = mix(shallow_color, mid_color, smoothstep(0.0, 0.42, depth_mix));
	water_tint = mix(water_tint, storm_color * 1.6, storm * 0.55);
	// Light comes through the top of a wave, and wide patches of wind-ruffled water
	// break up the open sea all the way to the horizon.
	float crest = long_waves.z * 0.7 + waves.z * 0.7 + chop.z * 0.6;
	float patches = value_noise(p * 0.009 + t * 0.012) * 0.75 + foam_noise(p * 0.12, t) * 0.25;
	vec3 open_water = mix(deep_color, mid_color,
		clamp(0.3 * smoothstep(0.1, 1.2, crest) + 0.22 * (patches - 0.4), 0.0, 1.0));
	// Daylight still scatters through deep water under cloud cover.
	// Leave shallow visibility, foam, swell and the night palette unchanged.
	vec3 storm_water = storm_color * (1.0 + 1.25 * daylight);
	open_water = mix(open_water, storm_water * (0.65 + 0.5 * patches + 0.35 * max(crest, 0.0)), storm * 0.85);
	float night_dim = mix(0.6, 1.0, max(daylight, storm));
	water_tint = mix(water_tint, open_water, smoothstep(0.38, 1.0, depth_mix)) * night_dim;
	// Clear Caribbean shallows reveal the sand and an occasional fish. Color and
	// detail disappear quickly below that layer, avoiding an aquarium-like ocean.
	// Preserve the bright beach shelf while preventing deep coral, schools and
	// caustic planes from reading through the surface like floating props.
	float shallow_column_visibility = 1.0 - smoothstep(0.65, 2.2, water_column);
	float transmission = exp(-water_column * optical_density) * shallow_visibility
		* shallow_column_visibility;
	vec3 color_out = mix(water_tint, refracted_scene, transmission);

	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, fresnel_power);
	vec3 sky_reflection = mix(reflection_color, storm_color * 2.2, storm * 0.8) * night_dim;
	color_out = mix(color_out, sky_reflection, fresnel * 0.3);
	vec4 screen_reflection = trace_screen_reflection(
		VERTEX, NORMAL, VIEW, SCREEN_UV, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	color_out = mix(color_out, screen_reflection.rgb, screen_reflection.a * ssr_strength * (0.22 + fresnel * 0.78));

	float foam_breakup = foam_noise(p, t);
	float shore = 1.0 - smoothstep(0.05, shore_foam_width, water_column);
	vec3 below = (INV_VIEW_MATRIX * vec4(scene_view.xyz, 1.0)).xyz;
	shore *= smoothstep(swimmer.w * 0.8, swimmer.w + 0.01, distance(below, swimmer.xyz));
	// The surge runs along the depth contours, so foam laps along every beach
	// instead of striping across it at one world angle. Noise above the
	// shrinking threshold leaves a solid waterline edge and lace further out.
	float surge = 0.5 + 0.5 * sin(TIME * shore_surge_speed - water_column * 4.5);
	float coverage = shore * (0.55 + 0.45 * surge);
	float shore_foam = smoothstep(1.0 - coverage, 1.22 - coverage, foam_breakup) * shore;
	// Whitecaps gather where the simulated sea breaks. The ridges of its smallest
	// waves form a net, which tears each patch into lace that thins towards the edge.
	float breaking = long_waves.a * 0.5 + waves.a * 0.8 + chop.a * 0.25;
	float cap = smoothstep(mix(0.4, 0.1, storm), mix(0.9, 0.6, storm), breaking);
	float net = 0.5 + sea_patch(p, 7.0, 1.3).z * 0.3 + sea_patch(p, 2.3, 3.1).z * 0.3;
	float crest_foam = smoothstep(0.72 - cap * 0.22, 0.86 - cap * 0.22, net) * smoothstep(0.0, 0.2, cap);
	float foam = clamp(shore_foam + crest_foam * mix(0.55, 0.85, storm), 0.0, 1.0);
	color_out = mix(color_out, foam_color, foam * 0.88);

	ALBEDO = color_out;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.17, 0.055, fresnel);
	SPECULAR = 0.92;
	EMISSION = (foam_color * foam * 0.2 + sky_reflection * fresnel * 0.035) * daylight * (1.0 - storm * 0.6);
	// Alpha follows the actual water column, not the palette blend. This lets a
	// hand-deep shoreline stay translucent while fully masking deep sea life.
	float depth_opacity = mix(0.53, 1.0, smoothstep(0.08, 1.0, water_column));
	ALPHA = clamp(depth_opacity + fresnel * 0.08 + foam * 0.18, 0.52, 1.0);
}


void light() {
	vec3 light_world = normalize(mat3(INV_VIEW_MATRIX) * LIGHT);
	vec3 view_world = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	float detail = micro_detail(world_position, INV_VIEW_MATRIX[3].xyz);
	vec3 n = surface_normal_world;

	float ndl = clamp(dot(n, light_world), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * ndl * 0.31831;

	// Glitter belongs to sky lights; fade it out as a light sinks to the horizon
	// so dawn/dusk shimmer dies with the sun instead of popping off.
	float sky_fade = smoothstep(-0.04, 0.14, light_world.y);

	vec3 h = normalize(view_world + light_world);
	// Elongate the highlight along the light's azimuth so the bright band runs
	// from the viewer toward the sun the way a real sea path does.
	vec3 h_path = h;
	float az_len = length(light_world.xz);
	if (az_len > 0.001) {
		vec2 az = light_world.xz / az_len;
		h_path.xz -= az * dot(h.xz, az) * glitter_path_stretch;
		h_path = normalize(h_path);
	}
	float path_ndh = clamp(dot(n, h_path), 0.0, 1.0);
	// A wider lobe carries the same energy, so its peak drops by the same factor.
	float path_scale = mix(glitter_far_tightness_scale, 0.4, detail);
	// Close to the camera only the separate glints show; a smooth band there reads as haze.
	float path = pow(path_ndh, glitter_path_tightness * path_scale) * path_scale * (1.0 - 0.9 * detail);

	float facing = clamp(dot(n, view_world), 0.0, 1.0);
	float grazing = pow(1.0 - facing, 2.0);

	// Two glint layers: fine near-field pins and coarser mid-field flashes, each a
	// round point of a fixed size on screen, set at random inside its world cell.
	// Pins fade with distance; the continuous path term carries the horizon.
	float dist = length(world_position - INV_VIEW_MATRIX[3].xyz);
	float pin_fade = 1.0 - smoothstep(sparkle_view_distance * 0.4, sparkle_view_distance, dist);
	float pins = 0.0;
	if (pin_fade > 0.001) {
		mat2 to_pixels = mat2(world_to_pixels.xy, world_to_pixels.zw);
		for (int layer = 0; layer < 2; layer++) {
			float cell_scale = sparkle_density * (layer == 0 ? 1.0 : 0.37);
			vec2 cell = floor(world_position.xz * cell_scale);
			vec2 rnd = hash22(cell + float(layer) * 17.17);
			vec2 centre = (cell + 0.25 + 0.5 * hash22(cell + 71.3)) / cell_scale;
			float pixels = length(to_pixels * (world_position.xz - centre));
			float point = 1.0 - smoothstep(glint_radius * 0.35, glint_radius, pixels);
			float twinkle = sin(
				TIME * sparkle_twinkle_speed * (0.55 + rnd.y * 0.9) + rnd.x * 6.28318);
			vec3 jitter_n = normalize(n + vec3(rnd.x - 0.5, 0.0, rnd.y - 0.5) * sparkle_spread);
			float pin_ndh = clamp(dot(jitter_n, h), 0.0, 1.0);
			pins += smoothstep(sparkle_threshold, 1.0, pin_ndh) * point * max(twinkle, 0.0);
		}
	}

	float glitter = (path * glitter_path_strength + pins * sparkle_strength * pin_fade)
		* grazing * sky_fade * (1.0 - storm * 0.9);
	if (sky_fade > 0.0) {
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * glitter;
	}
}
