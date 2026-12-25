// What is above the walls of the dungeon (DungeonSky): a big dome around the camera, painted in
// chunky pixels like the rest of the game. Every value comes from data/floors.json "skies".
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 horizon : source_color = vec3(0.1);
uniform vec3 zenith : source_color = vec3(0.02);
// 0 = nothing, 1 = stalactites hanging down, 2 = tree tops, 3 = mountains.
uniform int shape = 0;
uniform vec3 shape_color : source_color = vec3(0.05);
uniform float stars = 0.0;
uniform float moon = 0.0;
uniform float clouds = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.3);
uniform float aurora = 0.0;
uniform float glints = 0.0;
uniform vec3 glint_color : source_color = vec3(1.0, 0.7, 0.3);
// Darker scenes (night, a dark room, a boss scene) darken the sky with them.
uniform float dim = 1.0;

// Painted pixels around the whole horizon and per degree of height.
const float ACROSS = 720.0;
const float PER_DEGREE = 2.0;

varying vec3 direction;

void vertex() {
	direction = VERTEX;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// `i` counted around the horizon (0 .. count - 1). Not mod(): on some graphics cards mod(14, 14)
// is 14, that showed as a seam in the clouds.
float lap(float i, float count) {
	return i - count * floor((i + 0.5) / count);
}

// Smooth noise that closes around the horizon: `x` 0..1 = once around, `count` bumps.
float around(float x, float count, float y) {
	float at = x * count;
	float i = floor(at);
	float f = smoothstep(0.0, 1.0, at - i);
	float row = floor(y);
	float g = smoothstep(0.0, 1.0, y - row);
	float low = mix(hash(vec2(lap(i, count), row)), hash(vec2(lap(i + 1.0, count), row)), f);
	float high = mix(hash(vec2(lap(i, count), row + 1.0)), hash(vec2(lap(i + 1.0, count), row + 1.0)), f);
	return mix(low, high, g);
}

// One row of spikes: how far (0..1) the spike at `x` reaches; `sharp` = how pointed.
float spikes(float x, float count, float seed, float sharp) {
	float best = 0.0;
	float at = x * count;
	for (float k = -1.0; k <= 1.0; k += 1.0) {
		float i = floor(at) + k;
		float id = lap(i, count);
		float middle = i + 0.2 + 0.6 * hash(vec2(id, seed));
		float wide = 0.45 + 0.55 * hash(vec2(id, seed + 7.0));
		float tall = 0.3 + 0.7 * hash(vec2(id, seed + 13.0));
		best = max(best, tall * pow(max(0.0, 1.0 - abs(at - middle) / wide), sharp));
	}
	return best;
}

void fragment() {
	vec3 d = normalize(direction);
	// Everything below works on whole painted pixels.
	float x = (floor((atan(d.x, d.z) / TAU + 0.5) * ACROSS) + 0.5) / ACROSS;
	float up = (floor(degrees(asin(clamp(d.y, -1.0, 1.0))) * PER_DEGREE) + 0.5) / PER_DEGREE;
	vec2 cell = vec2(floor(x * ACROSS), floor(up * PER_DEGREE));

	// Colour from the horizon up, in a few steps.
	float height = clamp(up / 65.0, 0.0, 1.0);
	height = floor(height * 14.0 + hash(cell) * 0.8) / 14.0;
	vec3 color = mix(horizon, zenith, clamp(height * 1.25, 0.0, 1.0));

	if (stars > 0.0) {
		float roll = hash(cell + 3.0);
		if (roll > 1.0 - 0.006 * stars && up < 75.0) {
			float twinkle = 0.55 + 0.45 * sin(TIME * (0.6 + 2.0 * hash(cell + 9.0)) + roll * 900.0);
			color += vec3(0.75, 0.8, 0.95) * twinkle * smoothstep(8.0, 30.0, up);
		}
	}
	if (aurora > 0.0) {
		// Two waving curtains, brighter at their lower edge.
		for (float k = 0.0; k < 2.0; k += 1.0) {
			float edge = 24.0 + k * 9.0 + 7.0 * sin(x * TAU * (2.0 + k) + TIME * 0.12 + k * 2.0) + 3.0 * sin(x * TAU * 7.0 - TIME * 0.2);
			float above = (up - edge) / 20.0;
			if (above > 0.0 && above < 1.0) {
				float folds = 0.45 + 0.55 * around(x, 90.0, TIME * 0.35 + k * 5.0);
				float light = floor((1.0 - above) * folds * 6.0) / 6.0;
				color += mix(vec3(0.1, 0.55, 0.4), vec3(0.35, 0.2, 0.6), above) * light * aurora;
			}
		}
	}
	if (moon > 0.0) {
		float angle = (x - 0.5) * TAU;
		float rise = radians(up);
		vec3 painted = vec3(sin(angle) * cos(rise), sin(rise), cos(angle) * cos(rise));
		vec3 place = normalize(vec3(-0.45, 0.52, -0.75));
		float away = degrees(acos(clamp(dot(painted, place), -1.0, 1.0)));
		if (away < 4.2) {
			float spots = step(0.62, around(x, 240.0, up * 0.7));
			color = vec3(0.86, 0.88, 0.8) * moon * (1.0 - 0.16 * spots);
		} else {
			color += vec3(0.3, 0.34, 0.42) * moon * floor(max(0.0, 1.0 - away / 22.0) * 5.0) / 5.0 * 0.5;
		}
	}
	if (clouds > 0.0) {
		float drift = x + TIME * 0.0012;
		drift -= floor(drift);
		float puff = around(drift, 14.0, up * 0.09) * 0.6 + around(drift, 41.0, up * 0.22 + 5.0) * 0.4;
		float thick = smoothstep(1.0 - clouds * 0.62, 1.05, puff + 0.25);
		color = mix(color, cloud_color, floor(thick * 4.0 + 0.5) / 4.0 * 0.85);
	}

	bool rock = false;
	if (shape == 1) {
		// A cavern: stalactites of the high ceiling, a far row and a near, darker one.
		float far_tip = 40.0 - 24.0 * spikes(x, 44.0, 1.0, 1.4) - 3.0 * around(x, 120.0, 1.0);
		float near_tip = 58.0 - 30.0 * spikes(x, 24.0, 5.0, 1.6) - 3.0 * around(x, 90.0, 4.0);
		float rough = around(x, 180.0, up * 0.35);
		rock = up > min(far_tip, near_tip);
		if (up > far_tip) {
			color = shape_color * (0.75 + 0.5 * floor(rough * 3.0) / 3.0);
			color *= 1.0 + 0.7 * (1.0 - smoothstep(0.0, 5.0, up - far_tip));
		}
		if (up > near_tip) {
			color = shape_color * (0.35 + 0.3 * floor(rough * 3.0) / 3.0);
			color *= 1.0 + 0.6 * (1.0 - smoothstep(0.0, 4.0, up - near_tip));
		}
	} else if (shape == 2) {
		// Fir tops behind the wall: a far row and a near, darker one, with ragged branches.
		float ragged = 2.2 * fract(up * 0.34);
		float far_top = 13.0 + 15.0 * spikes(x, 70.0, 2.0, 0.8) - ragged;
		float near_top = 9.0 + 24.0 * spikes(x, 38.0, 8.0, 0.8) - ragged * 1.4;
		if (up < far_top) {
			color = mix(shape_color, horizon, 0.35);
		}
		if (up < near_top) {
			color = shape_color * 0.6;
		}
	} else if (shape == 3) {
		float far_top = 14.0 + 13.0 * spikes(x, 17.0, 3.0, 1.0) + 2.5 * around(x, 110.0, 2.0);
		float near_top = 9.0 + 12.0 * spikes(x, 11.0, 6.0, 0.9) + 2.5 * around(x, 90.0, 6.0);
		if (up < far_top) {
			color = mix(shape_color, horizon, 0.4);
			color = mix(color, horizon * 1.5, step(far_top - 3.5 + 2.0 * hash(cell), up) * 0.6);
		}
		if (up < near_top) {
			color = shape_color * 0.65;
		}
	}
	if (glints > 0.0 && (rock || (shape != 1 && up > 12.0))) {
		// Ore and crystals in the rock, sparks over the lava.
		float roll = hash(cell + 41.0);
		if (roll > 1.0 - 0.004 * glints) {
			color += glint_color * (0.4 + 0.35 * sin(TIME * (0.4 + hash(cell + 5.0)) + roll * 700.0));
		}
	}
	ALBEDO = color * dim;
}
