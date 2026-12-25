// Enemy picture: like the normal Sprite3D (unshaded, turns to the camera around the Y axis,
// leans towards it when high up (`tilt`),
// alpha cut), but `flash` (0..1) paints it white for the hit flash. The sprite's modulate comes in
// as the vertex COLOR; the sheet is set by Enemy._set_sheet (a custom material does not get it).
// Also: `outline` = a bright edge while it winds up, `lean` = tips forwards / backwards in the
// picture, `appear` = grows out of the floor when it arrives. See-through (COLOR.a) is a pixel
// pattern, so half-visible ghosts really show.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D sprite_texture : source_color, filter_nearest;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
// 0 = upright (turns only around Y); 1 = faces the camera fully, also up/down. High in the air
// (a flying dragon) Enemy sets a bit of it, so the picture leans down towards the player.
uniform float tilt : hint_range(0.0, 1.0) = 0.0;
// Radians the picture is tipped (around its middle).
uniform float lean = 0.0;
// Pictures across and down in the sheet.
uniform vec2 grid = vec2(1.0);
// Colour of the edge, a = how bright (0 = none).
uniform vec4 outline = vec4(1.0, 0.6, 0.2, 0.0);
// 0 = not there yet, 1 = complete.
uniform float appear : hint_range(0.0, 1.0) = 1.0;
uniform vec3 appear_color = vec3(1.0, 0.6, 0.2);
// Right in front of the eyes the picture gets see-through (metres: full there, thinnest here), so
// a boss standing on the player does not fill the whole view.
uniform float near_full = 1.7;
uniform float near_thin = 0.7;
varying flat float nearness;

void vertex() {
	// Billboard around Y (as BaseMaterial3D.BILLBOARD_FIXED_Y), keeping the node's scale.
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 forward = normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0)));
	// Tilt: the front turns part of the way to the camera (around the picture's own right axis).
	vec3 to_camera = normalize(INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz);
	to_camera = normalize(to_camera - right * dot(to_camera, right));
	forward = normalize(mix(forward, to_camera, tilt));
	vec3 up = normalize(cross(forward, right));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right, 0.0),
		vec4(up, 0.0),
		vec4(forward, 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	nearness = clamp((length((INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz).xz) - near_thin) / (near_full - near_thin), 0.35, 1.0);
	VERTEX.xy = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * VERTEX.xy;
}

// How solid the sheet is at `at`; 0 outside the picture `cell` (its neighbours do not count).
float solid(vec2 at, vec2 cell) {
	vec2 inside = step(abs(at * grid - cell - 0.5), vec2(0.5));
	return texture(sprite_texture, at).a * inside.x * inside.y;
}

// 4 x 4 pattern: which of 16 pixels go first when something fades.
float pattern(vec2 pixel) {
	vec2 p = floor(mod(pixel + 0.01, 4.0));
	vec2 q = floor(p / 2.0);
	vec2 r = p - q * 2.0;
	float low = r.x * 2.0 + r.y * 3.0 - 4.0 * r.x * r.y;
	float high = q.x * 2.0 + q.y * 3.0 - 4.0 * q.x * q.y;
	return (low * 4.0 + high + 0.5) / 16.0;
}

void fragment() {
	vec4 picture = texture(sprite_texture, UV);
	vec2 size = vec2(textureSize(sprite_texture, 0));
	vec2 cell = floor(UV * grid);
	vec2 pixel = floor(UV * size);
	vec3 color = mix(picture.rgb * COLOR.rgb, vec3(1.0), flash);
	bool there = picture.a >= 0.5;
	// Thinned out right in front of the eyes: no edge, it would fill the view with big pixels.
	float edge_on = outline.a * smoothstep(0.6, 1.0, nearness);
	if (!there && edge_on > 0.0) {
		vec2 d = 1.0 / size;
		float near = max(max(solid(UV + vec2(d.x, 0.0), cell), solid(UV - vec2(d.x, 0.0), cell)),
				max(solid(UV + vec2(0.0, d.y), cell), solid(UV - vec2(0.0, d.y), cell)));
		if (near >= 0.5 && pattern(pixel) < edge_on) {
			there = true;
			color = outline.rgb;
		}
	} else if (there && edge_on > 0.0) {
		color = mix(color, outline.rgb, edge_on * 0.22);
	}
	if (appear < 1.0) {
		// From the feet up; the edge of what is there already glows.
		float height = 1.0 - (UV.y * grid.y - cell.y);
		float edge = appear * 1.15 - height;
		if (edge < 0.0) {
			there = false;
		}
		color = mix(appear_color * 1.3, color, smoothstep(0.02, 0.22, edge));
	}
	// The near fade is made of screen pixels: finer than the big sprite pixels up close.
	if (!there || pattern(pixel) >= COLOR.a || pattern(floor(FRAGCOORD.xy)) >= nearness) {
		discard;
	}
	ALBEDO = color;
}
