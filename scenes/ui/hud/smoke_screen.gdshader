// Smoke over the whole screen (HUD SmokeScreen): drifting grey smoke, thicker at the edges.
// `amount` 1 = blind (almost nothing to see), 0 = clear; while it clears, thin spots open first.
shader_type canvas_item;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7778;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		value += weight * noise(p);
		p *= 2.03;
		weight *= 0.5;
	}
	return value;
}

void fragment() {
	vec2 p = UV * vec2(aspect, 1.0) * 2.6;
	float t = TIME * 0.22;
	float base = fbm(p + vec2(t, t * 0.55));
	float smoke = fbm(p * 1.6 - vec2(t * 0.7, -t * 0.35) + base * 1.5);
	float edge = clamp(length(UV - 0.5) * 1.6, 0.0, 1.0);
	// Thick parts stay longest when the smoke clears.
	float thick = smoke + edge * 0.35;
	float shown = smoothstep(1.0 - amount * 1.25, 1.25 - amount * 1.25, thick + 0.15);
	float alpha = shown * min(1.0, amount * 4.0) * clamp(0.82 + (smoke - 0.5) * 0.4 + edge * 0.12, 0.0, 0.97);
	vec3 colour = mix(vec3(0.36, 0.36, 0.39), vec3(0.72, 0.71, 0.69), smoke);
	COLOR = vec4(colour, alpha);
}
