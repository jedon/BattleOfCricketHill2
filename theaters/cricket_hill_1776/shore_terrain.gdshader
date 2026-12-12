shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Transvoxel seam fix (required when CUSTOM0 is present; harmless on VoxelTerrain).
uniform int u_transition_mask;

uniform float uv_scale : hint_range(0.02, 1.2) = 0.55;
uniform float top_sharpness : hint_range(0.01, 0.5) = 0.12;
uniform float sand_height_start = -0.2;
uniform float sand_height_end = 1.6;
uniform vec3 grass_color_a : source_color = vec3(0.22, 0.38, 0.14);
uniform vec3 grass_color_b : source_color = vec3(0.36, 0.50, 0.18);
uniform vec3 dirt_color_a : source_color = vec3(0.32, 0.22, 0.14);
uniform vec3 dirt_color_b : source_color = vec3(0.46, 0.32, 0.20);
uniform vec3 sand_color_a : source_color = vec3(0.52, 0.46, 0.30);
uniform vec3 sand_color_b : source_color = vec3(0.60, 0.53, 0.36);
uniform float roughness_grass : hint_range(0.0, 1.0) = 0.94;
uniform float roughness_dirt : hint_range(0.0, 1.0) = 0.97;
uniform float texture_strength : hint_range(0.0, 1.0) = 0.85;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float get_transvoxel_secondary_factor(int idata) {
	int transition_mask = u_transition_mask & 0xff;
	int cell_border_mask = (idata >> 8) & 0xff;
	int vertex_border_mask = idata & 0xff;
	int m = transition_mask & cell_border_mask;
	float t = float(m != 0);
	t *= float((vertex_border_mask & ~transition_mask) == 0);
	return t;
}

vec3 get_transvoxel_position(vec3 vertex_pos, vec4 fdata) {
	int idata = floatBitsToInt(fdata.a);
	float secondary_factor = get_transvoxel_secondary_factor(idata);
	vec3 secondary_pos = fdata.rgb;
	vec3 pos = mix(vertex_pos, secondary_pos, secondary_factor);
	int itransition = (idata >> 16) & 0xff;
	float transition_cull = float(itransition == 0 || (itransition & u_transition_mask) != 0);
	pos *= transition_cull;
	return pos;
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * value_noise(p);
		p = p * 2.07 + vec3(1.7, 3.1, 2.3);
		a *= 0.5;
	}
	return v;
}

// Cheap triplanar "grain" so flats aren't plastic-smooth.
float surface_grain(vec3 p, vec3 n) {
	vec3 b = abs(n);
	b = b / (b.x + b.y + b.z + 1e-5);
	float gx = fbm(vec3(p.y, p.z, 0.0) * 3.4);
	float gy = fbm(vec3(p.x, p.z, 2.0) * 3.4);
	float gz = fbm(vec3(p.x, p.y, 4.0) * 3.4);
	return gx * b.x + gy * b.y + gz * b.z;
}

void vertex() {
	VERTEX = get_transvoxel_position(VERTEX, CUSTOM0);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 p = v_world_pos * uv_scale;

	float grit = fbm(p * 7.5);
	float patch = fbm(p * 1.8 + vec3(2.1, 0.0, 7.7));
	float fine = fbm(p * 22.0 + vec3(0.0, 5.0, 0.0));
	float micro = surface_grain(v_world_pos * 1.15, n);
	float mottling = mix(grit, fine, 0.55);
	mottling = mix(mottling, micro, 0.65);

	vec3 grass = mix(grass_color_a, grass_color_b, mottling);
	grass = mix(grass, grass * 0.72, patch * 0.7);
	// Dry thatch / clover flecks
	grass = mix(grass, grass * vec3(1.2, 1.08, 0.7), step(0.66, fine) * 0.28);

	vec3 dirt = mix(dirt_color_a, dirt_color_b, fine);
	dirt = mix(dirt, dirt * 0.78, grit * 0.45);
	dirt = mix(dirt, dirt * vec3(1.15, 0.95, 0.75), step(0.6, micro) * 0.3);

	vec3 sand = mix(sand_color_a, sand_color_b, grit);
	sand = mix(sand, sand * 0.88, fine * 0.5);

	float topness = smoothstep(0.5 - top_sharpness, 0.5 + top_sharpness, n.y);
	vec3 ground = mix(dirt, grass, topness);

	float sand_w = 1.0 - smoothstep(sand_height_start, sand_height_end, v_world_pos.y);
	sand_w *= smoothstep(0.15, 0.55, n.y);
	vec3 albedo = mix(ground, sand, clamp(sand_w, 0.0, 1.0));

	// Stronger contrast so footsteps / slopes read clearly.
	float tex = mix(0.58, 1.28, mottling);
	albedo *= mix(1.0, tex, texture_strength);

	float crease = 1.0 - abs(n.y);
	albedo *= 1.0 - crease * 0.28;
	// Subtle slope darkening for depth cues while walking.
	albedo *= mix(0.88, 1.05, topness);

	ALBEDO = albedo;
	ROUGHNESS = mix(roughness_dirt, roughness_grass, topness);
	ROUGHNESS = clamp(ROUGHNESS + (micro - 0.5) * 0.12, 0.7, 1.0);
	SPECULAR = 0.08;
}
