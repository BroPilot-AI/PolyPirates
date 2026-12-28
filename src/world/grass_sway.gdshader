shader_type spatial;
// Opaque twin of each grass mesh's own StandardMaterial3D (same texture, tint,
// roughness, specular, cull, diffuse/specular model) plus height-weighted wind
// sway and player push. Gust field and player global after 2Retr0/GodotGrass
// (MIT); re-derived, no code copied. Never write ALPHA: the layers' FADE_SELF
// visibility fade relies on the engine-provided ALPHA.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

// Published every frame by Weather.gd; declared in project.godot [shader_globals].
global uniform vec2 grass_wind;   // world XZ wind direction * eased strength (0.75-1.65)
global uniform vec3 grass_pusher; // player feet, world space

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap, repeat_enable;

const float REF_HEIGHT = 0.7;       // m above the ground plane that gets full bend (shin-high tufts)
const float SWAY_AMOUNT = 0.1;      // m of tip travel per unit wind strength
const float GUST_WAVELENGTH = 10.0; // m between gust crests
const float GUST_SPEED = 3.0;       // m/s that gust crests travel downwind
// Both rates complete whole cycles in the 3600 s shader TIME rollover, so the wrap
// never jumps the sway: gust (TAU/10)*3 rad/s = 1080 cycles, flutter 2865 cycles.
const float FLUTTER_RATE = TAU * 2865.0 / 3600.0; // rad/s (about 0.8 Hz)
const float PUSH_RADIUS = 0.9;      // m around the player's feet
const float PUSH_AMOUNT = 0.25;     // m of tip travel right at the player
const float PUSH_MAX_DROP = 1.5;    // m vertical gap beyond which push is off

void vertex() {
	// TIME is read here, not in a helper: with 3D upscaling Forward+ only draws a
	// static MultiMesh in the motion pass when vertex() itself reads TIME.
	float t = TIME;
	vec3 origin = MODEL_MATRIX[3].xyz; // per-tuft origin (node * instance)
	// VERTEX is world space (world_vertex_coords). Quadratic height mask above the
	// ground plane through the origin, tilted by the terrain slope PropScatter stores
	// in custom data: 0 at the soil line so roots stay planted on hillsides too, and
	// ~0.1 m ground cover barely moves.
	float ground = origin.y + dot(INSTANCE_CUSTOM.xy, VERTEX.xz - origin.xz);
	float h = clamp((VERTEX.y - ground) / REF_HEIGHT, 0.0, 1.0);
	float bend = h * h;
	vec2 dir = grass_wind / max(length(grass_wind), 1e-4);
	float k = TAU / GUST_WAVELENGTH;
	float gust = 0.5 + 0.5 * sin(dot(VERTEX.xz, dir) * k - t * k * GUST_SPEED);
	float flutter = sin(t * FLUTTER_RATE + dot(VERTEX.xz, vec2(1.7, 1.3)));
	vec2 offset = grass_wind * SWAY_AMOUNT * (0.8 * gust + 0.2 * flutter);
	vec2 away = VERTEX.xz - grass_pusher.xz;
	float d = max(length(away), 1e-3);
	float near = 1.0 - smoothstep(0.3 * PUSH_RADIUS, PUSH_RADIUS, d);
	near *= step(abs(origin.y - grass_pusher.y), PUSH_MAX_DROP);
	offset += away / d * near * PUSH_AMOUNT;
	VERTEX.xz += offset * bend;
}

void fragment() {
	ALBEDO = albedo.rgb * texture(texture_albedo, UV).rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
