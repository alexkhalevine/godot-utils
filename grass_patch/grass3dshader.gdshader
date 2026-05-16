shader_type spatial;
render_mode cull_disabled;

// ── Size & shape ──────────────────────────────────────────────────────────────
uniform float size_small : hint_range(0.1, 2.0) = 0.4;
uniform float size_large : hint_range(0.1, 2.0) = 0.9;
uniform float blade_bend : hint_range(0.0, 1.5) = 0.45;

// ── Color ─────────────────────────────────────────────────────────────────────
uniform vec3 color_small : source_color = vec3(0.18, 0.42, 0.10);
uniform vec3 color_large : source_color = vec3(0.38, 0.62, 0.15);

// ── Patch clumping ────────────────────────────────────────────────────────────
// Tune patch_scale to match zone size (maps are ~3840x2160 units)
uniform float patch_scale : hint_range(50.0, 2000.0) = 400.0;

// ── Wind ──────────────────────────────────────────────────────────────────────
uniform float wind_speed : hint_range(0.0, 3.0) = 0.6;
uniform float wind_strength : hint_range(0.0, 1.5) = 0.3;
uniform vec2 wind_direction = vec2(1.0, 0.4);

varying float bottom_to_top;  // 0 at base, 1 at tip
varying float patch_factor;   // 0..1 clump noise per instance
varying float v_wind;         // current wind intensity at this blade

// ── Inline value noise (no texture asset required) ────────────────────────────
float _hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float _noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_hash(i),                _hash(i + vec2(1.0, 0.0)), f.x),
		mix(_hash(i + vec2(0.0, 1.0)), _hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	// UV.y: 0 at tip, 1 at base (PlaneMesh FACE_Z convention)
	// If blades look inverted, swap to: bottom_to_top = UV.y
	bottom_to_top = 1.0 - UV.y;

	// Per-instance clump factor — constant across all vertices of one blade
	patch_factor = _noise(NODE_POSITION_WORLD.xz / patch_scale);

	// Blade lean: tip bends forward, base stays grounded
	VERTEX.z += blade_bend * pow(bottom_to_top, 2.0);

	// Slow wind sway — two offset sine waves for organic feel
	vec2 wdir = normalize(wind_direction);
	float wave = sin(TIME * wind_speed + NODE_POSITION_WORLD.x * 0.015 + NODE_POSITION_WORLD.z * 0.011)
			   + 0.35 * sin(TIME * wind_speed * 1.7 + NODE_POSITION_WORLD.z * 0.009);
	float sway = wave * wind_strength * pow(bottom_to_top, 2.0);
	v_wind = abs(wave) * bottom_to_top;
	VERTEX.x += wdir.x * sway;
	VERTEX.z += wdir.y * sway;

	// Scale: small blades in sparse patches, tall in dense clumps
	VERTEX *= mix(size_small, size_large, patch_factor);
}

void fragment() {
	// Fix backface normals when cull_disabled is active with custom normals
	if (!FRONT_FACING) NORMAL = -NORMAL;

	ALBEDO = mix(color_small, color_large, patch_factor);

	// Self-shadowing: dark base, bright tip (matches real grass occlusion)
	AO = bottom_to_top;
	AO_LIGHT_AFFECT = 1.0;

	// Bend normals upward at tip so specular highlights appear correctly
	NORMAL = mix(NORMAL, vec3(0.0, 1.0, 0.0), bottom_to_top);

	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	// Translucency: light passes through thin blades
	BACKLIGHT = ALBEDO * 0.25;
}
