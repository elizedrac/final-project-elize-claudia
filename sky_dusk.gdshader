shader_type sky;
// Dreamy dusk sky: purple-to-orange gradient, twinkling stars, drifting
// aurora ribbons and a glowing moon. All colors and amounts are uniforms,
// so they can be tweaked in the Inspector (WorldEnvironment > Environment >
// Sky > Sky Material > Shader Parameters).

group_uniforms Gradient;
uniform vec3 zenith_color : source_color = vec3(0.04, 0.02, 0.14);
uniform vec3 mid_color : source_color = vec3(0.30, 0.10, 0.42);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.42, 0.36);
uniform vec3 ground_color : source_color = vec3(0.07, 0.03, 0.11);
uniform float horizon_glow : hint_range(0.0, 1.0) = 0.35;

group_uniforms Stars;
uniform float star_amount : hint_range(0.0, 1.0) = 0.5;
uniform float star_brightness : hint_range(0.0, 4.0) = 1.6;

group_uniforms Aurora;
uniform vec3 aurora_color_low : source_color = vec3(0.15, 1.0, 0.7);
uniform vec3 aurora_color_high : source_color = vec3(0.55, 0.3, 1.0);
uniform float aurora_strength : hint_range(0.0, 2.0) = 0.7;
uniform float aurora_speed : hint_range(0.0, 1.0) = 0.15;

group_uniforms Moon;
uniform vec3 moon_direction = vec3(-0.35, 0.32, -0.88);
uniform vec3 moon_color : source_color = vec3(1.0, 0.88, 0.95);
uniform float moon_size : hint_range(0.01, 0.3) = 0.09;
uniform float moon_glow : hint_range(0.0, 2.0) = 0.6;


float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}


void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;

	// Gradient: ground -> horizon -> mid -> zenith.
	vec3 col;
	if (y >= 0.0) {
		float t = sqrt(y);
		col = mix(horizon_color, mid_color, smoothstep(0.0, 0.45, t));
		col = mix(col, zenith_color, smoothstep(0.35, 1.0, t));
	} else {
		col = mix(horizon_color * 0.55, ground_color, smoothstep(0.0, 0.2, -y));
	}
	col += horizon_color * horizon_glow * exp(-abs(y) * 14.0);

	// Moon: soft disc with a crater-ish texture and a wide glow.
	vec3 md = normalize(moon_direction);
	float c = dot(d, md);
	float disc = smoothstep(cos(moon_size), cos(moon_size * 0.92), c);
	float craters = 0.85 + 0.15 * noise((d - md).xy * 60.0);
	col = mix(col, moon_color * craters * 0.95, disc);
	col += moon_color * moon_glow * pow(max(c, 0.0), 60.0) * 0.35;
	col += moon_color * moon_glow * pow(max(c, 0.0), 8.0) * 0.08;

	// Stars and aurora are skipped when Godot bakes the lighting cubemap,
	// which keeps reflections cheap and stable.
	if (!AT_CUBEMAP_PASS && y > 0.0) {
		// Stars: random points on a grid wrapped around the sky.
		vec3 sp = d * 160.0;
		vec3 cell = floor(sp);
		float h = hash3(cell);
		float is_star = step(1.0 - 0.03 * star_amount, h);
		float r = length(fract(sp) - 0.5);
		float twinkle = 0.55 + 0.45 * sin(TIME * (1.5 + h * 3.0) + h * 90.0);
		float fade = smoothstep(0.04, 0.35, y) * (1.0 - disc);
		col += is_star * smoothstep(0.22, 0.0, r) * twinkle * fade * star_brightness;

		// Aurora: wavy ribbons projected onto a plane overhead.
		vec2 uv = d.xz / (y + 0.2);
		float tm = TIME * aurora_speed;
		float wave = uv.x * 0.9 + noise(uv * 0.6 + vec2(tm, -tm * 0.7)) * 3.5 + tm;
		float band = sin(wave) * 0.5 + 0.5;
		float ribbon = pow(band, 6.0);
		float streaks = 0.55 + 0.45 * noise(vec2(uv.x * 10.0 + uv.y * 4.0, tm * 3.0));
		float height = smoothstep(0.08, 0.3, y) * smoothstep(0.95, 0.45, y);
		vec3 aurora = mix(aurora_color_low, aurora_color_high, smoothstep(0.15, 0.7, y));
		col += aurora * ribbon * streaks * height * aurora_strength;
	}

	COLOR = col;
}
